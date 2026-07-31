# Fuse IT Kiro Base

A production-ready configuration repository for Kiro — steering documents, hooks, skills, and AI agents that enforce Fuse IT's development standards and power the agentic development workflow.

---

## 🚀 Install

This is a private repository, so you need GitHub access before running the installer. The repo is cloned to `~/.kiro-src` (or `$HOME\.kiro-src` on Windows) — the installer then copies the relevant files into `~/.kiro` where Kiro picks them up. Your existing `~/.kiro` is never overwritten directly.

The installer only requires **Git** and **jq** to be present. All other tools (Node.js, Python, uvx, Docker) are detected and reported but are not required — you only need them if you plan to use MCP servers that depend on them.

---

## macOS / Linux

### Option 1 — GitHub CLI one-liner (easiest)

No cloning needed upfront. The installer fetches and runs itself via the GitHub API.

```bash
# Authenticate once if you haven't already
gh auth login

# Run the installer directly
gh api repos/Fuse-IT-South/kiro_base/contents/install.sh \
  -H "Accept: application/vnd.github.raw" | bash
```

### Option 2 — Clone with GitHub CLI, then run

```bash
gh auth login
gh repo clone Fuse-IT-South/kiro_base ~/.kiro-src
bash ~/.kiro-src/install.sh
```

### Option 3 — Clone with Git, then run

```bash
# HTTPS
git clone https://github.com/Fuse-IT-South/kiro_base.git ~/.kiro-src

# SSH
git clone git@github.com:Fuse-IT-South/kiro_base.git ~/.kiro-src

bash ~/.kiro-src/install.sh
```

### Updating or reconfiguring

```bash
bash ~/.kiro-src/install.sh
```

### Testing local changes

To test uncommitted or unpushed changes in your local clone without the installer
pulling from GitHub, run it in local mode from the repo directory:

```bash
KIRO_LOCAL_INSTALL=1 bash install.sh
```

This installs from your current checkout (current branch and all unpushed changes)
instead of cloning/pulling `main` into `~/.kiro-src`, and skips the self-update
re-exec. It still writes to `~/.kiro` as usual.

---

## Windows (PowerShell)

### Option 1 — GitHub CLI one-liner (easiest)

```powershell
gh auth login
$tmp = "$env:TEMP\kiro-install.ps1"
gh api repos/Fuse-IT-South/kiro_base/contents/install.ps1 `
  -H "Accept: application/vnd.github.raw" | Out-File $tmp -Encoding utf8
& $tmp
```

### Option 2 — Clone with GitHub CLI, then run

```powershell
gh auth login
gh repo clone Fuse-IT-South/kiro_base "$HOME\.kiro-src"
& "$HOME\.kiro-src\install.ps1"
```

### Option 3 — Clone with Git, then run

```powershell
git clone https://github.com/Fuse-IT-South/kiro_base.git "$HOME\.kiro-src"
& "$HOME\.kiro-src\install.ps1"
```

### Updating or reconfiguring

```powershell
& "$HOME\.kiro-src\install.ps1"
```

> **Note:** If you see a script execution policy error, run:
> `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned`

---

The installer will:
- Check that **Git** and **jq** are installed (required); offer to install jq if missing
- Scan for optional runtimes: npx, uvx, Docker, Podman — and warn if absent, but not fail
- Ask how you want to run Node.js MCP servers (npx / npm / Docker / Podman)
- Ask how you want to run Python MCP servers (uvx / Docker / Podman)
- Ask which optional components to enable (AWS, Azure, Figma)
- Prompt for a Figma API token if enabled
- Prompt for a default-account AWS SSO profile name if AWS tooling is enabled (used as AWS_PROFILE for the aws-mcp server)
- Prompt for Zoho Projects credentials (client ID, secret, refresh token) and the local zoho MCP server path if Zoho integration is enabled
- Install steering documents, hooks, skills, and agent definitions to `~/.kiro/`

Idempotent — safe to re-run to update or reconfigure.

---

## Kiro IDE vs Kiro CLI — Choose Based on Preference

Both Kiro IDE and Kiro CLI share the **same `~/.kiro` configuration** — the same agents, steering documents, MCP servers, and hooks are active in both. The choice between them is purely about how you prefer to work, not about the tasks you can perform.

> **Two different binaries — don't confuse them.** `kiro` is the **IDE application launcher** (opens the graphical Kiro editor). `kiro-cli` is the **terminal agent runner** you use for everything in this document's CLI sections. All `kiro-cli ...` commands below must be typed with the `-cli` suffix; plain `kiro` will launch the IDE instead.

> **Also available: Claude Code.** This repo ships a parallel Claude Code layer (`.claude/` directory + `CLAUDE.md`) so you can run the same 14 agents inside Claude Code instead of — or alongside — Kiro. See [Using These Agents in Claude Code](#using-these-agents-in-claude-code) below.

### Kiro IDE

A full graphical development environment. Best for developers who prefer:
- A visual interface with a built-in agent switcher panel
- The Spec Generation UI for structured feature planning
- The Powers marketplace for browsing available skills
- In-editor code changes with diff previews

Install from [kiro.dev/downloads](https://kiro.dev/downloads). Agents are invoked by selecting them in the agent switcher panel. Each agent runs sequentially in the conversation panel — subagents and parallel task execution are not available in the IDE.

**IDE workflow:**
1. Select the `supervisor` agent in the panel and describe what you want to build
2. The supervisor guides you through the pipeline; switch agents when prompted
3. All outputs land in `.workbench/<task-name>/` in your project

### Kiro CLI

A terminal-based agent runner (`kiro-cli`). Best for developers who prefer:
- Working entirely in the terminal
- Scripted workflows and CI/CD pipelines
- Subagents and parallel task execution (the CLI supports these; the IDE does not)
- Headless / non-interactive automation (`kiro-cli --no-interactive`, **v2 engine only** — see the v3 note below)

Install:

```bash
# macOS / Linux
curl -fsSL https://kiro.dev/install.sh | sh
kiro-cli login

