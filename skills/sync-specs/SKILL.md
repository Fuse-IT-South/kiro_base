---
name: sync-specs
description: Update spec files to match the current state of the code after implementation — native `.kiro/specs/<name>/` in the Kiro v3 path, `.workbench/<name>/` in the fallback / Claude Code path
license: MIT
compatibility: kiro
metadata:
  workflow: git
  audience: developers
---

## What I do

I review all code changes on the current branch and update the corresponding spec files so they accurately reflect what the code actually does. Specs drift during implementation — this skill brings them back in sync.

I reconcile the spec at its source of truth (dual-source):

- **Native path (Kiro CLI v3):** if `.kiro/specs/<name>/` exists, I reconcile `design.md` and `tasks.md` there. Writing to SPEC_DIR is normally reserved for the built-in Spec agent, but post-implementation reconciliation by this skill is the **one sanctioned custom-writer exception** (see `workbench-protocol.md` and OQ-9). I never touch `requirements.md`.
- **Fallback / Claude Code path:** if no `.kiro/specs/<name>/` exists, I update `.workbench/<name>/spec.md` and `.workbench/<name>/task.md`.

## When to use me

Use this skill whenever specs need to be reconciled with the current implementation. This includes any mention of updating, syncing, or refreshing specs after code has been written.

Activate phrases:
- "sync specs"
- "update the specs"
- "specs are out of date"
- "refresh the spec"
- "reconcile spec with code"
- "bring spec up to date"
- "sync spec to code"

## How I work

### Step 1: Identify the spec directory

I first derive the task `<name>` (from the provided task name, or the current git branch):
```bash
git branch --show-current
```

Then I resolve the spec source in this order:

1. **Prefer SPEC_DIR** — if `.kiro/specs/<name>/` exists, that is the reconciliation target (native path).
2. **Else fall back to HANDOFF_DIR** — `.workbench/<name>/` (fallback / Claude Code path).
3. If a task name was not provided, I list both `.kiro/specs/` and `.workbench/` directories and find the matching one.
4. If ambiguous — ask the user which spec directory to use.

### Step 2: Read existing spec files

I read whichever of these exist for the resolved source:

- **Native path (`.kiro/specs/<name>/`):** `design.md` (architecture/decisions) and `tasks.md` (task breakdown). I read `requirements.md` for context but never modify it.
- **Fallback path (`.workbench/<name>/`):** `spec.md` — the design spec written by the designer; `task.md` — the execution plan written by the planner.

### Step 3: Get the code changes

I run:
```bash
git diff main... -- ':!.workbench' ':!package-lock.json' ':!**/package-lock.json' ':!node_modules'
```

This gives me all code changes on the current branch relative to main, excluding non-meaningful files.

If main doesn't work (e.g. the base branch is `develop` or `dev`), I fall back to:
```bash
git merge-base --fork-point HEAD main || git merge-base --fork-point HEAD develop || git merge-base --fork-point HEAD dev
```

If the diff is very large, I also get the list of changed files:
```bash
git diff main... --name-only -- ':!.workbench' ':!package-lock.json' ':!**/package-lock.json'
```

And read key files directly to understand the full context.

### Step 4: Compare code to specs and update

For each spec file that exists, I:

1. Compare what the code actually does against what the spec describes
2. Identify discrepancies:
   - Things the code does differently than the spec says
   - New functionality not in the spec
   - Spec items that weren't implemented (mark as descoped)
   - Technical details that changed (component names, API shapes, file paths)
3. Update the spec file to accurately describe the current code behaviour

I preserve the existing structure and formatting style of each spec file. Changes I make include:
- Updating descriptions to match actual implementation details
- Adding new sections for functionality that was added but not originally specced
- Marking items that were descoped or not implemented
- Updating task completion status in `task.md`
- Correcting technical details (component names, API shapes, file paths)

### Step 5: Present a summary

After updating, I provide a brief summary of what changed in each spec file and why.

## Constraints

- I only modify spec files — never application code. In the native path that means `.kiro/specs/<name>/design.md` + `tasks.md` (the sanctioned SPEC_DIR write exception; I never touch `requirements.md`). In the fallback path that means `.workbench/<name>/spec.md` + `task.md`.
- I preserve the existing formatting conventions of each spec file
- **NEVER run any git command that modifies the repository state.** Git usage is strictly limited to read-only commands: `git status`, `git diff`, `git log`, `git show`, `git branch`, `git remote`, `git rev-parse`, `git merge-base`.
- I do not create new spec files — I only update existing ones
- If no spec exists in either `.kiro/specs/<name>/` or `.workbench/<name>/`, I report that and suggest running `/spec new <name>` (native) or the designer (fallback) first
