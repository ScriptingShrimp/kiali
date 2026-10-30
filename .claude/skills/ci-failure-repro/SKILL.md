---
name: ci-failure-repro
description: Reproduce and debug Kiali CI (GitHub Actions) test failures locally. Find failed runs with the gh CLI, extract failure details and Cypress screenshots from logs, map job names to test suites and feature files, then reproduce against a local KinD cluster. Use when the user asks to reproduce a CI failure, investigate a failed GitHub Actions run, or triage Jenkins/GHA test failures.
---
#### Debugging CI Test Failures Locally

Use the `gh` CLI to identify failures from CI, then reproduce locally.

**Step 1: Find the failed CI job**

```bash
# List recent failed Kiali CI runs
gh run list --repo kiali/kiali --status failure --limit 10 \
  --json databaseId,name,headBranch,createdAt \
  --jq '.[] | select(.name == "Kiali CI") | {id: .databaseId, branch: .headBranch, date: .createdAt}'

# Or given a specific run URL (https://github.com/kiali/kiali/actions/runs/<RUN_ID>):
gh run view <RUN_ID> --repo kiali/kiali --json jobs \
  --jq '.jobs[] | select(.conclusion == "failure") | {name: .name, id: .databaseId}'
```

**Step 2: Extract failure details from logs**

```bash
# Get the failing test names and error messages
gh run view <RUN_ID> --repo kiali/kiali --log --job <JOB_ID> 2>&1 \
  | grep -E "(failing|AssertionError|CypressError|Error:)" | head -20

# Get context around failures (test name + error)
gh run view <RUN_ID> --repo kiali/kiali --log --job <JOB_ID> 2>&1 \
  | grep -B5 "AssertionError" | head -40
```

**Step 3: Download failure screenshots**

Cypress takes screenshots on failure and uploads them as artifacts.

```bash
# Download all cypress screenshots from the run
gh run download <RUN_ID> --repo kiali/kiali --dir /tmp/ci-artifacts --pattern "*cypress*"

# View the screenshots to understand the failure visually
# Screenshots are at: /tmp/ci-artifacts/cypress-screenshots-*/
```

The screenshots show the Cypress test runner (left) with the failing step highlighted, and the Kiali UI (right) showing the actual state at the time of failure.

**Step 4: Identify the test suite and feature file**

Map the failed job name to a test suite:

| CI Job Name Pattern | Test Suite | Feature Files |
|---------------------|------------|---------------|
| `Run frontend core 1 integration tests` | `frontend-core-1` | `@core-1` tagged scenarios |
| `Run frontend core 2 integration tests` | `frontend-core-2` | `@core-2` tagged scenarios |
| `Run Ambient frontend integration tests` | `frontend-ambient` | `@ambient`, `@waypoint` scenarios |
| `Run frontend multicluster multi-primary` | `frontend-multi-primary` | `@multi-primary` scenarios |
| `Run frontend multicluster primary-remote` | `frontend-primary-remote` | `@multi-cluster` scenarios |
| `Run frontend local and offline mode` | `local` / `offline` | `@smoke` / `@offline` scenarios |
| `Run backend integration tests` | `backend` | Go tests in `tests/integration/` |

**Step 5: Reproduce locally**

```bash
# Checkout the failing branch
git checkout <branch-name>

# Build
make build-ui build

# Setup cluster for the correct suite (if not already running)
hack/run-integration-tests.sh --test-suite <suite> --setup-only true

# Start Kiali (if not already running)
$(go env GOPATH)/bin/kiali \
  -c hack/ci-yaml/ci-test-config-no-cache.yaml run \
  --cluster-name-overrides kind-ci=cluster-default \
  --port-forward-tracing --enable-tracing \
  --port-forward-prom --port-forward-grafana --no-browser &

# Run just the failing test with debug browser
cd frontend
CYPRESS_BASE_URL=http://localhost:20001 \
CYPRESS_REMOTE_DEBUGGING_PORT=9222 \
npx cypress run --browser chrome --headed --no-exit \
  --spec "cypress/integration/featureFiles/<failing-feature>.feature"
```

**Step 6: Debug with Playwright MCP**

With the Cypress browser on port 9222 and `--no-exit` keeping it open, use `cypress-debugger` MCP tools to inspect the Cypress Chrome browser, examine the DOM state, and understand why the assertion failed. Use `Ctrl+R` to re-run the test after making fixes. See [Debugging Cypress Tests with Playwright MCP](#debugging-cypress-tests-with-playwright-mcp) for full details.

