# Review — spec-pipeline (feat/v3-spec-pipeline vs feat/v3-migration)

**Reviewer:** reviewer agent
**Date:** 2026-07-31
**Diff reviewed:** `git diff feat/v3-migration...feat/v3-spec-pipeline` (17 files, +955/-96)
**Source of truth:** `.workbench/spec-pipeline/spec.md`

## Verdict: NEEDS_CHANGES

One Important defect (supervisor read-authorisation) that undermines the primary native path and leaves OQ-7 only half-implemented. Everything else in the branch is correct, consistent, and faithful to the spec. The fix is small and localised (two installer edits).

---

## CRITICAL / IMPORTANT (fix before merge)

### [Important] Supervisor lacks `.kiro/specs/*` read-resources — native path read-authorisation gap (OQ-7 half-done)

**Where:** `install.sh` (supervisor `generate_agent`, ~L913-921) and `install.ps1` (supervisor `New-AgentMarkdown`).

**What:** The rewritten `agents/supervisor.md` now instructs the supervisor to *read* the native spec at step 0 of the Implementation Pipeline:

> "Read `.kiro/specs/<name>/requirements.md` … `design.md` … `tasks.md` … **Derive a wave-based execution plan directly from `tasks.md`** yourself"

and the Context Management section lists "Native spec files (from `.kiro/specs/<name>/{requirements,design,tasks}.md`)" as what the supervisor holds. OQ-7's resolved default is explicit: *"Grant supervisor `read` for both dirs; keep it write-less."*

However, the supervisor's generated `resources` list was **not** updated. It still contains only:
```
file://~/.kiro/steering/**/*.md
file://.kiro/steering/**/*.md
file://.workbench/**/*.md          ← old planning-artifact location
skill://…
```
The `.kiro/specs/*/{requirements,design,tasks}.md` globs that were correctly added to the five back-half agents were **not** added to the supervisor.

**Why this matters:** The design's own §4 establishes that the `resources` glob is the mechanism that pre-authorises an agent to read a directory ("the `read` tag grants `fs_read` … the `resources` glob simply pre-authorises the directory"). That is the entire justification for adding the specs globs to the five back-half agents. By the same rule, the supervisor — the **entry point for the whole native New-Feature and Amendment flow** — needs those globs to read `tasks.md` and derive waves at step 0. The planning artifacts it previously read (`spec.md`/`task.md`) lived under `.workbench/**` (which it *is* authorised for); they have now moved to `.kiro/specs/`, and the authorisation did not move with them.

- If `resources` hard-gate reads (as §4 implies): the supervisor **cannot read the native spec**, breaking the native path at its very first step → this becomes Critical.
- If the `read` tool alone permits arbitrary reads: it is still an inconsistency that leaves OQ-7 only partially implemented and contradicts the mechanism used for the five back-half agents.

Either way it must be fixed for correctness and to actually satisfy OQ-7.

**Fix:** Add the three globs to the supervisor's `resources` in **both** installers, alongside the existing `.workbench/**` entry:
```
file://.kiro/specs/*/requirements.md
file://.kiro/specs/*/design.md
file://.kiro/specs/*/tasks.md
```
Confirm the supervisor keeps NO `fs_write` (it currently has `tools: read subagent` and an empty permissions block — correct; leave that as-is).

---

## MINOR (recommend, not blocking)

### [Minor] `dart-developer` not updated for the native path
`agents/dart-developer.md` was intentionally excluded (Wave B/C scoped to exactly the five back-half agents, matching spec §4 which never lists dart-developer). But functionally, when Dart tooling is enabled and a Dart feature runs the native path, `dart-developer` will neither be instructed to read `.kiro/specs/<name>/` (its prompt still points at `.workbench/<task>/task.md`) nor be authorised to (no specs glob in its installer resources). This is a spec omission rather than a defect against the written scope. Recommend either (a) adding dart-developer to the same dual-source + resources treatment, or (b) a one-line note in the spec/dev-notes acknowledging Dart native-path support is deferred.

