# AGENTS.md Refactoring Plan — Complete Review

Branch: `agents-md-refactoring` (master + 1 commit `aab55eec4`: the plan file only)
Reviewed: `agents-md-refactoring-plan.md` (158 lines)
Method: local recon of the actual repo (read-only) + 3 parallel research subagents (web, SearXNG) verifying every external claim against primary sources. Subagent reports in Appendix B.
Date: 2026-10-27

---

## 1. Executive summary

**Verdict: the approach is philosophically sound and worth doing. The plan's core thesis is correct on the facts. But the implementation details have real defects that must be fixed before Phase 1, and the plan's own size target is not arithmetically reachable under its own disposition table.**

Headline findings:

| # | Finding | Severity |
|---|---------|----------|
| F1 | Skill-extraction line ranges are wrong and **overlap**: the same lines are assigned to two different skills; 113 lines of e2e content are silently orphaned into a misnamed skill | **Blocking for Phase 1** |
| F2 | Skills cannot be shipped in a kiali PR as the plan assumes: `.agents/` and `.claude/` are gitignored (except `.claude/skills`, which is un-ignored but empty in git); canonical home is the separate ai-tools repo, never mentioned by the plan | **Blocking for Phase 1** |
| F3 | The "24 primary sources" are not committed anywhere; notes exist only in `/tmp/agentsmd/` (ephemeral); plan claims research "Nov 2026" but the commit and the notes are dated **Oct 23, 2026** | Medium |
| F4 | Target size "~250–350 lines / <16 KiB" contradicts the plan's own disposition table, which arithmetic gives ~450–470 lines / ~15–16 KiB at best. Codex cap (<32 KiB) is still met; the line target is not. | Medium |
| F5 | "Verified consumers" table overstates: `.agents/rules/` dual-frontmatter has no documented consumer in either Cursor (only `.cursor/rules/*.mdc` + `.agents/skills/`) or Claude Code (reads `.claude/rules/`, `paths` field only; explicitly does **not** read `.agents/`). Pre-existing repo condition, but the plan propagates it as "verified" | Medium |
| F6 | Unit sloppiness: "70.1 KiB" is actually 70,100 **bytes** = 68.4 KiB; "11–13k tokens" underestimates (~17–19k at ~3.7–4 chars/token). Conclusions unaffected. | Low |
| F7 | `openwiki/architecture/` is cited as an "existing architecture layer" but is **untracked** (local-only; not on master). `docs/agents/backend-architecture.md` is flagged **drifted** in its own STATUS.md — the pointer index would point at a stale doc. | Low |
| F8 | Plan misquotes cloudflare/workers-sdk in quotes ('prefer authoritative config over copied details' is a paraphrase; real sentence quoted in §3.2). "grafana … root index … best kiali analog" is partially wrong (grafana's root is a full 181-line doc, not an index). | Low |
| F9 | OpenWiki interaction: the daily `openwiki-update.yml` run will ingest the new AGENTS.md after merge; the workflow has `continue-on-error: true` + `if: !cancelled()` on the PR step, so a broken run can open a bad PR. Plan's manual-dispatch approach (Phase 4) is correct; note the daily-run follow-up. | Low |

Everything else in the plan checks out: metrics, section map (to ±1 line), stale links, CI-suite drift, pi behavior, and — most importantly — **all of the load-bearing external evidence is verified against primary sources** (Codex 32 KiB cap, Claude Code <200-lines guidance, Agent Skills progressive disclosure, IFScale, Chroma context rot, Lost-in-the-Middle, HumanLayer, Cursor/Gemini/Copilot AGENTS.md support). Details in §2–§4.

---

## 2. What the plan gets right (verified against the actual repo)

Local recon, this branch:

| Plan claim | Verified? | Evidence |
|---|---|---|
| AGENTS.md = 2101 lines / 8,536 words / 70,100 bytes | **Yes** (word/byte exact; "70.1 KiB" is mislabeled KB) | `wc -l -w -c AGENTS.md` |
| Section line map (13 sections) | **Yes, ±1 line** — plan uses end-exclusive bounds consistently (e.g. "File Protection (1539–1568)", actual section ends 1569, next starts 1570). Cosmetic convention, not errors | `grep -n '^## '` |
| `RELEASING.adoc` stale link (actual file `RELEASING.md`) | **Yes** | `AGENTS.md:1829`; `ls RELEASING.md` exists, no `.adoc` |
| `operator/DEVELOPING.adoc` broken (operator/ is external-repo symlink, absent in checkouts) | **Yes** — `operator/` absent in this checkout | `ls operator/` empty |
| CI suite table drifted: workflows have `chat`/`core-caching` suites missing from table | **Yes** — `integration-tests-frontend-chat.yml`, `integration-tests-frontend-core-caching.yml` exist; `hack/run-integration-tests.sh` has `ai-chatbot` (L745) and `TEST_GROUP="@core-caching"` (L842); `@ai-chatbot`/`@core-caching` tags exist in feature files + `frontend/package.json` — all absent from AGENTS.md's suite table (L351–369) and tag table (L437–450). (Plan's two examples are exactly right; note `frontend-multiple-controlplanes` is in the script's help text but has **no** CI workflow, so its absence from the table is arguably correct.) | grep of workflows + script + features |
| Branch/version table is top drift engine (commits #9984, #9955, #9829) | **Yes** | `git log -- AGENTS.md` |
| `.claude/` and `.agents/` are copied twin trees, rules identical | **Yes** (identical except local-only `.claude/settings.local.json`) | `diff -rq .agents .claude` |
| 9 existing skills with name+description frontmatter | **Yes** — all 9 `SKILL.md` present; format matches Agent Skills standard | `ls .agents/skills/*/SKILL.md`, `head` of frontmatter |
| pi injects root AGENTS.md as project instructions ("verified live") | **Yes** — observed live in this session; pi source: `resource-loader.js` candidates `AGENTS.override.md > AGENTS.md > AGENTS.MD > CLAUDE.md`, loaded from agent dir + cwd + **ancestors**; `--no-context-files` disables | pi `docs/configuration.md`, `dist/core/resource-loader.js` |
| `openwiki-update.yml` stages AGENTS.md daily; only CI reference | **Yes** — `cron: "0 8 * * *"`, `paths=openwiki,AGENTS.md,...` (L59–62); grep of all workflows finds no other reference | workflow file |
| `docs/agents/` 8 docs exist | **Yes** (8 topic docs + STATUS.md; plan's "2,943 lines" includes STATUS.md — topic docs alone are 2,910) | `wc -l docs/agents/*` |
| `operator/AGENTS.md` nested file rejected (symlink, cross-repo, absent in CI) | **Yes** — correct call | `operator/` absent |

### 2.1 pi nested-AGENTS.md behavior — resolves the plan's stated gap

Plan §6: "pi's nested-AGENTS.md loading behavior: unverified — assume root-only". Locally verified now, from pi's own docs/source:

- pi loads context files from the agent dir, **the working directory, and its parent directories** ("A context file applies whenever Pi runs in its directory or anywhere below it").
- A `frontend/AGENTS.md` therefore loads for pi **only when cwd is inside `frontend/`**. It does **not** load for a pi session started at the repo root.
- The plan's conservative assumption (root-only from the root) is **directionally correct**; Phase 2's "keep anything pi-critical in root" mitigation is the right one. No plan change required, but the gap can be closed in the plan with this finding.

---

## 3. Findings — plan internal inconsistencies (fix before Phase 1)

### F1 (blocking) — Skill-extraction line ranges are wrong and overlap

Actual 4-level section map of the relevant region (verified by header scan of the 2101-line file):

| Actual section | Actual lines | Size |
|---|---|---|
| `#### The local Suite` | 370–390 | 21 |
| `#### Running Individual Cypress Tests` (run cmds, tag table, @selected tip) | 391–453 | 63 |
| `#### Debugging Cypress Tests with Playwright MCP` | 454–591 | **138** |
| `#### Debugging CI Test Failures Locally` | 592–679 | **88** |
| `#### Writing New E2E Tests` (file structure, step-by-step, OSSMC rules) | 680–842 | **163** |
| `#### Common Options` | 843–863 | 21 |
| `### Molecule Tests` (inside Operator Development) | 1421–1538 | **118** |

Plan's Phase 1 claims, checked:

| Plan claim | Actual | Problem |
|---|---|---|
| `cypress-mcp-debugging` "~430 lines from AGENTS.md **365–798**" | The MCP section alone is 454–591 (138 lines). Range 365–798 (434 lines) actually spans: tail of the suite table (365–369), the `local` suite (370–390), all of Running Individual (391–453), all of MCP (454–591), **all of CI-failure repro (592–679)**, and the first 119 lines of Writing New E2E (680–798) | Misnamed scope + **overlap** with the other two extractions |
| `ci-failure-repro` "~85 lines from **598–680**" | Actual 592–679 (88 lines) | Off by 6–8 lines at the start; range is a **subset** of the cypress-mcp range → same lines assigned to two skills |
| `write-e2e-tests` "~50 lines from **799–845**" | Actual section is 680–842 (163 lines). 799–845 is only its tail (44 lines) + 3 lines of `Common Options` | Undercounts by 113 lines. Lines 680–798 (file structure, step-by-step, key patterns, the whole OSSMC-compatibility block) fall inside the cypress-mcp range — **orphaned into a misnamed skill** under the plan's own ranges |
| `molecule-testing` "~90 lines from operator section" | Actual 1421–1538 (118 lines) | Undercount ~28 lines (minor) |
| Phase 1 total "~650–900 lines" | Clean, non-overlapping total: 138+88+163+118 = **507**; up to ~590 if `Running Individual` (63) + `Common Options` (21) also move | Overstated by ~65–360 lines (the 654 "sum" double-counts 598–680) |

**Corrected extraction map** (use this, not the plan's):

| Skill | Source range (actual) | Size |
|---|---|---|
| `cypress-mcp-debugging` | 454–591 | 138 |
| `ci-failure-repro` | 592–679 | 88 |
| `write-e2e-tests` | 391–453 + 680–863 (run cmds, tag table, full section, common options) | ~245 |
| `molecule-testing` | 1421–1538 | 118 |
| **Total moved** | | **~590** |

Root AGENTS.md keeps, condensed: suite list (pointer to `hack/run-integration-tests.sh --help`, which already contains the authoritative list — verified), compact tag table, core run commands, `local`-suite summary.

### F2 (blocking) — Where do the new skills actually get committed?

Verified repo state:

- `.gitignore:60` → `.agents/` **fully ignored** (labeled "OpenAI / Codex / ChatGPT Desktop").
- `.gitignore:52–53` → `.claude/*` ignored **except** `!.claude/skills` (explicitly un-ignored — clear intent that project skills are committable).
- `git ls-tree master` → **zero** tracked files under `.claude/` or `.agents/`. The 13 files under `.claude/skills/` are currently untracked local copies.
- `.agents/README.md` self-describes as the **ai-tools** repository ("This repository serves as a centralized location…", with a `ai-tools/` tree and "symlink or copy into the tool-specific directory" instructions). The kiali `.agents/` dir is a local copy of that external repo.

Consequences for the plan:

1. "Copy to both `.agents/skills/` and `.claude/skills/`" (Phase 1) and "Add to both in same PR" (risk table) **do not work in the kiali repo** — a kiali PR touching `.agents/skills/` changes nothing in git, and `.claude/skills/` is empty in git today.
2. The plan never mentions the ai-tools repo, which is the canonical home.
3. Tool coverage per location (verified in §4): `.agents/skills/` is read by **pi** (local pi docs: "Pi also supports the Agent Skills locations `~/.agents/skills/` and `.agents/skills/`"), **Cursor** (project-level, cursor.com/docs/skills), and **Codex** (`$REPO_ROOT/.agents/skills`, developers.openai.com/codex/skills). **Claude Code** reads `.claude/skills/` and does **not** read `.agents/`. Cursor also compat-loads `.claude/skills/`.
   ⇒ No single directory covers all four tools. Both are needed; only `.claude/skills/` is committable in kiali.

**Recommendation (decision needed from maintainers, pick one):**

- **Option A (minimal, recommended for this repo):** commit the 4 new skills (and ideally the existing 9) to **kiali at `.claude/skills/`** (gitignore already un-ignores it; covers Claude Code + Cursor-compat), and ship the same set in **ai-tools** (covers pi + Codex + Cursor-native for devs who sync it). AGENTS.md skills index lists the canonical paths in both locations.
- **Option B:** un-ignore `.agents/skills/` in kiali `.gitignore` and treat kiali as canonical; sync to ai-tools. More git churn; changes the "copy, don't commit" convention the repo currently uses.
- Either way: the plan's risk row "`.claude/`/`.agents/` copy drift → add to both in same PR" must be rewritten to name the two repos, and Phase 5 validation must include a **fresh-clone dry run** (skills dir present where committed, index paths resolve).

### F3 (medium) — Untraceable sources + wrong date

- Plan: "Sources: web research (24 primary sources, Nov 2026 — see 'External evidence' below)". There is **no** source list in the plan, and no "research notes" file is committed.
- The notes exist only at `/tmp/agentsmd/` (5 verbatim copies: grafana, nextjs, node, rust, workers — dated **2026-10-23 16:40**, i.e. the same evening as the commit at 22:08). So: (a) "Nov 2026" is wrong — it's Oct 23, 2026; (b) "24 primary sources" is not verifiable from the committed artifact; (c) /tmp is ephemeral — the evidence base can rot out from under the plan.
- Fix: commit the notes (or a condensed source list with URLs) as part of the branch, or fold the verified source list from this review (Appendix C) into the plan.

### F4 (medium) — Target size vs. the plan's own math

Applying the plan's **own** disposition table to the actual file (2101 lines), with the corrected extraction map:

| Disposition | Lines out |
|---|---|
| Skill extraction (corrected map, §3/F1) | ~590 |
| Quick Command Reference (1843–1995, DELETE) | 153 |
| Important Reminders (2050–2085, DELETE, fold critical bits up top) | 35 |
| Cluster workflows (892–1309 = 418) → env table + `--help` pointers (~80 kept) | ~338 |
| Code Quality (93–235 = 143) → invariants + pointer (~30 kept) | ~113 |
| Common Patterns (1570–1723 = 154) → pointer (~25 kept) | ~129 |
| Troubleshooting (1724–1820 = 97) → high-frequency only (~40 kept) | ~57 |
| Building & Testing remainder (236–390 = 155) → ~60 kept | ~95 |
| Additional Resources (21 lines) → folded into pointer index | ~21 |
| TOC (24) → regenerated ~10 | ~14 |
| PR section (53) → condensed 35 | ~18 |
| **Total out / result** | **~1,463 out → ~640 remaining at these kept-sizes** |

Even with aggressive kept-sizes (cluster ~60, code quality ~15, troubleshooting ~25, PR ~25, quick-ref ~45) the floor is roughly **450–500 lines ≈ 15–16.5 KiB** (at the current 33.4 B/line average). The plan's "250–350 lines" is **not reachable under its own disposition table**.

This is not fatal: ~470 lines / ~15.5 KiB still clears the Codex 32 KiB chain cap with 2× headroom, and sits near the verified precedents (rust 258, workers-sdk 157, grafana 181 — though those are leaner in scope). **Recommendation: reset the target to "≤ 32 KiB hard, ~450–500 lines / <16 KiB soft"** and drop the 250–350 number, or add explicit deeper cuts (e.g. troubleshooting → pointer only, cluster env vars → pointer only) if the hard line count is a priority.

### F5 (medium) — "Verified consumers" table overstates verification

Plan §1 lists as **verified** consumers: pi (true — verified live), Claude Code (true on the fallback claim — verified in §4: CC reads AGENTS.md only when no CLAUDE.md in cwd/ancestors, v2.1.277+; kiali has no CLAUDE.md), Cursor — ".agents/rules/ with dual frontmatter (alwaysApply/globs for Cursor, paths for Claude Code)". The Cursor leg is **not supported by any official doc**:

- Cursor's rules live in `.cursor/rules/` as **`.mdc`** ("A plain `.md` file in .cursor/rules is ignored"); the Rules page never mentions `.agents/` (cursor.com/docs/rules).
- Cursor's only documented `.agents/` consumption is **`.agents/skills/`** (cursor.com/docs/skills).
- Claude Code: `.claude/rules/` is native, but "`paths` is the only field Claude Code reads from a rule; any other field is ignored without an error" — and CC explicitly does **not** read anything under `.agents/` (code.claude.com/docs/en/memory).
- ⇒ kiali's `.agents/rules/*.md` dual-frontmatter files are currently documented as consumed by **neither** tool as-is. This is a pre-existing repo condition (the ai-tools README's "dual frontmatter" claim is unsupported), but the plan's table should say "consumer behavior unverified per official docs" and, if the rules matter, be fixed separately (e.g. publish to `.cursor/rules/*.mdc` and `.claude/rules/*.md` with `paths` only).

### F6 (low) — Unit/estimate sloppiness

- "70.1 KiB" → 70,100 bytes = **68.4 KiB** (1024-based). "2.2× over cap" → 68.4/32 = **2.1×**. Same conclusion.
- "11–13k tokens" → at 3.7–4 chars/token, 70,100 B ≈ **17–19k tokens**. Underestimate; the point (far over budget) stands.

### F7 (low) — Architecture-layer claims vs. repo reality

- `openwiki/architecture/` (5 pages, 1,258 lines) is **untracked** — `git ls-tree master -- openwiki` is empty; the dir exists only locally (generated; the daily workflow opens PRs with it). Plan §1 "architecture layer already exists … + openwiki/architecture/" misstates repo state. Fix wording to "local/uncommitted" or drop it.
- `docs/agents/STATUS.md` marks **backend-architecture.md as drifted** (freshness 60, "review pending (drifted)") plus minor annotations on 3 other topics. The plan's pointer index to `docs/agents/*` would point at a known-stale doc. Recommend: run `/codebase-scribe` refresh for that topic before/with Phase 3, or footnote it.

### F8 (low) — Precedent mischaracterizations (from live re-verification)

- **Misquote in quotes:** plan's `'prefer authoritative config over copied details'` (cloudflare/workers-sdk) does not exist verbatim. Actual (line 3–4 of their AGENTS.md): *"Prefer authoritative configuration and documentation over copying details into this file: copied versions, rule lists, and counts become stale."* If quoting, quote this.
- **"grafana … root index + nested per-directory AGENTS.md + skills — best kiali analog"**: nested files (4 verified, e.g. `docs/AGENTS.md` 150L, `pkg/storage/unified/AGENTS.md` 30L) and 2 committed skills (`.claude/skills/`) are real — but grafana's root is a **full 181-line working doc** (commands, architecture tables, env-specific gotchas), not an index. The closer model for kiali's *root* shape is **workers-sdk** (157L: navigation map + anti-dup rules + defer-to-config).
- **node (64L) and rust (258L) are LLM-usage *policy* files**, not build/dev guides — weak precedents for a *documentation restructure* size argument. Keep them for "AGENTS.md can be tiny", not for structure.
- **next.js (plan: 546)**: now **558 lines, and only on the `canary` branch** (default branch; `main`/`master` 404). "Counter-example" still stands (and it now ships 12 skills under `.agents/skills/` + a "keep baseline in this file" root/skill split — useful as a positive pattern).
- Line counts otherwise verified: workers-sdk 157 ✓, node 64 ✓, rust 258 ✓ (default branch moved to `main`, file byte-identical), grafana 180→181 (+1 drift since the plan's snapshot).

### F9 (low) — OpenWiki interaction after merge

`openwiki-update.yml` (daily 08:00) stages `openwiki,AGENTS.md,<workflow>` and opens a PR via `peter-evans/create-pull-request` with `if: !cancelled()` while the openwiki step is `continue-on-error: true` → a failed regeneration can still open a PR with stale/empty content (pre-existing workflow risk, unrelated to this branch but worth a note). The plan's Phase 4 (manual `workflow_dispatch` once, review the diff) is the right call; add: after merge, the *next daily* run will also ingest the new AGENTS.md — expect another review pass, and consider fixing the `continue-on-error`/`if:` pairing in the same effort.

---

## 4. External claims — verification results (primary sources loaded by research subagents)

Full reports: Appendix B. Table of every load-bearing claim in plan §2:

| # | Plan claim | Verdict | Source (loaded) |
|---|---|---|---|
| E1 | Codex default 32 KiB `project_doc_max_bytes`, truncated not rejected | **VERIFIED, with correction**: it is a **combined chain budget** (global `~/.codex` + repo-root→cwd, all envs), not per-file; truncation confirmed in source (`agents_md.rs` truncates; later files skipped when budget exhausted) | learn.chatgpt.com AGENTS.md docs; `openai/codex` `config_toml.rs` (`DEFAULT_PROJECT_DOC_MAX_BYTES: usize = 32 * 1024`, comment "Maximum **total** bytes … across all selected environments"), `core/src/agents_md.rs` |
| E2 | Codex walks root→cwd at session start, follows no links | **PARTIALLY VERIFIED**: walk + once-per-run ✓ (docs also add a global layer the plan omits); link-following **not documented** (loader reads bytes only; "not documented" ≠ "confirmed absent") | same as E1 |
| E3 | Claude Code: no CLAUDE.md → reads AGENTS.md | **VERIFIED** (v2.1.277+; "Claude reads AGENTS.md only when you have no CLAUDE.md in your working directory or above it"; CC never reads `.agents/`) | code.claude.com/docs/en/memory |
| E4 | Claude Code official "<200 lines per file" | **VERIFIED** ("target under 200 lines per CLAUDE.md file. Longer files consume more context and reduce adherence") | same |
| E5 | Claude Code `@imports` are eager (organize ≠ save) | **VERIFIED** ("Imported files are expanded and loaded into context alongside the CLAUDE.md that references them … don't reduce its context cost"; max 4 hops) | same |
| E6 | Nested AGENTS.md/CLAUDE.md: "nearest wins", on-demand for subdirs | **VERIFIED per tool**: CC loads subdir files on demand when reading/editing a file there (nested AGENTS.md only if that dir has no CLAUDE.md); Cursor auto-applies nested when working in that dir, more-specific wins; Codex at session start only (cwd path); Gemini JIT-scans per dir for GEMINI.md (AGENTS.md only if configured via `context.fileName`); Copilot supports `**/AGENTS.md` (changelog 2025-08-28) | code.claude.com/docs/en/memory; cursor.com/docs/rules; learn.chatgpt.com; geminicli.com/docs/cli/gemini-md; docs.github.com + github.blog changelog |
| E7 | "Cursor <500 lines" | **VERIFIED for rules only** ("Keep rules under 500 lines"); **no** size guidance for AGENTS.md anywhere in Cursor docs | cursor.com/docs/rules |
| E8 | No tool auto-follows markdown hyperlinks in AGENTS.md | **CONSISTENT, not explicitly confirmed** — for all five tools, no official doc describes auto-following; only explicit mechanisms exist (CC `@path`, Gemini `@file.md`, Cursor on-demand `@file` reads, Codex filename walk only) | all of the above |
| E9 | IFScale "68% @ 500 instructions, best frontier model" | **VERIFIED with nuance**: real paper ("How Many Instructions Can LLMs Follow at Once?", Jaroslawicz/Distyl AI, arXiv:2507.11538, 2025-07-15, 20 models/7 providers); 68% is the **abstract-only** headline; body per-model @500 shows o3 62.8%, grok-3 61.9%; word is "accuracy"; primacy effects peak ~150–200 instructions then converge | arxiv.org/abs/2507.11538 + full text + distylai.github.io |
| E10 | Chroma context rot: degrades with input length | **VERIFIED** (18 LLMs; "model performance degrades as input length increases, often in surprising and non-uniform ways"; single distractor already hurts; **structured haystacks perform worse than shuffled** — a nuance relevant to AGENTS.md structure; "context anxiety" term not in primary text) | trychroma.com/research/context-rot |
| E11 | Lost-in-the-middle U-shape | **VERIFIED** (Liu et al., arXiv:2307.03172: "performance is often highest when relevant information occurs at the beginning or end … significantly degrades when models must access relevant information in the middle") | arxiv.org/abs/2307.03172 |
| E12 | HumanLayer "budget 150–200, consensus <300 lines" | **VERIFIED with nuance**: humanlayer.dev "Writing a good CLAUDE.md"; 150–200 = **instructions** (sourced from IFScale), not lines; "<300 lines" = "general consensus", not official; HumanLayer's own root CLAUDE.md **<60 lines**; Claude Code's own system prompt ≈ 50 instructions ≈ "nearly a third of the instructions your agent can reliably follow" | humanlayer.dev/blog/writing-a-good-claude-md |
| E13 | Agent Skills: format, 3-level progressive disclosure, description guidance, locations | **VERIFIED**: name ≤64 chars, description ≤1,024 chars (open spec + Anthropic docs); metadata always loaded (~100 tokens), SKILL.md body on activation, resources on demand; description must state what+when+triggers; "Keep the SKILL.md body under 500 lines"; locations `~/.claude/skills` + `.claude/skills` (+ plugins); Cursor: `.agents/skills/` + `.cursor/skills/` + compat `.claude/skills/`, `.codex/skills/`; Codex: `$REPO_ROOT/.agents/skills`, `~/.agents/skills`, 2%-of-context / 8,000-char initial-list budget; pi (local docs): same 3-level model, `.agents/skills/` supported | anthropic.com engineering blog; docs.claude.com agent-skills; agentskills.io/specification; cursor.com/docs/skills; developers.openai.com/codex/skills; pi docs/skills.md |
| E14 | Precedent line counts (grafana 180 / workers-sdk 157 / node 64 / rust 258 / next.js 546) | **4/5 accurate at snapshot time**; live: 181 / 157 / 64 / 258 / 558-on-canary. See F8 for characterization corrections | raw.githubusercontent.com fetches, 2026-10-27 |

Note on E1's correction: the plan's conclusion "Codex users get a truncated file today" **still stands and is the plan's strongest concrete fact** — a single 68 KiB root file alone exhausts the entire 32 KiB chain budget. At the file's average density (33.4 B/line), truncation lands near **line ~980**, i.e. Codex users currently lose the entire Operator section, File Protection Rules, PR workflow, and everything after. (Estimate; exact byte depends on line lengths.)

---

## 5. Philosophical assessment — does the approach make sense?

The plan's design, decomposed into decisions, checked against the verified evidence above:

### D1. "Shrink the always-injected file below the hard cap" — **Sound, and the most defensible part**

Codex's 32 KiB combined budget is a verified, source-confirmed hard limit, and kiali's single root file already exceeds it 2.1× — content after ~line 980 is **unavailable to a Codex user today**. This is not a performance theory; it is a correctness bug. Any size reduction is a net win for the worst-affected tool regardless of what the performance evidence says.

### D2. "Bloat degrades agents, so smaller is better even beyond the cap" — **Sound directionally, honest about its own evidence base**

The plan labels this "adjacent evidence, inference" — that self-labeling is accurate: no benchmark measures "AGENTS.md length vs. adherence" directly. But the adjacent evidence is real and consistent: IFScale (adherence falls as instruction density rises; primacy peak ~150–200 instructions — kiali's current file is a few thousand), Chroma context rot (performance degrades with input length, *and* structured content degrades more than shuffled — a caution for writing a nicely-organized 500-line doc: organization does not rescue length), Lost-in-the-middle (mid-file content is the worst position — the plan's "critical rules at top / invariants inline, not buried at line 1600" is exactly right; note current File Protection Rules sit at line 1539, deep in the worst zone for any consumer that doesn't truncate). One addition for the plan: HumanLayer's data point that **Claude Code's own system prompt already contains ~50 instructions (~1/3 of reliable budget)** means the *effective* instruction headroom a project file can use is smaller than raw IFScale numbers suggest — another argument for the lean target.

### D3. "Critical invariants stay inline; everything else behind pointers" — **Sound, and forced by the tool matrix**

Verified mechanics: no tool auto-follows markdown links; Codex doesn't at all (and can't, by design — it only sees the chain); Claude Code `@imports` are eager (organizing does not save context); Cursor/Gemini are on-demand/explicit only. Therefore: (a) anything a Codex user must have must be inline — the plan keeps file protection, build order, fork/PR rules, and the branches table inline ✓; (b) the pointer index is worth keeping for Cursor/CC/on-demand readers and for humans, with the explicit understanding that it is **dead weight for Codex** (a few KiB of budget). The plan handles both correctly. One refinement: the pointer index should use **explicit paths + "read X before doing Y" phrasing** (verified to be the working pattern in workers-sdk, grafana, next.js) rather than bare markdown links, since the only link mechanism any tool honors is explicit agent-initiated reads.

### D4. "Move procedures to skills" — **Sound, best-practice-aligned, but execution must be fixed (F1, F2)**

This matches the Agent Skills open standard and Anthropic's own guidance verbatim: "Create a skill when … a section of CLAUDE.md has grown into a procedure rather than a fact. Unlike CLAUDE.md content, a skill's body loads only when it's used, so long reference material costs almost nothing until you need it." All four relevant tools discover skills (pi + Codex + Cursor from `.agents/skills/`; Claude Code from `.claude/skills/`; Cursor compat-loads both). The plan's risk #1 ("skill content invisible unless invoked") is real but **partially self-mitigating**: every tool puts name+description in context at startup (pi verified live this session; Codex 2%-of-context budget; Cursor auto-discovery), so a well-written description *is* the discovery mechanism. This argues for spending real effort on the 4 new descriptions (what+when+trigger phrases, ≤1,024 chars, per spec) — the plan's "descriptions written to match natural trigger queries" is the right instinct; add the concrete spec limits to Phase 1. The plan also undercounts the payoff (F1: real movable mass is ~590 lines, not 650–900) — which *lowers* the attractiveness of the line-count target but not of the approach.

What should **not** move to skills: the suite/tag tables (reference, not procedure — keep condensed at root or point at `hack/run-integration-tests.sh --help`, which is the live authoritative source and already lists every suite), and anything a Codex user needs inline (D3).

### D5. "Optional nested `frontend/AGENTS.md`" — **Sound to keep optional; value is narrower than it looks**

Verified per tool: Cursor auto-applies (more-specific wins); CC loads on demand when editing files there (only if that dir has no CLAUDE.md); **Codex: only when cwd is inside `frontend/`**, and it consumes the same 32 KiB chain budget; **pi: only when cwd is inside `frontend/`** (verified locally, §2.1). So for the dominant workflow (sessions started at repo root) it helps only Cursor and CC. Keep it small (the plan's 60–100 lines is right — every line is chain budget for Codex when someone does work inside `frontend/`). No plan change needed; the plan's "verify no tool regression, keep pi-critical in root" is correct.

### D6. "Delete Quick Command Reference + Important Reminders as internal duplicates" — **Sound**

Verified: both are near-verbatim repeats of earlier sections (cluster refs, test commands, reminders). Deleting them loses nothing that isn't repeated; the "fold critical bits up top" instruction is the right safeguard (build order must survive at the top of the file — top-of-file is also the best position per E9/E11).

### D7. "Accept drift in branch/suite tables" — **Half sound**

The drift is real and recurring (verified: #9984/#9955/#9829 churn; two suites + two tags currently missing). But "accepted" is a surrender that will recur every release. The cheap fix the plan half-suggests is actually available **now**: `hack/run-integration-tests.sh --help` already contains the authoritative suite list (verified, L292). Making the suite table a one-line pointer to that help text kills the drift engine entirely; the branches table (small, release-critical, no script equivalent) stays inline and gets the per-release update — that part of "accepted" is fine.

### D8. "Phase 4: re-run OpenWiki once, review the PR" — **Sound, with the F9 caveat**

The workflow is verified (daily cron, stages AGENTS.md, PR via create-pull-request). Manual dispatch + human review is the right call for the first post-refactor regeneration. Add the note that the *daily* run also fires after merge (expect a second review) and the pre-existing `continue-on-error`/`if: !cancelled()` pairing can open a PR on failure.

### D9. Phase 5 validation suite — **Sound; add three checks**

The plan's 6 checks are good (size, pi dry-run, CC dry-run, link check, stale-heading grep, skill invocation). Add: (1) `wc -c` gate < 32,768 **and** < 16,384 (soft) as a CI-able assertion; (2) **fresh-clone dry run** — verify the skills index paths resolve where they're committed (see F2); (3) confirm new skill name+description fit the 64/1,024-char spec limits and the total listing fits Codex's 8,000-char initial-list budget (4 additions is trivially fine, but make it explicit).

### Overall verdict

**The approach is philosophically sound.** It is the same architecture the strongest live precedents converged on independently (workers-sdk: root = navigation + anti-dup, defer to authoritative config; next.js: root = baseline, procedures as skills, nested = tiny; rust: agent files must not be the sole source of a rule; grafana: root + nested + skills), it is forced by verified tool mechanics (the 32 KiB chain cap makes shrinkage a correctness fix, not an optimization), and it is consistent with the performance literature (top-of-file invariants, total length down, procedures out). The plan's main failures are operational: a wrong extraction map (F1), an unresolvable skills-repo question (F2), untraceable sources (F3), and a self-inconsistent size target (F4). Fix those four and proceed.

---

## 6. Recommended plan corrections (concrete)

1. **Replace the Phase 1 extraction ranges** with the corrected map in §3/F1 (138 / 88 / ~245 / 118 = ~590 lines; no overlaps; `write-e2e-tests` includes the OSSMC-compatibility block at 744–797 which the plan's range would have orphaned).
2. **Decide the skills-repo question (F2)** before Phase 1. Default recommendation: commit to kiali `.claude/skills/` (already un-ignored) + ship identical set in ai-tools; update the plan's risk table to name both repos; add fresh-clone validation.
3. **Commit the evidence base (F3)**: add a `sources` appendix (or commit `/tmp/agentsmd` notes) to the branch; fix "Nov 2026" → Oct 23, 2026.
4. **Reset the size target (F4)**: hard ≤ 32,768 B (CI-assertable), soft ~450–500 lines / < 16 KiB; drop 250–350 unless deeper cuts are added.
5. **Fix the "verified consumers" table (F5)**: mark Cursor/CC `.agents/rules` consumption as unverified per official docs; note the rules-as-is may be dead weight; separate follow-up to publish them where tools actually read them if they matter.
6. **Close the pi gap in §6** with the local verification from §2.1 (pi loads cwd+ancestors only; nested frontend/AGENTS.md invisible from root).
7. **Suite table → pointer** to `hack/run-integration-tests.sh --help` (kills drift); branches table stays inline, updated per release.
8. **OpenWiki (F9)**: keep manual dispatch + PR review; note the post-merge daily run; optionally fix the workflow's `continue-on-error`/`if:` pairing.
9. **Quote fixes (F8)**: verbatim workers-sdk sentence if quoting; recharacterize grafana ("root is a full doc — use workers-sdk as the root model"); note next.js is on `canary` only and is now 558 lines.
10. **docs/agents pointer index (F7)**: refresh `backend-architecture.md` (codebase-scribe) before pointing at it, or footnote the drift.

---

## 7. Open questions for the maintainers

1. **F2 decision**: commit skills in kiali `.claude/skills/` (Option A) vs. un-ignore `.agents/skills/` (Option B) vs. ai-tools-only? This gates Phase 1.
2. Should the 9 *existing* skills be committed to kiali alongside the 4 new ones (consistency), or only the new 4?
3. Is the `frontend/AGENTS.md` (Phase 2) wanted at all, given verified value is limited to Cursor + CC from root sessions? (Recommend: defer to a follow-up; it's the least-justified phase.)
4. Do we want a CI check asserting `AGENTS.md` byte size < 32,768 (cheap, prevents regression to today's broken state)?

---

## Appendix A — Local recon evidence (read-only, this branch)

- `wc -l -w -c AGENTS.md` → `2101 8536 70100` (matches plan)
- Section header map: `grep -n '^## \|^#### ' AGENTS.md` (full map in §3/F1 table; all plan section ranges ±1 line, end-exclusive convention)
- Stale links: `AGENTS.md:1828` (`operator/DEVELOPING.adoc`, operator/ absent), `:1829` (`RELEASING.adoc`; `RELEASING.md` exists)
- CI drift: `.github/workflows/integration-tests-frontend-{chat,core-caching}.yml` exist; `hack/run-integration-tests.sh` L745 `cypress:run:ai-chatbot`, L842 `TEST_GROUP="@core-caching"`, L292 usage lists all suites incl. `frontend-multiple-controlplanes` (no workflow for it); tags `@ai-chatbot`/`@core-caching` present in feature files + `frontend/package.json`; absent from AGENTS.md L351–369 & L437–450
- git: `git log --oneline master..HEAD` → 1 commit (plan file only); `git ls-tree -r master --name-only | grep -E '^(\.claude|\.agents)/'` → empty (nothing tracked); `git ls-tree -d master -- openwiki` → empty (openwiki/ untracked, local-only)
- gitignore: L52 `.claude/*`, L53 `!.claude/skills`, L60 `.agents/` (labeled "OpenAI / Codex / ChatGPT Desktop")
- Twin trees: `diff -rq .agents .claude` → identical except `Only in .claude: settings.local.json`
- Skills: 9 dirs, all with `SKILL.md`; frontmatter `name`+`description` (e.g. `kiali-start`); sizes 44–454 lines
- pi (installed, local): `docs/configuration.md` (context files: agent dir + cwd + parents; `AGENTS.override.md` same-dir override; no trust required), `dist/core/resource-loader.js:116` (candidate order), `docs/skills.md` (3-level progressive disclosure; `.agents/skills/` project support; description = routing)
- `openwiki-update.yml`: `schedule: cron "0 8 * * *"`; L55–62 paths step (`openwiki,AGENTS.md,<workflow>`, CLAUDE.md conditional); `continue-on-error: true` on openwiki step; `if: !cancelled()` on create-pull-request
- `docs/agents/STATUS.md`: 8 topics; backend-architecture **fresh 60, "pending (drifted)"**; 3 topics PASS_WITH_ANNOTATIONS (minor line-number/metric issues); "No active stale flags"; "None detected" contradictions
- `/tmp/agentsmd/`: 5 verbatim snapshot copies (grafana/nextjs/node/rust/workers AGENTS.md), mtime 2026-10-23 16:40 — pre-dates the plan commit (22:08 same day); no copy committed to the repo

## Appendix B — Subagent research reports (full text)

All three lanes ran to completion on primary sources; the runs then errored on an agent tool-allowlist issue *after* producing full outputs (saved artifacts, read in full for this report):

| Lane | Artifact (full report) |
|---|---|
| R1 — tool mechanics (Codex/CC/Cursor/Gemini/Copilot/links) | `/Users/pmarek/.pi/agent/sessions/--Users-pmarek-work-github.com-scriptingShrimp-kiali--/subagent-artifacts/386e66da-ce5f-43c8-a7dd-c13966a7df84_researcher_output.md` |
| R2 — precedent repos (5 live fetches + /tmp/agentsmd cross-check) | `.../subagent-artifacts/c06ac42e-0f3d-4e7e-bd91-72e1af4467cc_researcher_output.md` |
| R3 — performance evidence + skills spec | `.../subagent-artifacts/2a8b507d-5095-4348-8cca-9af99773608c_researcher_output.md` |

## Appendix C — Primary sources loaded during this review (evidence base to commit per F3)

- Codex AGENTS.md docs — https://learn.chatgpt.com/docs/agent-configuration/agents-md
- Codex config reference — https://learn.chatgpt.com/docs/config-file/config-reference
- openai/codex source — https://raw.githubusercontent.com/openai/codex/main/codex-rs/core/src/agents_md.rs , https://raw.githubusercontent.com/openai/codex/main/codex-rs/config/src/config_toml.rs
- Codex Skills — https://developers.openai.com/codex/skills ; https://github.com/openai/codex/blob/main/docs/skills.md
- Claude Code memory (CLAUDE.md/AGENTS.md/imports/rules) — https://code.claude.com/docs/en/memory
- Claude Code Skills — https://code.claude.com/docs/en/skills
- Agent Skills open spec — https://agentskills.io/specification
- Anthropic: Agent Skills engineering post — https://www.anthropic.com/engineering/equipping-agents-for-the-real-world-with-agent-skills
- Anthropic: Agent Skills overview + best practices — https://docs.claude.com/en/docs/agents-and-tools/agent-skills/overview , .../best-practices
- Cursor Rules — https://cursor.com/docs/rules ; Cursor Skills — https://cursor.com/docs/skills ; Cursor IDE release notes — https://cursor.com/docs/release-notes/ide
- Gemini CLI GEMINI.md — https://geminicli.com/docs/cli/gemini-md/
- Copilot coding agent — https://docs.github.com/en/copilot/tutorials/coding-agent/get-the-best-results ; https://github.blog/changelog/2025-08-28-copilot-coding-agent-now-supports-agents-md-custom-instructions/
- IFScale — https://arxiv.org/abs/2507.11538 (+full text v1) , https://distylai.github.io/
- Chroma Context Rot — https://www.trychroma.com/research/context-rot
- Lost in the Middle — https://arxiv.org/abs/2307.03172
- HumanLayer "Writing a good CLAUDE.md" — https://www.humanlayer.dev/blog/writing-a-good-claude-md
- Precedent files (fetched 2026-10-27) — raw.githubusercontent.com: grafana/grafana main AGENTS.md (+docs/, +pkg/storage/unified/, +public/app/… nested, +.claude/skills/×2); cloudflare/workers-sdk main AGENTS.md (+5 nested); nodejs/node main AGENTS.md; rust-lang/rust main AGENTS.md; vercel/next.js canary AGENTS.md (+test/, +packages/next/, +turbopack/ nested, +.agents/skills/ probes); GitHub API default-branch metadata for all five
