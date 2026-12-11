"""Draw the article's maps and charts from the warehouse.

Usage: python -I analysis/charts.py docs/charts

Colours come from one sequential blue ramp (lighter is nearer, darker is further) and the text inks
of the site. Every chart has a plain title and a source line.
"""
import os
import sys
from pathlib import Path

import geopandas as gpd
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402
import psycopg  # noqa: E402
from dotenv import load_dotenv  # noqa: E402
from matplotlib.colors import BoundaryNorm, ListedColormap  # noqa: E402
from matplotlib.patches import Patch  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
load_dotenv(ROOT / ".env")

INK = "#191919"
INK_2 = "#666666"
RULE = "#e3e3e0"
BLUES = ["#84b9f3", "#519ced", "#2370cd", "#1757ac", "#0e3d7e"]  # validated ordinal ramp
ACCENT = "#1757ac"
MUTED = "#84b9f3"
SOURCE = "Population: WorldPop 2025. Facilities: Maina et al. (2019). Straight-line distance."

plt.rcParams.update({
    "font.family": "sans-serif",
    "font.sans-serif": ["Helvetica Neue", "Helvetica", "Arial", "DejaVu Sans"],
    "font.size": 10,
    "text.color": INK,
    "axes.labelcolor": INK_2,
    "xtick.color": INK_2,
    "ytick.color": INK,
    "axes.edgecolor": RULE,
    "figure.dpi": 100,
    "savefig.dpi": 200,
})


def query(sql):
    with psycopg.connect(host=os.environ["WAREHOUSE_HOST"], port=os.environ["WAREHOUSE_PORT"],
                         dbname=os.environ["WAREHOUSE_DB"], user=os.environ["WAREHOUSE_USER"],
                         password=os.environ["WAREHOUSE_PASSWORD"]) as conn:
        return pd.read_sql(sql, conn)


def titles(fig, title, subtitle):
    fig.text(0.02, 0.975, title, fontsize=14, fontweight="bold", va="top")
    fig.text(0.02, 0.925, subtitle, fontsize=10, color=INK_2, va="top")
    fig.text(0.02, 0.015, SOURCE, fontsize=8, color=INK_2, va="bottom")


def counties():
    df = query("select county_code, county_name, st_astext(geom) as wkt from staging.stg_boundaries__counties")
    return gpd.GeoDataFrame(df, geometry=gpd.GeoSeries.from_wkt(df.wkt), crs=4326).to_crs(
        "+proj=laea +lat_0=0.5 +lon_0=38 +datum=WGS84 +units=m +no_defs")


def distance_map(out):
    """Every populated square kilometre, coloured by its people's average distance to a public facility."""
    grid = query("""
        select floor(st_x(geom_laea) / 1000) * 1000 + 500 as x, floor(st_y(geom_laea) / 1000) * 1000 + 500 as y,
               sum(people * any_facility_m) / sum(people) / 1000 as km, sum(people) as people
        from intermediate.int_cell_access group by 1, 2""")
    bounds = [0, 2, 5, 10, 20, 1000]
    cmap, norm = ListedColormap(BLUES), BoundaryNorm(bounds, len(BLUES))
    fig, ax = plt.subplots(figsize=(8, 9))
    fig.subplots_adjust(left=0.02, right=0.98, top=0.88, bottom=0.05)
    c = counties()
    c.plot(ax=ax, facecolor="#f4f4f1", edgecolor="none")
    ax.scatter(grid.x, grid.y, c=grid.km, cmap=cmap, norm=norm, s=0.35, marker="s", linewidths=0)
    c.boundary.plot(ax=ax, color="white", linewidth=0.5)
    ax.set_axis_off()
    ax.set_aspect("equal")
    labels = ["Under 2 km", "2 to 5 km", "5 to 10 km", "10 to 20 km", "Over 20 km"]
    ax.legend(handles=[Patch(color=col, label=lab) for col, lab in zip(BLUES, labels)], loc="lower left",
              frameon=False, fontsize=9, title="Distance to the nearest\npublic facility", title_fontsize=9,
              alignment="left")
    titles(fig, "Distance to the nearest public health facility",
           "Each dot is a populated square kilometre, coloured by its residents' average straight-line distance")
    fig.savefig(out / "distance-map.png", facecolor="white")
    plt.close(fig)