# Windows (PowerShell)
powershell -ExecutionPolicy ByPass -c "irm https://kiro.dev/install.ps1 | iex"
kiro-cli login
```

> ### Kiro v3 (Early Access) — opt-in
>
> The v3 engine is **opt-in** and runs **alongside** your existing v2 install — nothing changes until you pass `--v3`. Before your first v3 session:
>
> - **Back up `~/.kiro/sessions/`.** v3 uses a new session format; sessions created under v3 **cannot be resumed under v2**.
> - **Re-run `install.sh`** to install the v3-format agents (tag-based `tools` + `permissions` blocks).
> - **Verify:** `kiro-cli agent list` shows the agents, then launch `kiro-cli --v3` and run `/agent` in the TUI to confirm agent selection works.
>
> **v3 requires the TUI.** The classic non-TUI / `--no-interactive` headless mode is **not supported by the v3 engine** — headless runs use v2. For CI/headless full-trust, use a `permissions.yaml` template with `capability: all` (see [permissions-ci.yaml](#) / `settings/permissions-ci.yaml`) rather than any `--trust-all-tools` flag (that flag was removed in v3).
>
> **Native-spec front-end (experimental, not on `main`).** In the Kiro CLI v3 path the native `/spec` feature owns the front of the pipeline: you run `/spec new <name>` in the TUI to author `.kiro/specs/<name>/{requirements,design,tasks}.md`, then hand off to `supervisor`, which reads those artifacts and drives the existing `developer → simplifier → reviewer → tester → documenter` back half. This front-end lives on a **separate experimental branch and is not merged to `main` until v3 GA** — `main` stays on the v2 `designer`/`planner` + `.workbench/` model. The supervisor **cannot** drive `/spec` for you (it is TUI-only); **you must run `/spec` manually** before handing off. Never use `/spec run` — its autonomous execution bypasses the simplify/review/test quality gates.

---

## CLI Workflow — How Agents Connect

In the CLI, **`supervisor` is the single entry point for all work.** You never call `planner`, `developer`, or any other agent directly — the supervisor classifies your request and routes it through the appropriate pipeline automatically.

```bash
# Start any task — launch the supervisor agent (v3 engine, TUI), then type your request
kiro-cli --v3 --agent supervisor

# In v2, drop --v3:  kiro-cli --agent supervisor
# Prefer a persistent default?  kiro-cli agent set-default supervisor  (then just run kiro-cli)
# Already in a session?  swap agents from the TUI with  /agent swap

# Once the supervisor session is open, describe what you want, e.g.
#   "Build a REST API endpoint for user registration"
# and it routes automatically based on request type:
# New feature  → you run /spec new <name> in the TUI (native Requirements→Design→Tasks)
#                → supervisor reads .kiro/specs/<name>/ → developer → simplifier → reviewer → tester → documenter
# Amendment    → you run /spec <name> to resume → supervisor re-reads .kiro/specs/<name>/ → developer → reviewer
# Quick change → (fallback, no /spec) designer updates spec → planner → developer → reviewer
# Bug          → debugger → developer → reviewer
# Research     → researcher
# Hard decision → council-master (calls councillor-a, -b, -c in parallel)

