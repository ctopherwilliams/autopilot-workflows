# autopilot-workflows

Shared GitHub Actions workflows for the ctopherwilliams repos' PR autopilot.

- `.github/workflows/ai-review.yml`: the reusable, blocking AI reviewer (security and quality). The caller snippet is in the file header. It needs a `CLAUDE_CODE_OAUTH_TOKEN` (or `ANTHROPIC_API_KEY`) secret in the calling repo and fails closed without one.
- The submit logic lives in `scripts/submit-review.sh`, has tests in `tests/test-submit.sh`, and is inlined into the workflow by `scripts/build.sh`. CI checks that they match.

Self-test probe line.
