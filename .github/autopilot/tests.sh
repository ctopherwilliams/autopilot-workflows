#!/usr/bin/env bash
# Project tests for the code quality review, same suite as the CI "test" job
# except actionlint (CI already runs that).
set -euo pipefail
bash tests/test-submit.sh
bash tests/test-open-pr.sh
./scripts/build.sh
git diff --exit-code -- .github/workflows/ai-review.yml .github/workflows/open-pr.yml
