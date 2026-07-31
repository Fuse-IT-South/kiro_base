# Dev Notes — spec-pipeline

## Wave A — supervisor + designer/planner re-scope (developer)

Branch: `feat/v3-spec-pipeline` (created off `feat/v3-migration` HEAD).

### agents/supervisor.md — rewritten (spec §2)

Front-half of the New Feature and Amendment pipelines replaced with the native `/spec` flow:

- **Request classification** table updated: New feature → "instruct user to run `/spec new <name>`";
  Amendment → "instruct user to run `/spec <name>` to resume" (designer-shim fallback); added a
  "Clear task / native spec exists (`tasks.md` present)" row → Read Native Spec directly.
  Bug / Research / Council / Zoho rows unchanged.
- Added **Directories** section defining SPEC_DIR (`.kiro/specs/<name>/`, read-only for supervisor)
  vs HANDOFF_DIR (`.workbench/<name>/`).
- Added **Native `/spec` vs Fallback decision rule** (precedence block from spec §3): Claude Code →
  always designer+planner; Kiro v3 → native path unless small/no-spec/declined.
- **New Feature Pipeline** now: propose kebab name → instruct `/spec new <name>` → BLOCK until
  `tasks.md` exists → Implementation Pipeline. Supervisor cannot run `/spec` itself (TUI-only).
- **Implementation Pipeline** gained **step 0 "Read Native Spec"**: confirm `tasks.md`, read
  requirements/design/tasks, and **derive waves directly from `tasks.md`** (OQ-3 — supervisor derives,
  planner is fallback only). Prompt for `/spec` ONLY when `tasks.md` is missing (OQ-10, detect-and-prompt).
- KEPT unchanged: plan-confirmation gate, wave orchestration, bounded-retry protocol (Stages 1–4),
  simplify → review → test → document → sync-specs → report back half, post-push Zoho offer,
  developer/dart-developer selection, context-management section.
- **Amendment Pipeline**: default = native `/spec <name>` resume; designer-shim fallback (OQ-2).
- Added **Task-Name Coordination** section: native `<name>` IS the workbench task name; adopt the
  actual created dir name verbatim (OQ-8); **mismatch guard** before dispatching any wave (R4).
- Rules: supervisor is **READ-ONLY on both `.kiro/specs/` and `.workbench/`** (OQ-7); never writes
  SPEC_DIR (single-writer = built-in Spec agent); never runs `/spec` or `/spec run`; derives waves
  from `tasks.md` in native path, calls planner only in fallback.

### agents/designer.md + agents/planner.md — header notes (spec §3)

Added a one-paragraph header note to each: KEPT as fallback — used for quick/no-spec tasks and
REQUIRED for the Claude Code layer (no native `/spec`); in the Kiro native-spec path
requirements/design/tasks come from `.kiro/specs/<name>/` instead and these agents are not called.

### Not touched (out of scope for Wave A)

Bug/Research/Council pipelines (unchanged by design). Back-half agent path changes (§4),
workbench-protocol.md (§5), Claude Code layer (§6), installer/README (§7–8) are other waves.

## Wave B — back-half agent read-paths + protocol (developer)

Branch: `feat/v3-spec-pipeline`.

### Back-half agents — dual-source read rule (spec §4)

Applied the dual-source spec-read instruction to the five reading agents. Only the spec/plan read
instructions changed; no other behaviour touched. Each now: prefer native `.kiro/specs/<name>/`
(requirements/design/tasks), else fall back to `.workbench/<name>/spec.md` + `task.md`; all runtime
notes still read/written under `.workbench/<name>/`. Per-agent read map from §4 applied:

- **agents/developer.md** — Workflow steps 1–2 rewritten: read SPEC_DIR `tasks.md` (sub-task),
  `design.md` (source of truth), `requirements.md` (acceptance criteria); then prior
  `.workbench/<name>/dev-notes.md` and `feedback-investigation.md` (bug path) from HANDOFF_DIR.
- **agents/reviewer.md** — Workflow step 1 rewritten: read SPEC_DIR `requirements.md` (meets
  acceptance criteria), `design.md` (architecture conformance), `tasks.md` (scope met); step 2 now
  reads both `dev-notes.md` and `simplifier-notes.md`.
