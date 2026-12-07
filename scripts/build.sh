#!/usr/bin/env bash
# Inline helper scripts into the reusable workflows.
set -euo pipefail
cd "$(dirname "$0")/.."
inline() {
  local wf=$1 marker=$2 script=$3
  python3 - "$wf" "$marker" "$script" <<'PY'
import sys
wf, marker, script = sys.argv[1], sys.argv[2], sys.argv[3]
s = open(wf).read()
# Replace the run: block of the step whose preceding comment or name we know.
# We look for "        run: |" or "        run: |" after a unique marker line.
i = s.find(marker)
if i < 0:
    raise SystemExit(f"marker not found in {wf}: {marker!r}")
# from the next "        run:" after the marker, replace through the end of that block
j = s.find("        run:", i)
if j < 0:
    raise SystemExit(f"run: not found after marker in {wf}")
# end: next step or end of file (a line starting with "      - " after j, or EOF)
import re
m = re.search(r"\n      - |\n  [a-z]", s[j+1:])
end = j+1+m.start() if m else len(s)
body = [l for l in open(script).read().splitlines() if not l.startswith("#")]
block = "        run: |\n" + "".join(("          " + l if l else "") + "\n" for l in body)
s = s[:j] + block + (s[end:] if end > j else "")
open(wf, "w").write(s)
print(f"inlined {script} -> {wf}")
PY
}
inline .github/workflows/ai-review.yml "      - name: submit the review" scripts/submit-review.sh
inline .github/workflows/open-pr.yml "      - name: open or skip" scripts/open-pr.sh
