#!/usr/bin/env bash
# What a factory change may never do, whatever the agents say. Checks the staged change against
# a base commit: policy.sh <base>. AGENTS.md explains these rules to agents; this enforces them.
set -euo pipefail

base=$1
max_lines=1000
failed=0
fail() { echo "POLICY: $1"; failed=1; }

protected='^(\.github|\.claude|scripts)/|(^|/)(AGENTS|CLAUDE)(\.local)?\.md$|^(\.mcp\.json|\.gitattributes|\.gitmodules|\.gitignore|\.pre-commit-config\.yaml|LICENSE|setup\.py|setup\.cfg|pyproject\.toml|uv\.lock|uv\.toml|\.?ruff\.toml|\.python-version|pytest\.ini|tox\.ini)$|(^|/)conftest\.py$'

while IFS= read -r -d '' path; do
  if grep -qiE "$protected" <<< "$path"; then
    fail "$path is out of bounds for the factory (see AGENTS.md). Revert it."
  fi
done < <(git diff --cached --name-only --no-renames -z "$base")

# 120000 is a symlink, 160000 a submodule.
links=$(git diff --cached --raw --no-renames "$base" | awk '$2 ~ /^1[26]0000$/' | wc -l)
if (( links > 0 )); then
  fail "symlinks and submodules are not allowed."
fi

read -r lines binaries < <(git diff --cached --numstat --no-renames "$base" |
  awk '$1 == "-" {b++; next} {n += $1 + $2} END {print n + 0, b + 0}')
if (( binaries > 0 )); then fail "$binaries binary file(s) changed."; fi
if (( lines > max_lines )); then fail "$lines changed lines, limit $max_lines. Split the task."; fi

if (( failed )); then exit 1; fi
echo "POLICY: ok ($lines changed lines)"
