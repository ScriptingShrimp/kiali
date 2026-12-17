# Playwright testing guide (local workflow)

How to run, read, and debug Playwright e2e tests in this repo, against the local `kiali`
binary. Part 1 explains the moving parts; Part 2 is a guided walkthrough you execute step
by step.

> **Disposition:** this file is a durable how-to. Unlike [`README.md`](README.md),
> [`AGENTS.md`](AGENTS.md), and [`MIGRATION-PLAN.md`](MIGRATION-PLAN.md) — temporary
> migration files deleted before merging to `master` — this guide survives cutover.
> Migration conventions live there; this file only covers running tests locally.

---

## Part 1 — Conceptual overview

### What runs where

Playwright lives in `frontend/e2e/`. A test run needs three things running:

1. **A cluster** — KinD with Istio and demo apps (bookinfo, sleep, error-rates).
2. **Kiali** — the local binary (`kiali run`). The CI config does not override the default
   `WebRoot: "/"`, so the two deployments serve at different URLs:

   - local binary: `http://localhost:20001` — web root, **no** path prefix
   - in-cluster: `http://<metallb-ip>/kiali` — MetalLB ingress with `web_root: /kiali`

   Point `PLAYWRIGHT_BASE_URL` at the local form; the `/kiali` path exists only in-cluster.
3. **Playwright** — `yarn playwright test` from `frontend/`, pointed at that URL via
   `PLAYWRIGHT_BASE_URL`.

The one-command path (`hack/run-integration-tests.sh --test-suite playwright-local`) does all
three: creates the cluster, starts the local binary, runs the smoke project. Part 2 breaks
that into steps so you can see and control each part.

### Configuration anatomy (`frontend/playwright.config.ts`)

The full quick reference lives in [`README.md`](README.md); the essentials for this walkthrough:

- **`testIdAttribute: 'data-test'`** — `getByTestId('x')` finds `data-test="x"`. Primary
  selector strategy, seconded by `getByRole`.
- **Timeouts** — `actionTimeout` and `expect` timeout 40 s, test timeout 60 s. Tests never
  sleep manually; Playwright auto-waits (see AGENTS.md "trust auto-wait").
- **Projects mirror the `hack/run-integration-tests.sh` suites.** Suite membership comes from
  Playwright `tag` options exported in `e2e/utils/suite-tags.ts` (e.g. `core1`,
  `smokeAndCoreCaching`), matched by each project's `grep`. Tags are never embedded in titles.
- **Setup projects**: `setup` (auth — writes `storageState`, then every suite project reuses
  it via `storageState` in `use`) and `demo-bookinfo` / `demo-sleep` / `demo-error-rates`
  (install and repair demo apps under a lock, `e2e/utils/demoApps.ts`). The `smoke` project
  depends on `setup` only; the demo projects are dependencies of `core-1`/`core-2` and friends.
- **Failure artifacts** — `trace: 'on-first-retry'`, `screenshot: 'only-on-failure'`,
  `video: retain-on-failure`. Output dirs and junit file names are derived from
  `PLAYWRIGHT_BLOB_NAME` (see below).
- **Reporters** — locally: `list` + `html` + `junit`. When `PLAYWRIGHT_BLOB_NAME` is set (all
  suite-named `playwright:run:*` scripts set it; `playwright:run:perf` is the exception, it
  uses a separate config), the HTML reporter is replaced by a per-suite blob zip so chained
  Jenkins runs keep one zip and one `junit-<suite>.xml` each; `playwright:combine:reports`
  merges them. Consequence for local runs: the `playwright:run:*` scripts produce **no**
  browsable HTML report — only the blob zip, junit XML, and `test-results/<suite>/` artifacts.
  For local runs prefer the bare `npx playwright test --project=<suite>` form: it keeps the
  HTML reporter on; the `run:*` scripts exist for CI parity.

**Artifact naming rule** (worth memorizing): whatever `PLAYWRIGHT_BLOB_NAME` is set to (or
`results` when unset) becomes both the junit name
(`playwright/results/junit-<name>.xml`) and the artifact dir
(`playwright/test-results/<name>/`). `yarn playwright:run:smoke` → `smoke`;
`yarn playwright:run:core1` → `core-1`; the CI one-command path runs `run:local` → `local`;
a bare `npx playwright test` → `results`.

### Test anatomy

```
frontend/e2e/
├── pages/       # Page objects — extend BasePage (getBySel, waitForLoad only)
├── tests/       # Specs grouped by area: apps/, graph/, services/, …
├── fixtures/    # kialiFixtures.ts — shared pages/auth fixtures
├── global-setup/# auth.setup.ts, demo-apps.setup.ts, caching.setup.ts
└── utils/       # suite-tags.ts, demoApps.ts, health.ts, kubectl.ts, …
```

Every test gets suite tags: `test('name', core1, async ({ ... }) => { … })`. A tag with no
matching project `grep` is invisible to CI operators — that is why tags live in `suite-tags.ts`.