- **agents/tester.md** — Workflow step 1 rewritten: SPEC_DIR `requirements.md` EARS acceptance
  criteria as the **primary test-case source** (OQ-5), plus `tasks.md`; exploration-brief/dev-notes
  reads reordered but unchanged in intent.
- **agents/simplifier.md** — Workflow step 2 rewritten: SPEC_DIR `design.md` (conventions/intent),
  `tasks.md` (scope), plus `.workbench/<name>/dev-notes.md`. Git-MCP change detection (step 1) kept.
- **agents/documenter.md** — "When You Run" spec bullet + Workflow step 2 rewritten: SPEC_DIR
  `design.md` (intent) + `requirements.md` (what/why), fallback `.workbench/<name>/spec.md`.

### steering/workbench-protocol.md — active SPEC_DIR/HANDOFF_DIR model (spec §5)

Replaced the placeholder "Future-Proofing: SPEC_DIR and HANDOFF_DIR Logical Names" paragraph with an
**active** two-directory model: SPEC_DIR = `.kiro/specs/<name>/` (native, single-writer = built-in
Spec agent / user; sole sanctioned custom-writer exception = sync-specs, OQ-9), HANDOFF_DIR =
`.workbench/<name>/` (runtime IPC). Added both file-ownership tables (SPEC_DIR: requirements/design/
tasks; HANDOFF_DIR: spec/task fallback + all runtime artifacts) and the three rules — native
single-writer, name-equality, resolution-order (native first, else fallback).

### skills/sync-specs/SKILL.md — dual-path reconciliation (OQ-9)

- Frontmatter description + "What I do" now dual-source. Native path reconciles
  `.kiro/specs/<name>/design.md` + `tasks.md` (sanctioned SPEC_DIR write exception; `requirements.md`
  never touched); fallback path updates `.workbench/<name>/spec.md` + `task.md`.
- Step 1 resolution order: prefer `.kiro/specs/<name>/`, else `.workbench/<name>/`. Step 2 reads the
  resolved source's files. Constraints updated: modifies only spec files (native design/tasks or
  fallback spec/task), never application code; **read-only git usage kept verbatim**; missing-spec
  message now suggests `/spec new <name>` (native) or designer (fallback).

### Not touched (out of scope for Wave B)

Front-half agents (Wave A). Installer `resources` frontmatter (§7). README (§8). Claude Code layer
(§6). Bug/Research/Council pipelines. sync-specs git-diff commands left as-is (read-only, unchanged).

## Wave C — installer resources + README/CLAUDE divergence (developer)

Branch: `feat/v3-spec-pipeline`.

### install.sh + install.ps1 — SPEC_DIR read-resources (spec §7)

Added three `.kiro/specs/` read-only `file://` globs to the generated `resources` list of the
**five back-half agents** (developer, reviewer, tester, simplifier, documenter) in BOTH installers,
alongside the existing steering + skill entries:

```
file://.kiro/specs/*/requirements.md
file://.kiro/specs/*/design.md
file://.kiro/specs/*/tasks.md
```

Placement: after the two steering globs, before the two skill globs. Glob so it resolves per active
task at runtime (concrete `<name>` known only then, per §4).

- **install.sh**: edited the five `generate_agent` resources `printf` strings (anchored on each
  agent's unique perms var + welcome prompt for a safe single-occurrence match, since all five
  share an identical base resources string). tester anchored on its inline heredoc `<<'PERMS'`
  opener. Note: the five back-half agents' original resources lists contained only steering + skill
  entries (NO `.workbench/` glob — only `supervisor` and `project-manager` carry that). I did **not**
  invent a `.workbench/` entry for them (they reach `.workbench/` via the `read`/`write` tags and
  `fs_write` allow-lists, not `resources`). Only the three spec globs were added — minimal change.
- **install.ps1**: edited the five `-Resources @(...)` arrays identically, anchored on
  `-PermissionsBlock` + `-WelcomeMessage`.

