# Council Decision: Kiro Base Config Repo — Migration to Kiro CLI v3

**Requested by**: Fuse IT team (via supervisor pipeline)
**Date**: 2026-07-30

## Final Verdict
**APPROVE WITH CONDITIONS**

## Decisive Answers

### Fork 1 — Incremental Migration (Option B)
### Fork 2 — Keep .workbench/ As-Is (Option i)

## Synthesis

All three councillors reached **unanimous agreement** on both forks. This is rare and decisive — there is no dissent to reconcile.

**Fork 1:** Incremental migration wins because install.sh is a battle-tested 620+ line state machine handling OS detection, credential management, runtime selection, and idempotent installs. The actual v3 delta is confined to the agent generation section (~lines 777-1100): rewrite `generate_agent()` to emit v3 Markdown-with-frontmatter format, extract embedded hooks to standalone JSON files, and add a `permissions.yaml` template. The peripheral machinery (MCP generation, steering copy, skills copy, runtime detection, Zoho/AWS/Figma credential handling) is completely unchanged. A from-scratch rebuild duplicates all that validated logic for zero gain — the end state is byte-for-byte identical except for the three changed subsystems.

Councillor C offers an important honesty check: the "incremental" framing understates the work. Every agent config call site gets touched because the output format changes entirely (JSON → Markdown-with-frontmatter, `allowedTools` → tag-based `tools`). Budget this as a rewrite of the agent generation section, not a tweak. But the 60% of install.sh that handles everything else (runtime detection, credential prompts, MCP config, directory scaffolding) remains untouched — that's the real value of Option B.

**Fork 2:** The council is emphatic — v3 native specs **cannot** replace .workbench. This is not a tradeoff; it is a hard constraint. Native specs cover 3 artifact types (requirements, design, tasks). The workbench protocol defines 11. The remaining 8 runtime handoff artifacts (dev-notes, review, test-results, feedback-investigation, simplifier-notes, doc-notes, council-synthesis, exploration-brief) have no v3 equivalent and no announced roadmap. Option (ii) full replacement is physically impossible. Option (iii) hybrid creates split-brain (two directories, two path conventions, synchronization burden) for zero immediate value on an Early Access feature that may change shape before GA. The workbench protocol's single-writer semantics, owned schema, and single-directory simplicity are architecturally superior for multi-agent IPC.

**The uncomfortable truth all three councillors agree on:** v3 is Early Access. The team uses v2 in production today. The v3 branch should exist for readiness testing but must NOT replace main until v3 reaches GA. Tag v2-final as the escape hatch.

## Conditions (unanimous across all three councillors)

1. **GATE: Verify `kiro agent run` exists in v3 BEFORE writing migration code.** Run `kiro-cli --v3` and test `kiro agent run supervisor "test"`. If this subcommand is gone, the entire CLI workflow model must be redesigned — halt and reassess. (5 minutes of testing eliminates the biggest unknown.)

2. **GATE: Verify model name format.** Test `claude-sonnet-4.6` vs `claude-sonnet-4` in v3. If the `.6` suffix isn't accepted, every agent fails at runtime. 15-agent blast radius from one string. (5 minutes.)

3. **Tag `v2-final` on main before creating the v3 branch.** Non-negotiable. If v3 breaks, developers revert in 60 seconds with `git checkout v2-final && bash install.sh`.

4. **Do NOT touch .workbench/ or agent prompts in the initial migration PR.** First commit: structural changes only (generate_agent format, hook extraction, permissions.yaml). Agent prompt content stays identical. This isolates risk — if the v3 format is wrong, only the install machinery is broken, not the pipeline logic.

5. **Parameterize model names** in `generate_agent()` — do not hardcode version-specific model IDs. Use variables (`MODEL_SONNET`, `MODEL_OPUS`) that can be updated in one place.

6. **Ship permissions.yaml as restrictive-by-default.** Explicit allow-lists for common dev operations. Never ship `capability: all, effect: allow` as a default — that's CI-only and must be documented as such.

