"""
Load the nine Olist CSVs into BigQuery dataset `raw`, all columns as STRING,
plus a `_loaded_at` audit column, so the dbt staging models run unchanged.

Prerequisites:
    pip install google-cloud-bigquery
    gcloud auth application-default login
    export GCP_PROJECT=your-project-id   (optional: BQ_LOCATION, default US)

Usage:
    python scripts/load_raw_bigquery.py [--raw-dir data/raw]
"""
from __future__ import annotations

import argparse
import csv
import os
from pathlib import Path

from google.cloud import bigquery

from load_raw import RAW_FILES  # same file -> table mapping as the DuckDB loader


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--raw-dir", default="data/raw", type=Path)
    args = parser.parse_args()

    project = os.environ["GCP_PROJECT"]
    location = os.environ.get("BQ_LOCATION", "US")
    client = bigquery.Client(project=project, location=location)

    dataset = bigquery.Dataset(f"{project}.raw")
    dataset.location = location
    client.create_dataset(dataset, exists_ok=True)

    for file_name, table in RAW_FILES.items():
        path = args.raw_dir / file_name
        with path.open(newline="", encoding="utf-8") as f:
            header = next(csv.reader(f))

        landing = f"{project}.raw.{table}__landing"
        job_config = bigquery.LoadJobConfig(
            source_format=bigquery.SourceFormat.CSV,
            skip_leading_rows=1,
            allow_quoted_newlines=True,  # review comments contain line breaks
            schema=[bigquery.SchemaField(col, "STRING") for col in header],
            write_disposition=bigquery.WriteDisposition.WRITE_TRUNCATE,
        )
        with path.open("rb") as f:
            client.load_table_from_file(f, landing, job_config=job_config).result()

        client.query(
            f"""
            create or replace table `{project}.raw.{table}` as
            select *, current_timestamp() as _loaded_at
            from `{landing}`
            """
        ).result()
        client.delete_table(landing, not_found_ok=True)

        n = client.get_table(f"{project}.raw.{table}").num_rows
        print(f"  raw.{table:<36} {n:>9,} rows")


if __name__ == "__main__":
    main()
