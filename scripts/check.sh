#!/usr/bin/env bash
# The one quality gate. CI, the factory and humans all run exactly this.
# Offline and deterministic: live-data checks live in scripts/smoke.py.
set -euo pipefail
cd "$(dirname "$0")/.."

snapshot() { cat nbs/*.ipynb rugbypy/*.py | git hash-object --stdin; }

before=$(snapshot)
nbdev_clean
if [ "$(snapshot)" != "$before" ]; then
  echo "FAIL: notebooks contained stray metadata. nbdev_clean has now fixed them; keep the result."
  exit 1
fi

nbdev_export
if [ "$(snapshot)" != "$before" ]; then
  echo "FAIL: nbs/ and rugbypy/ were out of sync. nbdev_export has just regenerated rugbypy/ from nbs/."
  echo "If you edited rugbypy/*.py, those edits were overwritten: redo them, then run nbdev_update BEFORE this script."
  exit 1
fi

pytest -q
echo "PASS: all checks"
