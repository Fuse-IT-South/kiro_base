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

## Future-Proofing: SPEC_DIR and HANDOFF_DIR Logical Names

All agents treat `.workbench/<task>/` as a single unified directory that serves two logical roles: **SPEC_DIR** (the location of structured planning artefacts — `task.md`, `spec.md`, `exploration-brief.md`) and **HANDOFF_DIR** (the location of runtime communication artefacts — `dev-notes.md`, `review.md`, `test-results.md`, `feedback-investigation.md`, `simplifier-notes.md`, `doc-notes.md`, `council-synthesis.md`). Today both SPEC_DIR and HANDOFF_DIR resolve to the same physical path (`.workbench/<task>/`), and no code or agent prompt distinguishes between them. This logical separation is documented here — not yet enforced — so that if Kiro v3 native specs (requirements, design, tasks) mature to the point where they can host the structured planning artefacts, SPEC_DIR can be redirected to the native v3 spec store without touching the handoff pipeline. Agents will continue to write and read HANDOFF_DIR files from `.workbench/<task>/` regardless of where SPEC_DIR ultimately resolves. Do not act on this distinction today; it is a named escape hatch for a future migration decision.
