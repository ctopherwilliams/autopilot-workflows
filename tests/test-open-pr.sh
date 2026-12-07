#!/usr/bin/env bash
set -u
cd "$(dirname "$0")/.."
t=$(mktemp -d); fails=0
mkdir -p "$t/bin"
cat > "$t/bin/gh" <<'G'
#!/usr/bin/env bash
echo "gh $*" >> "$FAKE_LOG"
cmd="$1"
if [ "$cmd" = "api" ]; then
  echo "$FAKE_COMMIT_MSG"
  exit 0
fi
if [ "$cmd" = "pr" ] && [ "$2" = "list" ]; then
  printf '%s' "${FAKE_EXISTING-}"
  exit 0
fi
if [ "$cmd" = "pr" ] && [ "$2" = "create" ]; then
  echo "https://github.com/o/r/pull/9"
  echo "CREATED $*" >> "$FAKE_LOG"
  exit 0
fi
if [ "$cmd" = "workflow" ] && [ "$2" = "run" ]; then
  echo "DISPATCH $*" >> "$FAKE_LOG"
  exit 0
fi
echo "unexpected: $*" >&2; exit 2
G
chmod +x "$t/bin/gh"
run() { # name expect_rc expect_grep env...
  local name=$1 rc=$2 g=$3; shift 3
  : > "$t/log"
  env PATH="$t/bin:$PATH" FAKE_LOG="$t/log" GH_TOKEN=x REPO=o/r REF_NAME=feat/x DEFAULT_BRANCH=main SHA=abc \
      GITHUB_SERVER_URL=https://github.com GITHUB_REPOSITORY=o/r GITHUB_RUN_ID=1 \
      FAKE_COMMIT_MSG="Add a thing" FAKE_EXISTING="" "$@" \
      bash scripts/open-pr.sh > "$t/out" 2>&1
  got=$?
  if [ "$got" = "$rc" ] && grep -qE "$g" "$t/out" "$t/log"; then echo "ok   $name"
  else echo "FAIL $name rc=$got (want $rc) grep=$g"; echo '--- out ---'; cat "$t/out"; echo '--- log ---'; cat "$t/log"; fails=$((fails+1)); fi
}
run "skips default branch" 0 "skip: push is to the default" REF_NAME=main
run "skips bot/ prefix" 0 "starts with bot/" REF_NAME=bot/dexcom-archive
run "skips data/ prefix" 0 "starts with data/" REF_NAME=data/hvac-snapshots
run "skips agent/ prefix" 0 "starts with agent/" REF_NAME=agent/host-push
run "skips bot/tix-export" 0 "starts with bot/" REF_NAME=bot/tix-export
run "skips wip branch" 0 "hold or draft marker" REF_NAME=wip/experiment
run "skips [draft] commit" 0 "last commit is a hold" FAKE_COMMIT_MSG='[draft] not ready'
run "skips do-not-merge commit" 0 "last commit is a hold" FAKE_COMMIT_MSG='do-not-merge until reviewed'
run "existing PR is a no-op" 0 "already open" FAKE_EXISTING='{"number":3,"isDraft":false,"labels":[]}'
run "existing draft is skipped" 0 "draft or has a hold" FAKE_EXISTING='{"number":4,"isDraft":true,"labels":[]}'
run "existing hold label skipped" 0 "draft or has a hold" FAKE_EXISTING='{"number":5,"isDraft":false,"labels":[{"name":"hold"}]}'
run "opens and dispatches" 0 "opened https://github.com/o/r/pull/9"
grep -q 'CREATED' "$t/log" && grep -q 'DISPATCH' "$t/log" && echo "ok   created + dispatched" || { echo "FAIL dispatch log"; cat "$t/log"; fails=$((fails+1)); }
# "blocked" in a normal sentence must not be treated as a hold (G4 lesson)
run "blocked in a title is not a hold" 0 "opened https://github.com/o/r/pull/9" FAKE_COMMIT_MSG='Document a path that was blocked yesterday'
rm -rf "$t"
[ "$fails" = 0 ] && echo "all open-pr tests passed" || { echo "$fails failed"; exit 1; }
