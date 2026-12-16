#!/usr/bin/env python3
"""Import the material daily Excel extract into a raw SQLite staging database.

The import deliberately preserves source values as text. Business meanings,
zero/null handling, and derived inventory logic are not inferred at this stage.
"""
from __future__ import annotations

import argparse
import json
import sqlite3
from collections import Counter
from datetime import date, datetime
from decimal import Decimal, InvalidOperation
from pathlib import Path
from typing import Any

from openpyxl import load_workbook

PROJECT_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SOURCE = PROJECT_ROOT / "data" / "L68出入库.xlsx"
DEFAULT_DB = PROJECT_ROOT / "data" / "material_inventory_analysis.db"
DEFAULT_REPORT = PROJECT_ROOT / "output" / "material_inventory_import_report.json"
SHEET_NAME = "Sheet1"

# Stable technical names; source headers are retained separately in metadata.
FIELDS = [
    ("material_code", "料号"),
    ("rank_raw", "排名"),
    ("trade_date_raw", "交易日期"),
    ("shipped_qty_raw", "出货数量"),
    ("received_qty_raw", "入库数量"),
    ("purchase_order_placed_qty_raw", "采购单下单量"),
    ("purchase_sales_order_new_qty_raw", "采购销售订"),
    ("inventory_sales_order_new_qty_raw", "库存量"),
    ("guangdong_plan_order_qty_raw", "广东计划订单"),
    ("daily_borrow_qty_raw", "当天借货量"),
    ("stock_qty_snapshot_raw", "库存数"),
    ("available_stock_qty_snapshot_raw", "库存有效量"),
    ("ending_inventory_amount_raw", "期末库存额"),
    ("purchase_order_qty_snapshot_raw", "采购下单量"),
    ("purchase_remaining_qty_snapshot_raw", "采购剩余量"),
    ("purchase_unallocated_remaining_qty_snapshot_raw", "采购分货剩余量"),
    ("purchase_sales_order_qty_snapshot_raw", "采购销售订单量"),
    ("inventory_sales_order_qty_snapshot_raw", "库存销售订单量"),
    ("sales_order_borrow_qty_snapshot_raw", "销售订单借货量"),
    ("purchase_sales_order_excluding_plan_qty_snapshot_raw", "采购销售订单剔除计划用户量"),
]

NUMERIC_FIELDS = [name for name, _ in FIELDS if name not in {"material_code", "trade_date_raw"}]


def to_raw_text(value: Any) -> str | None:
    if value is None:
        return None
    if isinstance(value, (datetime, date)):
        return value.isoformat(sep=" ") if isinstance(value, datetime) else value.isoformat()
    return str(value).strip()


def is_numeric(value: str | None) -> bool:
    if value is None or value == "":
        return True
    try:
        Decimal(value.replace(",", ""))
        return True
    except (InvalidOperation, ValueError):
        return False


