# Spec Pipeline — v3 Native Specs at the Front, Custom Pipeline at the Back — Design

## Overview

Kiro CLI v3 ships a native **Specs** feature (`/spec`) that produces a structured
Requirements → Design → Tasks artifact set under `.kiro/specs/<name>/`. This spec designs the
integration in which **v3 native Specs own the FRONT of the Fuse IT pipeline** (replacing the
custom `designer` + `planner` agents for the design/planning phase) while the **custom execution
pipeline** (`developer → simplifier → reviewer → tester → documenter`) is **kept and owns the
BACK**.

The decision has already been made (see "Decision — fixed" below). This document designs *how* to
implement it: pipeline flows, the supervisor rewrite, the fate of `designer`/`planner`, path
changes for the back-half agents, the `workbench-protocol.md` update, the Claude Code divergence,
installer and README impact, risks, and open questions.

This work targets a **separate experimental branch** (`feat/v3-migration` or a child of it) and is
**not merged to `main` until v3 reaches GA**, per the council synthesis.

## Decision — fixed (do not relitigate)

- v3 native Specs own the FRONT: `/spec new <name>` produces
  `.kiro/specs/<name>/{requirements.md, design.md, tasks.md}`.
- The custom back-half pipeline is KEPT: `developer → simplifier → reviewer → tester → documenter`.
- We do **NOT** use `/spec run` — its autonomous execution bypasses our quality gates
  (simplify/review/test/bounded-retry).
- Flow: user runs `/spec new <name>` in the v3 TUI → supervisor reads
  `.kiro/specs/<name>/tasks.md` (plus requirements + design for context) → supervisor drives the
  existing implementation pipeline in waves.
- Back-half artifacts (`dev-notes.md`, `simplifier-notes.md`, `review.md`, `test-notes.md`,
  `doc-notes.md`, `feedback-investigation.md`, `council-synthesis.md`) stay in `.workbench/<name>/`.

## Goals & Non-Goals

**Goals**
- Define the new pipeline flows (New Feature, Amendment, Bug, Research, Council) and mark which
  change and which stay identical.
- Specify the supervisor rewrite: drop `designer`/`planner` calls in the native-spec path; add
  "read `.kiro/specs/<name>/*.md`, then run implementation waves"; keep bounded-retry, wave
  orchestration, and user plan-confirmation.
- Decide the fate of `designer.md` / `planner.md` (recommendation: KEEP as scoped fallback).
- Specify exact source-path changes for `developer`, `reviewer`, `tester`, `simplifier`,
  `documenter` (read from `.kiro/specs/<name>/` via `file://` resources + `read` tag).
- Resolve the `SPEC_DIR` vs `HANDOFF_DIR` split already placeholdered in `workbench-protocol.md`
  and define a file-ownership table for both directories.
- Specify the Claude Code divergence (no native `/spec` → keep `designer`+`planner`+`.workbench/`).
- Spell out installer and README impact.
- Enumerate risks with mitigations and open questions.

**Non-Goals**
- Writing any code, editing `install.sh`/`install.ps1`, or editing any agent `.md` (this is a spec
  only).
- Using `/spec run` autonomous execution.
- Forcing native specs into the Claude Code layer.
- Retiring `.workbench/` — it stays as the runtime handoff surface (per council Fork 2).
- Merging to `main` before v3 GA.

## Terminology

- **SPEC_DIR** = `.kiro/specs/<name>/` — the native v3 spec store. Holds `requirements.md`,
  `design.md`, `tasks.md`. Owned by the built-in Spec agent (authored via `/spec`).
- **HANDOFF_DIR** = `.workbench/<name>/` — the runtime inter-agent IPC store. Holds all back-half
  artifacts.
- **`<name>`** — a single kebab-case identifier used for BOTH the native spec name and the
  `.workbench/` task name. Coordinating these to be identical is a core design requirement (see
  §Task-Name Coordination).

---

## 1. Pipeline Flow Diagrams

### 1a. New Feature — CHANGES (front replaced by native /spec)