Page objects extend `BasePage` and use only its helpers (`getBySel`, `waitForLoad`) — no
custom sleep/retry helpers, no hand-rolled click loops; Playwright's auto-wait covers it.

### The failure loop

Fail → Playwright writes a screenshot (always) plus trace/video under
`playwright/test-results/<name>/`, and an HTML report under `playwright/report/` when the
blob reporter is off. You inspect with:

- `yarn playwright:show-report` — HTML report with embedded traces.
- `yarn playwright:ui` — UI mode: watch mode, action log, locator picker, re-run on save.

---

## Part 2 — Guided walkthrough (local binary, smoke → core-1)

Run the steps in order. Each has the command, the expected result, and what to look at.
Work suite by suite: run one group by hand, review its HTML report, then continue with the
next group.

### Step 0 — Prerequisites

Tooling: Docker, Go (repo's pinned version, checked by `make go-check`), `kind` and `kubectl`
in PATH, Node ≥ 24 with corepack. Then:

```bash
corepack enable                 # once per machine; make build-ui fails without it
cd frontend && yarn install && cd ..   # once per checkout; step 1 hard-exits without node_modules
cd frontend && yarn playwright:install chromium && cd ..   # optional; step 1 installs it if missing
make build-ui build             # from repo root; UI must be built before the backend
```

### Step 1 — Create the cluster with Istio and demo apps

```bash
hack/run-integration-tests.sh --test-suite playwright-local --setup-only true
```

Expected: KinD cluster `ci` created, Istio installed via Sail, bookinfo/sleep/error-rates
deployed. The script verifies the Kiali binary exists (from step 0) but does not build it.
Takes several minutes. Verify:

```bash
kubectl config current-context          # must be kind-ci (kind sets it; step 2 depends on it)
kubectl --context kind-ci get deploy -A | grep -E 'bookinfo|sleep|error'
```

The `kiali run` command and the demo-setup projects use the **current** kubeconfig context —
if you switch contexts between steps, everything silently talks to the wrong cluster.

### Step 2 — Start Kiali locally

In a second terminal:

```bash
$(go env GOPATH)/bin/kiali \
  -c hack/ci-yaml/ci-test-config-no-cache.yaml run \
  --cluster-name-overrides kind-ci=cluster-default \
  --port-forward-tracing --enable-tracing \
  --port-forward-prom --port-forward-grafana --no-browser
```

Verify the API answers: `curl -s http://localhost:20001/api | head` (root, no `/kiali`).
An ERROR-level `grafana URL is not set in Kiali configuration` appears in the kiali log the
first time the UI loads; it is harmless. Keep it running in the second terminal.

### Step 3 — First contact: watch Playwright in UI mode

```bash
cd frontend
export PLAYWRIGHT_BASE_URL=http://localhost:20001
yarn playwright:ui
```

A browser window opens beside the test list. Tick a project (e.g. `smoke`) — or single
specs — and watch Chromium run the tests live, with every action logged.

Use this for the edit→run→see loop:

- Pick specs/projects in the left panel; tick a whole project to watch a full suite run,
  or single tests to explore. Failing tests show an action log with per-step timing.
- "Pick locator" mode: click elements in the live browser and get copyable locator code
  (`getByRole`/`getByTestId` suggestions) — useful when adding `data-test` hooks.
- Re-runs automatically on save; great for iterating on a single failing spec.

Headless runs (step 4) are what CI uses; UI mode is for seeing and debugging. Do both.

### Step 4 — Run the smoke suite

```bash
cd frontend
export PLAYWRIGHT_BASE_URL=http://localhost:20001
npx playwright test --project=smoke
```

Default reporters are used: `list` on the console plus a browsable HTML report at
`playwright/report/index.html` (`yarn playwright:show-report` opens it).

Expected: the `setup` (auth) project runs first, then the `@smoke` tests stream by, ending
in `N passed`. The demo-app projects do **not** run here — they are dependencies of
core-1/core-2, not smoke. Auth strategy on KinD is anonymous (`kiali run` forces it), so no
login screen; OpenShift-only specs skip themselves.

What to look at:

- The HTML report (`playwright/report/`) — every test with its result; open the trace or
  screenshot of any failure from the browser.
- `frontend/playwright/results/junit-results.xml` — machine-readable results. The name is
  `results` because no `PLAYWRIGHT_BLOB_NAME` is set locally (see Part 1).

Review the report before moving on — then run the next suite by hand (Step 7) with the same
loop: run → open report → review failures → continue.

CI-parity variant: `yarn playwright:run:smoke` sets `PLAYWRIGHT_BLOB_NAME=smoke`, matching
what CI runs — but that swaps in the blob reporter and produces **no** HTML report. Prefer
the bare `npx playwright test` form locally. (Do not use `yarn playwright:test` as a
"browse the results" command — it runs with no project filter and schedules every project in
the config, including multi-cluster setups, against your single cluster.)

### Step 5 — Feel a failure

Deliberately break something. Pick a smoke spec (e.g. one asserting the About modal) and
change one expected string in the assertion, or better, change a page-object selector and see
which specs collapse. Run it:

```bash
PLAYWRIGHT_BASE_URL=http://localhost:20001 \
  npx playwright test --project=smoke --grep "<the test name>"
```

Locally `retries: 0`, so a break fails on the first attempt. On failure Playwright always
writes a screenshot; with no `PLAYWRIGHT_BLOB_NAME` set, artifacts land in
`playwright/test-results/results/<test>/` (the dir name tracks the env var, see Part 1):

```
playwright/test-results/results/<test>/
└── test-failed-1.png     # screenshot at failure — always present
```

What to look at:

- The error message: Playwright points at the locator that timed out and prints the call
  log — this replaces hand-rolled debugging.
- The screenshot: is the app in the expected state, or did navigation/overlay break earlier?

Traces (and the `error-context.md` page snapshot they carry) only exist when a retry happened,
which needs `--retries` locally. Re-run once to capture one and open it in the HTML report:

```bash
PLAYWRIGHT_BASE_URL=http://localhost:20001 \
  npx playwright test --project=smoke --grep "<name>" --retries=1 --trace=on
yarn playwright:show-report    # → the test → "Trace" → trace viewer
```

In the trace viewer you can scrub through actions, see DOM snapshots before each step, and
read console/network logs.

Revert the deliberate break after the exercise, then re-run the test once and confirm it
passes — continue with the next suite from green.

### Step 6 — One-command alternative

The same smoke loop exists as a single command (it sets up the cluster, starts the Kiali
process itself, and runs the smoke project):

```bash
hack/run-integration-tests.sh --test-suite playwright-local
```

It runs `yarn playwright:run:local`, so its artifacts carry the `local` name:
`playwright/results/junit-local.xml` and `playwright/test-results/local/`. Use the
one-command path when you want a clean-room reproduction; use the manual steps when you want
to keep the cluster and Kiali warm across many test runs. After code changes: `make build`
(UI needs `make build-ui` too) and restart the local binary; no image push or cluster
redeploy needed.

### Step 7 — Graduate to core-1

Once smoke is green and the workflow is familiar:

```bash
export PLAYWRIGHT_BASE_URL=http://localhost:20001
npx playwright test --project=core-1
```

Notes:

- `core-1` is the biggest core suite; the test count drifts, so treat
  `e2e/utils/suite-tags.ts` and the project `grep`s as the source of truth for membership.
- Locally it runs with Playwright's default worker count (CPUs/2) — faster than CI's
  `workers: 2`.
- Unlike smoke, core-1 **does** trigger the `demo-*` setup projects; if a demo is missing,
  setup tries to repair it (`ensureDemoApp` under a demo lock) before tests run.
- Review `playwright/report/index.html` after the run, then move on to the next suite.
  CI-parity variant: `yarn playwright:run:core1` produces blob artifacts under the `core-1`
  name (`test-results/core-1/`, `junit-core-1.xml`, no HTML report); `yarn
  playwright:combine:reports` merges chained blob runs.
- Fidelity note: CI's core-1 parity (`--test-suite playwright-core-1`) runs against
  **in-cluster** Kiali; the local-binary setup here is for iteration, not a full CI
  reproduction.

### Step 8 — Cleanup

Nothing else needs cleanup: this suite never deploys Kiali in-cluster, so there is nothing
to purge (no CRs, no operator). The `bin/` prefix in the pkill pattern below keeps it from
matching unrelated processes.

```bash
# Stop Kiali: Ctrl-C in the kiali terminal, or from anywhere:
pkill -f 'bin/kiali.*run'
kind delete cluster --name ci          # when the cluster is no longer needed
# optional artifact cleanup:
cd frontend && yarn playwright:delete:reports
```

---

## Cheat sheet

All commands from `frontend/` unless noted. `PLAYWRIGHT_BASE_URL` defaults to
`http://localhost:3001` (dev server); point it at the local binary with
`http://localhost:20001` (no `/kiali`).

| Goal | Command |
|---|---|
| Clean-room full run (repo root) | `hack/run-integration-tests.sh --test-suite playwright-local` |
| Setup cluster only (repo root) | `hack/run-integration-tests.sh --test-suite playwright-local --setup-only true` |
| Tests only, cluster exists (repo root) | `hack/run-integration-tests.sh --test-suite playwright-local --tests-only true` |
| Smoke suite | `PLAYWRIGHT_BASE_URL=http://localhost:20001 npx playwright test --project=smoke` |
| Core-1 suite | `PLAYWRIGHT_BASE_URL=http://localhost:20001 npx playwright test --project=core-1` |
| Single test | `PLAYWRIGHT_BASE_URL=http://localhost:20001 npx playwright test --project=smoke --grep "<name>"` |
| Interactive | `PLAYWRIGHT_BASE_URL=http://localhost:20001 yarn playwright:ui` |
| View HTML report | `yarn playwright:show-report` (after any default-reporter run) |
| CI-parity run (blob artifacts, no HTML report) | `yarn playwright:run:smoke` / `yarn playwright:run:core1` |
| Clean artifacts | `yarn playwright:delete:reports` |
