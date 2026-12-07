#!/usr/bin/env bash
# Inline scripts/submit-review.sh into the reusable workflow's last step.
set -euo pipefail
cd "$(dirname "$0")/.."
wf=.github/workflows/ai-review.yml
python3 - "$wf" <<'PY'
import sys,re
p=sys.argv[1]; s=open(p).read()
marker='      - name: submit the review\n'
i=s.index(marker); j=s.index('        run:', i)
body=open('scripts/submit-review.sh').read().splitlines()
body=[l for l in body if not l.startswith('#')]
block='        run: |\n'+''.join(('          '+l if l else '')+'\n' for l in body)
s=s[:j]+block
open(p,'w').write(s)
PY
