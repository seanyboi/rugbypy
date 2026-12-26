#!/usr/bin/env bash
# GitHub setup, safe to repeat. Run it yourself, as an admin: .github/factory/setup.sh
set -euo pipefail

gh label create factory --color 5319E7 --force --description "Build this. Adding it starts a run"
gh label create factory:needs-human --color D93F0B --force --description "The factory stopped and needs a person"
gh label create factory:hold --color CCCCCC --force --description "Add while opening an issue to stop it starting"

# Lets workflows open pull requests. Off by default.
repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
gh api --method PUT "repos/$repo/actions/permissions/workflow" \
  -f default_workflow_permissions=read -F can_approve_pull_request_reviews=true

# Only GitHub's own actions may run here. Anyone else's could change under us.
gh api --method PUT "repos/$repo/actions/permissions" -F enabled=true -f allowed_actions=selected
gh api --method PUT "repos/$repo/actions/permissions/selected-actions" --input - > /dev/null <<< \
  '{"github_owned_allowed": true, "verified_allowed": false, "patterns_allowed": []}'

# A person must approve every workflow run on an outsider's pull request.
gh api --method PUT "repos/$repo/actions/permissions/fork-pr-contributor-approval" \
  -f approval_policy=all_external_contributors

# main: reviewed by a code owner, so never by a bot alone.
gh api --method PUT "repos/$repo/branches/main/protection" --input - > /dev/null <<< '{
  "required_status_checks": null, "enforce_admins": false, "restrictions": null,
  "required_pull_request_reviews": {
    "required_approving_review_count": 1, "dismiss_stale_reviews": true, "require_code_owner_reviews": true },
  "allow_force_pushes": false, "allow_deletions": false }'

# main: history cannot be rewritten or deleted. The older setting above reports force pushes as
# allowed even when told not to, so a ruleset enforces it.
rules=$(gh api "repos/$repo/rulesets" --jq '.[] | select(.name == "Keep main history") | .id')
if [[ -z "$rules" ]]; then
  gh api --method POST "repos/$repo/rulesets" --input - > /dev/null <<< '{
    "name": "Keep main history", "target": "branch", "enforcement": "active",
    "conditions": { "ref_name": { "include": ["~DEFAULT_BRANCH"], "exclude": [] } },
    "rules": [{ "type": "non_fast_forward" }, { "type": "deletion" }] }'
fi

# Only main may publish to PyPI. release.yml runs its publish job in this environment.
gh api --method PUT "repos/$repo/environments/pypi" --input - > /dev/null <<< \
  '{"deployment_branch_policy": {"protected_branches": true, "custom_branch_policies": false}}'

# Refuse pushes that contain a credential.
gh api --method PATCH "repos/$repo" --input - > /dev/null <<< '{"security_and_analysis": {
  "secret_scanning": {"status": "enabled"}, "secret_scanning_push_protection": {"status": "enabled"}}}'

# Brand-new accounts cannot open issues, comment or open pull requests. GitHub ends this after
# six months at most, so run this script again then.
gh api --method PUT "repos/$repo/interaction-limits" -f limit=existing_users -f expiry=six_months \
  --jq '"New accounts are limited until \(.expires_at)"'

secrets=$(gh secret list --json name --jq '.[].name')
if grep -qE '^(ANTHROPIC_API_KEY|CLAUDE_CODE_OAUTH_TOKEN)$' <<< "$secrets"; then
  echo "Ready. Open an issue."
else
  echo "Last step, one of:"
  echo "  gh secret set ANTHROPIC_API_KEY          # API billing; use a key with a spend limit"
  echo "  gh secret set CLAUDE_CODE_OAUTH_TOKEN    # Claude subscription; from 'claude setup-token'"
fi
