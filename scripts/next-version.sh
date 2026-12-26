#!/usr/bin/env bash
# Which version to release: next-version.sh <version in pyproject.toml> <latest on PyPI>
# A higher major in pyproject.toml is a breaking release. Anything else is the next minor.
set -euo pipefail

declared=$1
published=$2
for version in "$declared" "$published"; do
  if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Not a plain x.y.z version: '$version'" >&2
    exit 1
  fi
done

IFS=. read -r major minor _ <<< "$published"
if (( ${declared%%.*} > major )); then
  echo "$declared"
elif (( ${declared%%.*} == major )); then
  echo "$major.$((minor + 1)).0"
else
  echo "pyproject.toml says $declared, but $published is already on PyPI" >&2
  exit 1
fi
