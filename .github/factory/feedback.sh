#!/usr/bin/env bash
# Turns one attempt's results into markdown: feedback.sh <attempt-number> <artifacts-dir>
# Read by the next attempt and by the person looking at the PR.
set -euo pipefail

review=$2/attempt-$1-review/review.json
log=$2/attempt-$1-verify/verify.log

if [[ -s $review ]]; then
  jq -r '"**Reviewer:** \(.checked)\n",
    (.findings | sort_by(.severity)[] | "- **\(.severity)** `\(.location)`: \(.problem)")' "$review"
elif [[ -s $log && $(tail -n 1 "$log") == "PASS: all checks" ]]; then
  echo "The gate passed, but the reviewer did not finish, so nobody has reviewed this."
elif [[ -s $log ]]; then
  printf '**The gate failed.** End of its output:\n\n~~~~~~text\n%s\n~~~~~~\n' "$(tail -c 6000 "$log")"
else
  echo "This attempt stopped before it was verified."
fi
