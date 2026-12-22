from __future__ import annotations

import hashlib
from pathlib import Path

import pandas as pd


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "data" / "L68" / "L68出入库.xlsx"
TARGET = ROOT / "data" / "L68" / "L68出入库.csv"


def main() -> None:
    if not SOURCE.exists():
        raise FileNotFoundError(f"找不到源文件：{SOURCE}")

    # 读取第一个工作表，保留原始列和全部数据行。
    df = pd.read_excel(SOURCE, sheet_name=0)

    # 将常见日期列标准化为 YYYY-MM-DD，其他列不做业务口径变更。
    date_candidates = {"日期", "业务日期", "单据日期", "date", "Date"}
    for column in df.columns:
        if str(column).strip() in date_candidates:
            parsed = pd.to_datetime(df[column], errors="coerce")
            valid = df[column].notna()
            if parsed[valid].notna().all():
                df[column] = parsed.dt.strftime("%Y-%m-%d")
            break

    TARGET.parent.mkdir(parents=True, exist_ok=True)
    df.to_csv(TARGET, index=False, encoding="utf-8-sig")

    digest = hashlib.sha256(TARGET.read_bytes()).hexdigest()
    print(f"源文件：{SOURCE.relative_to(ROOT)}")
    print(f"输出文件：{TARGET.relative_to(ROOT)}")
    print(f"数据行数：{len(df)}")
    print(f"列数：{len(df.columns)}")
    print(f"列名：{list(df.columns)}")
    print(f"CSV大小：{TARGET.stat().st_size:,} bytes")
    print(f"SHA-256：{digest}")


if __name__ == "__main__":
    main()