```
USER (in v3 TUI)
  │  /spec new <name>
  ▼
BUILT-IN SPEC AGENT  ── interactive Requirements → Design → Tasks
  │  writes .kiro/specs/<name>/{requirements.md, design.md, tasks.md}
  │  (user reviews/edits between phases; approval gates are native)
  ▼
USER switches back to supervisor  (/agent swap  → supervisor)
  │  "implement spec <name>"
  ▼
SUPERVISOR
  │  reads .kiro/specs/<name>/{requirements,design,tasks}.md
  │  derives wave plan from tasks.md (checkbox/ordered task list)
  │  presents wave plan → USER CONFIRMS  ◄── plan-confirmation gate KEPT
  ▼
IMPLEMENTATION PIPELINE (unchanged, back half)
  developer (waves) → simplifier → reviewer → tester → documenter → sync-specs → report
       │  writes .workbench/<name>/{dev-notes,simplifier-notes,review,test-notes,doc-notes}.md
       └─ bounded-retry protocol KEPT (max 3 attempts/sub-task)
```

**What changed:** the `designer` + `planner` steps are replaced by the native `/spec` flow, which
the **user drives manually** in the TUI. The supervisor no longer calls `designer`/`planner` in
this path; it reads the native spec artifacts and plans waves directly from `tasks.md`.

**What stayed:** everything from `developer` onward, including plan-confirmation, wave
orchestration, and bounded-retry.

### 1b. Amendment — CHANGES (native /spec resume, with fallback)

```
USER (in v3 TUI)
  │  /spec <name>            ← resume existing spec; native agent re-enters at the right phase
  ▼
BUILT-IN SPEC AGENT  ── updates requirements/design/tasks for the change
  │  appends/edits .kiro/specs/<name>/tasks.md (new tasks for the amendment)
  ▼
USER → supervisor  "implement the amendment to <name>"
  ▼
SUPERVISOR
  │  re-reads .kiro/specs/<name>/tasks.md; identifies the NEW/CHANGED tasks only
  │  presents amendment wave plan → USER CONFIRMS
  ▼
IMPLEMENTATION PIPELINE from developer onward (unchanged)
```

**Primary path:** `/spec <name>` (native resume). This is the documented "Resume an existing spec
where you left off" behaviour.

**Fallback path (see §3 and OQ-2):** if native resume does not cleanly re-open a hand-continued
spec, or the change is too small to warrant re-entering the Spec agent, the supervisor may fall
back to the custom `designer` agent to amend a **`.workbench/<name>/spec.md`** shim (fallback mode
only — see §3). The amendment still requires the "spec must never fall behind implementation" rule.

**What changed:** the "designer updates spec" front step becomes "user resumes native `/spec`".
**What stayed:** the rest of the amendment pipeline (plan → develop → review).

### 1c. Bug — UNCHANGED

```
SUPERVISOR ── classify: bug
  ▼
debugger → writes .workbench/<name>/feedback-investigation.md
  ▼
developer (applies fix, reads feedback-investigation.md)
  ▼
reviewer → report
```