**Single-writer confirmed (spec §5.3 / §7.3, R7):** the developer `fs_write` allow-list
(`_DEV_PERMS` / `$DevPerms`) does **NOT** include `.kiro/specs/**` and I did not add it. Custom
agents READ SPEC_DIR only; the built-in Spec agent (via the user) is the sole writer in the native
path. `grep '.kiro/specs/\*\*'` over both installers returns nothing in any `fs_write` block.

**No agent dropped.** `designer` and `planner` `generate_agent`/`New-AgentMarkdown` calls remain
intact in both installers (KEEP decision, §3/§7.1).

**Verification:** `bash -n install.sh` → SYNTAX_OK (exit 0). `grep -c` of the requirements glob = 5
in each installer. `pwsh` is not installed on this host, so install.ps1 could not be AST-parsed;
edits were surgical additions inside existing single-line array literals (structure unchanged).

### README.md — 6 sections (spec §8)

1. **CLI Workflow code block** — routing example rewritten: New feature = "you run /spec new <name>
   in the TUI → supervisor reads .kiro/specs/<name>/ → developer → simplifier → reviewer → tester →
   documenter"; Amendment = "/spec <name> resume"; Quick change marked "(fallback, no /spec)".
   Footer notes native specs in `.kiro/specs/<name>/`, runtime handoff in `.workbench/<name>/`.
2. **Request Classification table** — Build-me/new-feature row → `/spec new <name>`; Also-add row →
   `/spec <name>` resume (fallback designer shim); "Clear task" row → spec in `.kiro/specs/<name>/`;
   added a "Quick change, no /spec desired (fallback)" row. Bug/research/council rows unchanged.
3. **Core Pipeline Agents table** — annotated `designer` and `planner` as "Fallback / Claude Code
   front-end — superseded by native /spec in the Kiro CLI v3 native path"; planner note adds that
   the supervisor derives waves directly from `tasks.md` and does not call planner in the native path.
4. **Inter-Agent Communication** — replaced the single `.workbench/` table with the SPEC_DIR vs
   HANDOFF_DIR split: intro bullets defining both dirs + resolution order, a SPEC_DIR table
   (requirements/design/tasks, written by built-in Spec agent) and a HANDOFF_DIR table (spec/task
   marked fallback/Claude-Code-only + all runtime artifacts).
5. **Claude Code auto-routing** — added a "Spec front-end divergence (v3)" paragraph: Claude Code
   has no `/spec`, keeps designer+planner+`.workbench/`, do not create `.kiro/specs/`, layers
   converge at the back half.
6. **v3 Early Access callout** — added a "Native-spec front-end (experimental, not on `main`)"
   note: user drives `/spec` manually (TUI-only; supervisor cannot drive it), not merged to `main`
   until GA, never use `/spec run`.

### Claude Code divergence (spec §6)

- **CLAUDE.md** — added a "Spec front-end divergence (v3)" paragraph under "Routing in Claude Code
  vs Kiro CLI": keeps designer/planner + `.workbench/`; explicit non-goal to emulate `/spec` or
  create `.kiro/specs/` in Claude Code.
- **.claude/agents/supervisor.md** — appended a "No native `/spec` in Claude Code" note to the
  existing Claude Code note block: designer→planner remain the front half, `.workbench/` is source
  of truth, non-goal to create `.kiro/specs/`.

### Not touched (out of scope for Wave C)

Agent `.md` prompts (Wave A/B). `generate_agent`/`New-AgentMarkdown` function bodies, model
defaults, permission templates (unchanged beyond the resources arrays). Installation/MCP/Zoho/hooks
README sections. The `.claude/` `designer.md`/`planner.md` prompts (intentionally kept unchanged).

## Review-Fix Wave — supervisor + dart-developer read-resources, protocol cleanup (developer)

Branch: `feat/v3-spec-pipeline`. Addresses `.workbench/spec-pipeline/review.md` (1 Important + 2 Minor).

### [Important — fixed] Supervisor `.kiro/specs/*` read-resources (OQ-7 read side)

Added the three native-spec read-globs to the **supervisor's** generated `resources` in BOTH
installers, alongside its existing steering + `.workbench/**` entries:

