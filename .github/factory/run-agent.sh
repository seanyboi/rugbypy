#!/usr/bin/env bash
# Runs one agent station: run-agent.sh <plan|build|review> <output-dir> < context
# Writes <output-dir>/<station>.json (the validated answer) and <station>.transcript.jsonl.
# The agent never gets a GitHub token. It can only hand back files for later jobs to check.
set -euo pipefail

station=$1
out=$2
here=$(cd "$(dirname "$0")" && pwd)
prompts=$here/prompts
mkdir -p "$out"
transcript=$out/$station.transcript.jsonl

read_only=Read,Grep,Glob
settings='{}'
case $station in
  plan)   budget=2; tools=$read_only; allowed=$read_only ;;
  review) budget=2; tools=$read_only; allowed=$read_only ;;
  build)
    budget=5
    # Commands get no network, no credential and no writes outside the project, or do not run.
    settings=$(cat "$here/sandbox.json")
    tools=$read_only,Edit,Write,NotebookEdit,Bash
    allowed="$read_only,Edit,Write,NotebookEdit,Bash(./scripts/check.sh),Bash(pytest *),Bash(nbdev_update),Bash(nbdev_export),Bash(nbdev_clean)"
    ;;
  *) echo "unknown station: $station" >&2; exit 2 ;;
esac

# Actions passes missing secrets as empty strings, which would shadow the other credential.
[[ -n "${ANTHROPIC_API_KEY:-}" ]] || unset ANTHROPIC_API_KEY
[[ -n "${CLAUDE_CODE_OAUTH_TOKEN:-}" ]] || unset CLAUDE_CODE_OAUTH_TOKEN

# The sandbox keeps the credential away from the agent's commands. Do not also set
# CLAUDE_CODE_SUBPROCESS_ENV_SCRUB: it makes files outside the project writable, so a command
# could replace a program that this script runs next.

# Git settings can run programs, and the agent's commands can write to the project folder.
if [[ $station == build ]]; then
  saved_git=$(mktemp -d)
  cp -a .git "$saved_git/"
fi

status=0
{ cat "$prompts/$station.md"; printf '\n---\n\n'; cat; } |
  claude --print --verbose --output-format stream-json \
    --model "${FACTORY_MODEL:-claude-opus-5-6}" \
    --max-budget-usd "$budget" \
    --json-schema "$(cat "$prompts/$station.schema.json")" \
    --restricted --strict-mcp-config --settings "$settings" \
    --tools "$tools" --allowedTools "$allowed" \
    --no-session-persistence > "$transcript" || status=$?

jq -s 'map(select(.type == "result")) | last // {}' "$transcript" > "$out/$station.result.json"
jq '.structured_output // empty' "$out/$station.result.json" > "$out/$station.json"
cost=$(jq -r '(.total_cost_usd // 0) * 100 | round / 100' "$out/$station.result.json")
echo "- **$station**: \$$cost, $(jq -r '.num_turns // 0' "$out/$station.result.json") turns" >> "${GITHUB_STEP_SUMMARY:-/dev/stderr}"

if [[ $station == build ]]; then
  rm -rf .git
  cp -a "$saved_git/.git" .git
  if [[ -n $(find . -mindepth 2 -name .git -print -quit) ]]; then
    echo "::error::build left a nested git repository behind"
    exit 1
  fi
  git add --all
  git diff --cached --binary "$BASE" > "$out/change.patch"
fi

# These files become public artifacts and comments. Refuse to hand over anything holding a credential.
for secret in "${ANTHROPIC_API_KEY:-}" "${CLAUDE_CODE_OAUTH_TOKEN:-}"; do
  if [[ -n "$secret" ]] && grep -rqF -- "$secret" "$out"; then
    rm -rf "$out"
    echo "::error::$station output contained a credential and was destroyed. Rotate the credential."
    exit 1
  fi
done

if [[ $status -ne 0 || ! -s $out/$station.json ]]; then
  echo "::error::$station gave no valid answer: $(jq -r '.subtype // "no result"' "$out/$station.result.json")"
  exit 1
fi
if [[ $station == build && ! -s $out/change.patch ]]; then
  echo "::error::build finished without changing anything"
  exit 1
fi