# Native spec/design/tasks live in .kiro/specs/<name>/; runtime handoff notes in .workbench/<name>/
# No further commands needed — supervisor orchestrates the back half after you author the spec
```

### Request Classification

| What you say | What supervisor does |
|---|---|
| "Build me...", "I want...", new feature | You run `/spec new <name>` in the TUI (native Requirements→Design→Tasks) → supervisor reads `.kiro/specs/<name>/` → developer → simplifier → reviewer → tester → documenter |
| "Also add...", "Update it to...", "Quickly add..." | You run `/spec <name>` to resume → supervisor re-reads `.kiro/specs/<name>/` → developer → reviewer (fallback: designer updates `.workbench/<name>/spec.md`) |
| Clear task with spec already in `.kiro/specs/<name>/` | supervisor reads `.kiro/specs/<name>/` → developer → reviewer → tester |
| Quick change, no `/spec` desired (fallback) | designer updates spec → planner → developer → reviewer |
| "Not working", "bug", error message | debugger → developer → reviewer |
| "How does", "what is", research question | researcher |
| "Should we use X or Y", architectural trade-off | council-master |

### Useful CLI Commands

```bash
# List available agents
kiro-cli agent list

# Launch the supervisor agent (v3 engine) — then describe your task in the TUI
kiro-cli --v3 --agent supervisor

# Launch a specific agent directly (only for targeted use, not normal workflow)
kiro-cli --v3 --agent debugger
#   e.g. then type: "The login endpoint returns 500 when email contains a +"

# Set a default agent once, then just run kiro-cli
kiro-cli agent set-default supervisor

# Headless / CI mode (v2 engine only — the v3 engine requires the TUI)
kiro-cli --no-interactive --agent supervisor "Generate migration scripts"
# For CI full-trust, install a permissions.yaml with `capability: all` at
# ~/.kiro/settings/permissions.yaml (see settings/permissions-ci.yaml)

