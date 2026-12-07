# Posts the AI verdict as a PR review. Inlined into
# .github/workflows/ai-review.yml by scripts/build.sh; tested by
# tests/test-submit.sh. Env: GH_TOKEN REPO NUMBER SHA AUTHOR SENSITIVE
# VERDICT_FILE CLAUDE_OUTCOME GITHUB_STEP_SUMMARY.
set -uo pipefail
f="$VERDICT_FILE"
if [ "$CLAUDE_OUTCOME" != "success" ] || [ ! -s "$f" ] || \
   ! jq -e '(.verdict == "APPROVE" or .verdict == "REQUEST_CHANGES") and (.summary | type == "string")' "$f" > /dev/null 2>&1; then
  echo "::error::the AI reviewer produced no valid verdict (claude step: $CLAUDE_OUTCOME), so this holds"
  exit 1
fi
verdict=$(jq -r .verdict "$f")
event="$verdict"
note=""
if [ "$SENSITIVE" = "true" ]; then
  event=COMMENT
  note="This PR touches merge, review or workflow machinery, so the AI reviewer never approves it. A human confirms it."
elif [ "$AUTHOR" = "github-actions[bot]" ]; then
  event=COMMENT
  note="Opened by github-actions, which cannot review its own pull request, so this is posted as a comment."
fi
comments=$(jq -c '[(.comments // [])[] | select((.path | type == "string") and (.line | type == "number") and (.body | type == "string")) | {path, line, side: "RIGHT", body: .body[0:4000]}][0:25]' "$f")
body=$(jq -r --arg note "$note" '"**AI review: \(.verdict)**\n\n\(.summary[0:6000])" + (if $note == "" then "" else "\n\n_\($note)_" end)' "$f")
payload=$(jq -nc --arg sha "$SHA" --arg event "$event" --arg body "$body" --argjson c "$comments" '{commit_id: $sha, event: $event, body: $body, comments: $c}')
if ! gh api -X POST "repos/$REPO/pulls/$NUMBER/reviews" --input - <<< "$payload" > /dev/null; then
  # GitHub rejects the whole review if one inline comment points at a line
  # outside the diff. Fold the comments into the body instead.
  echo "::warning::inline comments rejected, posting them in the review body"
  extra=$(jq -r '[.[] | "- `\(.path):\(.line)` \(.body)"] | join("\n")' <<< "$comments")
  payload=$(jq -nc --arg sha "$SHA" --arg event "$event" --arg body "$body"$'\n\n'"$extra" '{commit_id: $sha, event: $event, body: $body}')
  gh api -X POST "repos/$REPO/pulls/$NUMBER/reviews" --input - <<< "$payload" > /dev/null || { echo "::error::could not post the review"; exit 1; }
fi
{
  echo "### AI review"
  echo "- pull request: #$NUMBER at \`$SHA\`"
  echo "- verdict: $verdict, posted as $event"
  echo "- inline comments: $(jq length <<< "$comments")"
} >> "$GITHUB_STEP_SUMMARY"
if [ "$verdict" != "APPROVE" ]; then
  echo "::error::the AI reviewer requested changes, so this holds"
  exit 1
fi
echo "AI reviewer approved"
