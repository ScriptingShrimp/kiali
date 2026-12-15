# Implementation Steps — AGENTS.md Refactor & AI-Docs Consolidation

Step-by-step execution guide synthesized from `agents-md-refactoring-plan.md` (PLAN) and `agents-md-refactoring-review.md` (REVIEW), both committed on this branch, plus kiali/kiali#10382 (ISSUE) and two working analyses (ISSUE, INTERSECTION) that were not committed.

Governing rules (from INTERSECTION resolutions — do not deviate):

- **R5:** REVIEW wins all factual disputes. Use REVIEW's corrected extraction map (§3/F1), size target (F4: hard ≤ 32,768 B, soft ~450–500 lines / < 16 KiB), skills placement Option A pending maintainer decision (F2), and Appendix C as the evidence base.
- **R1/R2:** Consolidation first. No new AI-context files except as *replacements*. The `product-model/` pilot is sequenced last and must be net-zero on context surface.
- **R3:** Drift prevention = mechanical checks (CI gates, pointers to authoritative sources), never manual discipline alone.
- **R4:** Repo-native, tool-agnostic formats only (plain Markdown, Agent Skills spec). No new toolchain dependencies.
- **R6:** Every surviving layer gets an owner or an automated freshness check. Escalate cross-repo / ai-tools questions to maintainers; do not decide silently.
- **R7:** The Codex 32 KiB chain budget is shared by everything always-loaded. The shrink lands before any pointer layer is added.

Scope: `AGENTS.md` plus related repo markdown (`README.adoc`, `CONTRIBUTING.md`, `STYLE_GUIDE.adoc`, `ARCHITECTURE.md`, `docs/agents/*`, `I18N-AGENTS.md`) and skills placement. Cross-repo files (kiali-operator, helm-charts, openshift-servicemesh-plugin, ai-tools) are flagged, not edited.

---

## Phase 0 — Baseline and blocking decisions

**Step 0.1 — Record baseline.**
```bash
wc -l -w -c AGENTS.md   # expect 2101 / 8536 / 70100
git ls-tree -r master --name-only | grep -E '^(\.claude|\.agents)/'   # expect empty
git status --porcelain  # expect clean
```

**Step 0.2 — Commit the evidence base (fixes REVIEW F3).**
Copy REVIEW Appendix C (primary-source URL list) into the refactor branch as a committed file (e.g. `docs/agents/refactor-sources.md` or a section of the plan file). Corrects "Nov 2026" → Oct 2026 and makes claims traceable.
*Verify:* `git log` shows the file committed; every URL in it was loaded during REVIEW.

**Step 0.3 — Obtain maintainer decisions before any edit.** These gate later phases (R6, REVIEW §7):