# Monitor parallel subagent progress
# Press Ctrl+G while a task is running to open the crew monitor
```

> There is **no `kiro-cli agent run` subcommand.** The `kiro-cli agent` subcommands are `list`, `create`, `edit`, `validate`, `migrate`, and `set-default`. To launch an agent, use the global `--agent` flag (`kiro-cli --agent <name>` / `kiro-cli chat --agent <name>`), `agent set-default`, or `/agent swap` inside the TUI.

---

## What's Included

### AI Agents (`agents/`)

15 specialist agents installed to `~/.kiro/agents/` (16 when Dart tooling is enabled). Agent prompts live in `.md` files; JSON configs are generated at install time and reference those files — so editing a `.md` and re-running `install.sh` is all you need to update an agent.

#### Supervisor

| Agent | Model | Effort | Purpose |
|---|---|---|---|
| `supervisor` | Sonnet | Low-Medium — routing/classification, no code | Single entry point. Classifies requests, derives a kebab-case task name, routes to the correct pipeline, and orchestrates specialists. Never writes code, specs, or research itself. |

#### Core Pipeline Agents

| Agent | Model | Effort | Purpose |
|---|---|---|---|
| `designer` | Opus | High — architecture + spec judgment | Software architect. **Fallback / Claude Code front-end — superseded by native `/spec` in the Kiro CLI v3 native path.** Produces and maintains design specs in `.workbench/<task>/spec.md` when native `/spec` is unavailable or not desired (quick/no-spec tasks, Claude Code layer). |
| `planner` | Sonnet | Medium — codebase mapping + wave planning | Maps the codebase and produces a wave-based execution plan in `.workbench/<task>/task.md`. **Fallback / Claude Code front-end — in the Kiro CLI v3 native path the supervisor derives waves directly from `.kiro/specs/<name>/tasks.md` and does not call planner.** |
| `developer` | Sonnet 5 | Medium — executes scoped coding tasks | Writes and edits code. Always creates a feature branch; commits after each logical unit of work. |
| `dart-developer` | Sonnet 5 | Medium — Dart/Flutter execution | Dart/Flutter specialist (optional — installed only with Dart tooling). Same workflow as `developer`, plus the Dart MCP server for analysis, testing, pub.dev search, and running apps. |
| `simplifier` | Sonnet | Low-Medium — behaviour-preserving refactor | Refines recently changed code for clarity and maintainability without changing behaviour. Uses the git MCP server to scope changes; writes `.workbench/<task>/simplifier-notes.md`. Runs before the reviewer. |
| `reviewer` | Opus | High — correctness/security/arch review | Code review against Fuse IT standards. Pass 1 simplifies; Pass 2 checks correctness, security, and architecture. |
| `tester` | Sonnet | Medium — writes tests to pattern | Writes and runs tests. Reports coverage to `.workbench/<task>/test-results.md`. |
| `debugger` | Opus | High — root-cause reasoning | Root cause analysis and targeted fixes. Writes `feedback-investigation.md`. |
| `researcher` | Sonnet | Medium — research + synthesis | Web research, documentation lookup, and dependency guidance. |
| `documenter` | Haiku | Low — mechanical doc generation | Incremental documentation. Reads implementation after each task and writes/updates domain docs in `docs/`. Reports to `.workbench/<task>/doc-notes.md`. |

#### Project Management

| Agent | Model | Effort | Purpose |
|---|---|---|---|
| `project-manager` | Haiku | Low — reconciles commits↔Zoho | Zoho Projects specialist. Reconciles git commits with task tracking and time logs. Triggered after a feature branch push or on demand. |

#### Council Pipeline

| Agent | Model | Effort | Purpose |
|---|---|---|---|
| `councillor-a` | Opus 5 | Very high (xhigh) — deep architecture/security reasoning | Architecture and security perspective. |
| `councillor-b` | Opus 5 | Very high (xhigh) — pragmatism/ecosystem reasoning | Pragmatist — developer experience, ecosystem health, cost, incremental delivery. |
| `councillor-c` | Opus 5 | Very high (xhigh) — devil's-advocate risk reasoning | Devil's advocate — failure modes, threat models, unvalidated assumptions. |
| `council-master` | Opus 5 | Very high (xhigh) — synthesises 3 perspectives | Orchestrates all three councillors in parallel and synthesises a single recommendation. |

> **Effort is applied per-model, not per-agent.** Kiro v3 has no per-agent effort field, so the **Effort** column above reflects the effort tier of each agent's assigned model. The installer writes these tiers to `~/.kiro/settings/cli.json` under `chat.modelDefaults` (e.g. `claude-opus-5` → `xhigh`, `claude-sonnet-5`/`claude-sonnet-4.6` → `medium`, `claude-haiku-4.5` → `low`). All agents on the same model therefore share an effort level. You can override the effort for any individual session with the `/effort` slash command.
>
> **Note:** `claude-opus-5` and `claude-sonnet-5` are experimental preview models and may change before v3 GA.

---

### Inter-Agent Communication (`.workbench/`)

All agents communicate through two directories in your project. See `steering/workbench-protocol.md` for the full spec.

- **SPEC_DIR — `.kiro/specs/<name>/`** — the native v3 Specs store (`requirements.md`, `design.md`, `tasks.md`). Authored via `/spec` (single-writer = the built-in Spec agent / you); the back-half agents **read** it. This is where the planning artifacts live in the Kiro CLI v3 native path.
- **HANDOFF_DIR — `.workbench/<name>/`** — the runtime inter-agent IPC store. Holds all back-half handoff artifacts (dev-notes, review, test-results, etc.). In the **fallback path and the Claude Code layer** (no native `/spec`), the planning artifacts `spec.md`/`task.md` also live here.

Agents resolve the spec source at runtime: prefer `.kiro/specs/<name>/` if present, else fall back to `.workbench/<name>/spec.md` + `task.md`. The `<name>` is the identical kebab-case string for both directories.

**SPEC_DIR — `.kiro/specs/<name>/` (native v3, authored via `/spec`)**

| File | Written by | Read by |
|---|---|---|
| `requirements.md` | built-in Spec agent (you, via `/spec`) | developer, reviewer, tester, documenter, supervisor |
| `design.md` | built-in Spec agent | developer, simplifier, reviewer, documenter, supervisor |
| `tasks.md` | built-in Spec agent | supervisor (derives waves), developer, reviewer, tester |

**HANDOFF_DIR — `.workbench/<name>/` (runtime IPC)**

| File | Written by | Read by |
|---|---|---|
| `spec.md` *(fallback / Claude Code only)* | designer | planner, developer |
| `task.md` *(fallback / Claude Code only)* | planner | developer, reviewer, tester |
| `dev-notes.md` | developer (append) | reviewer |
| `simplifier-notes.md` | simplifier | reviewer, supervisor |
| `feedback-investigation.md` | debugger | developer |
| `test-results.md` | tester | reviewer, supervisor |
| `review.md` | reviewer | supervisor |
| `council-brief.md` | supervisor | councillors |
| `council-synthesis.md` | council-master | supervisor |
| `doc-notes.md` | documenter | supervisor |

---

### Steering Documents (`steering/`)

Always-active guides installed globally to `~/.kiro/steering/` — injected into every agent context:

- **AWS CLI Best Practices** — `--no-cli-pager` and AWS integration patterns
- **CDK Best Practices** — Project structure, testing, and deployment patterns
- **Development Standards** — Dependency management, code quality, documentation
- **Docker Best Practices** — Container security and optimisation
- **Git Best Practices** — Conventional commits, branching, and security
- **MCP Best Practices** — MCP server configuration and usage
- **Python Best Practices** — Code style, virtual environments, and testing
- **React Best Practices** — Component patterns, hooks, and accessibility
- **Security Best Practices** — Code security, dependency management, data protection
- **Testing Best Practices** — Minimal verbosity, output management, performance
- **TypeScript Best Practices** — Code style, type safety, and testing guidelines
- **Workbench Protocol** — Inter-agent IPC via `.workbench/` directories

> **Per-project steering:** Each project should also have its own `.kiro/steering/` folder containing project-specific documents — at minimum a `code-style.md` defining formatting, naming, and structural conventions for that codebase. These are project-specific because every codebase has different requirements.

---

### Skills (`skills/`)

Reusable workflows installed to `~/.kiro/skills/`:

| Skill | Purpose |
|---|---|
| `cartography` | Maps unfamiliar repositories into hierarchical `codemap.md` files. Includes `cartographer.py` for initialising and tracking changes. |
| `sync-specs` | Updates `.workbench/` spec files to match the current implementation. Reads git diff and reconciles specs post-implementation. Read-only git usage. |

---

### MCP Servers

The installer configures MCP servers based on your chosen runtimes and enabled integrations:

| Server | Type | Purpose |
|---|---|---|
| `context7` | Local (Node.js) | Up-to-date library and framework documentation |
| `github-grep` | Remote (HTTP) | Search public GitHub code — no token required |
| `aws-docs` | Local (Node.js) | AWS service documentation — optional |
| `aws-mcp` | Local (Python) | AWS MCP proxy (`mcp-proxy-for-aws`) — runs AWS operations through your SSO profile; optional; wired into the developer and dart-developer agents |
| `azure` | Local (Node.js) | Azure SDK and documentation — optional |
| `figma` | Local (Node.js) | Figma design file access — optional |
| `zoho` | Local (Node.js) | Zoho Projects task tracking + time logs for the project-manager agent — optional; locally-built server, credentials prompted at install |

Remote MCP servers (`github-grep`) require no local runtime — they connect over HTTP/SSE.

---

### Hooks (`hooks/`)

#### Fuse IT Workflow Hooks
> **Note:** Git hooks require the GitHub repo name to be set in `.kiro/settings/github_config.md`.

- **Pre-Task Branch Creator** — Creates a GitHub branch for each task before work begins
- **Post-Task Git Workflow with Q Developer Review** — Commits code, raises a PR, triggers Amazon Q review, iterates on feedback (up to 10 loops), then merges

#### Automatic Hooks (file-save triggers)
- **Auto Test on Save** — Runs tests with minimal verbosity when code changes
- **Lint and Format on Save** — Auto-formats and lints following project standards
- **Security Scan on Dependencies** — Audits when package files change
- **CDK Synth on Change** — Validates CDK code and runs synthesis
- **Validate Docker on Change** — Checks Dockerfiles for best practices and security
- **MCP Config Validation** — Validates MCP server configurations
- **Environment File Validation** — Checks `.env` files for security issues
- **API Schema Validation** — Validates OpenAPI/GraphQL schemas and generates types

#### Manual Hooks (button triggers)
- **Commit Message Helper** — Creates conventional commit messages
- **README Spell Check** — Fixes spelling and grammar in documentation
- **MCP Server Test** — Tests all configured MCP servers
- **Dependency Update Check** — Finds outdated packages and security issues
- **Code Coverage Check** — Analyses test coverage gaps
- **Performance Analysis** — Identifies optimisation opportunities

#### Optional Hooks (disabled by default)
- **Accessibility Audit** — Checks React components for accessibility issues
- **Update Documentation** — Updates docs when code changes
- **Translation Update** — Syncs translation files

---

## After Installation

- **Steering documents** and **skills** become active immediately — no restart needed
- **Hooks** require restarting Kiro or reopening the project to activate
- **Agents** are available immediately

### Kiro IDE — verify installation

Open the IDE, navigate to a project, and check:
- Agent switcher panel shows all 14 agents: `supervisor`, `designer`, `planner`, `developer`, `simplifier`, `reviewer`, `tester`, `debugger`, `researcher`, `documenter`, `council-master`, `councillor-a`, `councillor-b`, `councillor-c` (plus `dart-developer` when Dart tooling is enabled)
- Settings → MCP Servers shows `context7`, `git`, and `github-grep` as connected (plus `dart` when Dart tooling is enabled)

### Kiro CLI — verify installation

```bash
# List available agents
kiro-cli agent list

