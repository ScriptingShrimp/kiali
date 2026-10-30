---
name: write-e2e-tests
description: Write new Kiali Cypress e2e tests (Gherkin .feature files plus TypeScript step definitions), run them against a local cluster with @selected tags, and follow OSSMC compatibility rules (cy.request object form, **/ intercept patterns, linkSelector). Use when writing or modifying Cypress tests, adding scenarios to feature files, creating step definitions, or running individual Cypress tests locally.
---
#### Running Individual Cypress Tests

After setting up a cluster with `--setup-only true`, you can start Kiali locally and run specific tests interactively. This is the recommended workflow for writing and debugging individual e2e tests.

**Step 1: Start Kiali locally**

```bash
# Start Kiali binary locally (uses anonymous auth, port-forwards to in-cluster services)
$(go env GOPATH)/bin/kiali \
  -c hack/ci-yaml/ci-test-config-no-cache.yaml run \
  --cluster-name-overrides kind-ci=cluster-default \
  --port-forward-tracing --enable-tracing \
  --port-forward-prom --port-forward-grafana --no-browser
```

Kiali will be available at `http://localhost:20001`.

**Step 2: Run specific tests**

Tests use Gherkin `.feature` files with `@tags` for grouping. Tests are in `frontend/cypress/integration/featureFiles/` with step definitions in `frontend/cypress/integration/common/`.

```bash
cd frontend

# Run a specific test tag
yarn cypress run -e TAGS="@smoke"
yarn cypress run -e TAGS="@core-1"
yarn cypress run -e TAGS="@core-2"

# Run a specific feature file
npx cypress run --spec "cypress/integration/featureFiles/services.feature"

# Run a specific feature file with a specific tag
npx cypress run --spec "cypress/integration/featureFiles/services.feature" -e TAGS="@smoke"

# Open Cypress GUI to pick tests interactively
yarn cypress open -e TAGS="@core-1"

# Use make targets
make cypress-gui        # Opens GUI with core tests
make cypress-run        # Headless core tests
make cypress-selected   # Runs @selected tagged tests (tag a scenario with @selected for debugging)
```

**Available test tags:**

| Tag | Description | Suite |
|-----|-------------|-------|
| `@smoke` | Quick smoke tests (~30 scenarios) | `local` |
| `@core-1` | Core UI tests group 1 (~130 scenarios) | `frontend-core-1` |
| `@core-2` | Core UI tests group 2 (~155 scenarios) | `frontend-core-2` |
| `@crd-validation` | CRD validation tests | `frontend-core-optional` |
| `@perses` | Perses dashboard tests | `frontend-core-optional` |
| `@multi-cluster` | Primary-remote multicluster tests | `frontend-primary-remote` |
| `@multi-primary` | Multi-primary multicluster tests | `frontend-multi-primary` |
| `@multi-mesh` | Multi-mesh tests | `frontend-multi-mesh` |
| `@ambient` | Ambient mesh tests | `frontend-ambient` |
| `@tracing` | Distributed tracing (Tempo) tests | `frontend-tempo` |
| `@offline` | Offline mode tests | `offline` |
| `@selected` | Manual selection for debugging | N/A |

**Tip:** To debug a single scenario, add the `@selected` tag to it in the `.feature` file, then run `make cypress-selected`.

#### Writing New E2E Tests

AI agents can write new Cypress e2e tests, run them against a local cluster, and iterate until they pass.

**Test file structure:**

Tests use Gherkin BDD (`.feature` files) paired with TypeScript step definitions:

```
frontend/cypress/integration/
├── featureFiles/           # Gherkin .feature files (scenarios with @tags)
│   ├── services.feature
│   ├── app_details.feature
│   └── ...
└── common/                 # TypeScript step definitions (shared across features)
    ├── table.ts            # Reusable table assertions (getColWithRowText, colExists, etc.)
    ├── navigation.ts       # Page navigation steps ("user is at the X page")
    ├── transition.ts       # Loading state helpers (ensureKialiFinishedLoading)
    ├── services.ts         # Service-specific steps
    ├── hooks.ts            # Before/After hooks for demo app setup
    └── ...
```