| ID | Decision | Default recommendation | Gates |
|----|----------|----------------------|------|
| MD-1 | Skills location: commit to kiali `.claude/skills/` (Option A) vs un-ignore `.agents/skills/` (Option B) vs ai-tools-only | Option A (`.gitignore:52–53` already un-ignores `.claude/skills`; ai-tools remains canonical for pi/Codex/Cursor-native) | Phase 1 |
| MD-2 | Commit the 9 *existing* skills to kiali alongside the 4 new ones (consistency) or only new 4? | Commit all 13 in same PR | Phase 1 |
| MD-3 | Create `frontend/AGENTS.md` (PLAN Phase 2)? Verified value limited to Cursor + Claude Code from root sessions; pi/Codex only see it when cwd is inside `frontend/` | Defer — least-justified phase | Phase 3 |
| MD-4 | Add a CI check asserting `wc -c AGENTS.md < 32768`? | Yes — cheap, prevents regression to today's truncated state | Phase 7 |
| MD-5 | Who owns each surviving layer (root AGENTS.md, `docs/agents/*`, skills, pointer targets)? | Name an owner per layer or an automated freshness check (STATUS.md + codebase-scribe cadence) | Phase 5 |
| MD-6 | Fix pre-existing `openwiki-update.yml` `continue-on-error: true` + `if: !cancelled()` pairing (REVIEW F9) in this effort or separately? | Fix here, small diff | Phase 6 |
| MD-7 | `product-model/` pilot (#10382): proceed at all, and if so with code references dropped + plain-Markdown format (R4, ISSUE Open Qs 4–5)? | Not before Phase 6; net-zero surface required | Phase 6 |

Do not start Phase 1 until MD-1 and MD-2 are answered.

---

## Phase 1 — Extract skills (REVIEW F1 corrected map)

**Step 1.1 — Create 4 SKILL.md files** using the *corrected* ranges (not the PLAN's, which overlap and orphan 113 lines):

| Skill | Source range in current AGENTS.md | ~Lines |
|---|---|---|
| `cypress-mcp-debugging` | 454–591 (`#### Debugging Cypress Tests with Playwright MCP`) | 138 |
| `ci-failure-repro` | 592–679 (`#### Debugging CI Test Failures Locally`) | 88 |
| `write-e2e-tests` | 391–453 + 680–863 (`#### Running Individual Cypress Tests` + `#### Writing New E2E Tests` incl. OSSMC-compatibility block + `#### Common Options`) | ~245 |
| `molecule-testing` | 1421–1538 (`### Molecule Tests`) | 118 |

Total moved: **~590 lines**. Do not also move the suite/tag tables (reference, not procedure — they get pointer treatment in Phase 2).

**Step 1.2 — Write frontmatter to spec:** `name` ≤ 64 chars, `description` ≤ 1,024 chars stating what + when + trigger phrases ("debugging a failing Cypress test", "reproduce CI failure locally", …). Spec: Agent Skills open standard. SKILL.md body < 500 lines each.

**Step 1.3 — Commit per MD-1/MD-2** (Option A: commit to kiali `.claude/skills/`; mirror into ai-tools repo separately — that is a cross-repo change outside this repo's PR).

*Verify per step:*
- `grep -c '^## \|^#### ' AGENTS.md` section map matches the F1 table before/after extraction (no orphaned headings between 391–863, 1421–1538).
- Each SKILL.md: `awk '/^---$/,/^---$/' <file>` parses; `wc -L` on name/description lines within 64/1,024.
- Frontmatter name matches directory name.
- Fresh clone (`git clone` to /tmp): skills present at committed path; AGENTS.md skills-index paths resolve (`test -e`).

---

## Phase 2 — Rewrite root AGENTS.md lean (corrects REVIEW F4)

**Step 2.1 — Apply the disposition table** (REVIEW F4 arithmetic). Deletions and condensations:

| Action | Lines | Result |
|---|---|---|
| Skill extraction (Phase 1) | ~590 out | done |
| Quick Command Reference (1843–1995) | **DELETE** — internal duplicate | ~153 out |
| Important Reminders (2050–2085) | **DELETE** — fold build order + env vars into top of file | ~35 out |
| Cluster-Specific Workflows (892–1309) | Condense to env-var table + pointers to `hack/k8s-minikube.sh --help`, `hack/start-kind.sh --help`, `hack/crc-openshift.sh --help` | ~338 out (~80 kept) |
| Code Quality Standards (93–235) | Condense to invariants + pointer to `STYLE_GUIDE.adoc` | ~113 out (~30 kept) |
| Common Patterns checklists (1570–1723) | Condense to pointer (content references external kiali-operator repo) | ~129 out (~25 kept) |
| Troubleshooting (1724–1820) | Trim to high-frequency items only | ~57 out (~40 kept) |
| Building & Testing remainder | Keep build/test/local-run essentials; suite table → **one-line pointer to `hack/run-integration-tests.sh --help`** (kills the verified drift engine: `chat`, `core-caching` suites missing today) | ~95 out |
| Additional Resources (1821–1841) | Fold into pointer index | ~21 out |
| TOC | Regenerate (~10 lines) | ~14 out |
| Creating Pull Requests (1996–2048) | Condense + pointer to `CONTRIBUTING.md` | ~18 out |

**Keep inline (Codex follows no links; critical universal rules stay in the chain):** Supported Branches table (updated per release — small, no script equivalent), File Protection Rules **condensed**, build order, PR/fork rules, identity/repo-layout.

**Step 2.2 — Fix verified stale links:** `RELEASING.adoc` → `RELEASING.md` (AGENTS.md:1829 region); qualify/remove `operator/DEVELOPING.adoc` (operator/ is an external-repo symlink, absent in most checkouts). Update the missing-suite drift is moot once the table becomes a `--help` pointer.

**Step 2.3 — Pointer index.** Explicit paths + "read X before doing Y" phrasing (verified working pattern), one-line descriptions, pointing at: `docs/agents/*`, `hack/*.sh --help`, `STYLE_GUIDE.adoc`, `CONTRIBUTING.md`, skills index with trigger phrases. Not bare markdown links — no tool auto-follows them; they are dead weight for Codex and a map for everyone else.

*Verify:*
- `wc -c AGENTS.md` → **< 32,768 hard gate, target < 16,384 (~450–500 lines)**. If line count exceeds 500, apply deeper cuts (troubleshooting → pointer only, cluster env vars → pointer only) rather than relaxing the gate. Do NOT resurrect the PLAN's 250–350 target (superseded, R5/F4).
- Link check: extract every relative path from the new file → `test -e` each (small script, reused in Phase 7 CI).
- Stale-heading grep: `grep -rn "Quick Command Reference\|Important Reminders" --include="*.md" --include="*.adoc" .` returns nothing that references the deleted sections.
- pi dry-run: fresh subagent session at repo root — file injects; ask "what is the build order" and "what files must I never modify" — both must resolve from inline content.
- Claude Code dry-run: `claude -p "what files must I never modify"` — must resolve from inline AGENTS.md or `.claude/rules/file-protection.md`.
- `grep -c '@ai-chatbot\|@core-caching' AGENTS.md` → 0 (table now a pointer; drift class eliminated).

---

## Phase 3 — (Optional, deferred per MD-3) `frontend/AGENTS.md`

Only if maintainer approves. Move frontend-specific conventions out of root, keep ≤ 100 lines (every line is Codex chain budget when cwd is inside `frontend/`). Keep anything pi-critical in root — pi only loads it when cwd is inside `frontend/`.

*Verify:* root AGENTS.md still answers frontend-build questions needed from root sessions; `git ls-files frontend/AGENTS.md` tracked; size gate on root file re-passed.

---

## Phase 4 — Related repo markdown files

**Step 4.1 — `STYLE_GUIDE.adoc` (231 lines).** No content change needed; it becomes the single authority for code style (AGENTS.md keeps invariants + pointer per Step 2.1). Check its own internal links and that it covers everything the condensed AGENTS.md invariants reference.
*Verify:* every rule named in AGENTS.md invariants section exists in STYLE_GUIDE.adoc (spot-check grep).

**Step 4.2 — `CONTRIBUTING.md` (65 lines).** Becomes the pointer target for PR workflow. Verify it covers fork/PR essentials the condensed AGENTS.md section assumes; add missing bits *there*, not back into AGENTS.md.
*Verify:* `grep -n "fork\|pull request" CONTRIBUTING.md` finds the workflow; no duplication re-introduced in AGENTS.md.

**Step 4.3 — `README.adoc` (597 lines).** Overlap audit only — do not restructure (external inbound links from kiali.io; PLAN deferred human-doc consolidation and REVIEW upheld it). Flag to maintainers: README "Developer setup" (lines 33–455) substantially duplicates AGENTS.md cluster/build content and `hack/*.sh --help`. Recommended minimal action: none in this refactor; record as follow-up. If maintainers want action, apply the same pointer pattern (`--help` pointers) rather than deletion.
*Verify:* audit note recorded; no README edits unless maintainer approves.

**Step 4.4 — `ARCHITECTURE.md` (18 lines).** Already a lean index pointing at `docs/agents/*`. Verify all 8 links resolve and descriptions match post-refresh (Phase 5) docs.
*Verify:* `grep -o 'docs/agents/[a-z-]*\.md' ARCHITECTURE.md | while read f; do test -e "$f" || echo "BROKEN: $f"; done` → empty output.

**Step 4.5 — `I18N-AGENTS.md` (145 lines).** In scope for consolidation accounting only: it is a separate always-candidate context file enumerated in the sprawl problem. Check whether any tool auto-loads it (none documented — it is read only via explicit reference). Minimal action: ensure the root AGENTS.md pointer index references it for frontend i18n work ("read I18N-AGENTS.md before editing locale files"). Do not merge or delete without maintainer decision (MD-5 ownership).
*Verify:* pointer present in new AGENTS.md index; file untouched otherwise.

**Step 4.6 — `docs/agents/*` (8 docs + STATUS.md, ~2,910 topic lines).** Content unchanged in this refactor (PLAN: architecture layer; REVIEW F7: only refresh needed). See Phase 5.

---

## Phase 5 — Ownership and freshness for the architecture layer (fixes REVIEW F7, gap G2)

**Step 5.1 — Refresh the known-drifted doc:** `docs/agents/backend-architecture.md` is flagged "review pending (drifted)" in `docs/agents/STATUS.md` (freshness 60). Run `/codebase-scribe` refresh for that topic *before* Phase 2's pointer index points at it, or footnote the drift in the index.
*Verify:* STATUS.md shows backend-architecture refreshed; spot-check a few claims against current source.

**Step 5.2 — Assign owners (MD-5).** For each surviving layer — root AGENTS.md, each `docs/agents/*` topic, skills, pointer targets — record an owner or an automated check in STATUS.md (codebase-scribe refresh cadence is the existing half-working mechanism to build on). A layer with neither is the failure mode all source documents diagnose.
*Verify:* STATUS.md lists an owner or check per topic; no topic has neither.

**Step 5.3 — `.agents/rules/` dead-weight note (REVIEW F5).** The dual-frontmatter `.agents/rules/*.md` files have no documented consumer in either Cursor (reads `.cursor/rules/*.mdc`) or Claude Code (reads `.claude/rules/`, `paths` field only). Pre-existing condition; do not fix silently. Flag to maintainers: publish to `.cursor/rules/*.mdc` + `.claude/rules/*.md` (paths only) if the rules matter, as a separate follow-up.
*Verify:* decision recorded; no unapproved edits to rules files.

---

## Phase 6 — `product-model/` pilot (#10382) — only after everything above lands

Sequenced last per R2 and R7: the AGENTS.md shrink must land first because the 32 KiB chain budget is shared by everything always-loaded, and a pointer layer fits only after the shrink.

**Step 6.1 — Recompute context cost (R7).** Before any adoption: measure post-refactor `wc -c AGENTS.md` + any always-loaded additions. Confirm headroom for a pointer line (a pointer, not content — the model itself lives behind on-demand reads).

**Step 6.2 — Pilot shape (if maintainers approve, MD-7):** incremental per the issue's own offer — map one small area (e.g., namespace auto-injection) with the hard constraint that the change is **net-zero or negative on AI-context surface**: the pilot's model sections absorb their counterparts in `docs/agents/business-logic.md` ("Key Domain Concepts") and `docs/agents/auth-and-security.md` ("RBAC Modes") in the same change (R1; the issue's "Dedupe existing docs" item).

**Step 6.3 — Format (R4):** plain repo-native Markdown with a lint check, not pdd-kit-format dependence (Node ≥ 22.12, single-maintainer provenance, unresolved trust question). If the model *content* is adopted (view-only enforcement split, injection/revision label interactions, ambient gating are genuinely dense product knowledge), preserve content in repo-native Markdown and drop the toolkit dependency. Code references in model files: dropped unless maintainers opt in (ISSUE Open Q5, author already offered).

**Step 6.4 — Success metric defined before the pilot starts (R8):** pass/fail on measurable criteria — e.g., an agent correctly answers N product-behavior questions from the model that it previously guessed, and maintainers review the model diff in under M minutes. Without this the pilot is unfalsifiable.

**Step 6.5 — Drift gate (R3):** if the pilot runs, gate it on a lint check in CI, not on agent discipline (`pdd-verify` loop is untested and opt-in).

*Verify:* pre-pilot byte measurement recorded; pilot diff shows net-zero-or-fewer always-loaded lines; lint check wired before merge; metric recorded before start.

---

## Phase 7 — Validation, CI gates, OpenWiki

**Step 7.1 — CI gates (MD-4, R3).** Add cheap assertions: `wc -c AGENTS.md < 32768` (hard); link-check script (relative paths → `test -e`) run against AGENTS.md and ARCHITECTURE.md; optionally soft gate < 16,384 as a warning.
*Verify:* gate fails when tested against a temporarily-inflated file; passes on refactored file.

**Step 7.2 — Full validation suite (PLAN Phase 5 + REVIEW D9 additions):**
1. Size gates (above).
2. pi fresh-session dry-run (build order + protected files).
3. Claude Code dry-run (protected files).
4. Link check (all relative paths, AGENTS.md + ARCHITECTURE.md).
5. Stale-heading grep for removed section anchors repo-wide.
6. Invoke each new skill by name once.
7. Skill name/description within 64/1,024 spec limits; total skill listing fits Codex 8,000-char initial-list budget (4–13 additions trivially fine — assert anyway).
8. **Fresh-clone dry run:** clone to /tmp; skills present at committed path; all pointer-index paths resolve.

**Step 7.3 — OpenWiki regeneration (REVIEW F9).** Trigger `workflow_dispatch` on `openwiki-update.yml` once; human-review the generated PR diff before merge (workflow has `continue-on-error: true` + `if: !cancelled()` — a failed regen can still open a bad PR; fix per MD-6). Expect the next *daily* run to ingest the new AGENTS.md — plan a second review pass.

---

## Phase 8 — Cross-repo follow-ups (flag only; no edits in this repo — gap G1)

Record for maintainers; each is a separate PR in its own repo:
- ai-tools repo is the hidden fourth player (canonical skills home per REVIEW F2) — its governance folds into MD-1/MD-2.
- kiali-operator, helm-charts, openshift-servicemesh-plugin have parallel AI-doc files; no strategy exists. Applying the same pattern (lean root + pointers + CI size gate) is the obvious template, but each repo needs its own maintainer decision.
- `.code-reviewer/`, `.scribe/` — enumerated in the sprawl problem, untouched by any source document; audit-and-decide is a maintainer follow-up (gap G5).

---

## Superseded content — explicit removal ledger

| Superseded item | Source | Action here |
|---|---|---|
| PLAN Phase 1 extraction ranges (overlap 598–680, orphan 680–798) | REVIEW F1 | Not used; corrected map in Phase 1 |
| PLAN "250–350 lines" target | REVIEW F4 | Dropped; ≤ 32,768 B hard / ~450–500 lines soft |
| PLAN "copy skills to `.agents/skills/` + `.claude/skills/` in a kiali PR" | REVIEW F2 | Unexecutable as written (`.agents/` gitignored); replaced by MD-1 Option A |
| PLAN "verified consumers" table (Cursor/CC read `.agents/rules/`) | REVIEW F5 | Marked unverified; follow-up flagged, Phase 5.3 |
| PLAN "openwiki/architecture/ existing layer" | REVIEW F7 | Untracked local-only; not cited as existing |
| PLAN "Nov 2026" / uncommitted 24 sources | REVIEW F3 | Corrected + committed in Step 0.2 |
| `.businesslens/` naming | ISSUE (renamed) | Moot; `product-model/` only, and only per Phase 6 |
| "Nothing maintained by hand" claim | ISSUE Open Q2 | Not relied on; CI gates instead (R3) |
| Copied volatile suite/branch tables | PLAN/REVIEW D7 | Suite table → `--help` pointer; branch table stays inline, per-release update |
| Current 2101-line AGENTS.md as usable Codex artifact | REVIEW E1 | Obsolete regardless of proposals — content past ~line 980 invisible to Codex today |

## Maintainer-decision summary (do not decide silently)

MD-1 skills location · MD-2 commit existing 9 skills · MD-3 frontend/AGENTS.md · MD-4 CI size gate · MD-5 layer ownership · MD-6 openwiki workflow fix · MD-7 product-model pilot (scope, format, code refs) · README.adoc overlap action (Step 4.3) · `.agents/rules/` republish (Step 5.3) · cross-repo rollout (Phase 8).
