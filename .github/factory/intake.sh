#!/usr/bin/env bash
# Station 1. No model. Decides whether this event may start a run, and freezes the task text.
# Needs: GH_TOKEN, HAS_CREDENTIALS, and the standard GitHub Actions variables.
set -euo pipefail

event() { jq -r "$1 // empty" "$GITHUB_EVENT_PATH"; }
output() { echo "$1=$2" >> "$GITHUB_OUTPUT"; }

thread=$(event .issue.number) # where the conversation is: an issue, or a factory PR
actor=$(event .sender.login)

# The workflow's `if:` is a cheap filter. This is the real check.
permission=$(gh api "repos/$GITHUB_REPOSITORY/collaborators/$actor/permission" --jq .permission)
if [[ "$permission" != admin && "$permission" != write ]]; then
  echo "::error::$actor has '$permission' access; starting the factory needs write access."
  exit 1
fi

# Opening an issue already starts it. Labelling it straight afterwards must not start it twice.
if [[ "$(event .action)" == labeled ]] && jq -e '.issue
    | (.author_association | IN("OWNER", "MEMBER", "COLLABORATOR"))
      and (.created_at | fromdateiso8601 > now - 300)
      and ([.labels[].name] | index("factory:hold") == null)' "$GITHUB_EVENT_PATH" > /dev/null; then
  echo "::notice::Opening this issue already started a run."
  output start false
  exit 0
fi

if [[ "$HAS_CREDENTIALS" != true ]]; then
  gh issue comment "$thread" --body "The factory has no model credentials yet. Add an \`ANTHROPIC_API_KEY\` or \`CLAUDE_CODE_OAUTH_TOKEN\` Actions secret, then comment \`/factory\`."
  exit 1
fi

# A brake on accidents and on a stolen account. Events that were skipped do not count, so
# strangers cannot use up the allowance.
limit=${FACTORY_DAILY_LIMIT:-10}
since=$(jq -nr 'now - 86400 | todate')
runs=$(gh run list --workflow factory.yml --created ">$since" --limit 1000 --json conclusion \
  --jq '[.[] | select(.conclusion != "skipped")] | length')
if (( runs > limit )); then
  gh issue comment "$thread" --body "The factory has reached its limit of $limit runs in 24 hours. Try again later, or raise the \`FACTORY_DAILY_LIMIT\` variable."
  exit 1
fi

request=""
if [[ "$GITHUB_EVENT_NAME" == issue_comment ]]; then
  request=$(event .comment.body)
  request=${request#/factory}
fi

mkdir -p task
if [[ -n "$(event .issue.pull_request.url)" ]]; then
  # Revision of an open factory PR. Its body, written by the factory, carries the original task.
  # The issue is not re-read: a stranger could have edited it since it was approved.
  pr=$(gh pr view "$thread" --json number,title,body,state,headRefName,isCrossRepository)
  branch=$(jq -r .headRefName <<< "$pr")
  if [[ ! "$branch" =~ ^factory/issue-([0-9]+)$ || $(jq -r '"\(.isCrossRepository) \(.state)"' <<< "$pr") != "false OPEN" ]]; then
    gh issue comment "$thread" --body "\`/factory\` only works on issues and on open pull requests the factory made."
    exit 1
  fi
  issue=${BASH_REMATCH[1]}
  {
    echo "# Revise pull request #$thread (for issue #$issue)"
    echo "Only change what the maintainer asks for at the end."
    jq -r '"\n## Pull request\n\(.title)\n\n\(.body)"' <<< "$pr"
  } > task/task.md
else
  issue=$thread
  # A stranger could swap the text just before a maintainer approves it. Make them look again.
  if [[ ! "$(event .issue.author_association)" =~ ^(OWNER|MEMBER|COLLABORATOR)$ ]]; then
    # shellcheck disable=SC2016 # these are GraphQL variables
    recent=$(gh api graphql -F owner="${GITHUB_REPOSITORY%/*}" -F repo="${GITHUB_REPOSITORY#*/}" -F number="$issue" \
      -f query='query($owner: String!, $repo: String!, $number: Int!) {
        repository(owner: $owner, name: $repo) { issue(number: $number) { lastEditedAt } } }' \
      --jq '.data.repository.issue.lastEditedAt // empty | select(fromdateiso8601 > now - 600)')
    if [[ -n "$recent" ]]; then
      gh issue comment "$issue" --body "This issue was edited in the last 10 minutes, so the factory did not start. Read it again, then comment \`/factory\` in 10 minutes if it is still what you want."
      exit 1
    fi
  fi
  branch=factory/issue-$issue
  # Title and body come from the event, so they are what the maintainer saw when they acted.
  jq -r '"# Issue #\(.issue.number): \(.issue.title)\n\n\(.issue.body // "(no description)")"' \
    "$GITHUB_EVENT_PATH" > task/task.md
  # Only the maintainers' and the factory's own comments. Strangers' comments are never included.
  gh api --paginate "repos/$GITHUB_REPOSITORY/issues/$issue/comments" \
    --jq '.[] | select((.author_association | IN("OWNER", "MEMBER", "COLLABORATOR")) or .user.login == "github-actions[bot]")
          | "\n## Comment from \(.user.login)\n\(.body)"' > comments.md
  if [[ -s comments.md ]]; then
    printf '\n# Discussion so far\n' >> task/task.md
    tail -c 20000 comments.md >> task/task.md
  fi
fi
# Continue from the PR if one is open, otherwise start fresh from the default branch.
open_pr=$(gh pr list --head "$branch" --state open --json number --jq '.[0].number // empty')
if [[ -n "$open_pr" ]]; then
  printf '\n# Starting point\nThe working tree already contains open pull request #%s for this issue.\n' "$open_pr" >> task/task.md
  base=$(gh api "repos/$GITHUB_REPOSITORY/git/ref/heads/$branch" --jq .object.sha)
else
  base=$GITHUB_SHA
fi

if [[ -n "${request//[[:space:]]/}" ]]; then
  printf '\n# What the maintainer asked for in this run\n%s\n' "$request" >> task/task.md
fi

# Hidden comments do not show on the page, so nobody approved them.
perl -0pi -e 's/<!--.*?(-->|\z)//gs' task/task.md

output start true
output issue "$issue"
output thread "$thread"
output branch "$branch"
output pr "$open_pr"
output base "$base"

gh issue edit "$issue" --add-label factory --remove-label factory:needs-human > /dev/null
