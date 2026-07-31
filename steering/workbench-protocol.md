---
title: Workbench Protocol
inclusion: always
---

# Workbench Protocol — Inter-Agent Communication

The `.workbench/` directory is the standard location for all inter-agent communication and project artefacts. Every agent reads from and writes to this directory using the conventions below.

## Directory Structure

```
.workbench/
├── <task-name>/                  # One folder per implementation task
│   ├── exploration-brief.md      # Written by: explorer
│   ├── task.md                   # Written by: planner
│   ├── questions.md              # Written by: planner
│   ├── answers.md                # Written by: code-supervisor (after user input)
│   ├── dev-notes.md              # Written by: developer (appended per wave)
│   ├── design-spec.md            # Written by: spec-designer (if UI task)
│   ├── simplifier-notes.md       # Written by: simplifier
│   ├── test-notes.md             # Written by: tester
│   ├── review.md                 # Written by: reviewer
│   ├── feedback-investigation.md # Written by: debugger
│   ├── librarian-research.md     # Written by: librarian
│   └── doc-notes.md              # Written by: documenter
├── <project>-design.md           # Written by: spec-designer (root spec)
├── <project>/                    # Written by: spec-designer (sub-specs)
│   └── <subsystem>.md
└── council-<decision-name>.md    # Written by: council-master
```

## File Ownership

| File | Writer | Readers |
|------|--------|---------|
| `exploration-brief.md` | explorer | planner, developer, reviewer, simplifier, tester, debugger |
| `task.md` | planner | code-supervisor, developer, reviewer, tester |
| `questions.md` | planner | code-supervisor (presents to user) |
| `answers.md` | code-supervisor | planner, developer |
| `dev-notes.md` | developer | reviewer, simplifier, debugger |
| `design-spec.md` | spec-designer | developer, reviewer |
| `simplifier-notes.md` | simplifier | reviewer |
| `test-notes.md` | tester | reviewer, code-supervisor |
| `review.md` | reviewer | code-supervisor, developer |
| `feedback-investigation.md` | debugger | code-supervisor, developer |
| `librarian-research.md` | librarian | developer, explorer |
| `doc-notes.md` | documenter | code-supervisor |

## Task Naming Convention

Task names must be short kebab-case strings derived from the feature or bug being worked on.

- `user-auth` — not `implement-user-authentication-feature`
- `payment-refactor` — not `refactor-the-payment-module`
- `fix-null-pointer` — not `fix-the-null-pointer-bug-in-checkout`

The `code-supervisor` sets the task name at the start of every session. All agents use the same name for the same task.

## Rules

- **Create the directory before writing.** Every agent must `mkdir -p .workbench/<task-name>/` before writing any file.
- **Append, do not overwrite dev-notes.md.** The developer agent appends a new section for each wave rather than replacing the file.
- **Never delete workbench files during a task.** Files serve as a record for other agents and for the user.
- **Design specs live at the root, not in task folders.** Files written by `spec-designer` go directly under `.workbench/`, not inside a task subfolder.
- **Council decisions live at the root.** `council-master` writes to `.workbench/council-<decision-name>.md`.

## SPEC_DIR and HANDOFF_DIR — Two-Directory Model

The pipeline now uses two distinct directories with distinct owners:

> **SPEC_DIR** = `.kiro/specs/<name>/` (native v3 Specs; feature/amendment planning artifacts).
> **HANDOFF_DIR** = `.workbench/<name>/` (runtime inter-agent IPC artifacts).
> In the Kiro CLI v3 native-spec path these are **distinct physical directories**. In the fallback
> path and in the Claude Code layer, SPEC_DIR planning artifacts (`spec.md`, `task.md`) live inside
> HANDOFF_DIR (`.workbench/<name>/`) because no native spec store exists there. Agents resolve the
> spec source at runtime: prefer `.kiro/specs/<name>/` if present, else `.workbench/<name>/`.

### File ownership — SPEC_DIR (`.kiro/specs/<name>/`, authored via `/spec`)

| File | Writer | Readers |
|------|--------|---------|
| `requirements.md` | Built-in Spec agent (user-driven `/spec`) | developer, reviewer, tester, documenter, supervisor |
| `design.md` | Built-in Spec agent | developer, simplifier, reviewer, documenter, supervisor |
| `tasks.md` | Built-in Spec agent | supervisor (derives waves), developer, reviewer, tester |

> Custom agents do **not** write into SPEC_DIR in the native path (single-writer = Spec agent /
> user). The one sanctioned custom-writer exception is the `sync-specs` skill, which may reconcile
> `design.md` + `tasks.md` post-implementation. In the fallback path, `designer` writes `spec.md`
> and `planner` writes `task.md` into HANDOFF_DIR (not SPEC_DIR).

### File ownership — HANDOFF_DIR (`.workbench/<name>/`, runtime IPC)

| File | Writer | Readers |
|------|--------|---------|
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

### Rules

- **Native path is single-writer for SPEC_DIR:** only the built-in Spec agent (via the user)
  authors `.kiro/specs/<name>/*`. Custom agents READ it, never write it. This preserves the native
  managed lifecycle and avoids corrupting the Spec agent's state. The sole sanctioned exception is
  the `sync-specs` skill reconciling `design.md` + `tasks.md` post-implementation.
- **Name equality:** the SPEC_DIR name and HANDOFF_DIR name must be the identical kebab-case string.
- **Resolution order:** any agent needing the spec reads `.kiro/specs/<name>/` first; if absent,
  falls back to `.workbench/<name>/spec.md` + `task.md`.
