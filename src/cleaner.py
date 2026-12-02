"""物料出入库数据清洗模块。

负责把 SQL 导出的日粒度 Excel 转成可直接用于分析和绘图的干净数据，
并同步产出质量报告。流量字段与库存快照字段采用不同处理规则。
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List, Optional, Union

import numpy as np
import pandas as pd

MATERIAL_COL = "物料"
DATE_COL = "日期"
FLAG_COL = "_quality_flag"

FLOW_COLUMNS: List[str] = [
    "销售出货数量",
    "入库量",
    "采购下单量",
    "采购销售订单",
    "库存销售订单量",
    "采购销售订单剔除计划用户",
    "销售订单借货量",
]
SNAPSHOT_COLUMNS: List[str] = ["库存数", "库存有效量", "期末库存额"]
REQUIRED_COLUMNS: List[str] = [MATERIAL_COL, DATE_COL] + FLOW_COLUMNS
ALL_METRIC_COLUMNS: List[str] = FLOW_COLUMNS + SNAPSHOT_COLUMNS

REPORT_COLUMNS = ["规则", "物料", "日期", "字段", "原始值", "处理后值", "说明"]


@dataclass
class CleanResult:
    """清洗结果。"""

    data: pd.DataFrame
    quality_report: pd.DataFrame

    @property
    def issue_count(self) -> int:
        return len(self.quality_report)


def _add_issue(
    report: List[Dict],
    rule: str,
    material: object = "",
    date: object = None,
    column: str = "",
    original: object = None,
    new: object = None,
    message: str = "",
) -> None:
    report.append(
        {
            "规则": rule,
            "物料": "" if material is None or pd.isna(material) else str(material),
            "日期": "" if date is None or pd.isna(date) else str(date),
            "字段": column,
            "原始值": original,
            "处理后值": new,
            "说明": message,
        }
    )


def _append_flag(work: pd.DataFrame, index: object, flag: str) -> None:
    current = str(work.at[index, FLAG_COL]).strip()
    work.at[index, FLAG_COL] = f"{current}|{flag}".strip("|") if current else flag


def clean_dataframe(df: pd.DataFrame) -> CleanResult:
    """清洗 DataFrame，返回干净数据和质量报告。"""
    if not isinstance(df, pd.DataFrame):
        raise TypeError("df 必须是 pandas.DataFrame")

    raw = df.copy()
    raw.columns = [str(column).strip() for column in raw.columns]

    missing = [column for column in REQUIRED_COLUMNS if column not in raw.columns]
    if missing:
        raise ValueError(f"缺少必填列: {', '.join(missing)}")

    report: List[Dict] = []
    work = raw.copy()

    # 1. 可选库存列：多物料导出文件可能没有，补空值后走前向填充逻辑
    for column in SNAPSHOT_COLUMNS:
        if column not in work.columns:
            work[column] = np.nan
            _add_issue(
                report,
                rule="MISSING_OPTIONAL_COLUMN",
                column=column,
                message="可选库存列缺失，已补为空值，相关库存指标置空",
            )

    # 2. 日期解析
    work[DATE_COL] = pd.to_datetime(work[DATE_COL], errors="coerce")
    invalid_date = work[DATE_COL].isna()
    for index in work.index[invalid_date]:
        _add_issue(
            report,
            rule="INVALID_DATE",
            material=work.at[index, MATERIAL_COL],
            original=raw.at[index, DATE_COL] if index in raw.index else None,
            message="日期无法解析，该行已剔除",
        )
    work = work.loc[~invalid_date].copy()

    # 3. 物料编码标准化
    work[MATERIAL_COL] = work[MATERIAL_COL].astype(str).str.strip().replace("", np.nan)
    invalid_material = work[MATERIAL_COL].isna() | work[MATERIAL_COL].str.lower().isin(["nan", "none"])
    for index in work.index[invalid_material]:
        _add_issue(
            report,
            rule="INVALID_MATERIAL",
            original=work.at[index, MATERIAL_COL],
            message="物料编码为空，该行已剔除",
        )
    work = work.loc[~invalid_material].copy()

    # 4. 数值列转换
    for column in ALL_METRIC_COLUMNS:
        converted = pd.to_numeric(work[column], errors="coerce")
        invalid_value = converted.isna() & work[column].notna()
        for index in work.index[invalid_value]:
            _add_issue(
                report,
                rule="INVALID_NUMERIC",
                material=work.at[index, MATERIAL_COL],
                date=work.at[index, DATE_COL],
                column=column,
                original=work.at[index, column],
                message="无法转换为数值，按空值处理",
            )
        work[column] = converted

    # 5. 按物料 + 日期排序并聚合重复键
    work = work.sort_values([MATERIAL_COL, DATE_COL]).reset_index(drop=True)
    duplicated = work.duplicated([MATERIAL_COL, DATE_COL], keep=False)
    if duplicated.any():
        keys = work.loc[duplicated, [MATERIAL_COL, DATE_COL]].drop_duplicates()
        _add_issue(
            report,
            rule="DUPLICATE_KEY",
            message=f"发现 {len(keys)} 个重复物料+日期组合，流量求和、快照取最后有效值",
        )
        aggregation = {column: "sum" for column in FLOW_COLUMNS}
        aggregation.update({column: "last" for column in SNAPSHOT_COLUMNS})
        work = work.groupby([MATERIAL_COL, DATE_COL], as_index=False, sort=True).agg(aggregation)

    work[FLAG_COL] = ""

    # 6. 流量负值归零
    for column in FLOW_COLUMNS:
        negative = work[column] < 0
        for index in work.index[negative]:
            _add_issue(
                report,
                rule="NEGATIVE_FLOW",
                material=work.at[index, MATERIAL_COL],
                date=work.at[index, DATE_COL],
                column=column,
                original=work.at[index, column],
                new=0,
                message="流量字段出现负值，已归零",
            )
            _append_flag(work, index, "NEGATIVE_FLOW")
        work.loc[negative, column] = 0.0

    # 7. 流量空值填 0
    for column in FLOW_COLUMNS:
        empty = work[column].isna()
        if empty.any():
            _add_issue(
                report,
                rule="MISSING_FLOW_FILLED_ZERO",
                column=column,
                new=0,
                message=f"{int(empty.sum())} 个空值已填 0",
            )
        work[column] = work[column].fillna(0.0)

    # 8. 库存快照前向填充；末行快照为 0 时回退到最近非零值并标记
    work[SNAPSHOT_COLUMNS] = work.groupby(MATERIAL_COL)[SNAPSHOT_COLUMNS].ffill()
    for material, index_group in work.groupby(MATERIAL_COL).groups.items():
        indexes = list(index_group)
        for column in SNAPSHOT_COLUMNS:
            series = work.loc[indexes, column]
            valid = series.dropna()
            if valid.empty:
                continue
            last_index = valid.index[-1]
            if work.at[last_index, column] != 0:
                continue
            nonzero = valid[valid != 0]
            if nonzero.empty:
                continue
            previous_index = nonzero.index[-1]
            fallback_value = work.at[previous_index, column]
            work.at[last_index, column] = fallback_value
            _add_issue(
                report,
                rule="SNAPSHOT_ZERO_FALLBACK",
                material=material,
                date=work.at[last_index, DATE_COL],
                column=column,
                original=0,
                new=fallback_value,
                message=f"最新快照为 0，已回退到 {work.at[previous_index, DATE_COL]:%Y-%m-%d} 的值；请人工确认",
            )
            _append_flag(work, last_index, "SNAPSHOT_ZERO_FALLBACK")

    quality_report = pd.DataFrame(report, columns=REPORT_COLUMNS)
    work = work.reset_index(drop=True)
    return CleanResult(data=work, quality_report=quality_report)


def load_and_clean(
    path: Union[str, Path],
    sheet_name: Union[str, int] = 0,
) -> CleanResult:
    """读取 Excel 并清洗。"""
    frame = pd.read_excel(path, sheet_name=sheet_name)
    return clean_dataframe(frame)


def clean_excel(
    input_path: Union[str, Path],
    output_dir: Optional[Union[str, Path]] = None,
    cleaned_name: str = "cleaned_data.xlsx",
    quality_name: str = "quality_report.xlsx",
    sheet_name: Union[str, int] = 0,
) -> CleanResult:
    """读取、清洗，可选把清洗结果和质量报告写入输出目录。"""
    result = load_and_clean(input_path, sheet_name=sheet_name)
    if output_dir is not None:
        directory = Path(output_dir)
        directory.mkdir(parents=True, exist_ok=True)
        result.data.to_excel(directory / cleaned_name, index=False)
        result.quality_report.to_excel(directory / quality_name, index=False)
    return result


def main() -> None:
    import argparse

    project_root = Path(__file__).resolve().parents[1]
    parser = argparse.ArgumentParser(description="清洗物料出入库 Excel")
    parser.add_argument(
        "--input",
        default=str(project_root / "data" / "LAURA-68出入库.xlsx"),
        help="输入 Excel 路径",
    )
    parser.add_argument("--sheet", default="0", help="工作表名或序号")
    parser.add_argument("--output-dir", default=None, help="清洗结果输出目录")
    args = parser.parse_args()

    sheet: Union[str, int] = int(args.sheet) if args.sheet.isdigit() else args.sheet
    result = clean_excel(args.input, output_dir=args.output_dir, sheet_name=sheet)
    print(f"清洗完成: {len(result.data)} 行, 质量问题 {result.issue_count} 条")
    if result.issue_count:
        print(result.quality_report.to_string(index=False))


if __name__ == "__main__":
    main()
