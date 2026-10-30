# AI Agent Development Guide for Kiali

Lean root guide: universal facts and rules only. Everything procedural or detailed lives
behind pointers. Prefer authoritative sources (`hack/*.sh --help`, `STYLE_GUIDE.adoc`,
`CONTRIBUTING.md`) over copied details — copied versions become stale.

**Read before doing:**

- Writing or reviewing code → read `STYLE_GUIDE.adoc`
- Contributing / PR workflow → read `CONTRIBUTING.md`
- Frontend i18n work → read `I18N-AGENTS.md`
- Architecture questions → read `ARCHITECTURE.md` and `docs/agents/*` (see bottom table)
- Cluster setup, test suites, script options → run the relevant `hack/*.sh --help`
- Testing/debugging procedures → see the Skills index below

## Critical Rules

- **Build order:** always `make build-ui` before `make build`.
- **Environment variables:** `CLUSTER_TYPE` (minikube | kind | openshift), `MINIKUBE_PROFILE`
  (minikube) or `KIND_NAME` (kind), `DORP` (docker | podman), `CLIENT_EXE` (kubectl, or `oc`
  for OpenShift). Set these for all cluster make targets.
- **Before committing:** `make format lint`, then `make test`. No trailing whitespace.
  Sort Go struct fields and YAML keys alphabetically.
- **Yarn:** managed via corepack. Run `corepack enable` once; version pinned in
  `frontend/package.json` (`packageManager` field).
- **Branches:** never push feature branches to upstream `kiali/*` repos — push to the
  developer's fork and create PRs from there (see Creating Pull Requests).
- **Operator changes:** ask to run molecule tests; update all installation methods
  (Helm, OLM, operator templates); check backward compatibility with versioned roles.

## Supported Branches

The currently supported Kiali release branches (which receive backports and security fixes) are:

| OSSM  | Branch | Kiali Version |
|-------|--------|---------------|
| 3.4   | v2.27  | 2.27          |
| 3.3   | v2.22  | 2.22          |
| 3.2   | v2.17  | 2.17          |
| 3.1   | v2.11  | 2.11          |
| 3.0   | v2.4   | 2.4           |

`master` is the active development branch for the next release. Update this table per release.

## Repository Structure

The Kiali project consists of multiple repositories that should be cloned together:

```
kiali_sources/
├── kiali/              # Main server and UI repo
├── kiali-operator/     # Operator repo (link as kiali/operator)
└── helm-charts/        # Helm charts repo
```

```bash
mkdir kiali_sources && cd kiali_sources
git clone https://github.com/kiali/kiali.git
git clone https://github.com/kiali/kiali-operator.git
git clone https://github.com/kiali/helm-charts.git
ln -s $PWD/kiali-operator kiali/operator
```

Note: `operator/` is a symlink to a separate repo clone; it is absent in most checkouts,
so do not treat `operator/*` paths as always present.

## Code Quality Standards

Only invariants here; full rules in `STYLE_GUIDE.adoc` (single authority for style).

**Go:**

- Use `any` instead of `interface{}`
- No end-of-line spaces on lines you add or modify
- Sort struct fields and YAML keys alphabetically
- Import groups: stdlib, third-party, Kiali — separated by blank lines

**TypeScript:**

- Files `PascalCase` (general-purpose files `camelCase`); variables/functions `camelCase`;
  Redux actions `PascalCase`; constants `UPPER_SNAKE_CASE`
- New components must be functional components with hooks; do not introduce class components
- Add `data-test` attributes to interactive/identifiable elements (Cypress: `cy.getBySel()`)
- Use `kialiStyle` for styles, `className` over inline `style`; use `PFSpacer`,
  `PFFontSize`/`PFFontWeight`, `PFColors` tokens; prefer `rem` over `px`
- i18n: always use the `t` function (`import { t } from 'utils/I18nUtils'`, NOT from 'i18next')
- URL state in Redux; URL params override Redux on construction, then update URL from state