Step definitions are **global** — any `.ts` file in `cypress/integration/` is loaded for all feature files (configured via `"stepDefinitions": "cypress/integration/**/*.{js,ts}"` in `package.json`). This means steps defined in `table.ts` or `navigation.ts` are available to every feature file.

**Writing a new test — step by step:**

1. **Choose the right feature file** — add scenarios to an existing `.feature` file if the feature area matches. Only create a new file for an entirely new feature area.

2. **Tag the scenario** — use the appropriate tag(s) for the test suite it belongs to:
   ```gherkin
   @bookinfo-app
   @core-2
   Scenario: My new test scenario
     Given user is at administrator perspective
     And user is at the "services" page
     When user selects the "bookinfo" namespace
     Then user sees "productpage" in the table
   ```
   - `@bookinfo-app`, `@error-rates-app`, `@sleep-app` — hooks use these to ensure demo apps are installed
   - `@core-1`, `@core-2`, `@smoke` — which CI suite runs this test
   - Use `@selected` temporarily during development to run only your test

3. **Reuse existing step definitions** — check what's already available before writing new steps:
   - `navigation.ts`: `user is at the {string} page`, `user is at administrator perspective`
   - `table.ts`: `user selects the {string} namespace`, `user sees {string} in the table`, `table length should be {int}`, `the {string} column on the {string} row has a link ending in {string}`
   - `transition.ts`: `ensureKialiFinishedLoading()` — wait for loading spinners to disappear
   - `services.ts`, `apps.ts`, `workloads.ts` — domain-specific steps

4. **Write new step definitions** if needed — add them to the appropriate file in `cypress/integration/common/`:
   ```typescript
   import { Then, When } from '@badeball/cypress-cucumber-preprocessor';
   import { ensureKialiFinishedLoading } from './transition';

   Then('the service details page shows {string}', (expectedText: string) => {
     cy.get('[data-test="service-details"]').should('contain.text', expectedText);
   });
   ```

5. **Key patterns for step definitions:**
   - `cy.getBySel('name')` → selects `[data-test="name"]` (custom Kiali command)
   - `cy.get('td[data-label="Name"]')` → table cells by column header
   - `getColWithRowText(rowText, colName)` → find a cell by row content and column name (from `table.ts`)
   - `ensureKialiFinishedLoading()` → wait for Kiali to finish loading (from `transition.ts`)
   - `openTab(tabName)` → click a tab in the details page (from `transition.ts`)
   - Use `data-test` attributes on React components for reliable selectors

6. **OSSMC compatibility — required patterns:**

   Cypress tests must work in both standalone Kiali and OSSMC (OpenShift Service Mesh Console plugin). OSSMC runs Kiali in kiosk mode behind a proxy, which changes how links render and how API URLs are routed. Follow these three rules:

   **a) `cy.request` must use object format:**

   OSSMC proxies API calls, so `cy.request` needs the object form to let Cypress resolve the base URL correctly.

   ```typescript
   // ❌ BAD — breaks under OSSMC proxy
   cy.request('/api/config')

   // ✅ GOOD — works in both standalone and OSSMC
   cy.request({ url: '/api/config' })
   ```

   **b) `cy.intercept` patterns must start with `**`:**

   In OSSMC the API path is prefixed by the console proxy, so intercept patterns must use a leading wildcard glob to match regardless of prefix.

   ```typescript
   // ❌ BAD — only matches standalone Kiali
   cy.intercept('/api/namespaces').as('namespaces')

   // ✅ GOOD — matches both /api/namespaces and /proxy/.../api/namespaces
   cy.intercept('**/api/namespaces').as('namespaces')
   ```

   **c) Use `linkSelector` for Kiali navigation links:**

   In OSSMC kiosk mode, `KialiLink` renders `<button data-href="...">` instead of `<a href="...">`. The `linkSelector` utility (from `utils.ts`) builds a CSS selector that matches both.

   ```typescript
   import { linkSelector } from './utils';

   // ❌ BAD — only matches standalone Kiali <a> links
   cy.get('a[href*="/namespaces/bookinfo/services"]')

   // ✅ GOOD — matches <a href> and <button data-href>
   cy.get(linkSelector('/namespaces/bookinfo/services'))

   // Match by endsWith (useful for partial paths)
   cy.get(linkSelector('/services/productpage', 'endsWith'))

   // Match any link-like element (no pattern)
   cy.get(linkSelector())
   ```