7. **Add a `SPEC_DIR` / `HANDOFF_DIR` abstraction paragraph** to `workbench-protocol.md` as future-proofing. Both resolve to `.workbench/<task>/` today. This costs one paragraph and buys optionality to adopt v3 specs later without rearchitecting.

8. **Do NOT merge v3 branch to main until v3 exits Early Access** (or is near-GA with a stable format). Keep main on v2 for production use.

## Key Risks

| Risk | Severity | Mitigation |
|------|----------|------------|
| `kiro agent run` subcommand removed in v3 | High | Verify before starting migration. If gone, scope doubles (must redesign entry point model). |
| Model name validation rejects `claude-*-4.6` | High | Test in v3 session. Parameterize model names so fix is one-line. |
| v3 format changes between Early Access and GA | Medium | Delta is small enough (~30-line function) that re-adapting is half a day. Don't over-engineer. |
| Permissions.yaml too permissive globally | Medium | Ship restrictive template. Document CI override pattern separately. |
| Hook format fragmentation (IDE `.kiro.hook` + CLI `.json`) | Medium | Clearly document: CLI hooks → `~/.kiro/hooks/*.json`, IDE hooks → project `.kiro/hooks/*.kiro.hook`. Don't conflate. |
| .workbench path hardcoding creates future inertia | Low | The SPEC_DIR/HANDOFF_DIR abstraction paragraph enables future migration without rearchitecting. Acceptable cost. |
| Dual v2/v3 maintenance | Low | Don't maintain both. Tag v2-final, branch v3, promote when GA. Users on v2 stay on the tag. |

## Councillor Verdicts

| Councillor | Verdict | Key Concern |
|------------|---------|-------------|
| A — Architecture & Security | Approve with conditions | Model ID drift + `kiro agent run` survival. Insists on restrictive permissions.yaml and SPEC_DIR abstraction for future-proofing. |
| B — Pragmatism & Ecosystem | Approve with conditions | Don't ship to team until GA. The migration is trivially small — don't over-engineer for an unstable target. |
| C — Devil's Advocate | Approve with conditions | "Incremental" framing understates scope — agent generation section is a full rewrite. Verify v3 CLI behaviour BEFORE writing code. Early Access instability is the #1 risk. |

## Recommended Next Steps

1. **Immediately (today, 10 minutes):** Open terminal. Run `kiro-cli --v3`. Verify: (a) `kiro agent run` works, (b) model name format accepted, (c) a custom agent with tag-based `tools: [read, write, shell]` loads. Document results in `.workbench/v3-migration/v3-verification.md`.

2. **If verification passes:** Tag current `main` as `v2-final`. Create `feat/v3-migration` branch.

3. **First commit on v3 branch:** Rewrite `generate_agent()` to emit Markdown-with-frontmatter (YAML config block + prompt body). Extract hooks to standalone JSON. Add `permissions.yaml` template. Touch nothing else.

4. **Smoke test:** Run one agent (`researcher` — simplest, fewest tool deps) via `kiro-cli --v3`. Confirm it loads, runs, and produces output.

5. **If smoke test passes:** Migrate remaining 15 agents. Test full pipeline (supervisor → designer → planner → developer → reviewer) confirming .workbench/ handoffs work unchanged.

6. **Add future-proofing:** One paragraph in `workbench-protocol.md` defining SPEC_DIR/HANDOFF_DIR logical names.

7. **Wait for v3 GA.** When v3 exits Early Access, merge `feat/v3-migration` → `main`. Revisit Fork 2 (native specs) only then.

## Review Trigger

Revisit this decision when:
- Kiro CLI v3 exits Early Access / reaches GA
- v3 native specs adds support for arbitrary handoff artifacts beyond requirements/design/tasks
- `kiro agent run` is confirmed removed (triggers workflow redesign)
- The team encounters a limitation of .workbench/ that native specs would solve
