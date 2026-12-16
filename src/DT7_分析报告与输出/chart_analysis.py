"""基于清洗后的物料出入库数据生成分析图表。"""

from __future__ import annotations

from pathlib import Path

import matplotlib

matplotlib.use("Agg")

import matplotlib.pyplot as plt
import pandas as pd
from matplotlib import font_manager

from src.DT2_数据清洗.cleaner import DATE_COL, FLAG_COL, MATERIAL_COL, CleanResult, clean_excel

PROJECT_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_INPUT = PROJECT_ROOT / "data" / "LAURA-68出入库.xlsx"
OUTPUT_DIR = PROJECT_ROOT / "output"
CHART_DIR = OUTPUT_DIR / "charts"


def setup_chinese_font() -> str:
    """选择可用的中文字体，避免图表中文显示为方块。"""
    candidates = [
        "Microsoft YaHei",
        "SimHei",
        "SimSun",
        "KaiTi",
        "Arial Unicode MS",
        "Noto Sans CJK SC",
        "Source Han Sans SC",
    ]
    available = {font.name for font in font_manager.fontManager.ttflist}
    chosen = next((name for name in candidates if name in available), "DejaVu Sans")
    plt.rcParams["font.sans-serif"] = [chosen, "DejaVu Sans"]
    plt.rcParams["axes.unicode_minus"] = False
    return chosen


def _format_date_axis(axes) -> None:
    for ax in axes:
        ax.grid(alpha=0.25)
        ax.legend(loc="best", fontsize=9)
    axes[-1].tick_params(axis="x", labelrotation=20)


def _draw_sales(ax: plt.Axes, frame: pd.DataFrame) -> None:
    dates = frame[DATE_COL]
    ship = frame["销售出货数量"]
    ax.plot(dates, ship, color="#b8d8eb", linewidth=1, label="日出货量")
    for window, color in [(7, "#d62728"), (14, "#ff7f0e"), (30, "#2ca02c")]:
        ax.plot(
            dates,
            ship.rolling(window, min_periods=1).mean(),
            color=color,
            linewidth=2,
            label=f"{window}日均线",
        )
    ax.set_title("销售出货趋势")
    ax.set_ylabel("数量")


def _draw_inout(ax: plt.Axes, frame: pd.DataFrame) -> None:
    dates = frame[DATE_COL]
    inbound = frame["入库量"]
    outbound = frame["销售出货数量"]
    ax.plot(dates, inbound, color="#2ca02c", linewidth=1.4, label="入库量")
    ax.fill_between(dates, inbound, alpha=0.14, color="#2ca02c")
    ax.plot(dates, outbound, color="#d62728", linewidth=1.4, label="销售出货数量")
    ax.fill_between(dates, outbound, alpha=0.12, color="#d62728")
    ax.set_title("入库与出货对比")
    ax.set_ylabel("数量")


def _draw_inventory(ax: plt.Axes, frame: pd.DataFrame) -> None:
    dates = frame[DATE_COL]
    ax.plot(dates, frame["库存数"], color="#1f77b4", linewidth=1.6, label="库存数")
    ax.plot(dates, frame["库存有效量"], color="#ff7f0e", linewidth=1.6, label="库存有效量")
    flagged = frame[frame[FLAG_COL].str.contains("SNAPSHOT_ZERO_FALLBACK", na=False)]
    if not flagged.empty:
        ax.scatter(
            flagged[DATE_COL],
            flagged["库存有效量"],
            color="red",
            s=55,
            zorder=5,
            label="快照回退标记",
        )
        point = flagged.iloc[-1]
        previous = frame[
            (frame[DATE_COL] < point[DATE_COL]) & (frame["库存有效量"] > 0)
        ].iloc[-1]
        ax.annotate(
            f"{point[DATE_COL]:%m-%d} 快照为 0，\n已回退至 {previous[DATE_COL]:%m-%d}",
            xy=(point[DATE_COL], point["库存有效量"]),
            xytext=(-125, 30),
            textcoords="offset points",
            fontsize=9,
            color="red",
            arrowprops=dict(arrowstyle="->", color="red", lw=1),
        )
    ax.set_title("库存与可用库存（清洗后）")
    ax.set_ylabel("数量")


