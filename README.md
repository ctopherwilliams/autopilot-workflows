# autopilot-workflows

Shared GitHub Actions workflows for the ctopherwilliams repos' PR autopilot.

- `.github/workflows/ai-review.yml`: the reusable, blocking AI reviewer (security and quality). The caller snippet is in the file header. It needs a `CLAUDE_CODE_OAUTH_TOKEN` (or `ANTHROPIC_API_KEY`) secret in the calling repo and fails closed without one.
- The submit logic lives in `scripts/submit-review.sh`, has tests in `tests/test-submit.sh`, and is inlined into the workflow by `scripts/build.sh`. CI checks that they match.

- `.github/workflows/open-pr.yml`: after a push to a feature branch, open a PR to the default branch if none exists, titled from the last commit, and dispatch the review workflows (a `GITHUB_TOKEN` PR starts no `pull_request` runs). Skips `bot/*`, `data/*` and `agent/*`, drafts and hold labels. Caller snippet is in the file header. The repo setting "Allow GitHub Actions to create and approve pull requests" must be on.