def county_share_map(out, access):
    c = counties().merge(access[["county_code", "share_over_5km"]], on="county_code")
    bounds = [0, 0.02, 0.05, 0.10, 0.20, 1.0]
    cmap, norm = ListedColormap(BLUES), BoundaryNorm(bounds, len(BLUES))
    fig, ax = plt.subplots(figsize=(8, 9))
    fig.subplots_adjust(left=0.02, right=0.98, top=0.88, bottom=0.05)
    c.plot(ax=ax, column="share_over_5km", cmap=cmap, norm=norm, edgecolor="white", linewidth=0.6)
    for _, r in c.iterrows():
        if r.share_over_5km >= 0.2:
            p = r.geometry.representative_point()
            ax.annotate(f"{r.county_name}\n{r.share_over_5km:.0%}", (p.x, p.y), ha="center", va="center",
                        fontsize=7.5, color="white", fontweight="bold")
    ax.set_axis_off()
    ax.set_aspect("equal")
    labels = ["Under 2%", "2 to 5%", "5 to 10%", "10 to 20%", "Over 20%"]
    ax.legend(handles=[Patch(color=col, label=lab) for col, lab in zip(BLUES, labels)], loc="lower left",
              frameon=False, fontsize=9, title="Share of residents", title_fontsize=9, alignment="left")
    titles(fig, "People more than 5 km from a public facility, by county",
           "Share of each county's population, 2025")
    fig.savefig(out / "county-share-map.png", facecolor="white")
    plt.close(fig)


def bars(out, frame, column, title, subtitle, file_name, fmt, highlight=None, n=15):
    d = frame.sort_values(column, ascending=False).head(n).iloc[::-1]
    fig, ax = plt.subplots(figsize=(8, 0.34 * n + 1.6))
    fig.subplots_adjust(left=0.2, right=0.93, top=1 - 1.05 / (0.34 * n + 1.6), bottom=0.6 / (0.34 * n + 1.6))
    colors = [ACCENT if (highlight is None or highlight(r)) else MUTED for _, r in d.iterrows()]
    ax.barh(d.label, d[column], color=colors, height=0.68)
    for y, v in enumerate(d[column]):
        ax.text(v, y, " " + fmt(v), va="center", fontsize=9, color=INK)
    ax.spines[["top", "right", "bottom"]].set_visible(False)
    ax.tick_params(axis="x", bottom=False, labelbottom=False)
    ax.tick_params(axis="y", length=0)
    ax.set_xlim(0, d[column].max() * 1.15)
    titles(fig, title, subtitle)
    fig.savefig(out / file_name, facecolor="white")
    plt.close(fig)


def distance_bands(out):
    d = query("""select band_order, distance_band, round(sum(people)) as people from marts.mart_distance_bands
                 where facility_kind = 'Any public facility' group by 1, 2 order by 1""")
    fig, ax = plt.subplots(figsize=(8, 4.6))
    fig.subplots_adjust(left=0.06, right=0.98, top=0.8, bottom=0.16)
    colors = [BLUES[min(i, 4)] for i in [0, 0, 1, 2, 3, 4, 4]][: len(d)]
    ax.bar(d.distance_band, d.people / 1e6, color=colors, width=0.7)
    for x, v in enumerate(d.people / 1e6):
        ax.text(x, v, f"{v:.1f}m" if v >= 0.05 else f"{v * 1000:.0f}k", ha="center", va="bottom", fontsize=9)
    ax.spines[["top", "right", "left"]].set_visible(False)
    ax.tick_params(axis="y", left=False, labelleft=False)
    ax.tick_params(axis="x", length=0, colors=INK)
    titles(fig, "Kenyans by distance to the nearest public facility", "Millions of people, 2025")
    fig.savefig(out / "distance-bands.png", facecolor="white")
    plt.close(fig)


def main(out):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    access = query("select * from marts.mart_county_access")
    access["label"] = access.county_name
    distance_map(out)
    county_share_map(out, access)
    distance_bands(out)
    bars(out, access, "share_over_5km", "Counties with the most people far from a public facility",
         "Share of residents more than 5 km away in a straight line", "county-share-bars.png",
         lambda v: f"{v:.0%}")
    bars(out, access, "share_over_20km_hospital", "Counties where hospitals are furthest away",
         "Share of residents more than 20 km from a public hospital", "hospital-share-bars.png",
         lambda v: f"{v:.0%}")
    print("charts written to", out)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ROOT / "docs" / "charts")
