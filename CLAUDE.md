# Fuse IT — Claude Code Configuration

This project uses the Fuse IT agentic development workflow. Specialist sub-agents handle distinct roles (design, planning, coding, review, testing, debugging, research, architecture). All agents communicate through the `.workbench/` directory.

---

## Available Agents

| Agent | Model | When to Use |
|-------|-------|-------------|
| `supervisor` | Sonnet | **Start here.** Routes any request to the correct pipeline. Use for all tasks unless you want a specialist directly. |
| `designer` | Sonnet | Creates and maintains design specs in `.workbench/<task>/spec.md`. Called by supervisor when a new feature needs a design. |
| `planner` | Sonnet | Maps the codebase and produces a wave-based execution plan in `.workbench/<task>/task.md`. Called before coding begins. |
| `developer` | Sonnet | Writes and edits code for non-Dart projects. Follows the plan in `task.md`, commits after each logical unit. |
| `dart-developer` | Sonnet | Dart/Flutter specialist. Same as developer but with Dart MCP server for analysis, testing, pub.dev search, and device runs. |
| `simplifier` | Sonnet | Refines recently changed code for clarity without changing behaviour. Runs after developer, before reviewer. |
| `reviewer` | Sonnet | Two-pass code review: simplify first, then evaluate correctness, security, architecture, and performance. |
| `tester` | Sonnet | Writes and runs tests. Reports coverage to `.workbench/<task>/test-notes.md`. |
| `debugger` | Sonnet | Root cause analysis. Diagnoses issues and writes `feedback-investigation.md` — does NOT fix code. |
| `researcher` | Sonnet | Web research, documentation lookup, library/API docs via Context7. |
| `council-master` | Opus | Orchestrates three councillors in parallel for hard architectural decisions. |
| `councillor-a` | Opus | Architecture and security perspective. Called by council-master only. |
| `councillor-b` | Opus | Pragmatist — delivery, ecosystem health, cost. Called by council-master only. |
| `councillor-c` | Opus | Devil's advocate — failure modes, unvalidated assumptions. Called by council-master only. |

---

## Routing in Claude Code vs Kiro CLI

**Kiro CLI** enforces a hard pipeline: every request goes through `supervisor`, which calls agents in a specific sequence. Sub-agents cannot be called directly by the user in normal workflow.

**Claude Code** routes automatically based on sub-agent `description` fields. Claude may invoke a specialist directly without going through `supervisor` if the description matches the request well enough.

**Recommendation**: Invoke `supervisor` explicitly for all tasks to get the full orchestrated pipeline (discovery → design → plan → develop → simplify → review → test). Invoke specialists directly only for targeted, single-purpose tasks (e.g. "run researcher on X" or "run debugger on this error").

**Spec front-end divergence (v3):** Kiro CLI v3 uses the native `/spec` feature to produce `.kiro/specs/<name>/{requirements,design,tasks}.md` and retires `designer`/`planner` from the *native* Kiro path. **Claude Code has no `/spec` equivalent**, so this layer keeps `designer` and `planner` and the `.workbench/<name>/{spec.md,task.md}` artifacts exactly as before — they are the front of the Claude Code pipeline. **Explicit non-goal:** do not attempt to emulate the native `/spec` lifecycle or create `.kiro/specs/` in Claude Code — it has no runtime that manages them. The `.workbench/` protocol is the Claude Code source of truth; the two layers diverge at the front half and converge at the shared `developer → simplifier → reviewer → tester` back half.

### Request Classification (supervisor handles this automatically)

| What you say | Pipeline |
|---|---|
| "Build me…", "I want…", new feature | Discovery → designer → planner → developer → reviewer → tester |
| "Also add…", "Update it to…" | Designer updates spec → planner → developer → reviewer |
| Clear task, spec already in `.workbench/` | planner → developer → reviewer → tester |
| "Not working", "bug", error message | debugger → developer → reviewer |
| "How does", "what is", research question | researcher |
| "Should we use X or Y", architectural trade-off | council-master |

---

## `.workbench/` Inter-Agent Communication

Claude Code has no built-in inter-agent IPC mechanism. Agents communicate through files in `.workbench/<task-name>/`. This directory must exist before any agent writes to it.

