"""
Load the nine Olist CSV files into the DuckDB warehouse, schema `raw`.

Every column is loaded as text (all_varchar). Typing, cleaning and
deduplication are the job of the dbt staging layer, exactly as they would be
with a real ingestion tool (Fivetran, Airbyte) landing raw data.

Usage:
    python scripts/load_raw.py                      # defaults
    python scripts/load_raw.py --raw-dir data/raw --db warehouse/olist.duckdb
"""
from __future__ import annotations

import argparse
import os
import sys
from pathlib import Path

import duckdb

# file name in the Kaggle download  ->  table name in schema `raw`
RAW_FILES = {
    "olist_customers_dataset.csv": "customers",
    "olist_geolocation_dataset.csv": "geolocation",
    "olist_order_items_dataset.csv": "order_items",
    "olist_order_payments_dataset.csv": "order_payments",
    "olist_order_reviews_dataset.csv": "order_reviews",
    "olist_orders_dataset.csv": "orders",
    "olist_products_dataset.csv": "products",
    "olist_sellers_dataset.csv": "sellers",
    "product_category_name_translation.csv": "product_category_name_translation",
}


def load(raw_dir: Path, db_path: Path) -> dict[str, int]:
    missing = [f for f in RAW_FILES if not (raw_dir / f).exists()]
    if missing:
        sys.exit(
            "Missing raw files in {}:\n  {}\nRun scripts/get_data.sh first "
            "(or download the Kaggle dataset 'olistbr/brazilian-ecommerce' "
            "and unzip it into data/raw/).".format(raw_dir, "\n  ".join(missing))
        )

    db_path.parent.mkdir(parents=True, exist_ok=True)
    con = duckdb.connect(str(db_path))
    con.execute("create schema if not exists raw")

    counts: dict[str, int] = {}
    for file_name, table in RAW_FILES.items():
        path = (raw_dir / file_name).as_posix()
        # all_varchar: keep source values untouched; quote/escape handle the
        # multi-line review comments; _loaded_at gives a load audit column.
        con.execute(
            f"""
            create or replace table raw.{table} as
            select *, current_timestamp as _loaded_at
            from read_csv(
                '{path}',
                header = true,
                all_varchar = true,
                quote = '"',
                escape = '"',
                sample_size = -1
            )
            """
        )
        counts[table] = con.execute(f"select count(*) from raw.{table}").fetchone()[0]

    con.close()
    return counts


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--raw-dir", default="data/raw", type=Path)
    parser.add_argument(
        "--db", default=os.environ.get("DUCKDB_PATH", "warehouse/olist.duckdb"), type=Path
    )
    args = parser.parse_args()

    counts = load(args.raw_dir, args.db)
    width = max(len(t) for t in counts)
    print(f"Loaded into {args.db} (schema raw):")
    for table, n in counts.items():
        print(f"  raw.{table:<{width}}  {n:>9,} rows")


if __name__ == "__main__":
    main()
