#!/usr/bin/env bash
# One-time GitHub setup. Run it yourself, as an admin: .github/factory/setup.sh
set -euo pipefail

gh label create factory --color 5319E7 --force --description "Build this. Adding it starts a run"
gh label create factory:needs-human --color D93F0B --force --description "The factory stopped and needs a person"
gh label create factory:hold --color CCCCCC --force --description "Add while opening an issue to stop it starting"

# Lets workflows open pull requests. Off by default.
repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
gh api --method PUT "repos/$repo/actions/permissions/workflow" \
  -f default_workflow_permissions=read -F can_approve_pull_request_reviews=true

secrets=$(gh secret list --json name --jq '.[].name')
if grep -qE '^(ANTHROPIC_API_KEY|CLAUDE_CODE_OAUTH_TOKEN)$' <<< "$secrets"; then
  echo "Ready. Open an issue."
else
  echo "Last step, one of:"
  echo "  gh secret set ANTHROPIC_API_KEY          # API billing; use a key with a spend limit"
  echo "  gh secret set CLAUDE_CODE_OAUTH_TOKEN    # Claude subscription; from 'claude setup-token'"
fi
