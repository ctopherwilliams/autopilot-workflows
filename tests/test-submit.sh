#!/usr/bin/env bash
# Offline tests for scripts/submit-review.sh with a fake gh.
set -u
cd "$(dirname "$0")/.."
t=$(mktemp -d); fails=0
mkdir -p "$t/bin"
cat > "$t/bin/gh" <<'G'
#!/usr/bin/env bash
in=$(cat); echo "$in" >> "$FAKE_LOG"
if [ "${FAKE_REJECT_INLINE:-}" = 1 ] && jq -e '.comments | length > 0' <<< "$in" > /dev/null; then exit 1; fi
exit 0
G
chmod +x "$t/bin/gh"
run() { # name expect_rc expect_event verdict_json [env...]
  local name=$1 rc=$2 ev=$3 json=$4; shift 4
  : > "$t/log"; : > "$t/sum"
  if [ "$json" = NONE ]; then rm -f "$t/v.json"; else printf '%s' "$json" > "$t/v.json"; fi
  env PATH="$t/bin:$PATH" FAKE_LOG="$t/log" GH_TOKEN=x REPO=o/r NUMBER=7 SHA=abc AUTHOR=chris SENSITIVE=false \
      VERDICT_FILE="$t/v.json" CLAUDE_OUTCOME=success GITHUB_STEP_SUMMARY="$t/sum" "$@" \
      bash scripts/submit-review.sh > "$t/out" 2>&1
  got=$?
  gotev=$(tail -1 "$t/log" | jq -r '.event // "none"' 2>/dev/null); [ -n "$gotev" ] || gotev=none
  if [ "$got" = "$rc" ] && [ "$gotev" = "$ev" ]; then echo "ok   $name"; else echo "FAIL $name rc=$got event=$gotev"; cat "$t/out"; fails=$((fails+1)); fi
}
A='{"verdict":"APPROVE","summary":"fine","comments":[]}'
R='{"verdict":"REQUEST_CHANGES","summary":"bad","comments":[{"path":"a.js","line":3,"body":"eval"}]}'
run "no verdict file holds"            1 none NONE
run "malformed verdict holds"          1 none '{"verdict":"LGTM"}'
run "non-json verdict holds"           1 none 'APPROVE'
run "claude step failed holds"         1 none "$A" CLAUDE_OUTCOME=failure
run "claude step skipped holds"        1 none "$A" CLAUDE_OUTCOME=skipped
run "approve passes as APPROVE"        0 APPROVE "$A"
run "request changes holds"            1 REQUEST_CHANGES "$R"
run "machinery approve is COMMENT"     0 COMMENT "$A" SENSITIVE=true
run "machinery request changes holds"  1 COMMENT "$R" SENSITIVE=true
run "bot-authored approve is COMMENT"  0 COMMENT "$A" 'AUTHOR=github-actions[bot]'
run "inline rejected falls back"       1 REQUEST_CHANGES "$R" FAKE_REJECT_INLINE=1
grep -q 'a.js:3' "$t/log" && echo "ok   fallback keeps the comment text in the body" || { echo "FAIL fallback body"; fails=$((fails+1)); }
rm -rf "$t"
[ "$fails" = 0 ] && echo "all submit-review tests passed" || { echo "$fails failed"; exit 1; }