def _draw_orders(ax: plt.Axes, frame: pd.DataFrame) -> None:
    dates = frame[DATE_COL]
    order_total = frame["采购销售订单剔除计划用户"] + frame["库存销售订单量"]
    ax.plot(
        dates,
        order_total.rolling(14, min_periods=1).mean(),
        color="#9467bd",
        linewidth=2,
        label="订单量(14日均)",
    )
    ax.plot(
        dates,
        frame["销售出货数量"].rolling(14, min_periods=1).mean(),
        color="#d62728",
        linewidth=2,
        label="出货量(14日均)",
    )
    ax.set_title("在手订单与出货对比")
    ax.set_ylabel("数量(14日均)")


def _save_figure(fig: plt.Figure, path: Path) -> None:
    fig.autofmt_xdate()
    fig.tight_layout()
    fig.savefig(path, dpi=160, bbox_inches="tight")
    plt.close(fig)


def generate_charts(result: CleanResult, chart_dir: Path = CHART_DIR) -> list[Path]:
    """生成单图和分析仪表盘，返回图片路径列表。"""
    chart_dir.mkdir(parents=True, exist_ok=True)
    frame = result.data
    material = str(frame[MATERIAL_COL].iloc[0]) if not frame.empty else "物料"

    chart_specs = [
        (_draw_sales, f"01_{material}_销售出货趋势.png", "销售出货趋势分析"),
        (_draw_inout, f"02_{material}_出入库对比.png", "出入库对比分析"),
        (_draw_inventory, f"03_{material}_库存与可用库存.png", "库存与可用库存分析"),
        (_draw_orders, f"04_{material}_订单与出货对比.png", "订单与出货对比分析"),
    ]

    generated: list[Path] = []
    for draw, filename, title in chart_specs:
        fig, ax = plt.subplots(figsize=(13, 5.5))
        draw(ax, frame)
        ax.set_title(f"{title}（{material}，清洗后）", fontsize=13)
        _format_date_axis([ax])
        path = chart_dir / filename
        _save_figure(fig, path)
        generated.append(path)

    fig, axes = plt.subplots(2, 2, figsize=(16, 10))
    _draw_sales(axes[0, 0], frame)
    _draw_inout(axes[0, 1], frame)
    _draw_inventory(axes[1, 0], frame)
    _draw_orders(axes[1, 1], frame)
    _format_date_axis(axes.ravel())
    fig.suptitle(f"{material} 综合分析仪表盘（清洗后数据）", fontsize=16)
    dashboard = chart_dir / f"05_{material}_综合分析仪表盘.png"
    _save_figure(fig, dashboard)
    generated.append(dashboard)
    return generated


def print_summary(result: CleanResult) -> None:
    """打印关键统计，便于命令行核对图表结论。"""
    frame = result.data
    end_date = frame[DATE_COL].max()
    recent = lambda days: frame[frame[DATE_COL] > end_date - pd.Timedelta(days=days)]["销售出货数量"]
    avg7, avg14, avg30 = (recent(n).mean() for n in (7, 14, 30))
    std30 = recent(30).std()
    latest = frame.iloc[-1]
    fallback = frame[frame[FLAG_COL].str.contains("SNAPSHOT_ZERO_FALLBACK", na=False)]

    print(f"数据区间: {frame[DATE_COL].min():%Y-%m-%d} ~ {end_date:%Y-%m-%d}，共 {len(frame)} 行")
    print(f"近7/14/30日均销: {avg7:.1f} / {avg14:.1f} / {avg30:.1f}，近30日标准差 {std30:.1f}")
    print(f"最新可用库存: {latest['库存有效量']:.1f}（日期 {latest[DATE_COL]:%Y-%m-%d}）")
    print(f"质量问题: {result.issue_count} 条，其中快照回退 {len(fallback)} 行")


def main() -> None:
    font = setup_chinese_font()
    result = clean_excel(
        DEFAULT_INPUT,
        output_dir=OUTPUT_DIR,
        cleaned_name="cleaned_data.xlsx",
        quality_name="quality_report.xlsx",
    )
    images = generate_charts(result)
    print_summary(result)
    print(f"中文字体: {font}")
    print(f"清洗数据: {OUTPUT_DIR / 'cleaned_data.xlsx'}")
    print(f"质量报告: {OUTPUT_DIR / 'quality_report.xlsx'}")
    print(f"生成图片 {len(images)} 张，目录: {CHART_DIR}")
    for image in images:
        print(f"  - {image}")


if __name__ == "__main__":
    main()
