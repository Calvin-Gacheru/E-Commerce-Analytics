#!/usr/bin/env bash
# One-command setup and full pipeline run (macOS / Linux / WSL / Git Bash).
#
#   ./setup.sh            create venv, install, get data, load, build, test, export
#   ./setup.sh --notebook also re-execute the walkthrough notebook in place
#
set -euo pipefail
cd "$(dirname "$0")"

PYTHON="${PYTHON:-python3}"
export DBT_SEND_ANONYMOUS_USAGE_STATS=false

echo "==> 1/6  Python virtual environment (.venv)"
if [ ! -d .venv ]; then
  "$PYTHON" -m venv .venv
fi
# shellcheck disable=SC1091
if [ -f .venv/bin/activate ]; then source .venv/bin/activate; else source .venv/Scripts/activate; fi
python -m pip install --quiet --upgrade pip
python -m pip install --quiet -r requirements.txt

echo "==> 2/6  Raw data"
bash scripts/get_data.sh

echo "==> 3/6  Load CSVs into DuckDB (warehouse/olist.duckdb, schema raw)"
python scripts/load_raw.py

echo "==> 4/6  dbt build: seeds, models, tests"
dbt build --profiles-dir .

echo "==> 5/6  dbt docs"
dbt docs generate --profiles-dir .

echo "==> 6/6  Export marts for Power BI / Looker Studio (data/exports/)"
python scripts/export_marts.py --format parquet csv

if [[ "${1:-}" == "--notebook" ]]; then
  echo "==> Re-executing notebooks/olist_analytics_walkthrough.ipynb"
  jupyter nbconvert --to notebook --execute --inplace \
    --ExecutePreprocessor.timeout=900 notebooks/olist_analytics_walkthrough.ipynb
fi

cat <<'DONE'

Done.
  Browse the docs + lineage graph:  source .venv/bin/activate && dbt docs serve --profiles-dir .
  Open the walkthrough notebook:    jupyter lab notebooks/olist_analytics_walkthrough.ipynb
  Query the warehouse directly:     duckdb warehouse/olist.duckdb   (or python + duckdb)
  Build the dashboard:              see bi/dashboard_blueprint.md
DONE
