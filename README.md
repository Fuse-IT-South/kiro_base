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
- Install steering documents, hooks, skills, and agent definitions to `~/.kiro/`

Idempotent — safe to re-run to update or reconfigure.

---

## Kiro IDE vs Kiro CLI — Choose Based on Preference

Both Kiro IDE and Kiro CLI share the **same `~/.kiro` configuration** — the same agents, steering documents, MCP servers, and hooks are active in both. The choice between them is purely about how you prefer to work, not about the tasks you can perform.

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

A terminal-based agent runner. Best for developers who prefer:
- Working entirely in the terminal
- Scripted workflows and CI/CD pipelines
- Subagents and parallel task execution (the CLI supports these; the IDE does not)
- Headless mode (`kiro --no-interactive`) for automation

Install:

```bash
# macOS / Linux
curl -fsSL https://kiro.dev/install.sh | sh
kiro login

# Windows (PowerShell)
powershell -ExecutionPolicy ByPass -c "irm https://kiro.dev/install.ps1 | iex"
kiro login
```

---

## CLI Workflow — How Agents Connect

In the CLI, **`supervisor` is the single entry point for all work.** You never call `planner`, `developer`, or any other agent directly — the supervisor classifies your request and routes it through the appropriate pipeline automatically.

```bash
# Start any task — supervisor handles the rest
kiro agent run supervisor "Build a REST API endpoint for user registration"

# supervisor routes automatically based on request type:
# New feature  → designer → planner → developer → reviewer → tester
# Quick change → designer (updates spec) → planner → developer → reviewer
# Bug          → debugger → developer → reviewer
# Research     → researcher
# Hard decision → council-master (calls councillor-a, -b, -c in parallel)

# All outputs land in .workbench/rest-api-endpoint/
# No further commands needed — supervisor orchestrates the full pipeline
```

### Request Classification

| What you say | What supervisor does |
|---|---|
| "Build me...", "I want...", new feature | Discovery → designer → planner → developer → reviewer → tester |
| "Also add...", "Update it to...", "Quickly add..." | designer updates spec → planner → developer → reviewer |
| Clear task with spec already in `.workbench/` | planner → developer → reviewer → tester |
| "Not working", "bug", error message | debugger → developer → reviewer |
| "How does", "what is", research question | researcher |
| "Should we use X or Y", architectural trade-off | council-master |

### Useful CLI Commands

```bash
# List available agents
kiro agent list

# Start the full pipeline
kiro agent run supervisor "Describe your task here"

# Run a specific agent directly (only for targeted use, not normal workflow)
kiro agent run debugger "The login endpoint returns 500 when email contains a +"

# Headless / CI mode
kiro --no-interactive agent run supervisor "Generate migration scripts"

# Monitor parallel subagent progress
# Press Ctrl+G while a task is running to open the crew monitor
```

---

## What's Included

### AI Agents (`agents/`)

15 specialist agents installed to `~/.kiro/agents/` (16 when Dart tooling is enabled). Agent prompts live in `.md` files; JSON configs are generated at install time and reference those files — so editing a `.md` and re-running `install.sh` is all you need to update an agent.

#### Supervisor

| Agent | Model | Purpose |
|---|---|---|
| `supervisor` | Sonnet | Single entry point. Classifies requests, derives a kebab-case task name, routes to the correct pipeline, and orchestrates specialists. Never writes code, specs, or research itself. |

#### Core Pipeline Agents

| Agent | Model | Purpose |
|---|---|---|
| `designer` | Sonnet | Software architect. Produces and maintains design specs in `.workbench/<task>/spec.md`. |
| `planner` | Sonnet | Maps the codebase and produces a wave-based execution plan in `.workbench/<task>/task.md`. |
| `developer` | Sonnet | Writes and edits code. Always creates a feature branch; commits after each logical unit of work. |
| `dart-developer` | Sonnet | Dart/Flutter specialist (optional — installed only with Dart tooling). Same workflow as `developer`, plus the Dart MCP server for analysis, testing, pub.dev search, and running apps. |
| `simplifier` | Sonnet | Refines recently changed code for clarity and maintainability without changing behaviour. Uses the git MCP server to scope changes; writes `.workbench/<task>/simplifier-notes.md`. Runs before the reviewer. |
| `reviewer` | Sonnet | Code review against Fuse IT standards. Pass 1 simplifies; Pass 2 checks correctness, security, and architecture. |
| `tester` | Sonnet | Writes and runs tests. Reports coverage to `.workbench/<task>/test-results.md`. |
| `debugger` | Sonnet | Root cause analysis and targeted fixes. Writes `feedback-investigation.md`. |
| `researcher` | Sonnet | Web research, documentation lookup, and dependency guidance. |
| `documenter` | Sonnet | Incremental documentation. Reads implementation after each task and writes/updates domain docs in `docs/`. Reports to `.workbench/<task>/doc-notes.md`. |

#### Project Management

| Agent | Model | Purpose |
|---|---|---|
| `project-manager` | Sonnet | Zoho Projects specialist. Reconciles git commits with task tracking and time logs. Triggered after a feature branch push or on demand. |

#### Council Pipeline

| Agent | Model | Purpose |
|---|---|---|
| `councillor-a` | Opus | Architecture and security perspective. |
| `councillor-b` | Opus | Pragmatist — developer experience, ecosystem health, cost, incremental delivery. |
| `councillor-c` | Opus | Devil's advocate — failure modes, threat models, unvalidated assumptions. |
| `council-master` | Opus | Orchestrates all three councillors in parallel and synthesises a single recommendation. |

---

### Inter-Agent Communication (`.workbench/`)

All agents communicate through a shared `.workbench/<task-name>/` directory in your project. See `steering/workbench-protocol.md` for the full spec.

| File | Written by | Read by |
|---|---|---|
| `spec.md` | designer | planner, developer |
| `task.md` | planner | developer, reviewer, tester |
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
| `azure` | Local (Node.js) | Azure SDK and documentation — optional |
| `figma` | Local (Node.js) | Figma design file access — optional |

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
kiro agent list

# Check MCP server status
kiro mcp list

# Quick smoke test
kiro agent run supervisor "What agents are available and what can I build?"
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
# CLI
kiro agent run project-manager "Log commits on feat/my-feature"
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
