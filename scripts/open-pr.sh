# Open a PR to the default branch for this push, if none exists.
# Inlined into .github/workflows/open-pr.yml; tested by tests/test-open-pr.sh.
# Env: GH_TOKEN REPO REF_NAME DEFAULT_BRANCH SHA SKIP_PREFIXES REVIEW_WORKFLOWS
#      GITHUB_SERVER_URL GITHUB_REPOSITORY GITHUB_RUN_ID
set -euo pipefail
: "${GH_TOKEN:?}" "${REPO:?}" "${REF_NAME:?}" "${DEFAULT_BRANCH:?}" "${SHA:?}"
SKIP_PREFIXES=${SKIP_PREFIXES:-"bot/ data/ agent/"}
REVIEW_WORKFLOWS=${REVIEW_WORKFLOWS:-"reviews.yml"}

if [ "$REF_NAME" = "$DEFAULT_BRANCH" ]; then
  echo "skip: push is to the default branch"
  exit 0
fi
for p in $SKIP_PREFIXES; do
  case "$REF_NAME" in
    "$p"|"$p"*) echo "skip: branch $REF_NAME starts with $p"; exit 0 ;;
  esac
done

held() {
  printf '%s' "$1" | grep -qiE '\[(wip|draft|hold)\]|^(wip|draft)[:/[:space:]]|do[[:space:]-]*not[[:space:]-]*merge'
}

if held "$REF_NAME"; then
  echo "skip: branch name is a hold or draft marker"
  exit 0
fi

subject=$(gh api "repos/$REPO/commits/$SHA" --jq .commit.message | head -n 1)
subject=${subject:-"$REF_NAME"}
if held "$subject"; then
  echo "skip: last commit is a hold or draft marker"
  exit 0
fi

# Existing open PR for this head (same-repo).
existing=$(gh pr list --repo "$REPO" --head "$REF_NAME" --base "$DEFAULT_BRANCH" --state open \
  --json number,isDraft,labels --jq '.[0] // empty')
if [ -n "$existing" ]; then
  num=$(printf '%s' "$existing" | jq -r .number)
  draft=$(printf '%s' "$existing" | jq -r .isDraft)
  labels=$(printf '%s' "$existing" | jq -r '[.labels[].name] | join(",")')
  if [ "$draft" = "true" ] || printf '%s' "$labels" | grep -qiE '(^|,)(wip|hold|do-not-merge)(,|$)'; then
    echo "skip: PR #$num is a draft or has a hold label"
    exit 0
  fi
  echo "PR #$num already open for $REF_NAME"
  exit 0
fi

body="Opened automatically from a push to \`$REF_NAME\` (run $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/${GITHUB_RUN_ID:-unknown}). Auto-merges when the reviews are green."
url=$(gh pr create --repo "$REPO" --base "$DEFAULT_BRANCH" --head "$REF_NAME" --title "$subject" --body "$body")
echo "opened $url"

# A PR opened with GITHUB_TOKEN starts no pull_request workflows. Dispatch
# the review/CI workflows on this branch so auto-merge can see them.
for wf in $REVIEW_WORKFLOWS; do
  if gh workflow run "$wf" --repo "$REPO" --ref "$REF_NAME"; then
    echo "dispatched $wf on $REF_NAME"
  else
    echo "::warning::could not dispatch $wf on $REF_NAME"
  fi
done
