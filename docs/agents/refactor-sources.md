# AGENTS.md Refactor — Evidence Base and Decisions

Evidence base for the AGENTS.md refactor (per the refactoring plan review, Appendix C).
Primary sources loaded and verified during the review (2026-10):

- Codex AGENTS.md docs — https://learn.chatgpt.com/docs/agent-configuration/agents-md
- Codex config reference — https://learn.chatgpt.com/docs/config-file/config-reference
- openai/codex source — https://raw.githubusercontent.com/openai/codex/main/codex-rs/core/src/agents_md.rs , https://raw.githubusercontent.com/openai/codex/main/codex-rs/config/src/config_toml.rs
- Codex Skills — https://developers.openai.com/codex/skills ; https://github.com/openai/codex/blob/main/docs/skills.md
- Claude Code memory (CLAUDE.md/AGENTS.md/imports/rules) — https://code.claude.com/docs/en/memory
- Claude Code Skills — https://code.claude.com/docs/en/skills
- Agent Skills open spec — https://agentskills.io/specification
- Anthropic: Agent Skills engineering post — https://www.anthropic.com/engineering/equipping-agents-for-the-real-world-with-agent-skills
- Anthropic: Agent Skills overview + best practices — https://docs.claude.com/en/docs/agents-and-tools/agent-skills/overview , https://docs.claude.com/en/docs/agents-and-tools/agent-skills/best-practices
- Cursor Rules — https://cursor.com/docs/rules ; Cursor Skills — https://cursor.com/docs/skills ; Cursor IDE release notes — https://cursor.com/docs/release-notes/ide
- Gemini CLI GEMINI.md — https://geminicli.com/docs/cli/gemini-md/
- Copilot coding agent — https://docs.github.com/en/copilot/tutorials/coding-agent/get-the-best-results ; https://github.blog/changelog/2025-08-28-copilot-coding-agent-now-supports-agents-md-custom-instructions/
- IFScale — https://arxiv.org/abs/2507.11538 ; https://distylai.github.io/
- Chroma Context Rot — https://www.trychroma.com/research/context-rot
- Lost in the Middle — https://arxiv.org/abs/2307.03172
- HumanLayer "Writing a good CLAUDE.md" — https://www.humanlayer.dev/blog/writing-a-good-claude-md
- Precedent files (fetched 2026-10-27) — raw.githubusercontent.com: grafana/grafana main AGENTS.md (nested + `.claude/skills/`); cloudflare/workers-sdk main AGENTS.md (+5 nested); nodejs/node main AGENTS.md; rust-lang/rust main AGENTS.md; vercel/next.js canary AGENTS.md (nested + `.agents/skills/`)

## Maintainer decisions applied (recommended defaults; pending maintainer confirmation)

| ID | Decision | Applied default |
|----|----------|-----------------|
| MD-1 | Skills location | Option A: commit to kiali `.claude/skills/` (already un-ignored in `.gitignore`) |
| MD-2 | Commit existing skills | Commit all 9 existing skills alongside the 4 new ones in the same PR |
| MD-3 | `frontend/AGENTS.md` | Deferred — least-justified phase |
| MD-4 | CI size gate | Yes — `wc -c AGENTS.md < 32768` hard gate |
| MD-5 | Layer ownership | Automated freshness checks recorded in `docs/agents/STATUS.md`; see STATUS.md owners column |
| MD-6 | `openwiki-update.yml` fix | Fixed in this effort (small diff) |
| MD-7 | `product-model/` pilot (#10382) | NOT executed — gated on maintainer approval; see follow-ups below |

## Follow-ups flagged for maintainers (not decided here)

- `README.adoc` "Developer setup" (lines 33–455) substantially duplicates AGENTS.md cluster/build content and `hack/*.sh --help` — audit-only, no action taken.
- `.agents/rules/*.md` dual-frontmatter files have no documented consumer (Cursor reads `.cursor/rules/*.mdc`; Claude Code reads `.claude/rules/` with `paths` only) — republish decision needed.
- Cross-repo AI-docs (kiali-operator, helm-charts, openshift-servicemesh-plugin, ai-tools) — same lean-root + pointers + size-gate pattern is the template, each repo needs its own decision.
- `product-model/` pilot (#10382): if approved, must be net-zero on AI-context surface, plain repo-native Markdown, lint-gated in CI, success metric defined before start. See `implementation_steps-agents.md` Phase 6.
- `docs/agents/backend-architecture.md` flagged "review pending (drifted)" in STATUS.md — needs `/codebase-scribe` refresh; pointer index footnotes the drift.
