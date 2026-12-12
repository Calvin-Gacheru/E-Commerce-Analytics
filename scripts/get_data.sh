#!/usr/bin/env bash
# Download the Olist dataset into data/raw/.
#
# Option A (recommended): Kaggle CLI
#   pip install kaggle, then put your API token in ~/.kaggle/kaggle.json
#   (Kaggle > Settings > API > Create New Token)
#
# Option B: manual
#   Download the zip from https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce
#   and unzip it into data/raw/
#
# Dataset licence: CC BY-NC-SA 4.0 (Olist). Credit Olist when you publish results.
set -euo pipefail

cd "$(dirname "$0")/.."
RAW_DIR="data/raw"
mkdir -p "$RAW_DIR"

if ls "$RAW_DIR"/olist_orders_dataset.csv >/dev/null 2>&1; then
  echo "Raw files already present in $RAW_DIR. Nothing to do."
  exit 0
fi

if command -v kaggle >/dev/null 2>&1; then
  echo "Downloading olistbr/brazilian-ecommerce with the Kaggle CLI..."
  kaggle datasets download -d olistbr/brazilian-ecommerce -p "$RAW_DIR" --unzip
else
  cat <<'MSG'
Kaggle CLI not found.

  Either:  pip install kaggle   (and add ~/.kaggle/kaggle.json), then re-run this script
  Or:      download https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce
           and unzip all 9 CSV files into data/raw/
MSG
  exit 1
fi

echo "Files in $RAW_DIR:"
ls -lh "$RAW_DIR"
