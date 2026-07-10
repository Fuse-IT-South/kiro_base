---
name: sync-specs
description: Update spec files in .workbench/ to match the current state of the code after implementation
license: MIT
compatibility: kiro
metadata:
  workflow: git
  audience: developers
---

## What I do

I review all code changes on the current branch and update the corresponding spec files in `.workbench/<task>/` so they accurately reflect what the code actually does. Specs drift during implementation — this skill brings them back in sync.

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

I look for the task's workbench directory. I check in order:

1. If a task name was provided, use `.workbench/<task-name>/`
2. If not, get the current git branch name and derive the task name:
   ```bash
   git branch --show-current
   ```
3. List `.workbench/` directories and find the matching one
4. If ambiguous — ask the user which spec directory to use

### Step 2: Read existing spec files

I read whichever of these files exist in the workbench directory:
- `spec.md` — The design spec written by the designer
- `task.md` — The execution plan written by the planner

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

- I only modify files inside `.workbench/` — never application code
- I preserve the existing formatting conventions of each spec file
- **NEVER run any git command that modifies the repository state.** Git usage is strictly limited to read-only commands: `git status`, `git diff`, `git log`, `git show`, `git branch`, `git remote`, `git rev-parse`, `git merge-base`.
- I do not create new spec files — I only update existing ones
- If no spec exists in `.workbench/`, I report that and suggest running the designer first
