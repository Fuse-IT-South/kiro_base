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