# Check MCP server status
kiro-cli mcp list

# Quick smoke test — launch the supervisor agent (v3 engine) and describe a task in the TUI
kiro-cli --v3 --agent supervisor
```

---

## Project Setup

The installer puts agents and global steering docs into `~/.kiro`. To get hooks and steering docs active inside a specific project, copy them into the project's `.kiro/` directory:

```bash
mkdir -p /path/to/your/project/.kiro
cp -r ~/.kiro-src/{steering,hooks,settings} /path/to/your/project/.kiro/
```

Then add a project-specific `code-style.md` to `.kiro/steering/` defining the conventions for that codebase. After copying, restart Kiro or reopen the project to activate the hooks.

---

## Configuration

### Enabling/Disabling Hooks

Edit any `.kiro.hook` file and toggle the `enabled` field:

```json
{
  "enabled": false,
  "name": "Hook Name"
}
```

### Per-Project Steering Documents

Create additional documents in the project's `.kiro/steering/`:

```markdown
---
title: Code Style
inclusion: always
---

# Code Style
Define formatting, naming, and structural conventions specific to this project.
```

### Per-Project MCP Servers

For project-specific MCP servers (e.g. AWS), create `.kiro/settings/mcp.json` in the project root.

To point `aws-mcp` at a different AWS account, override `AWS_PROFILE` in the project's `.kiro/settings/mcp.json`:

```json
{
  "mcpServers": {
    "aws-mcp": {
      "command": "uvx",
      "args": ["mcp-proxy-for-aws@latest", "https://aws-mcp.us-east-1.api.aws/mcp", "--metadata", "INSTALL_SOURCE=aws-cli"],
      "env": {
        "AWS_PROFILE": "my-project-account-admin",
        "AWS_REGION": "us-east-1",
        "FASTMCP_LOG_LEVEL": "ERROR"
      },
      "timeout": 100000,
      "transport": "stdio",
      "disabled": false,
      "autoApprove": []
    }
  }
}
```

---

## Zoho Projects Integration

The `project-manager` agent logs git commits as time entries in Zoho Projects and keeps task statuses in sync. It requires a one-time OAuth 2.0 setup.

### How it works

After a developer pushes a feature branch, the supervisor offers to call `project-manager`. You can also trigger it any time by asking to "log time" or "sync Zoho tasks". The agent will:

1. Ask you which Zoho tasks the commits relate to
2. Analyse the commits and propose time estimates
3. Wait for your confirmation before writing anything
4. Set matched tasks to **In Progress** and POST the approved time logs

### First-time setup

**Step 1 — Create a self-client in the Zoho API Console**

1. Go to [https://api-console.zoho.com](https://api-console.zoho.com)
2. Click **Add Client** → choose **Self Client**
3. Note your **Client ID** and **Client Secret**

**Step 2 — Generate an authorisation code**

In the Self Client panel, request a code with these scopes:

```
ZohoProjects.portals.READ,ZohoProjects.projects.READ,ZohoProjects.tasks.ALL,ZohoProjects.timesheets.ALL
```

Set duration to **10 minutes** and generate the code.

**Step 3 — Exchange the code for tokens**

```bash
curl -X POST https://accounts.zoho.com/oauth/v2/token \
  -d "grant_type=authorization_code" \
  -d "client_id=<YOUR_CLIENT_ID>" \
  -d "client_secret=<YOUR_CLIENT_SECRET>" \
  -d "redirect_uri=https://api-console.zoho.com/" \
  -d "code=<YOUR_AUTH_CODE>"
