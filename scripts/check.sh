#!/usr/bin/env bash
# The one quality gate. CI, the factory and humans all run exactly this.
# Offline and deterministic: live-data checks live in scripts/smoke.py.
#
#   uv run ./scripts/check.sh
set -euo pipefail
cd "$(dirname "$0")/.."

if ! ruff format --check; then
  echo "FAIL: some files are not formatted. Run 'ruff format' and keep the result."
  exit 1
fi

pytest -q
echo "PASS: all checks"