**Running your new test:**

Ensure the cluster and Kiali are running (see [Prerequisites](#debugging-cypress-tests-with-playwright-mcp) in the MCP debugging section above).

```bash
# 1. Setup cluster (if not already running — check with `kind get clusters`)
hack/run-integration-tests.sh --test-suite local --setup-only true

# 2. Start Kiali (if not already running — check with `curl -s http://localhost:20001/kiali/api`)
$(go env GOPATH)/bin/kiali \
  -c hack/ci-yaml/ci-test-config-no-cache.yaml run \
  --cluster-name-overrides kind-ci=cluster-default \
  --port-forward-tracing --enable-tracing \
  --port-forward-prom --port-forward-grafana --no-browser &

# 3. Run just your test with debug browser (use @selected tag for fast iteration)
cd frontend
CYPRESS_BASE_URL=http://localhost:20001 \
CYPRESS_REMOTE_DEBUGGING_PORT=9222 \
npx cypress run --browser chrome --headed --no-exit \
  -e TAGS="@selected" \
  --spec "cypress/integration/featureFiles/<your-feature>.feature"

# Or run headless for quick pass/fail (no debug browser)
CYPRESS_BASE_URL=http://localhost:20001 \
npx cypress run -e TAGS="@selected"
```

With `CYPRESS_REMOTE_DEBUGGING_PORT=9222` and `--no-exit`, the `cypress-debugger` MCP tools can connect to inspect the browser, debug failures, and re-run the test with `Ctrl+R`. See the [Debugging Cypress Tests with Playwright MCP](#debugging-cypress-tests-with-playwright-mcp) section for details.

**Iteration loop:**

1. Write or modify the test
2. Run it with the debug browser flags above — if it fails, examine the error message
3. Use `cypress-debugger` MCP tools to inspect the browser state if the error isn't clear
4. Determine if the failure is a **test issue** (wrong selector, wrong assertion) or a **code issue** (feature not working)
5. Fix the test or the code accordingly
6. Re-run with `Ctrl+R` via `browser_press_key` if the debug browser is still open, or re-launch the cypress command
7. Remove the `@selected` tag and verify the test passes with its real suite tag

**Before committing:**

- Remove the `@selected` tag
- Ensure the test has the correct suite tag (`@core-1`, `@core-2`, etc.)
- Ensure the test has the correct demo app tag (`@bookinfo-app`, `@error-rates-app`, etc.) if it depends on demo apps
- Run `make format lint` on any changed Go code
- Verify the test passes headless: `npx cypress run -e TAGS="@your-suite-tag" --spec "your-feature.feature"`

#### Common Options

```bash
# Specify Istio version
hack/run-integration-tests.sh --test-suite frontend --istio-version 1.29.1

# Use minikube instead of kind
hack/run-integration-tests.sh --test-suite backend --cluster-type minikube

# Record video for Cypress tests
hack/run-integration-tests.sh --test-suite frontend --with-video true

# Enable ambient mode for multi-primary
hack/run-integration-tests.sh --test-suite frontend-multi-primary --ambient true

# Full help
hack/run-integration-tests.sh --help
```

---

## Development Workflows

