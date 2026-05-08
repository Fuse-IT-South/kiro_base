# Fuse IT Kiro Base

A production-ready configuration repository for Kiro — steering documents, hooks, skills, and AI agents that enforce Fuse IT's development standards and power the agentic development workflow.

---

## 🚀 Install

This is a private repository, so you need GitHub access before running the installer. The repo is cloned to `~/.kiro-src` (or `$HOME\.kiro-src` on Windows) — the installer then copies the relevant files into `~/.kiro` where Kiro picks them up. Your existing `~/.kiro` is never overwritten directly.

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
- Check that Git, Node.js >= 20, and `jq` are installed (offering to install `jq` if missing)
- Ask how you want to run Node.js MCP servers (npx / npm / Docker / Podman)
- Ask how you want to run Python MCP servers (uvx / Docker / Podman)
- Ask which optional components to enable (AWS, Azure, Figma)
- Let you choose the model for Councillor B (the pragmatist dissenter)
- Prompt for API keys (Exa, Figma) and store them in your shell profile
- Install steering documents, hooks, skills, and agent definitions to `~/.kiro/`
- Enable Exa and github-grep as remote MCP servers (no local runtime required)

Idempotent — safe to re-run to update or reconfigure.

---

## What's Included

### AI Agents (`agents/`)

18 specialist agents installed to `~/.kiro/agents/`. Agent prompts live in `.md` files; JSON configs are generated at install time and reference those files — so editing a `.md` and re-running the installer is all you need to update an agent.

Agents operate across two pipelines:

#### Design Pipeline

| Agent | Model | Purpose |
|---|---|---|
| `product-designer` | Sonnet | Primary entry point. Runs discovery, delegates to spec-designer, then implementer. |
| `spec-designer` | Sonnet | Software architect. Produces design docs and specs in `.workbench/<task>/`. Calls the council for hard decisions. |
| `implementer` | Sonnet | Executes implementation tasks from a completed spec. |

#### Implementation Pipeline

| Agent | Model | Purpose |
|---|---|---|
| `code-supervisor` | Sonnet | Orchestrates the implementation pipeline. Dispatches agents in dependency waves and monitors progress via `.workbench/<task>/`. |
| `explorer` | Sonnet | Deep codebase analysis. Reads, greps, and maps the repository. Writes `exploration-brief.md`. |
| `planner` | Sonnet | Translates exploration output into a concrete, phased implementation plan. |
| `developer` | Sonnet | Writes and edits code. Runs on a git-status hook so it always knows branch state. |
| `simplifier` | Sonnet | Reduces complexity after implementation. Uses Git MCP to compare against the baseline. |
| `tester` | Sonnet | Writes and runs tests. Validates coverage against the plan. |
| `reviewer` | Sonnet | Final code review against Fuse IT standards before the task is closed. |
| `debugger` | Sonnet | Root cause analysis and targeted fixes. |
| `librarian` | Sonnet | Dependency research, version compatibility, and migration guidance. |
| `researcher` | Sonnet | Web research using Exa. Runs searches in isolated Task agents to keep main context clean. |

#### Council Pipeline

| Agent | Model | Purpose |
|---|---|---|
| `councillor-a` | Opus | Architecture and security perspective. |
| `councillor-b` | Configurable* | Pragmatist — developer experience, ecosystem health, cost, incremental delivery. |
| `councillor-c` | Opus | Devil's advocate — failure modes, threat models, unvalidated assumptions. |
| `council-master` | Opus | Orchestrates all three councillors and synthesises a single recommendation. |

> \* Councillor B's model is chosen at install time. Default is `claude-sonnet-4-6`; set it to `claude-opus-4-6` for higher-stakes environments.

---

### Inter-Agent Communication (`.workbench/`)

All agents communicate through a shared `.workbench/<task-name>/` directory. See `steering/workbench-protocol.md` for the full spec. Key files:

| File | Written by | Read by |
|---|---|---|
| `task.md` | code-supervisor | all agents |
| `exploration-brief.md` | explorer | planner, developer |
| `plan.md` | planner | developer, tester, reviewer |
| `dev-notes.md` | developer (append) | reviewer, simplifier |
| `test-results.md` | tester | reviewer, code-supervisor |
| `review.md` | reviewer | code-supervisor |
| `council-brief.md` | spec-designer | councillors |
| `council-synthesis.md` | council-master | spec-designer |

---

### Steering Documents (`steering/`)

Always-active guides that shape every AI interaction:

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

---

### Skills (`skills/`)

Reusable workflows installed to `~/.kiro/skills/`:

| Skill | Purpose |
|---|---|
| `cartography` | Maps unfamiliar repositories into hierarchical `codemap.md` files. Includes `cartographer.py` for initialising and tracking changes. |
| `get-code-context-exa` | Finds authoritative code snippets and docs from GitHub, StackOverflow, and technical docs via Exa. Always runs in isolated Task agents. |

---

### MCP Servers

The installer configures MCP servers based on your chosen runtimes and enabled integrations:

| Server | Type | Purpose |
|---|---|---|
| `context7` | Local (Node.js) | Up-to-date library and framework documentation |
| `exa` | Remote (HTTP) | Web search and code context — requires `EXA_API_KEY` |
| `github-grep` | Remote (HTTP) | Search public GitHub code — no token required |
| `aws-docs` | Local (Node.js) | AWS service documentation — optional |
| `azure` | Local (Node.js) | Azure SDK and documentation — optional |
| `figma` | Local (Node.js) | Figma design file access — optional |

Remote MCP servers (`exa`, `github-grep`) require no local runtime — they connect over HTTP/SSE.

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
- **Agents** are available immediately via `kiro agent run <name>`

```bash
# Verify agents are installed
kiro agent list

# Start the design pipeline on a new feature
kiro agent run product-designer "Build a user notification preference centre"

# Ask the council to evaluate an architectural decision
kiro agent run council-master "Should we use event sourcing for our audit log?"

# Map an unfamiliar codebase
kiro agent run explorer "Cartograph this repository"
```

### Adding hooks and steering to a project

The installer puts agents and steering docs into `~/.kiro` (global). To get the hooks and steering docs active inside a specific project, copy them into the project's `.kiro/` directory:

```bash
mkdir -p /path/to/your/project/.kiro
cp -r ~/.kiro-src/{steering,hooks,settings} /path/to/your/project/.kiro/
```

After copying, restart Kiro or reopen the project to activate the hooks.

---

## Configuration

### Changing Councillor B's Model

Re-run the installer and enter a different model at the prompt. The JSON config is regenerated each time.

### Enabling/Disabling Hooks

Edit any `.kiro.hook` file and toggle the `enabled` field:

```json
{
  "enabled": false,
  "name": "Hook Name"
}
```

### Adding Project-Specific Steering

Create additional documents in `.kiro/steering/`:

```markdown
---
title: Your Team Standards
inclusion: always
---

# Team-Specific Guidelines
```

### Per-Project MCP Servers

For project-specific MCP servers (e.g. AWS), create `.kiro/settings/mcp.json` in the project root.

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

> Agent prompts live in `agents/*.md`. JSON configs are generated at install time and are gitignored — never edit the JSON directly.

---

## License

MIT License — feel free to use and modify for your own projects.

---

## Support

- **Issues**: Report bugs or request features via GitHub Issues
- **Discussions**: Share customisations and ask questions