```

The response contains an `access_token` (short-lived) and a `refresh_token` (persistent). Keep the refresh token safe — it does not expire unless revoked.

**Step 4 — Set environment variables**

> **Using the installer?** If you enabled Zoho integration when running `install.sh`, the installer already prompted for these values and injected them directly into the `zoho` MCP server env block in `~/.kiro/settings/mcp.json`. The shell-RC export step below is optional in that case — the credentials are already wired into the local config. You only need to set the shell variables if you want them available to other tools outside Kiro, or if you ran the installer before enabling Zoho and need to add them manually.

macOS / Linux — add to `~/.zshrc` or `~/.bashrc`:

```bash
export ZOHO_CLIENT_ID="..."
export ZOHO_CLIENT_SECRET="..."
export ZOHO_REFRESH_TOKEN="..."
```

Windows — add as User Environment Variables (search **Edit the system environment variables** in the Start menu), or in PowerShell:

```powershell
[System.Environment]::SetEnvironmentVariable("ZOHO_CLIENT_ID",     "<value>", "User")
[System.Environment]::SetEnvironmentVariable("ZOHO_CLIENT_SECRET",  "<value>", "User")
[System.Environment]::SetEnvironmentVariable("ZOHO_REFRESH_TOKEN",  "<value>", "User")
```

Once set, the `project-manager` agent handles token refresh automatically — the access token is renewed silently on each run.

### Multi-organisation accounts

If your Zoho account belongs to more than one organisation (portal), the agent lists all available portals on first run and asks you to pick the right one. The choice is persisted for the session in `.workbench/<task-name>/zoho-context.json`.

### Triggering manually

```bash
# CLI — launch the project-manager agent, then describe the branch/commit range
kiro-cli --v3 --agent project-manager
#   e.g. then type: "Log commits on feat/my-feature"
```

In the IDE, select `project-manager` in the agent panel and describe the branch or commit range.

---

## Technology Support

- **Languages**: TypeScript, JavaScript, Python
- **Frameworks**: React, CDK, Docker
- **Tools**: Git, npm/yarn, pytest, ESLint, Prettier
- **Cloud**: AWS (CLI, CDK, services), Azure (optional)
- **APIs**: OpenAPI/Swagger, GraphQL
- **Testing**: Jest, pytest, coverage analysis

---

## Security & Compliance

Built-in practices aligned with ISO 27001 and POPIA:

- Dependency vulnerability scanning
- Environment file validation (no secrets in code)
- Docker security best practices
- AWS security patterns
- POPIA data scan hook
- Audit logging hook
- MCP server security configurations

---

## Contributing

1. Create a branch: `git checkout -b feat/your-improvement`
2. Edit the relevant `.md` files in `agents/`, `steering/`, or `skills/`
3. Re-run `install.sh` to regenerate JSON configs and verify everything installs cleanly
4. Submit a pull request with a description of what changed and why

> Agent prompts live in `agents/*.md`. JSON configs are generated at install time — never edit the JSON directly.

---

## License

MIT License — feel free to use and modify for your own projects.

---

## Support

- **Issues**: Report bugs or request features via GitHub Issues
- **Discussions**: Share customisations and ask questions

---

## Using These Agents in Claude Code

This repository includes a parallel Claude Code layer alongside the Kiro configuration. No Kiro files were modified — both toolchains coexist.

### Installing Claude Code

Install the Claude Code CLI before copying the config layer into your project.

```bash
# npm (all platforms)
npm install -g @anthropic-ai/claude-code

# Native installer — macOS / Linux
curl -fsSL https://claude.ai/install.sh | bash

# Windows (PowerShell)
irm https://claude.ai/install.ps1 | iex
```

Then run `claude` to start. Authentication happens on first run — you will be prompted to sign in with an Anthropic account (Claude subscription or API key).

For full setup details see the [official docs](https://docs.anthropic.com/en/docs/claude-code/setup).

### `.claude/` Layout

```
.claude/
├── agents/               # 14 sub-agent definitions (YAML frontmatter + prompt)
│   ├── supervisor.md
│   ├── designer.md
│   ├── planner.md
│   ├── developer.md
│   ├── dart-developer.md
│   ├── simplifier.md
│   ├── reviewer.md
│   ├── tester.md
│   ├── debugger.md
│   ├── researcher.md
│   ├── council-master.md
│   ├── councillor-a.md
│   ├── councillor-b.md
│   └── councillor-c.md
├── rules/                # 12 rule files (Kiro steering docs → Claude Code rules)
│   ├── aws-cli-best-practices.md
│   ├── cdk-best-practices.md
│   ├── development-standards.md
│   ├── docker-best-practices.md   ← paths scoped to Dockerfile* / docker-compose*
│   ├── git-best-practices.md
│   ├── mcp-best-practices.md
│   ├── python-best-practices.md   ← paths scoped to **/*.py
│   ├── react-best-practices.md    ← paths scoped to **/*.tsx / **/*.jsx
│   ├── security-best-practices.md
│   ├── testing-best-practices.md
│   ├── typescript-best-practices.md
│   └── workbench-protocol.md
├── skills/cartography/
│   ├── SKILL.md          # Adapted cartography skill
│   └── scripts/
│       └── cartographer.py
└── settings.json         # Hooks + permissions
CLAUDE.md                 # Root context file (loaded into every session)
.mcp.json                 # MCP server configuration
```

### How Auto-Routing Differs from the Kiro Supervisor Pipeline

**Kiro CLI** enforces a hard pipeline. Every request must go through `supervisor`, which calls agents in a fixed sequence. The user cannot bypass this.

**Claude Code** auto-routes to sub-agents based on their `description` fields. If your request matches a specialist agent's description well enough, Claude Code may invoke that agent directly — without going through supervisor.

**Practical difference**:
- In Kiro: `supervisor` always runs first, coordinates every wave, and presents results.
- In Claude Code: Simple requests may go directly to `developer` or `researcher`. Complex multi-wave tasks benefit from explicitly invoking `supervisor` first.

**Recommendation**: For any non-trivial task, start with: `@supervisor Build me [feature]`. The supervisor will run discovery, call designer, get plan confirmation, and orchestrate waves exactly as described in the pipeline. For standalone lookups or quick fixes, calling a specialist directly is fine.

**Spec front-end divergence (v3)**: Claude Code has **no native `/spec` feature**. Where the Kiro CLI v3 native path retires `designer`/`planner` in favour of `/spec`-authored `.kiro/specs/<name>/{requirements,design,tasks}.md`, the Claude Code layer **keeps `designer` + `planner` and the `.workbench/<name>/{spec.md,task.md}` artifacts unchanged** — they are the front of the Claude Code pipeline. Do not attempt to create `.kiro/specs/` in Claude Code; it has no runtime that manages them. The two layers intentionally diverge at the front half and converge at the shared `developer → simplifier → reviewer → tester` back half over `.workbench/`.

### Install for a Project

Copy the Claude Code layer into your project:

```bash
# Clone this repo first if you haven't
git clone git@github.com:Fuse-IT-South/kiro_base.git ~/.kiro-src