## Building and Testing

```bash
make build-ui          # Build UI — must be done before building backend
make build             # Build backend
make build-linux-multi-arch
make clean clean-ui clean-all

make test              # Unit tests
make -e GO_TEST_FLAGS="-race -v -run=\"TestName\"" test   # Specific tests
make test-integration  # Backend integration tests (cluster required)

make format lint       # Format and lint (install tools: make lint-install)
make go-check          # Verify Go version matches go.mod
```

Frontend (Cypress) tests: `make build-ui-test`, `make cypress-gui` (interactive),
`make cypress-run` (headless), `make perf-tests-gui` / `make perf-tests-run`.
Test requirements: Istio installed, Kiali deployed, demo apps installed
(`./hack/istio/install-testing-demos.sh -c kubectl`). Cypress env vars:
`CYPRESS_BASE_URL`, `CYPRESS_USERNAME`, `CYPRESS_PASSWD`, `CYPRESS_AUTH_PROVIDER`,
`CYPRESS_ALLOW_INSECURE_KIALI_API`, `CYPRESS_STERN`.

### Integration test suites

All cluster-backed integration test suites (backend, frontend core-1/core-2, ambient,
multicluster, local, offline, …), their options, and the matching Cypress tags are listed
by the authoritative source:

```bash
hack/run-integration-tests.sh --help
```

Do not copy suite/tag tables into docs — they drift.

### Local Development with Hot Reload (no cluster needed)

```bash
make build-ui  # once, or when UI changes
make run-backend    # Terminal 1 — extra args: make KIALI_RUN_ARGS="--log-level debug" run-backend
make run-frontend   # Terminal 2 — opens http://localhost:3001
```

### Running tests against local Kiali

```bash
make run-backend                                              # Terminal 1
make -e KIALI_PROXY_URL=http://localhost:20001/kiali yarn-start  # Terminal 2
make cypress-gui                                              # Terminal 3
```

## Cluster Development

Common flow: start cluster → install Istio → build/push images → deploy operator →
deploy Kiali → install demos. All script options are in each script's `--help` — use it
instead of copied command lists.

| Cluster type | Setup script | Kiali access |
|---|---|---|
| minikube | `./hack/k8s-minikube.sh --help` (start, dashboard, bookinfo, port-forward) | `./hack/k8s-minikube.sh -mp <profile> port-forward` |
| kind | `./hack/start-kind.sh --help` | `kubectl port-forward -n istio-system svc/kiali 20001:20001` |
| openshift (CRC) | `./hack/crc-openshift.sh --help` (start, status, routes) | `./hack/crc-openshift.sh routes \| grep kiali` |

Required env vars per cluster type (see Critical Rules). Optional: `HELM_CHARTS_REPO_PULL=false`
if your local helm-charts repo branch has no remote.

```bash
# Istio install (all cluster types)
./hack/istio/install-istio-via-istioctl.sh --client-exe ${CLIENT_EXE}

# Demos
./hack/istio/install-bookinfo-demo.sh -c ${CLIENT_EXE}
./hack/istio/install-testing-demos.sh -c ${CLIENT_EXE}
```

Build, deploy, and quick iteration (example: minikube):

```bash
make CLUSTER_TYPE=minikube MINIKUBE_PROFILE=${MINIKUBE_PROFILE} build-ui build test cluster-push
make CLUSTER_TYPE=minikube MINIKUBE_PROFILE=${MINIKUBE_PROFILE} operator-create
make CLUSTER_TYPE=minikube MINIKUBE_PROFILE=${MINIKUBE_PROFILE} kiali-create

# Fast re-deploy after code changes
make CLUSTER_TYPE=minikube MINIKUBE_PROFILE=${MINIKUBE_PROFILE} build cluster-push-kiali kiali-reload-image
```

Cleanup:

```bash
make CLUSTER_TYPE=<type> kiali-delete operator-delete   # per-type vars as above
./hack/purge-kiali-from-cluster.sh -c ${CLIENT_EXE}     # purge everything, all cluster types
```

