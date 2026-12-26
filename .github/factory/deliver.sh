#!/usr/bin/env bash
# Last station. No model, and nothing the agents wrote is executed: their patch is only applied.
# The only job with permission to push. Expects artifacts/ from the earlier stations.
# Needs: GH_TOKEN, ISSUE, THREAD, BRANCH, BASE, PR (empty if none), PASSED, RUN_URL
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)

attempt=0
for n in 1 2; do
  if [[ -s artifacts/attempt-$n-build/change.patch ]]; then attempt=$n; fi
done
if (( attempt == 0 )); then
  echo "::error::No attempt produced a change."
  exit 1
fi
build=artifacts/attempt-$attempt-build

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git switch --quiet --force-create "$BRANCH" "$BASE"
git apply --index "$build/change.patch"
bash "$here/policy.sh" "$BASE"

title=$(jq -r .title artifacts/plan/plan.json | tr -d '\n' | cut -c1-100)
git commit --quiet --message "$title" --message "Factory run for #$ISSUE: $RUN_URL"

{
  if [[ $PASSED != true ]]; then
    echo "> [!WARNING]"
    echo "> The factory did not get this change to pass its own checks. It needs a person."
    echo
  fi
  jq -r .summary "$build/build.json"
  printf '\n### Checks\n\n'
  bash "$here/feedback.sh" "$attempt" artifacts
  removed=$(git diff --numstat "$BASE" HEAD -- tests | awk '{n += $2} END {print n + 0}')
  if (( removed > 0 )); then
    printf '\n**%s line(s) of existing tests were removed or changed.** Check that none were weakened.\n' "$removed"
  fi
  cost=$(cat artifacts/*/*.result.json | jq -s 'map(.total_cost_usd // 0) | add * 100 | round / 100')
  printf '\n[Run and transcripts](%s) · attempt %s of 2 · $%s\n' "$RUN_URL" "$attempt" "$cost"
} > report.md

if [[ -n "$PR" ]]; then
  # Never forced: if someone pushed while we worked, this fails and says so.
  git push --quiet origin "HEAD:refs/heads/$BRANCH"
  { printf '## Revised\n\n'; cat report.md; } > comment.md
  gh pr comment "$PR" --body-file comment.md
  if [[ $PASSED == true ]]; then gh pr ready "$PR"; fi
else
  # No PR is open for this branch, so anything on it is left over from an abandoned run.
  git push --quiet --force origin "HEAD:refs/heads/$BRANCH"
  {
    printf 'Closes #%s\n\n' "$ISSUE"
    cat report.md
    printf '\nTo change something, comment %s followed by what you want.\n' "\`/factory\`"
    printf '\n<details><summary>Plan</summary>\n\n%s\n\n</details>\n' "$(jq -r .plan artifacts/plan/plan.json)"
    # Fenced so that mentions and "fixes #n" in someone else's text have no effect here.
    printf '\n<details><summary>Task as given</summary>\n\n~~~~~~~~text\n%s\n~~~~~~~~\n\n</details>\n' \
      "$(head -c 20000 artifacts/task/task.md | sed 's/~~~~~~~~/~~~/g')"
  } > body.md
  draft=()
  if [[ $PASSED != true ]]; then draft=(--draft); fi
  PR=$(gh pr create --head "$BRANCH" --title "$title" --body-file body.md --label factory ${draft[@]+"${draft[@]}"})
  PR=${PR##*/}
fi

if [[ $PASSED != true ]]; then
  gh issue edit "$ISSUE" --add-label factory:needs-human > /dev/null
fi

# Pushes made with the built-in token do not trigger workflows, but an explicit dispatch does.
gh workflow run test.yaml --ref "$BRANCH"
echo "Delivered in #$PR" >> "$GITHUB_STEP_SUMMARY"