# Copy the Claude Code layer into your project
cp -r ~/.kiro-src/.claude /path/to/your/project/
cp ~/.kiro-src/CLAUDE.md /path/to/your/project/
cp ~/.kiro-src/.mcp.json /path/to/your/project/
```

### Install Globally (all Claude Code projects)

To make the agents and rules available across all your Claude Code projects:

```bash
mkdir -p ~/.claude/agents ~/.claude/rules ~/.claude/skills/cartography/scripts

# Agents
cp ~/.kiro-src/.claude/agents/* ~/.claude/agents/

# Rules
cp ~/.kiro-src/.claude/rules/* ~/.claude/rules/

# Skill
cp ~/.kiro-src/.claude/skills/cartography/SKILL.md ~/.claude/skills/cartography/
cp ~/.kiro-src/.claude/skills/cartography/scripts/cartographer.py ~/.claude/skills/cartography/scripts/

# MCP servers (merge with existing ~/.claude/mcp.json if it exists)
cp ~/.kiro-src/.mcp.json ~/.claude/mcp.json
```

> **Note**: Global agents in `~/.claude/agents/` are available in all projects. Project-level `.claude/agents/` take precedence for name conflicts.

### MCP Server Requirements

`.mcp.json` uses `uvx` to run MCP servers. Install `uv` first:

```bash
# macOS
brew install uv

# Or via pip
pip install uv
```

Servers download automatically on first use — no separate install step needed.

### Model Mapping

| Kiro model label | Claude Code model |
|---|---|
| Sonnet | `claude-sonnet` |
| Opus | `claude-opus` |
| Haiku | `claude-haiku` |

Supervisor, planner, developer, dart-developer, simplifier, tester, and researcher use `claude-sonnet`. Designer, reviewer, debugger, council-master, councillor-a, councillor-b, and councillor-c use `claude-opus`. Documenter and project-manager use `claude-haiku`.