## Operator Development

Setup: clone kiali-operator separately and symlink it as `kiali/operator` (see Repository
Structure) — a symlink preserves operator work when checking out old Kiali branches.

```bash
make run-operator-playbook-kiali      # Fast playbook-only testing (config in kiali-operator/dev-playbook-config/)
make run-operator-playbook-ossmconsole
make run-operator                     # Full local operator (ansible-operator)
make cluster-push-operator            # Build and push operator image
```

Playbook testing requires Python3, ansible collections
(`ansible-galaxy collection install -r operator/requirements.yml --force-with-deps`), and
python libs (`python -m pip install --user --upgrade -r operator/molecule/requirements.txt`).

Molecule tests: use the `molecule-testing` skill (see Skills index).

## File Protection Rules

**Never modify:**

- Versioned operator roles: `kiali-operator/roles/v2.4/`, `roles/v2.11/`, … — only the `default` role
- Old CSV versions: `kiali-operator/manifests/*/[version]/` — only the LATEST version
- CRD copies anywhere outside `kiali-operator/crd-docs/crd/` (golden copies = source of truth;
  sync with `make sync-crds` in the kiali-operator repo)
- Generated documentation (`kiali.io/content/...`) and anything under `_output/`

**Backward compatibility:** when modifying operator resources (roles, permissions, CSVs),
check whether changes break older supported versions in `kiali-operator/roles/`. Breaking
changes only after old versions are no longer supported.

## Changing Resources, Configuration, and CRDs

Full checklists for operator/server resource, permission, and configuration changes (which
files to update across kiali-upstream manifests, OSSM CSV, roles, helm-charts, CRD sync) are
long and version-sensitive. Rule of thumb: a change to any Kiali resource or permission must
be reflected in *every* installation method — operator templates (kubernetes/ and openshift/),
both helm-charts repos, and the operator manifests/CSVs. Golden CRD copies live in
`kiali-operator/crd-docs/crd/`; after editing them run `make validate-cr` and `make sync-crds`
in the kiali-operator repo. When in doubt, ask — the checklists exist in the operator repo
docs and recent git history of the touched files.

Upgrading dependencies (Go / PatternFly):

```bash
# Go: go mod edit -go=x.y && go mod tidy -v && make clean build build-ui test
# PatternFly: npx npm-check-updates -t latest -f '/^@patternfly/' && yarn install (from frontend/)
```

## Skills

Procedures for test debugging and operator testing are committed as Agent Skills
(`.claude/skills/`), invoked automatically when relevant:

| Skill | Use when |
|---|---|
| `write-e2e-tests` | Writing/modifying Cypress e2e tests, step definitions, running individual tests, OSSMC compatibility rules |
| `cypress-mcp-debugging` | Debugging a failing Cypress test via the Playwright MCP / CDP browser |
| `ci-failure-repro` | Reproducing a CI (GitHub Actions) test failure locally |
| `molecule-testing` | Running operator molecule tests (cluster prereqs, `-udi`/`-hcrp` flags) |
| `regression-triage` | Analyzing Jenkins nightly CI failure output |
| `regression-fix` | Investigating and fixing a failing Cypress test from a GitHub issue |
| `regression-report` | Filing a GitHub issue for a confirmed test failure |
| `kiali-start` / `kiali-delete` | Starting/tearing down Kiali + Istio + Bookinfo in Minikube |
| `kiali-cve` | OSSM Jira CVE triage/review |
| `kiali-check-syntax` | Validating kiali.io docs syntax |
| `kiali-backstage-validate-deps` | Validating Backstage dependency PRs |
| `progress-report` | Generating a task progress report |

## Troubleshooting (high-frequency)