### [Minor / pre-existing] Stale ownership table earlier in `workbench-protocol.md`
The new §"SPEC_DIR and HANDOFF_DIR — Two-Directory Model" (L65+) is correct and complete. But an older ownership table earlier in the same file (≈L44) still reads `| test-notes.md | tester | reviewer, code-supervisor |` using the retired `code-supervisor` name. This is **outside this branch's diff** (pre-existing) and not introduced here, but it now coexists with the new, authoritative table and could confuse readers. Recommend a follow-up cleanup pass to reconcile the two tables and drop the `code-supervisor` naming.

---

## Verified GOOD (per review focus)

**(a) supervisor.md** — Correct and thorough:
- New Feature + Amendment paths replace `designer`/`planner` with native `/spec` (instruct-and-block); designer/planner explicitly retained as fallback. ✓
- OQ-3: waves derived directly from `tasks.md` by the supervisor; `planner` called only in fallback — stated in both the pipeline (step 0) and the Rules block. ✓
- OQ-10: blocks until `tasks.md` exists and prompts for `/spec` **only when missing** ("do not print the instruction otherwise"). ✓
- Bounded-retry, wave orchestration (parallel-within-wave, sequential-across-waves), and plan-confirmation gate all preserved. ✓
- Never runs `/spec` / `/spec run`; single-writer respected. ✓
- Bug / Research / Council pipelines unchanged (only "(unchanged)" annotations + council artifact path note added). ✓
- OQ-7 (write side): supervisor is write-less (`tools: read subagent`, empty permissions). ✓ *(read side is the Important finding above.)*
- Task-Name Coordination + mismatch guard present. ✓

**(b) back-half agents** — All five (`developer`, `reviewer`, `tester`, `simplifier`, `documenter`) carry the identical dual-source read rule (prefer `.kiro/specs/<name>/`, else `.workbench/<name>/spec.md`+`task.md`; runtime notes always in `.workbench/`). ✓ OQ-5: `tester` uses `requirements.md` EARS acceptance criteria as its **primary test-case source**. ✓

**(c) designer / planner** — Both KEPT, each with a clear fallback/Claude-Code header note; neither dropped from either installer. ✓

**(d) workbench-protocol.md** — "Future-Proofing" placeholder replaced with an **active** SPEC_DIR/HANDOFF_DIR two-directory model; two ownership tables; single-writer rule for SPEC_DIR with the **sync-specs sanctioned exception (OQ-9)** and name-equality + resolution-order rules. ✓

**(e) sync-specs SKILL.md** — Updated for both paths: native reconciles `design.md`+`tasks.md` (never `requirements.md`) as the sole sanctioned SPEC_DIR write exception; fallback reconciles `.workbench/`. Resolution order and constraints updated consistently. ✓

**(f) installer** — `.kiro/specs/*/{requirements,design,tasks}.md` read-globs added to the 5 back-half agents in **both** `install.sh` and `install.ps1`. Developer `fs_write` allow-list (`_DEV_PERMS`) does **NOT** include `.kiro/specs/**` — single-writer preserved (R7). ✓ *(Gap: supervisor not included — see Important finding.)*

**(g) Claude Code layer** — `CLAUDE.md` and `.claude/agents/supervisor.md` both document the front-end divergence: designer/planner + `.workbench/` kept; explicit non-goal to emulate `/spec` or create `.kiro/specs/`. No `.kiro/specs/` references pushed into `.claude/`. ✓

**(h) README** — All six target sections updated (CLI workflow block, Request Classification table incl. new fallback row, Core Pipeline Agents fallback annotations, SPEC_DIR/HANDOFF_DIR split with two tables + resolution order, Claude Code divergence paragraph, v3 Early-Access native-spec callout). ✓

**(i) Hygiene** — `bash -n install.sh` → SYNTAX_OK (exit 0). Secret scan over the full branch diff (api key / secret / password / token / private-key / AKIA patterns on added lines) → NONE. Naming is consistent: `test-notes.md` used across tester + protocol + supervisor (`test-results` appears only as an unrelated log-file example in `testing-best-practices.md`). ✓

---

