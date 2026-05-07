# Fuse IT Kiro Base

A production-ready configuration repository for Kiro — steering documents, hooks, and AI agents that enforce Fuse IT's development standards and power the agentic development workflow.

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

Use this if you prefer to inspect the script before running it.

```bash
# Authenticate once if you haven't already
gh auth login

# Clone to ~/.kiro-src
gh repo clone Fuse-IT-South/kiro_base ~/.kiro-src

# Run the installer
bash ~/.kiro-src/install.sh
```

### Option 3 — Clone with Git, then run

Use whichever URL matches how you authenticate with GitHub (HTTPS, SSH, or a personal access token).

```bash
# HTTPS (works if gh is authenticated, or with a personal access token)
git clone https://github.com/Fuse-IT-South/kiro_base.git ~/.kiro-src

# SSH
git clone git@github.com:Fuse-IT-South/kiro_base.git ~/.kiro-src

# Then run the installer
bash ~/.kiro-src/install.sh
```

### Updating or reconfiguring

```bash
bash ~/.kiro-src/install.sh
```

---

## Windows (PowerShell)

The Windows installer is `install.ps1` and works the same way as the bash version. Run PowerShell as your normal user — no administrator privileges required.

### Option 1 — GitHub CLI one-liner (easiest)

```powershell
# Authenticate once if you haven't already
gh auth login

# Fetch the script and run it
$tmp = "$env:TEMP\kiro-install.ps1"
gh api repos/Fuse-IT-South/kiro_base/contents/install.ps1 `
  -H "Accept: application/vnd.github.raw" | Out-File $tmp -Encoding utf8
& $tmp
```

### Option 2 — Clone with GitHub CLI, then run

```powershell
# Authenticate once if you haven't already
gh auth login

# Clone to $HOME\.kiro-src
gh repo clone Fuse-IT-South/kiro_base "$HOME\.kiro-src"

# Run the installer
& "$HOME\.kiro-src\install.ps1"
```

### Option 3 — Clone with Git, then run

Use whichever URL matches how you authenticate with GitHub.

```powershell
# HTTPS (works if gh is authenticated, or with a personal access token)
git clone https://github.com/Fuse-IT-South/kiro_base.git "$HOME\.kiro-src"

# SSH
git clone git@github.com:Fuse-IT-South/kiro_base.git "$HOME\.kiro-src"

# Then run the installer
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
- Check that Git, Node.js ≥ 20, and `jq` are installed
- Ask how you want to run Node.js MCP servers (npx / npm / Docker / Podman)
- Ask how you want to run Python MCP servers (uvx / Docker / Podman)
- Ask which optional components to enable (AWS, Azure, Figma, council agents)
- Prompt for API keys (Exa, Figma) and store them in your shell profile
- Install steering documents, hooks, skills, and agent definitions to `~/.kiro/`

Idempotent — safe to re-run to update or reconfigure.

---

## 📦 What's Included

### 🤖 AI Agents (`agents/`)

Custom Kiro CLI agents installed to `~/.kiro/agents/`. Use them with:

```bash
kiro agent run <agent-name> "your prompt"
```

| Agent | Purpose |
|---|---|
| `product-designer` | Discovery → spec → implementation pipeline. Primary entry point for new features. |
| `spec-designer` | Software architect. Produces comprehensive design specs in `.workbench/`. |
| `implementer` | Executes implementation tasks from a spec, following `.workbench/` design docs. |
| `research` | Deep research on technologies, libraries, and patterns. |
| `councillor-a` | Architectural / security perspective (Opus). Council participant. |
| `councillor-b` | Pragmatist / developer experience perspective (Sonnet). Council participant. |
| `councillor-c` | Devil's advocate / failure modes perspective (Opus). Council participant. |
| `council-master` | Orchestrates the three councillors for high-stakes decisions, saves consensus to `.plan/`. |

> **Council agents** are optional — the installer asks whether to enable them. They are invoked automatically by `spec-designer` and `product-designer` when a difficult architectural decision is encountered.

### 🎯 Steering Documents (`steering/`)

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

### 🔄 Hooks (`hooks/`)

#### Fuse IT Workflow Hooks
> **Note:** Git hooks require the GitHub repo name to be set in [`.kiro/settings/github_config.md`](.kiro/settings/github_config.md).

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

## ⚠️ After Installation

- **Steering documents** become active immediately — no restart needed
- **Hooks** require restarting Kiro or reopening the project to activate
- **Agents** are available immediately via `kiro agent run <name>`

```bash
# Verify agents are installed
kiro agent list

# Test with a quick prompt
kiro agent run spec-designer "List the agents available to me"
```

### Adding hooks and steering to a project

The installer puts agents and steering docs into `~/.kiro` (global). To also get the hooks and steering docs active inside a specific project, copy them into the project's `.kiro/` directory:

```bash
mkdir -p /path/to/your/project/.kiro
cp -r ~/.kiro-src/{steering,hooks,settings} /path/to/your/project/.kiro/
```

After copying, restart Kiro or reopen the project to activate the hooks.

---

## ⚙️ Configuration

### Enabling/Disabling Hooks

Edit any `.kiro.hook` file and toggle the `enabled` field:

```json
{
  "enabled": false,
  "name": "Hook Name"
}
```

### Customising File Patterns

Modify the `patterns` array in hook files:

```json
{
  "when": {
    "type": "fileEdited",
    "patterns": ["src/**/*.ts", "lib/**/*.js"]
  }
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

## 🛠️ Technology Support

- **Languages**: TypeScript, JavaScript, Python
- **Frameworks**: React, CDK, Docker
- **Tools**: Git, npm/yarn, pytest, ESLint, Prettier
- **Cloud**: AWS (CLI, CDK, services), Azure (optional)
- **APIs**: OpenAPI/Swagger, GraphQL
- **Testing**: Jest, pytest, coverage analysis

---

## 🔒 Security & Compliance

Built-in practices aligned with ISO 27001 and POPIA:

- Dependency vulnerability scanning
- Environment file validation (no secrets in code)
- Docker security best practices
- AWS security patterns
- POPIA data scan hook
- Audit logging hook
- MCP server security configurations

---

## 🤝 Contributing

1. Create a branch: `git checkout -b feat/your-improvement`
2. Make your changes
3. Update relevant steering docs or agent prompts
4. Submit a pull request with a description of what changed and why

---

## 📄 License

MIT License — feel free to use and modify for your own projects.

---

## 🙋 Support

- **Issues**: Report bugs or request features via GitHub Issues
- **Discussions**: Share customisations and ask questions
