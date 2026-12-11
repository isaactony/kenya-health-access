# How far Kenyans live from a public health facility

Straight-line distance from every populated 100 m square in Kenya to the nearest public health facility,
the nearest health centre or hospital, and the nearest hospital, summed by county and sub-county.

Write-up: https://isaactony.github.io/projects/kenya-health-access/

## Sources

| Data | Source | Licence |
| --- | --- | --- |
| Public health facilities with coordinates | Maina et al. (2019), *A spatial database of health facilities managed by the public health sector in sub Saharan Africa*, on HDX | CC BY |
| Kenya Master Health Facility List, August 2017 export (no coordinates) | Ministry of Health via HDX | CC BY |
| Health facilities in OpenStreetMap, December 2026 | Humanitarian OpenStreetMap Team via HDX | ODbL |
| Population on a 100 m grid, 2025 (R2025A, constrained) | WorldPop, University of Southampton | CC BY 4.0 |
| County and sub-county boundaries | OCHA COD-AB via HDX | CC BY-IGO |

The files are not in this repository. `data/raw/SHA256SUMS` lists the exact versions used.

## How it fits together

- `ingest/load_raw.py` loads every file into a `raw` schema as text, with geometry as WKT and the raster as
  one row per populated cell (12.8 million rows in about 25 seconds), and records each file's SHA-256.
- `dbt/` builds everything else in Postgres 16 with PostGIS 3.7:
  - staging types the sources and resolves the four spellings of county names through a seed
  - `int_cells_located` puts every cell in a sub-county using subdivided polygons
  - `int_cell_access` finds the nearest facility of each kind for every cell with PostGIS's KNN index, in a
    Lambert azimuthal equal-area projection centred on Kenya. The lookups sit in parallel-safe SQL functions so
    Postgres spreads them over its workers
  - `int_facility_name_matches` matches the public list to the 2017 Ministry list by trigram similarity
  - the marts summarise by county, sub-county, distance band and facility
- Tests check that every person in the raster reaches the distance table, that projected distances stay within
  0.2% of geodesic ones, and, by brute force on a sample, that the index found the true nearest facility.
- `metabase/` defines four dashboards as YAML and deploys them through the Metabase API.
- `analysis/charts.py` draws the article's maps and charts.

## Running it

```bash
docker compose up -d
python -m venv .venv && .venv/bin/pip install -r requirements.txt
.venv/bin/python -I ingest/load_raw.py data/raw
set -a && . ./.env && set +a && (cd dbt && ../.venv/bin/dbt build --profiles-dir .)
.venv/bin/python -I metabase/connect.py
.venv/bin/python -I metabase/deploy.py --prune
.venv/bin/python -I analysis/charts.py docs/charts
```

`.env` needs `WAREHOUSE_PASSWORD`, `METABASE_READER_PASSWORD`, `MB_URL` and `MB_API_KEY`.