## Summary
The branch faithfully implements the spec's fixed decision — native `/spec` at the front, custom pipeline at the back — across the supervisor, the five back-half agents, both installers, the protocol doc, the sync-specs skill, the README, and the Claude Code divergence. All open questions in scope (OQ-3, OQ-5, OQ-7-write, OQ-9, OQ-10) are addressed. The single blocking issue is that the supervisor's read-authorisation (`resources`) was not migrated to `.kiro/specs/*` even though its prompt and OQ-7 now require reading there. Add the three specs globs to the supervisor in both installers and this is APPROVED.

---

## Re-verification — Review-Fix Wave (commit `2d5c992`)

Independent re-check of the three fixes. Each item re-run against the working tree on `feat/v3-spec-pipeline`; evidence cited inline.

**Check 1 — Supervisor read-resources + write-less: PASS**
- `install.sh` (generate_agent "supervisor", ~L912–920): resources block carries `file://.kiro/specs/*/requirements.md`, `/design.md`, `/tasks.md` alongside the existing steering + `.workbench/**/*.md` entries. Tools arg = `read subagent`; mcp arg = `""`; permissions arg (position 7 per the documented `generate_agent` signature) = `""` → no permissions block emitted, no `write` tag → **write-less confirmed**.
- `install.ps1` (New-AgentMarkdown -Name "supervisor", L812–817): `-Tools @("read","subagent")`, `-Resources` array includes all three specs globs + `.workbench/**`, and **no `-PermissionsBlock` argument** → write-less confirmed.

**Check 2 — dart-developer dual-source + globs + no `.kiro/specs/**` write: PASS**
- `agents/dart-developer.md` Workflow step 1 now states the dual-source rule ("Read the native spec at `.kiro/specs/<name>/` … If no `.kiro/specs/<name>/` exists (fallback / Claude Code path), read `.workbench/<name>/spec.md` and `.workbench/<name>/task.md`… runtime notes … in `.workbench/<name>/`"). Numbering intact (steps 1–8).
- Both installers: dart-developer resources include all three specs globs (`install.sh` L1053; `install.ps1` L941). Permissions = `${_DEV_PERMS}` / `$DevPerms`, whose `fs_write allow` list is `src/** tests/** .workbench/** hooks/** agents/** steering/** skills/** settings/** *.md *.sh *.ps1 *.json *.yaml *.yml` — **no `.kiro/specs/**`**. Repo-wide `grep 'kiro/specs/\*\*'` returns zero hits in either installer (matches only in `.workbench/` docs, `settings/permissions.yaml`, and the unrelated `v3-migration` notes).

**Check 3 — no `code-supervisor`, ownership tables consistent: PASS**
- `grep -c code-supervisor steering/workbench-protocol.md` → `0`.
- The old "## File Ownership" table is gone; the doc now carries two consistent tables (SPEC_DIR authored by the built-in Spec agent; HANDOFF_DIR authored by the respective back-half agents), a matching Directory-Structure ASCII, and `supervisor` (not `code-supervisor`) in the naming-convention prose. Tables agree with each other and with the README two-directory model.
- Minor, non-blocking: the `exploration-brief.md` row still labels the writer `planner/explorer` (legacy `explorer` name) in both the ASCII and the table — internally consistent, so it does not affect this verdict, but worth tidying in a future pass.

**Check 4 — `bash -n install.sh`: PASS** — exit 0 (SYNTAX_OK). `install.ps1` could not be AST-parsed (pwsh absent on host); edits are surgical single-line array/argument additions with unchanged structure, and the supervisor/dart-developer blocks read as well-formed.

**Glob-count sanity:** `grep -c 'file://.kiro/specs/*/requirements.md'` = **7** in each installer = 5 back-half agents (developer, simplifier, reviewer, tester, documenter) + supervisor + dart-developer. Consistent across `install.sh` and `install.ps1`.

### Final verdict: APPROVED
All four checks PASS. The previously blocking supervisor read-authorisation gap is closed in both installers, dart-developer carries the dual-source instruction plus read-globs without gaining SPEC_DIR write access, and the protocol doc is free of `code-supervisor` with consistent ownership tables. One non-blocking cleanup noted (legacy `explorer` label in the HANDOFF_DIR table).