Bugs do not require a native spec. The Bug pipeline is unchanged. (Optional future enhancement:
v3's native "Fix a Bug" spec type — explicitly out of scope here; noted in OQ-6.)

### 1d. Research — UNCHANGED

```
SUPERVISOR ── classify: research
  ▼
researcher → presents findings (writes .workbench/<name>/researcher-*.md if a task context exists)
```

No spec involved. Unchanged.

### 1e. Council — UNCHANGED

```
SUPERVISOR ── classify: hard decision
  ▼
council-master → councillor-a / -b / -c (parallel) → council-synthesis.md
  ▼
SUPERVISOR presents recommendation
```

Council artifacts remain in `.workbench/`. Unchanged. (A council decision surfaced *during* the
native design phase is handled by the user pausing `/spec` and invoking council via supervisor,
then returning to `/spec` — see OQ-4.)

### Summary: what changes vs stays

| Pipeline | Status | Reason |
|---|---|---|
| New Feature | **CHANGES** | Front half (designer+planner) → native `/spec new` |
| Amendment | **CHANGES** | Front half → native `/spec <name>` resume (fallback: designer shim) |
| Bug | Unchanged | No spec phase; debugger→developer→reviewer intact |
| Research | Unchanged | No spec phase |
| Council | Unchanged | No spec phase; still writes to `.workbench/` |

---

## 2. supervisor.md Rewrite

The supervisor prompt changes in the following specific ways. (This section specifies the *content
of the changes*; the actual edit happens in implementation, not here.)

### 2.1 Request classification — updated routing

| Type | Signals | New route (native-spec path) |
|---|---|---|
| New feature / unclear requirements | "build me", "I want", vague | **Instruct user to run `/spec new <name>` in the TUI** → then supervisor reads SPEC_DIR → implement |
| Amendment to existing work | "also add", "update it to" | **Instruct user to run `/spec <name>` to resume** → supervisor re-reads SPEC_DIR → implement (fallback: designer shim) |
| Clear task, spec exists in SPEC_DIR | tasks.md present | Read SPEC_DIR → implement (no `/spec` needed) |
| Bug | "not working", error | debugger → developer → reviewer (unchanged) |
| Research | "how does", "what is" | researcher (unchanged) |
| Hard decision | "should we", trade-off | council-master (unchanged) |
| Log time / Zoho | "log time", after push | project-manager (unchanged) |

### 2.2 New/replaced supervisor behaviour

**REMOVE from the New Feature and Amendment pipelines:**
- The `Design → Call the designer subagent` step (native-spec path).
- The `Plan → Call planner` step **as the source of `task.md`** (native-spec path). The wave plan is
  now derived by the supervisor from the native `tasks.md`.

**ADD a "Read Native Spec" step at the front of the Implementation Pipeline:**

```
0. Read Native Spec
   - Confirm .kiro/specs/<name>/tasks.md exists.
     - If missing: instruct the user to run `/spec new <name>` (feature) or
       `/spec <name>` (amendment) in the v3 TUI, then return. Do NOT proceed without tasks.md.
   - Read .kiro/specs/<name>/requirements.md  (acceptance criteria / EARS)
   - Read .kiro/specs/<name>/design.md        (architecture, decisions)
   - Read .kiro/specs/<name>/tasks.md         (ordered/checkboxed task list — source of waves)
   - Derive a wave-based execution plan from tasks.md:
     tasks with no interdependency → same wave; dependent tasks → later waves.
```

**KEEP unchanged:**
- **Plan-confirmation gate** — supervisor presents the derived wave plan to the user and waits for
  explicit approval before dispatching any developer sub-task.
- **Wave orchestration** — dispatch developers wave by wave; parallel within a wave; never start a
  wave until the prior completes.
- **Bounded-retry protocol** — max 3 attempts per sub-task; Stage 1 dispatch → Stage 2 informed
  re-dispatch → Stage 3 debugger-diagnosis-assisted → Stage 4 halt & report.
- **simplify → review → test → document → sync-specs → report** back half.
- **Post-push Zoho sync** offer.

### 2.3 Task-Name Coordination

The native spec `<name>` **is** the `.workbench/` task name. Rules the supervisor enforces:

1. When the user starts a feature, the supervisor proposes a kebab-case `<name>` and instructs the
   user to run `/spec new <name>` with that exact name. (The native `/spec new` takes a name
   argument.)
2. The supervisor uses the **same `<name>`** for `mkdir -p .workbench/<name>/` and all back-half
   artifacts.
3. If the user already created a spec under a different name, the supervisor reads the actual
   directory name from `.kiro/specs/` (via `/spec` list or a directory read) and adopts that exact
   string as the `.workbench/` task name — it never invents a divergent name.
4. **Mismatch guard:** before dispatching waves, the supervisor verifies that
   `.kiro/specs/<name>/tasks.md` exists AND `.workbench/<name>/` is the target handoff dir. If the
   spec name and the intended handoff name differ, it stops and asks the user to reconcile (see
   Risk R4).

### 2.4 What the supervisor still must NOT do

- Never write code, specs, or files itself.
- Never read implementation source files (only SPEC_DIR planning docs + HANDOFF_DIR reports).
- Never invoke `/spec run` (autonomous execution bypasses the quality gates). `/spec` authoring is a
  **user action in the TUI**; the supervisor *instructs* the user to run it but cannot drive it
  programmatically (v3 known gap: no non-TUI driving of `/spec`).

---

## 3. Fate of designer.md and planner.md

**Recommendation: KEEP both, re-scoped as an explicit fallback — do NOT retire them.**

### Rationale

1. **Claude Code has no native `/spec`.** The `.claude/` layer *requires* `designer` + `planner` to
   function (see §6). Retiring them from the repo would break the Claude Code pipeline. Since both
   toolchains share the same `agents/*.md` prompt sources conceptually, keeping them is the
   lowest-friction path.
2. **No-spec / quick-task path in Kiro CLI.** Not every task justifies driving the full native
   `/spec` TUI flow (a one-file change, a quick internal tweak). The custom `designer`/`planner`
   remain the mechanism for producing a lightweight `.workbench/<name>/spec.md` + `task.md` when the
   user does not want to run `/spec`.
3. **Fallback for native-spec gaps.** The research flags two **[UNDOCUMENTED]** behaviours (does
   `/spec <name>` resume a hand-edited spec; does the managed lifecycle adopt externally-authored
   specs). If native resume proves unreliable in Early Access, the custom `designer`/`planner` are
   the safety net.
4. **Low carrying cost.** Keeping two prompt files that are already written costs nothing at runtime
   in the native-spec path (they simply aren't called).

### Exact decision rule — when supervisor uses native `/spec` vs fallback designer/planner

The supervisor applies this precedence in the Kiro CLI (v3) environment:

```
IF running under Claude Code (no native /spec)      → ALWAYS use designer + planner (see §6)
ELSE (Kiro CLI v3):
  IF .kiro/specs/<name>/tasks.md already exists       → read SPEC_DIR, skip designer/planner
  ELIF task is a "new feature" or "amendment"
       AND the user wants a full structured spec       → instruct user to run /spec new|<name>
                                                          (native path; designer/planner NOT called)
  ELIF task is small / no-spec / user declines /spec    → FALLBACK: call designer (→ .workbench/<name>/spec.md)
                                                          then planner (→ .workbench/<name>/task.md)
  ELSE (bug / research / council)                       → no spec phase (unchanged pipelines)
```

**Key point:** in the native path the supervisor *cannot* run `/spec` for the user (TUI-only). It
must **instruct** and **wait**. The fallback designer/planner path is the only path the supervisor
can drive end-to-end without user TUI interaction. This makes the fallback important for
scripted/less-interactive use even under v3.

### Documentation of the re-scope

`designer.md` and `planner.md` get a short header note added (in implementation, not here):
"Fallback / Claude Code role: used when native v3 `/spec` is unavailable or not desired. In the
Kiro CLI v3 native-spec path, requirements/design/tasks come from `.kiro/specs/<name>/` instead."

---

## 4. Path Changes for Back-Half Agents

All five back-half agents currently read `.workbench/<task>/spec.md` and `.workbench/<task>/task.md`.
In the native-spec path they read from **SPEC_DIR = `.kiro/specs/<name>/`** instead, via `file://`
resources in agent frontmatter plus the `read` tag/capability (documented as supported: `resources:
file://...` + `read` tag). HANDOFF_DIR reads/writes are unchanged.

### Reading mechanism (all agents)

- Add to each back-half agent's v3 frontmatter `resources` a `file://` entry for the spec dir, e.g.
  `file://.kiro/specs/*/requirements.md`, `file://.kiro/specs/*/design.md`,
  `file://.kiro/specs/*/tasks.md` (glob so it resolves per active task), plus the existing
  `.workbench/` entries. The `read` tag grants `fs_read`.
- Because the concrete `<name>` is known only at runtime, the agent prompt instructs it to read the
  specific `.kiro/specs/<name>/…` paths for the task name it was given; the `resources` glob simply
  pre-authorises the directory.

### Per-agent read map

| Agent | Reads from SPEC_DIR (`.kiro/specs/<name>/`) | Reads from HANDOFF_DIR (`.workbench/<name>/`) | Writes to HANDOFF_DIR |
|---|---|---|---|
| **developer** | `tasks.md` (its sub-task), `design.md` (architecture/source-of-truth), `requirements.md` (acceptance criteria) | prior `dev-notes.md`, `feedback-investigation.md` (bug path) | `dev-notes.md` (append) |
| **simplifier** | `design.md` (conventions/intent context), `tasks.md` (what was in scope) | `dev-notes.md`; uses git MCP for changed files | `simplifier-notes.md` |
| **reviewer** | `requirements.md` (does code meet acceptance criteria), `design.md` (architecture conformance), `tasks.md` (was scope met) | `dev-notes.md`, `simplifier-notes.md` | `review.md` |
| **tester** | `requirements.md` (acceptance criteria → test cases), `tasks.md` | `dev-notes.md`, `exploration-brief.md` if present | `test-notes.md` |
| **documenter** | `design.md` (intent), `requirements.md` (what it does & why) | developer report | `doc-notes.md` + `docs/**` |

### Prompt-language change (all five)

Replace the current "Read the spec at `.workbench/…`" / "Read `.workbench/<task>/spec.md` and
`task.md`" instructions with:

> "Read the native spec at `.kiro/specs/<name>/` — `requirements.md` for acceptance criteria,
> `design.md` for architecture and decisions, `tasks.md` for the task breakdown. If no
> `.kiro/specs/<name>/` exists (fallback / Claude Code path), read `.workbench/<name>/spec.md` and
> `.workbench/<name>/task.md` instead. All runtime notes are still read from and written to
> `.workbench/<name>/`."

This dual-source instruction makes each agent work in both the native-spec path and the fallback
path without branching config.

---

## 5. workbench-protocol.md Update

Resolve the placeholdered SPEC_DIR/HANDOFF_DIR split into an enforced two-directory model.

### 5.1 Replace the "Future-Proofing" section

The existing "Future-Proofing: SPEC_DIR and HANDOFF_DIR Logical Names" section (which says "both
resolve to the same physical path… do not act on this distinction today") is **replaced** with an
**active** definition:

> **SPEC_DIR** = `.kiro/specs/<name>/` (native v3 Specs; feature/amendment planning artifacts).
> **HANDOFF_DIR** = `.workbench/<name>/` (runtime inter-agent IPC artifacts).
> In the Kiro CLI v3 native-spec path these are **distinct physical directories**. In the fallback
> path and in the Claude Code layer, SPEC_DIR planning artifacts (`spec.md`, `task.md`) live inside
> HANDOFF_DIR (`.workbench/<name>/`) because no native spec store exists there. Agents resolve the
> spec source at runtime: prefer `.kiro/specs/<name>/` if present, else `.workbench/<name>/`.

### 5.2 File ownership — two tables

**SPEC_DIR — `.kiro/specs/<name>/` (native v3, authored via `/spec`)**

| File | Writer | Readers |
|---|---|---|
| `requirements.md` | Built-in Spec agent (user-driven `/spec`) | developer, reviewer, tester, documenter, supervisor |
| `design.md` | Built-in Spec agent | developer, simplifier, reviewer, documenter, supervisor |
| `tasks.md` | Built-in Spec agent | supervisor (derives waves), developer, reviewer, tester |

> Custom agents do **not** write into SPEC_DIR in the native path (single-writer = Spec agent /
> user). Exception: fallback path, where `designer` writes `spec.md` and `planner` writes `task.md`
> into HANDOFF_DIR (not SPEC_DIR).

**HANDOFF_DIR — `.workbench/<name>/` (runtime IPC, unchanged owners)**

| File | Writer | Readers |
|---|---|---|
| `spec.md` *(fallback / Claude Code only)* | designer | planner, developer, reviewer, documenter |
| `task.md` *(fallback / Claude Code only)* | planner | developer, reviewer, tester |
| `questions.md` | planner | supervisor (presents to user) |
| `exploration-brief.md` | planner/explorer | developer, reviewer, simplifier, tester, debugger |
| `dev-notes.md` | developer (append per wave) | reviewer, simplifier, debugger |
| `simplifier-notes.md` | simplifier | reviewer, supervisor |
| `test-notes.md` | tester | reviewer, supervisor |
| `review.md` | reviewer | supervisor, developer |
| `feedback-investigation.md` | debugger | supervisor, developer |
| `doc-notes.md` | documenter | supervisor |
| `researcher-*.md` | researcher | developer, designer |
| `council-synthesis.md` | council-master | supervisor |

### 5.3 Rules added

- **Native path is single-writer for SPEC_DIR:** only the built-in Spec agent (via the user)
  authors `.kiro/specs/<name>/*`. Custom agents READ it, never write it. This preserves the native
  managed lifecycle and avoids corrupting the Spec agent's state.
- **Name equality:** the SPEC_DIR name and HANDOFF_DIR name must be the identical kebab-case string.
- **Resolution order:** any agent needing the spec reads `.kiro/specs/<name>/` first; if absent,
  falls back to `.workbench/<name>/spec.md` + `task.md`.

---

## 6. Claude Code Divergence

Claude Code has **no native `/spec` feature**. The Claude Code layer therefore **keeps
`designer` + `planner` + `.workbench/` unchanged** — it does not adopt SPEC_DIR at all.

### 6.1 What stays identical in `.claude/`

- `.claude/agents/designer.md` and `.claude/agents/planner.md` remain the front of the pipeline.
- `.workbench/<name>/spec.md` (designer) and `.workbench/<name>/task.md` (planner) remain the
  planning artifacts.
- The supervisor sub-agent in `.claude/agents/supervisor.md` keeps calling designer→planner.
- No `.kiro/specs/` references are introduced into `.claude/`.

### 6.2 Documentation of the divergence

Add a divergence note to **`CLAUDE.md`** and to **`.claude/agents/supervisor.md`**:

- **CLAUDE.md** — new subsection under "Routing in Claude Code vs Kiro CLI":

  > **Spec front-end divergence (v3):** Kiro CLI v3 uses the native `/spec` feature to produce
  > `.kiro/specs/<name>/{requirements,design,tasks}.md` and retires designer/planner from the
  > *native* Kiro path. **Claude Code has no `/spec` equivalent**, so this layer keeps `designer`
  > and `planner` and the `.workbench/<name>/{spec.md,task.md}` artifacts exactly as before. Do not
  > attempt to create `.kiro/specs/` in Claude Code — it has no runtime that manages them.

- **`.claude/agents/supervisor.md`** — one line in its routing section reaffirming designer→planner
  is the front half in Claude Code (no native spec).

### 6.3 Explicit non-goal

Do **NOT** attempt to emulate the native `/spec` lifecycle in Claude Code (no phase gates, no
managed tasks). The `.workbench/` protocol is the Claude Code source of truth. The two layers
intentionally diverge at the front half and converge at the back half (both use the same
developer→simplifier→reviewer→tester execution model over `.workbench/`).

---

## 7. Installer Impact (`install.sh` / `install.ps1`)

Because `designer` and `planner` are **KEPT** (not retired), the installer's agent-generation set is
**unchanged in membership** — it still generates all 15/16 agents including `designer` and
`planner`. The changes are:

1. **No agent removed.** `generate_agent` calls for `designer` and `planner` remain. (If the council
   had chosen to retire them, we would drop those two calls — but the recommendation is KEEP, so no
   removal.)
2. **Back-half agent `resources`** — when the installer emits v3 frontmatter for `developer`,
   `simplifier`, `reviewer`, `tester`, `documenter`, add `.kiro/specs/` `file://` globs to their
   `resources` arrays (alongside the existing `.workbench/` and steering entries). This is the only
   substantive installer change from this spec.
3. **No permissions change required** beyond the existing `fs_read`/`read` grant — reading
   `.kiro/specs/**` is covered by the `read` tag / `fs_read` capability the agents already have.
   Confirm the developer's `fs_write` allow-list does **not** need `.kiro/specs/**` (it must NOT —
   custom agents never write SPEC_DIR in the native path; §5.3).
4. **`workbench-protocol.md`** is copied by the installer as a steering doc; its content update
   (§5) ships automatically once the file is edited. No installer logic change for that.
5. This all lands on the **experimental v3 branch**; the installer's v2 output on `main` is
   untouched until GA.

**Net:** installer changes are limited to adding `.kiro/specs/` read-resources to five agents'
generated frontmatter. No agent is dropped; no PowerShell/bash structural rewrite is triggered *by
this spec* (the broader v3 `generate_agent` rewrite is covered by the separate v3-migration work,
not here).

---

## 8. README Impact

Sections of `README.md` that change:

1. **"CLI Workflow — How Agents Connect"** — update the flow example. New Feature now reads:
   `user runs /spec new <name> in the TUI → supervisor implements from .kiro/specs/<name>/`. Remove
   the implication that supervisor calls designer→planner for new features in the v3 native path.
2. **"Request Classification" table** — update the "Build me…/new feature" and "Also add…/amendment"
   rows to reference `/spec new <name>` and `/spec <name>` respectively, with supervisor reading
   `.kiro/specs/`.
3. **Core Pipeline Agents table** — annotate `designer` and `planner` as "fallback / Claude Code
   front-end; superseded by native `/spec` in the Kiro CLI v3 native path".
4. **"Inter-Agent Communication (`.workbench/`)"** — add the SPEC_DIR vs HANDOFF_DIR split; note
   `spec.md`/`task.md` move to `.kiro/specs/<name>/` (as requirements/design/tasks) in the native
   path and remain in `.workbench/` only in the fallback/Claude Code path.
5. **"Using These Agents in Claude Code" → auto-routing section** — add the spec front-end
   divergence note (designer/planner kept in Claude Code; no `/spec`).
6. **v3 Early Access callout** — add a short note that the native-spec front-end is on the
   experimental branch and not merged until GA; user must drive `/spec` manually in the TUI before
   handing to supervisor.

No change to installation, MCP, Zoho, or hooks sections.

---

## 9. Risks & Mitigations

| # | Risk | Severity | Mitigation |
|---|---|---|---|
| R1 | **Early Access instability** — `/spec` format, commands, or `.kiro/specs/` layout change before GA. | High | Keep everything on the experimental branch; do not merge to `main` until v3 GA. Keep `designer`/`planner` fallback fully functional so the pipeline works even if native `/spec` breaks. Tag `v2-final` (per council). |
| R2 | **Workflow change — user must manually drive `/spec`** before handing to supervisor (v3 has no non-TUI driving of `/spec`; supervisor cannot run it). | High | Supervisor gives explicit, copy-pasteable instructions (`/spec new <name>`) and blocks with a clear message until `tasks.md` exists. Document the two-step handoff prominently in README. Offer the fallback designer/planner path for users who don't want the TUI flow. |
| R3 | **[UNDOCUMENTED] native resume/adoption** — `/spec <name>` may not cleanly resume a hand-edited spec; managed lifecycle may not adopt externally-authored specs. | Medium | Empirically validate against a live `kiro-cli --v3` build before implementation (OQ-1). Until validated, treat native specs as authored *only* via `/spec new`/`/spec` (never hand-written by our agents). Fallback path covers the gap. |
| R4 | **Spec-name / task-name mismatch** — native `<name>` differs from `.workbench/` name → back-half agents read the wrong dir. | Medium | Supervisor mismatch-guard (§2.3.4): verify `.kiro/specs/<name>/tasks.md` and `.workbench/<name>/` use the identical string before dispatching; stop and reconcile with user otherwise. Name-equality rule in workbench-protocol (§5.3). |
| R5 | **Accidental `/spec run`** — user or agent triggers autonomous execution, bypassing simplify/review/test gates. | Medium | Supervisor never calls `/spec run`; README + supervisor prompt explicitly warn against it. Document that only `/spec new` and `/spec <name>` (authoring) are part of this workflow. |
| R6 | **Claude Code drift** — a future edit accidentally introduces `.kiro/specs/` into the Claude Code layer. | Low | Explicit non-goal + divergence note in CLAUDE.md and `.claude/agents/supervisor.md` (§6). |
| R7 | **Custom agent writes into SPEC_DIR** and corrupts native lifecycle state. | Low | Single-writer rule (§5.3): custom agents READ `.kiro/specs/` only. developer `fs_write` allow-list excludes `.kiro/specs/**` (§7.3). |
| R8 | **Two-directory cognitive load** for developers (planning in `.kiro/specs/`, notes in `.workbench/`). | Low | Clear ownership tables (§5.2) and consistent naming; documenter/README explain the split once. |

**Branch posture (all risks):** this design is implemented on a **separate experimental branch**,
not merged to `main` until v3 GA. `main` stays on the v2/`.workbench/`-only model, giving a
60-second revert path (`git checkout v2-final`).

---

## 10. Open Questions (answer before implementation)

| # | Question | Recommended default |
|---|---|---|
| **OQ-1** | Does `/spec <name>` in a live `kiro-cli --v3` build actually **resume a hand-edited or externally-continued** spec, and does the managed lifecycle adopt it? (Two [UNDOCUMENTED] points from research.) | Validate empirically first. Until proven, only ever author specs via `/spec new`; rely on fallback designer/planner if resume is unreliable. |
| **OQ-2** | For **amendments**, do we prefer native `/spec <name>` resume, or the fallback designer-shim (`.workbench/<name>/spec.md`) as the *default*? | Prefer native `/spec <name>` resume; fall back to designer-shim only if resume fails or the change is trivial. |
| **OQ-3** | Should the supervisor **auto-derive waves from `tasks.md`** itself, or should we keep `planner` in the loop to convert `tasks.md` → `.workbench/<name>/task.md` waves (planner as "wave translator" even in the native path)? | Supervisor derives waves directly from `tasks.md` (native tasks are already ordered/dependency-aware). Keep planner only for the fallback path. Confirm this is acceptable — it's the biggest behavioural change. |
| **OQ-4** | When a **council decision** is needed *during* native `/spec` design, what is the exact handoff? (User pauses `/spec`, invokes supervisor→council, returns to `/spec`?) | User pauses `/spec`, runs council via supervisor, manually folds the recommendation into `design.md`, resumes `/spec`. Confirm acceptable vs. a smoother mechanism. |
| **OQ-5** | Do we standardize on `requirements.md` **acceptance criteria (EARS)** as the tester's test-case source, replacing the current spec-derived approach? | Yes — tester reads `requirements.md` EARS criteria as the primary test-case source. Confirm. |
| **OQ-6** | Do we adopt v3's native **"Fix a Bug" spec type** for the Bug pipeline later, or keep the custom debugger→developer flow indefinitely? | Keep custom debugger flow for now (out of scope); revisit at GA. |
| **OQ-7** | Model/tooling: since the supervisor now **reads files** (`.kiro/specs/*.md`) directly, confirm the supervisor agent has the `read` tag/`fs_read` for `.kiro/specs/**` and `.workbench/**` but still **no `fs_write`**. | Grant supervisor `read` for both dirs; keep it write-less. Confirm. |
| **OQ-8** | Naming: enforce that `/spec new <name>` uses the **exact kebab-case** name the supervisor proposes. If the native `/spec` massages the name (spaces, casing), how do we reconcile? | Supervisor reads back the actual created directory name from `.kiro/specs/` and adopts it verbatim as the task name (§2.3.3). Confirm the native `/spec` name-handling behaviour empirically. |
| **OQ-9** | Should `sync-specs` skill now reconcile **`.kiro/specs/<name>/design.md`** (native) instead of `.workbench/<name>/spec.md` after implementation drift? | In the native path, `sync-specs` updates `.kiro/specs/<name>/design.md`+`tasks.md`; in fallback, it updates `.workbench/`. Confirm — and confirm writing to SPEC_DIR post-hoc doesn't violate the single-writer rule (this is the one sanctioned custom write, or route it back through `/spec`). |
| **OQ-10** | Do we want the supervisor to **offer to launch `/spec` for the user** via a printed instruction every time, or detect the missing spec and prompt only then? | Detect missing `tasks.md` and prompt only then (less noise). Confirm. |

> **OQ-9 is a genuine tension:** §5.3 says custom agents never write SPEC_DIR, but `sync-specs`'
> whole job is post-implementation spec reconciliation. This must be resolved before implementation
> — either sync-specs writes `.kiro/specs/` as a sanctioned exception, or spec drift is reconciled
> by the user via `/spec <name>` resume. Flagged as the highest-priority open question alongside
> OQ-1 and OQ-3.

---

## Design Decisions (summary)

1. **Native `/spec` owns front; custom pipeline owns back** — fixed by decision. Clean seam at
   `tasks.md`.
2. **KEEP designer/planner as scoped fallback** — required for Claude Code, useful for no-spec/quick
   tasks and as an Early-Access safety net. Retiring them would break the Claude Code layer.
3. **Supervisor reads SPEC_DIR and derives waves itself** (native path) — removes the planner as the
   task.md source in the native path; planner stays for fallback. (Confirm via OQ-3.)
4. **Dual-source read instruction** for back-half agents — prefer `.kiro/specs/<name>/`, else
   `.workbench/<name>/` — one config works in both native and fallback/Claude Code paths.
5. **SPEC_DIR single-writer = built-in Spec agent** — custom agents read-only, protecting the native
   managed lifecycle (one open exception under review: sync-specs, OQ-9).
6. **Name equality + mismatch guard** — the native spec name IS the workbench task name; supervisor
   verifies before dispatch.
7. **Claude Code intentionally diverges at the front, converges at the back** — documented, not
   emulated.
8. **Experimental branch only until v3 GA** — `main` stays on v2/`.workbench/`.
