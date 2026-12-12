"""
Export the core and reporting marts to Parquet and CSV in data/exports/.

Why: Power BI Desktop and Looker Studio do not read a DuckDB file directly
out of the box. Parquet (Power BI: Get Data > Parquet) or CSV (both tools,
or Google Sheets for Looker Studio) is the quickest route. For a live
connection, see bi/dashboard_blueprint.md (DuckDB ODBC or BigQuery).

Usage:
    python scripts/export_marts.py [--db warehouse/olist.duckdb] [--out data/exports] [--format parquet csv]
"""
from __future__ import annotations

import argparse
import os
from pathlib import Path

import duckdb


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--db", default=os.environ.get("DUCKDB_PATH", "warehouse/olist.duckdb"), type=Path
    )
    parser.add_argument("--out", default="data/exports", type=Path)
    parser.add_argument("--format", nargs="+", default=["parquet", "csv"], choices=["parquet", "csv"])
    args = parser.parse_args()

    args.out.mkdir(parents=True, exist_ok=True)
    con = duckdb.connect(str(args.db), read_only=True)
    tables = con.execute(
        """
        select table_schema, table_name
        from information_schema.tables
        where table_schema in ('core', 'reporting')
        order by table_schema, table_name
        """
    ).fetchall()

    for schema, table in tables:
        n = con.execute(f"select count(*) from {schema}.{table}").fetchone()[0]
        for fmt in args.format:
            target = (args.out / f"{table}.{fmt}").as_posix()
            opts = "(format parquet, compression zstd)" if fmt == "parquet" else "(header, delimiter ',')"
            con.execute(f"copy {schema}.{table} to '{target}' {opts}")
        print(f"  {schema}.{table:<34} {n:>9,} rows -> {', '.join(args.format)}")

    con.close()
    print(f"Exports written to {args.out}/")


if __name__ == "__main__":
    main()