```bash
make go-check                                   # Wrong Go version build failures
make clean-all && make build-ui build test      # Clean rebuild
make CLUSTER_TYPE=<type> ... cluster-status     # Cluster push failures — verify cluster access
kubectl logs -n kiali-operator deployment/kiali-operator --tail=100   # Operator issues
kubectl get kiali -A -o yaml                    # Kiali CR status
./hack/ci-get-debug-info.sh                     # Debug info collection
```

Frontend not loading: check backend (`curl http://localhost:20001/kiali/api`), verify proxy
in `frontend/rsbuild.config.ts`, restart `make run-frontend`.

## Creating Pull Requests

Requires Kiali organization membership; skip if you don't have org access.

1. Push feature branches to the developer's personal fork — never upstream `kiali/*`.
   Check `git remote -v` to identify fork vs upstream; ask the user if unsure.
2. Add assignee: `gh pr edit <PR#> --repo <REPO> --add-assignee <USER>`
3. Add to the Kiali GitHub Project: `gh project item-add <PROJECT#> --owner kiali --url <PR_URL>`
4. Set project status: "In progress" for draft PRs, "In review" for ready PRs
   (`gh project field-list` / `gh project item-edit`)
5. Ask the user who should review, then `gh pr edit <PR#> --add-reviewer <USER>`

Fork/PR basics: see `CONTRIBUTING.md`.

## Where to Look (pointer index)

- `STYLE_GUIDE.adoc` — code style (single authority)
- `CONTRIBUTING.md` — contribution and PR workflow
- `I18N-AGENTS.md` — frontend internationalization rules (read before editing locale files)
- `ARCHITECTURE.md` — index of architecture docs
- `docs/agents/*` — generated architecture documentation (see below)
- `hack/k8s-minikube.sh --help`, `hack/start-kind.sh --help`, `hack/crc-openshift.sh --help`,
  `hack/run-integration-tests.sh --help`, `hack/run-molecule-tests.sh` — authoritative
  command/option lists; do not copy their output into docs
- `docs/agents/refactor-sources.md` — evidence base and maintainer decisions for this
  file's structure

## Architecture Documentation

Generated by [codebase-scribe](https://github.com/TommasoBagassi/codebase-scribe). Run `/codebase-scribe` again to draft content for these stubs.

| Topic | Description | File |
|-------|-------------|------|
| [Backend Architecture](docs/agents/backend-architecture.md) | Server startup, HTTP routing, handlers, and middleware pipeline | `docs/agents/backend-architecture.md` |
| [Business Logic Layer](docs/agents/business-logic.md) | Core service-mesh domain logic — apps, workloads, health, Istio config, mesh topology | `docs/agents/business-logic.md` |
| [Kubernetes Client Layer](docs/agents/kubernetes-client.md) | K8s/Istio API access, multi-cluster support, client factory, offline mode | `docs/agents/kubernetes-client.md` |
| [Graph Engine](docs/agents/graph-engine.md) | Traffic graph computation, appenders, telemetry pipelines, graph caching | `docs/agents/graph-engine.md` |
| [Observability Integrations and AI](docs/agents/observability-and-ai.md) | Distributed tracing (Jaeger/Tempo/OTel), Grafana, Perses, metrics, and AI Chat integration | `docs/agents/observability-and-ai.md` |
| [Authentication and Security](docs/agents/auth-and-security.md) | Authentication controllers (OpenID, token, OpenShift), JWT, mTLS/TLS policy | `docs/agents/auth-and-security.md` |
| [Frontend Architecture](docs/agents/frontend-architecture.md) | React/TypeScript frontend — component structure, routing, Redux state, PatternFly, i18n, Cypress tests | `docs/agents/frontend-architecture.md` |
| [Build System and Dev Conventions](docs/agents/build-and-dev-conventions.md) | Build system, CI/CD, cluster deployment, operator lifecycle, code standards, file protection rules | `docs/agents/build-and-dev-conventions.md` |

See [docs/agents/STATUS.md](docs/agents/STATUS.md) for freshness scores. Note:
`docs/agents/backend-architecture.md` is currently flagged as drifted (review pending) —
verify its claims against source before relying on them.