```
file://.kiro/specs/*/requirements.md
file://.kiro/specs/*/design.md
file://.kiro/specs/*/tasks.md
```

- **install.sh** — supervisor `generate_agent` resources `printf` (anchored on the unique "What
  would you like to build or fix?" welcome line; project-manager shares the identical
  `.workbench/**` base string, so the welcome anchor kept the replace single-occurrence). Placed
  after `.workbench/**`, before the two `skill://` globs.
- **install.ps1** — supervisor `New-AgentMarkdown` `-Resources @(...)` array, same placement.
- **Write-less preserved:** supervisor tools stay `read subagent` (PS: `@("read","subagent")`) and
  its permissions arg stays empty `""` — NO `fs_write` added.

### [Minor 1 — fixed] dart-developer native-path support

- **agents/dart-developer.md** — Workflow steps 1–2 rewritten to the SAME dual-source rule the five
  back-half agents carry: prefer native `.kiro/specs/<name>/` (`requirements.md` acceptance criteria,
  `design.md` source of truth, `tasks.md` sub-task); else fall back to `.workbench/<name>/spec.md` +
  `task.md`; all runtime notes still read/written under `.workbench/<name>/`. Step numbering stays
  1–8 (register-roots/docs/implement/analyse-test/dev-notes unchanged).
- **install.sh + install.ps1** — added the same three `file://.kiro/specs/*` read-globs to
  dart-developer's generated `resources` in both installers (after steering, before skill globs).
- **Single-writer preserved:** dart-developer keeps `_DEV_PERMS` / `$DevPerms` for `fs_write`, which
  does NOT include `.kiro/specs/**` — did not add it. dart-developer READS SPEC_DIR only.

### [Minor 2 — fixed] workbench-protocol.md ownership-table reconciliation

The doc had an older Directory-Structure ASCII + "## File Ownership" table using the retired
`code-supervisor` name (and other retired agents: `spec-designer`, `explorer`, `librarian`,
`answers.md`, `design-spec.md`, `librarian-research.md`) that duplicated/contradicted the
authoritative SPEC_DIR/HANDOFF_DIR tables.

- Removed the old "## File Ownership" table entirely (superseded by the SPEC_DIR + HANDOFF_DIR
  tables — now a single authoritative ownership set).
- Rewrote the Directory-Structure ASCII to the current HANDOFF_DIR file set (designer `spec.md` /
  planner `task.md` marked fallback-only; no retired writers) + a pointer to the two-directory model
  and a note that native planning artifacts live in `.kiro/specs/<name>/`.
- Task Naming Convention prose: `code-supervisor` → `supervisor`.
- Rules: replaced the retired "Design specs live at the root … `spec-designer`" bullet with a
  "Planning artifacts live in SPEC_DIR (native) or the task folder (fallback)" bullet consistent with
  the new model. `grep -c code-supervisor` → 0.

### Verification

- `bash -n install.sh` → SYNTAX_OK (exit 0).
- `grep -c "file://.kiro/specs/*/requirements.md"` → **7** in each installer (5 back-half + supervisor
  + dart-developer); supervisor and dart-developer blocks each show all three globs (requirements/
  design/tasks) in install.sh and install.ps1.
- `grep "kiro/specs/**"` across both installers (fs_write/permissions) → NONE — developer &
  dart-developer `fs_write` still exclude `.kiro/specs/**`; supervisor still write-less.
- `grep -c code-supervisor steering/workbench-protocol.md` → 0.
- `pwsh` not installed on host — install.ps1 edits were surgical single-line array additions
  (structure unchanged), consistent with the prior Wave-C note.

## Commit & push — .workbench decision records (2026-07-31)

Committed the `.workbench/` migration + spec-pipeline decision docs (research findings,
task/plan, questions, reviews, council-synthesis, feedback-investigation, dev-notes, spec.md)
on `feat/v3-spec-pipeline`. Pushed `feat/v3-spec-pipeline`, `feat/v3-migration`, and the
`v2-final` tag to the `kiro_base` remote (Fuse-IT-South/kiro_base). No changes to `main`;
no force-push; no `--no-verify`. Only `.workbench/` files were staged.
