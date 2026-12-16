"""HsAnalyze 项目统一程序入口。

业务程序按 DT0-DT8 分目录维护；src 根目录只保留本入口。

示例：
  python -m src.main import-raw --source data/L68出入库.xlsx
  python -m src.main clean --input <清洗输入文件>
  python -m src.main charts
"""
from __future__ import annotations

import argparse
import importlib
import sys

MODULES = {
    "import-raw": "src.DT1_数据获取.import_material_inventory_data",
    "clean": "src.DT2_数据清洗.cleaner",
    "charts": "src.DT7_分析报告与输出.chart_analysis",
}

def main() -> int:
    parser = argparse.ArgumentParser(description="HsAnalyze 物料安全库存分析统一入口")
    parser.add_argument("module", nargs="?", choices=tuple(MODULES))
    args, remainder = parser.parse_known_args()
    if args.module is None:
        parser.print_help()
        return 0
    module = importlib.import_module(MODULES[args.module])
    sys.argv = [MODULES[args.module], *remainder]
    module.main()
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