def main() -> None:
    parser = argparse.ArgumentParser(description="导入物料每日出入库 Excel 到 SQLite 原始数据层")
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--db", type=Path, default=DEFAULT_DB)
    parser.add_argument("--report", type=Path, default=DEFAULT_REPORT)
    parser.add_argument("--sheet", default=SHEET_NAME)
    args = parser.parse_args()

    if not args.source.is_file():
        raise FileNotFoundError(f"找不到源 Excel：{args.source}")

    workbook = load_workbook(args.source, read_only=True, data_only=True)
    try:
        if args.sheet not in workbook.sheetnames:
            raise ValueError(f"工作表不存在：{args.sheet}；实际工作表：{workbook.sheetnames}")
        worksheet = workbook[args.sheet]
        iterator = worksheet.iter_rows(values_only=True)
        headers = next(iterator, None)
        expected_headers = [header for _, header in FIELDS]
        actual_headers = [to_raw_text(v) for v in (headers or ())]
        if actual_headers[: len(expected_headers)] != expected_headers:
            raise ValueError(
                "Excel 表头与已确认的 20 列不一致。\n"
                f"期望：{expected_headers}\n实际：{actual_headers}"
            )

        records: list[tuple[int, ...] | tuple[Any, ...]] = []
        for source_row, row in enumerate(iterator, start=2):
            values = list(row[: len(FIELDS)])
            if len(values) < len(FIELDS):
                values.extend([None] * (len(FIELDS) - len(values)))
            if all(value is None for value in values):
                continue
            records.append((source_row, *(to_raw_text(value) for value in values)))
    finally:
        workbook.close()

    args.db.parent.mkdir(parents=True, exist_ok=True)
    args.report.parent.mkdir(parents=True, exist_ok=True)

    column_sql = ",\n".join(f'"{name}" TEXT' for name, _ in FIELDS)
    placeholders = ", ".join("?" for _ in range(len(FIELDS) + 1))
    field_names = ", ".join(f'"{name}"' for name, _ in FIELDS)

    with sqlite3.connect(args.db) as connection:
        connection.execute("PRAGMA foreign_keys = ON")
        connection.execute("DROP TABLE IF EXISTS material_daily_raw")
        connection.execute(
            f"""CREATE TABLE material_daily_raw (
                source_row INTEGER PRIMARY KEY,
                {column_sql},
                imported_at TEXT NOT NULL DEFAULT (datetime('now'))
            )"""
        )
        connection.executemany(
            f"INSERT INTO material_daily_raw (source_row, {field_names}) VALUES ({placeholders})",
            records,
        )
        connection.execute("CREATE INDEX idx_material_daily_raw_code_date "
                           "ON material_daily_raw(material_code, trade_date_raw)")
        connection.execute("CREATE INDEX idx_material_daily_raw_date "
                           "ON material_daily_raw(trade_date_raw)")

        total_rows = connection.execute("SELECT COUNT(*) FROM material_daily_raw").fetchone()[0]
        material_count = connection.execute(
            "SELECT COUNT(DISTINCT material_code) FROM material_daily_raw "
            "WHERE material_code IS NOT NULL AND material_code <> ''"
        ).fetchone()[0]
        date_range = connection.execute(
            "SELECT MIN(trade_date_raw), MAX(trade_date_raw) FROM material_daily_raw"
        ).fetchone()
        duplicate_groups = connection.execute(
            """SELECT COUNT(*) FROM (
                   SELECT material_code, trade_date_raw
                   FROM material_daily_raw
                   GROUP BY material_code, trade_date_raw
                   HAVING COUNT(*) > 1
               )"""
        ).fetchone()[0]

        profiles: dict[str, dict[str, int]] = {}
        for field in [name for name, _ in FIELDS]:
            values = [row[0] for row in connection.execute(
                f'SELECT "{field}" FROM material_daily_raw'
            )]
            profile = {
                "blank_count": sum(value is None or value == "" for value in values),
                "zero_count": sum(value is not None and value.strip() in {"0", "0.0", "0.00"} for value in values),
            }
            if field in NUMERIC_FIELDS:
                profile["non_numeric_count"] = sum(not is_numeric(value) for value in values)
            profiles[field] = profile

        daily_rows = connection.execute(
            """SELECT trade_date_raw, COUNT(*) AS row_count,
                      COUNT(DISTINCT material_code) AS material_count
               FROM material_daily_raw
               GROUP BY trade_date_raw
               ORDER BY trade_date_raw"""
        ).fetchall()

    report = {
        "source_file": str(args.source.relative_to(PROJECT_ROOT)) if args.source.is_relative_to(PROJECT_ROOT) else args.source.name,
        "sheet": args.sheet,
        "database_file": str(args.db.relative_to(PROJECT_ROOT)) if args.db.is_relative_to(PROJECT_ROOT) else args.db.name,
        "source_headers": expected_headers,
        "imported_rows": total_rows,
        "distinct_material_count": material_count,
        "date_min": date_range[0],
        "date_max": date_range[1],
        "duplicate_material_date_groups": duplicate_groups,
        "field_profiles": profiles,
        "daily_row_counts": [
            {"trade_date": row[0], "row_count": row[1], "distinct_material_count": row[2]}
            for row in daily_rows
        ],
        "notes": [
            "本次仅建立原始数据层，所有字段按文本保存，保留源值。",
            "尚未推断空值与零值的业务含义，也未计算安全库存。",
            "重复料号+交易日期仅报告，不自动删除。",
        ],
    }
    args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")

    print("===== 导入完成 =====")
    print(f"数据库：{args.db}")
    print(f"导入行数：{total_rows}")
    print(f"物料数：{material_count}")
    print(f"日期范围：{date_range[0]} 至 {date_range[1]}")
    print(f"重复的料号+日期组合：{duplicate_groups}")
    print(f"审计报告：{args.report}")


if __name__ == "__main__":
    main()