```
.workbench/
├── <task-name>/
│   ├── task.md                   ← planner writes; developer + reviewer read
│   ├── dev-notes.md              ← developer appends per wave; reviewer reads
│   ├── simplifier-notes.md       ← simplifier writes; reviewer reads
│   ├── review.md                 ← reviewer writes; supervisor reads
│   ├── test-notes.md             ← tester writes; reviewer + supervisor read
│   ├── feedback-investigation.md ← debugger writes; developer reads
│   └── research.md               ← researcher writes; developer reads
├── <project>-design.md           ← designer writes (root spec)
└── council-<decision-name>.md    ← council-master writes
```

**Task naming**: kebab-case, short — `user-auth`, `payment-refactor`. All agents in the same pipeline use the same task name.

**Rules**:
- Always `mkdir -p .workbench/<task-name>/` before writing
- `dev-notes.md` is appended per wave, never overwritten
- Never delete workbench files during a task

---

## Rules (Active in All Contexts)

The following rules files in `.claude/rules/` are active:

| Rule | Scope |
|------|-------|
| `aws-cli-best-practices.md` | Always |
| `cdk-best-practices.md` | Always |
| `development-standards.md` | Always |
| `git-best-practices.md` | Always |
| `mcp-best-practices.md` | Always |
| `security-best-practices.md` | Always |
| `testing-best-practices.md` | Always |
| `typescript-best-practices.md` | Always |
| `workbench-protocol.md` | Always |
| `python-best-practices.md` | `**/*.py` files |
| `react-best-practices.md` | `**/*.tsx`, `**/*.jsx`, `**/*react*` |
| `docker-best-practices.md` | `**/Dockerfile*`, `**/docker-compose*`, `**/*.dockerfile` |

> **Note**: `java-best-practices.md` exists in `~/.kiro/steering/` but is not in this repository's `steering/` directory. It was not ported. To add it, copy it into `steering/` and create `.claude/rules/java-best-practices.md` with `paths: ["**/*.java"]`.

---

## Skills

### Cartography

Located at `.claude/skills/cartography/SKILL.md`. Generates hierarchical `codemap.md` files for unfamiliar repositories.

Use when starting work on a new codebase or when asked to document repository structure. Calls `cartographer.py` from `.claude/skills/cartography/scripts/`.

---

## MCP Servers

Configured in `.mcp.json`:

| Server | Purpose |
|--------|---------|
| `context7` | Up-to-date library and framework documentation |
| `aws-docs` | AWS service documentation |

Both use `uvx` — requires `uv` to be installed. Install with `brew install uv` or see https://docs.astral.sh/uv/getting-started/installation/.

---

## Not Yet Ported

The following Kiro-specific features have no clean Claude Code equivalent and were not ported:

| Feature | Reason |
|---------|--------|
| `.kiro/hooks/fuseit-review-requirements-md.kiro.hook` | Kiro `fileEdited` event type has no direct equivalent in Claude Code hooks. Closest equivalent would be a `PostToolUse` hook matching `Write` on `requirements.md`, but the `askAgent` action (which spawns a full agent prompt) does not map cleanly to Claude Code's `command` hook type. Document the intent manually: after editing `requirements.md`, run the reviewer agent manually with the file contents. |
| `.kiro/hooks/fuseit-spec-alignment-check.kiro.hook` | Kiro `userTriggered` (manual button) hook has no Claude Code equivalent. This is a manual workflow step. Invoke the reviewer or planner directly with the spec, design, and tasks documents when alignment check is needed. |
| Pre-Task Branch Creator (Kiro workflow hook) | Kiro-specific hook system. Covered by developer agent's mandatory git workflow section instead. |
| Post-Task Git Workflow with Q Developer Review | Amazon Q integration is Kiro-specific. No Claude Code equivalent. |
| Automatic file-save hooks (lint, format, test, CDK synth, Docker validate, etc.) | These were global `~/.kiro` hooks, not present in this repo's `hooks/` directory. They would need to be re-implemented per project using Claude Code's `PostToolUse` hook matching file write patterns and calling the relevant CLI tools. |

---

## Using These Agents in Claude Code

See the section "Using these agents in Claude Code" in `README.md` for install steps and workflow differences.
