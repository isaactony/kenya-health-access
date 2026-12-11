"""Load the downloaded source files into the warehouse's raw schema, as delivered.

Usage: python -I ingest/load_raw.py data/raw

Every attribute is stored as text so a malformed value can never stop a load. Geometry is stored as
WKT text and the population raster as one row per populated 100 m cell (centre longitude, latitude
and people). Each file's SHA-256 goes into raw._loads, and an unchanged file is skipped.
"""
import hashlib
import io
import os
import sys
import zipfile
from pathlib import Path

import geopandas as gpd
import numpy as np
import openpyxl
import psycopg
import rasterio
from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parents[1]
load_dotenv(ROOT / ".env")


def connect():
    return psycopg.connect(
        host=os.environ["WAREHOUSE_HOST"], port=os.environ["WAREHOUSE_PORT"],
        dbname=os.environ["WAREHOUSE_DB"], user=os.environ["WAREHOUSE_USER"],
        password=os.environ["WAREHOUSE_PASSWORD"],
    )


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def copy_rows(cur, table, columns, rows):
    """Replace a raw table's contents with rows of text values."""
    cols = ", ".join(f'"{c}"' for c in columns)
    cur.execute(f"drop table if exists raw.{table}")
    cur.execute(f"create table raw.{table} ({', '.join(f'{chr(34)}{c}{chr(34)} text' for c in columns)})")
    n = 0
    with cur.copy(f"copy raw.{table} ({cols}) from stdin") as cp:
        for r in rows:
            cp.write_row([None if v is None else str(v) for v in r])
            n += 1
    return n


def kmhfl(path):
    ws = openpyxl.load_workbook(path, read_only=True).worksheets[0]
    rows = ws.iter_rows(values_only=True)
    header = [str(h).strip().lower().replace(" ", "_") for h in next(rows)]
    return header, (r for r in rows if any(v is not None for v in r))


def osm(path):
    with zipfile.ZipFile(path) as z:
        name = next(n for n in z.namelist() if n.endswith(".gpkg"))
        g = gpd.read_file(io.BytesIO(z.read(name)))
    g["geometry_wkt"] = g.geometry.to_wkt()
    g = g.drop(columns="geometry")
    return list(g.columns), g.itertuples(index=False, name=None)


def boundaries(path):
    """Counties (admin1) and sub-counties (admin2) in one table."""
    out = []
    with zipfile.ZipFile(path) as z:
        for level in (1, 2):
            g = gpd.read_file(io.BytesIO(z.read(next(n for n in z.namelist() if n.endswith(f"admin{level}.geojson")))))
            for _, r in g.iterrows():
                out.append((level, r[f"adm{level}_pcode"], r[f"adm{level}_name"],
                            r["adm1_pcode"] if level == 2 else None, r.geometry.wkt))
    return ["admin_level", "pcode", "name", "parent_pcode", "geometry_wkt"], out


def population(path):
    with rasterio.open(path) as r:
        a = r.read(1, masked=True)
        rows, cols = np.nonzero(~np.ma.getmaskarray(a) & (a.filled(0) > 0))
        xs, ys = rasterio.transform.xy(r.transform, rows, cols, offset="center")
        pops = a.data[rows, cols]
    return ["lon", "lat", "people"], zip(np.round(xs, 6), np.round(ys, 6), np.round(pops, 4))


SOURCES = {
    "kenya-health-facilities-2017_08_02.xlsx": ("kmhfl_facilities_2017", kmhfl),
    "hotosm_ken_health_facilities_osm_gpkg.zip": ("osm_health_facilities", osm),
    "ken_admin_boundaries.geojson.zip": ("admin_boundaries", boundaries),
    "ken_pop_2025_CN_100m_R2025A_v1.tif": ("worldpop_cells_2025", population),
    "sub-saharan_health_facilities.xlsx": ("ssa_public_facilities", None),
}


def ssa_public(path):
    """The sub-Saharan public facility list, Kenya rows only. Its header is not on the first row."""
    ws = openpyxl.load_workbook(path, read_only=True).worksheets[0]
    rows = ws.iter_rows(values_only=True)
    for r in rows:
        if r and any(str(c).strip().lower() == "country" for c in r if c):
            header = [str(h).strip().lower().replace(" ", "_") for h in r if h is not None]
            break
    return header, (r[: len(header)] for r in rows if r and r[0] == "Kenya")


SOURCES["sub-saharan_health_facilities.xlsx"] = ("ssa_public_facilities", ssa_public)


def main(raw_dir):
    raw_dir = Path(raw_dir)
    with connect() as conn, conn.cursor() as cur:
        cur.execute("create table if not exists raw._loads (file_name text primary key, table_name text,"
                    " sha256 text, bytes bigint, row_count bigint, loaded_at timestamptz default now())")
        for file_name, (table, reader) in SOURCES.items():
            path = raw_dir / file_name
            if not path.exists():
                print(f"skip  {file_name}: not downloaded")
                continue
            digest = sha256(path)
            cur.execute("select sha256 from raw._loads where file_name = %s", (file_name,))
            if (row := cur.fetchone()) and row[0] == digest:
                print(f"same  {file_name}")
                continue
            columns, rows = reader(path)
            n = copy_rows(cur, table, columns, rows)
            cur.execute("insert into raw._loads (file_name, table_name, sha256, bytes, row_count) values (%s, %s, %s, %s, %s)"
                        " on conflict (file_name) do update set sha256 = excluded.sha256, bytes = excluded.bytes,"
                        " row_count = excluded.row_count, loaded_at = now()",
                        (file_name, table, digest, path.stat().st_size, n))
            conn.commit()
            print(f"load  {file_name} -> raw.{table}: {n:,} rows")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ROOT / "data" / "raw")
