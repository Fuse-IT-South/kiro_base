## Developer Notes — Register aws-api MCP server and wire into developer/dart-developer agents

### Files Created
- `.workbench/aws-mcp-tooling/dev-notes.md` — this file

### Files Modified
- `install.sh` — four edits (see below)
- `.mcp.json` — added `aws-api` server entry
- `settings/mcp.json` — added `aws-api` server entry with `disabled: false` and `autoApprove: []`
- `README.md` — added `aws-api` row to MCP Servers table

### Key Decisions

**EDIT 1 — install.sh MCP block**: Added `aws-api` server entry inside the existing `if [[ "$ENABLE_AWS" == true ]]` block, immediately after the `aws-docs` entry. Both are guarded by the same flag since neither server should be registered unless the user opted into AWS tooling.

**EDIT 2 — install.sh AWS_AGENT_TOOL variable**: Defined `AWS_AGENT_TOOL` immediately after `AGENT_COUNT=0`. The variable is empty string when AWS is disabled and `',"@aws-api"'` when enabled. Placed before all agent generation calls so it is always in scope, including inside the `ENABLE_DART` block.

**EDIT 3 & 4 — install.sh tool arrays**: Used the same single-quote/double-quote interleaving pattern already present in the file for other shell variable interpolations (e.g. the `agentSpawn` hook command). This produces:
- AWS disabled: `[..."@context7"]` — valid JSON
- AWS enabled: `[..."@context7","@aws-api"]` — valid JSON

Both variants confirmed valid via `jq empty`.

**EDIT 5 — .mcp.json**: Added `aws-api` after `aws-docs`, matching existing style (no `disabled`/`autoApprove` fields in this file). Added trailing comma to `aws-docs` block.

**EDIT 6 — settings/mcp.json**: Added `aws-api` after `aws-docs`, matching this file's fuller style (`disabled: false`, `autoApprove: []`). `autoApprove` is intentionally empty — AWS API calls can be destructive (create/delete resources) and every call must prompt the user.

**EDIT 7 — README.md**: Added row for `aws-api` in the MCP Servers table. Note: the existing `aws-docs` row says "Local (Node.js)" which appears to be a pre-existing documentation inaccuracy (it is actually a Python/uvx package). This was left untouched as it is out of scope for this task.

**Claude Code `.claude/agents/*.md` NOT modified**: These agent files inherit all tools from the Claude Code runtime environment. Adding the server to `.mcp.json` is sufficient — no per-agent allowlist edits are needed in that layer.

### Package Verification
`awslabs.aws-api-mcp-server` is a confirmed, real PyPI package:
- URL: https://pypi.org/project/awslabs.aws-api-mcp-server/
- Publisher: AWS Labs (official)
- Description: "enables AI assistants to interact with AWS services and resources through AWS CLI commands"
- Verified via web search — package exists and is actively maintained.

### Library Docs Consulted (Context7)
None — this task is pure configuration (shell script + JSON + Markdown). No third-party library APIs were called.

### Build & Test Results

```
bash -n install.sh   → install.sh syntax OK
jq empty .mcp.json   → .mcp.json valid
jq empty settings/mcp.json → settings/mcp.json valid
```

Quoting sanity check (developer agent, both AWS states):
```
AWS disabled: ["fs_read","fs_write","shell","grep","glob","code","web_search","web_fetch","@context7"]  → valid JSON
AWS enabled:  ["fs_read","fs_write","shell","grep","glob","code","web_search","web_fetch","@context7","@aws-api"]  → valid JSON
```

Quoting sanity check (dart-developer agent, both AWS states):
```
Dart, AWS disabled: ["fs_read","fs_write","shell","grep","glob","code","web_search","web_fetch","@dart","@context7"]  → valid JSON
Dart, AWS enabled:  ["fs_read","fs_write","shell","grep","glob","code","web_search","web_fetch","@dart","@context7","@aws-api"]  → valid JSON
```

### Open Issues
- The `aws-docs` row in README.md MCP table incorrectly says "Local (Node.js)" — it is a Python/uvx package. Flagged but left untouched (out of scope).
- `install.sh` was NOT run (it writes to `~/.kiro`). Full integration can only be verified by running it in a dev environment.

---

## Developer Notes — Replace aws-api with aws-mcp (mcp-proxy-for-aws) + SSO profile prompt

### Files Modified
- `install.sh` — four changes (see below)
- `.mcp.json` — replaced `aws-api` server with `aws-mcp`
- `settings/mcp.json` — replaced `aws-api` server with `aws-mcp`
- `README.md` — updated MCP table row, installer bullet list, added per-project override example

### Key Decisions

**EDIT 1 — install.sh AWS SSO profile prompt**: Added at the end of the `if [[ "$ENABLE_AWS" == true ]]` block in the "API Keys & Credentials" section, after the existing AWS CLI check. Sets `AWS_SSO_PROFILE` (defaulting to `"default"` if blank) and `AWS_REGION="us-east-1"`. These variables are in scope for the MCP generation section that follows.

**EDIT 2 — install.sh aws-mcp MCP entry**: Removed the `generate_server_entry "aws-api"` line and replaced with a direct `printf`-based entry. `generate_server_entry` cannot express `timeout`, `transport`, or the custom `args` array (URL + metadata), so a bespoke printf is required. The printf interpolates `$AWS_SSO_PROFILE` and `$AWS_REGION` at install time. The emitted entry has 4-space indent matching all other entries; no trailing comma (the join loop adds commas between entries).

**EDIT 3 — install.sh AWS_AGENT_TOOL**: Changed the comment and the enabled value from `',"@aws-api"'` to `',"@aws-mcp"'`. The developer and dart-developer tool array lines already interpolate `${AWS_AGENT_TOOL}` — no changes needed there.

**EDIT 4 — .mcp.json**: Replaced `aws-api` block with `aws-mcp` using the exact user-provided shape (no `disabled`/`autoApprove` fields, matching this file's style). Placeholder profile `"default"` used since this file is committed.

**EDIT 5 — settings/mcp.json**: Replaced `aws-api` block with `aws-mcp` using the fuller style (`disabled: false`, `autoApprove: []`). Same placeholder profile.

**EDIT 6 — README.md**:
- MCP Servers table: replaced `aws-api` row with `aws-mcp` row using correct package name and description
- Installer bullet list: added SSO profile prompt bullet after Figma token bullet
- Per-Project MCP Servers section: added full `aws-mcp` override example showing how to point at a project-specific account

### Library Docs Consulted (Context7)
None — pure configuration (shell script + JSON + Markdown).

### Build & Test Results

```
bash -n install.sh                → PASS: install.sh syntax OK
jq empty .mcp.json                → PASS: .mcp.json valid
jq empty settings/mcp.json        → PASS: settings/mcp.json valid

printf simulation (AWS_SSO_PROFILE=hollard-admin-048, AWS_REGION=us-east-1):
    "aws-mcp": {
      "command": "uvx",
      "args": ["mcp-proxy-for-aws@latest", "https://aws-mcp.us-east-1.api.aws/mcp", "--metadata", "INSTALL_SOURCE=aws-cli"],
      "env": {
        "AWS_PROFILE": "hollard-admin-048",
        "AWS_REGION": "us-east-1",
        "FASTMCP_LOG_LEVEL": "ERROR"
      },
      "timeout": 100000,
      "transport": "stdio",
      "disabled": false,
      "autoApprove": []
    }
→ PASS: printf output wrapped as {"mcpServers":{...}} passes jq empty

grep -n 'aws-api' install.sh .mcp.json settings/mcp.json README.md
→ PASS: no aws-api references found in any file
```

Commits on branch `feat/aws-mcp-tooling`:
- `fix(install): replace aws-api with aws-mcp (mcp-proxy-for-aws)`
- `fix(config): replace aws-api server with aws-mcp in mcp config files`
- `docs: update README for aws-mcp server and SSO profile prompt`

### Open Issues
- The `aws-docs` row in README.md MCP table still says "Local (Node.js)" — it is a Python/uvx package. Pre-existing inaccuracy, out of scope for this task.
- `install.sh` was NOT run (it writes to `~/.kiro`). Full integration verified by syntax check and JSON simulation only.

## Merge Notes — bring project-manager agent from main (2026-07-20)

### Merge Result
**Merge commit** — no conflicts. Git's 3-way merge resolved all changes automatically.

- Merge commit: `6040c4e merge: bring project-manager agent from main into feat/aws-mcp-tooling`
- Source: `kiro_base/main` (remote named `kiro_base`, not `origin`)
- Strategy: `ort` (no-ff merge)

### What arrived from main
- `agents/project-manager.md` — Zoho Projects specialist agent (267 lines)
- `agents/documenter.md` — incremental documentation agent
- `agents/supervisor.md` — updated with project-manager routing
- `skills/sync-specs/SKILL.md` — sync specs skill
- `install.sh` — project-manager agent generation block added
- `install.ps1` — Windows installer updates
- `steering/workbench-protocol.md` — minor update
- `README.md` — project-manager rows/sections added

### aws-mcp changes verified surviving
- `install.sh`: SSO profile prompt, `aws-mcp` MCP_ENTRIES block, `AWS_AGENT_TOOL` variable, `@aws-mcp` wiring ✅
- `.mcp.json`: `aws-mcp` server entry intact ✅
- `settings/mcp.json`: `aws-mcp` server entry intact ✅
- `README.md`: aws-mcp table row and per-project override example intact ✅

### Verification
- `bash -n install.sh` — OK ✅
- `jq empty .mcp.json` — OK ✅
- `jq empty settings/mcp.json` — OK ✅
- `agents/project-manager.md` present in working tree ✅
- `git status` clean ✅

## Developer Notes — Wire Zoho Projects MCP server into installer and project-manager agent

### Files Modified
- `install.sh` — five edits (see below)
- `.mcp.json` — added `zoho` server with placeholder credentials
- `settings/mcp.json` — added `zoho` server with placeholder credentials
- `README.md` — three edits (MCP table row, installer bullet, Zoho section installer note)

### Key Decisions

**EDIT 1 — install.sh ENABLE_ZOHO flag**: Added `ENABLE_ZOHO=false` alongside the other `ENABLE_*` flags, and appended the `prompt_yesno` call for Zoho after the Dart prompt.

**EDIT 2 — install.sh credential prompts**: Added a Zoho Projects block in the "API Keys & Credentials" section, immediately after the AWS block's closing `fi`. Uses `read -rsp` (silent mode) for `ZOHO_CLIENT_SECRET` and `ZOHO_REFRESH_TOKEN` so they are not echoed to the terminal. All four variables (`ZOHO_MCP_PATH`, `ZOHO_CLIENT_ID`, `ZOHO_CLIENT_SECRET`, `ZOHO_REFRESH_TOKEN`) default to placeholder strings if the user presses enter without typing. Variables are in scope for the MCP generation section that follows.

**EDIT 3 — install.sh zoho MCP_ENTRIES block**: Inserted after the Figma block, before Dart. Used the same single-quoted `printf` style as the existing `aws-mcp` entry — interpolating `$ZOHO_MCP_PATH`, `$ZOHO_CLIENT_ID`, `$ZOHO_CLIENT_SECRET`, `$ZOHO_REFRESH_TOKEN` at install time into the generated LOCAL config only. `autoApprove` is intentionally empty: writing time logs and changing task statuses are sensitive operations that must always prompt.

**EDIT 4 — install.sh ZOHO_AGENT_TOOL variable**: Added immediately after the `AWS_AGENT_TOOL` block. Empty string when Zoho is disabled; `',"@zoho"'` when enabled. Placed before all agent generation calls so it is always in scope.

**EDIT 5 — install.sh project-manager agent tools**: Changed both `tools` and `allowedTools` arrays to use the same single-quote/double-quote interleaving pattern already used in the developer and dart-developer agents for `AWS_AGENT_TOOL`. Produces:
- Zoho disabled: `["fs_read","fs_write","web_fetch","grep","glob"]` — valid JSON
- Zoho enabled: `["fs_read","fs_write","web_fetch","grep","glob","@zoho"]` — valid JSON

**Security**: Real credential values ONLY ever appear in the generated local `~/.kiro/settings/mcp.json` (written to `$MCP_DST`). All committed files (`.mcp.json`, `settings/mcp.json`) contain placeholder strings only.

### Library Docs Consulted (Context7)
None — pure configuration (shell script + JSON + Markdown). No third-party library APIs were called.

### Build & Test Results

```
bash -n install.sh                → PASS: install.sh syntax OK
jq empty .mcp.json                → PASS: .mcp.json valid
jq empty settings/mcp.json        → PASS: settings/mcp.json valid

printf simulation (sample values):
  ZOHO_MCP_PATH="/home/user/zoho-projects-mcp/dist/index.js"
  ZOHO_CLIENT_ID="test-client-id"
  ZOHO_CLIENT_SECRET="test-client-secret"
  ZOHO_REFRESH_TOKEN="test-refresh-token"
  → printf output wrapped as {"mcpServers":{...}} passes jq empty ✅

grep -rn '1000\.' . --include=*.json --include=*.sh
  → PASS: no real-secret-looking strings in committed files ✅
```

### Open Issues
- `install.sh` was NOT run (it writes to `~/.kiro`). Full integration can only be verified in a real dev environment.
- The Zoho MCP server is a locally-built Node project (`/path/to/zoho-projects-mcp`). Users must build it themselves before running the installer; the README Zoho Integration section explains the OAuth setup but not the server build step.

## Developer Notes — Add KIRO_LOCAL_INSTALL local install mode to install.sh

### Files Modified
- `install.sh` — Three additive changes; default (non-local) execution path is byte-for-byte unchanged in behaviour.
- `README.md` — Added "Testing local changes" subsection under macOS/Linux install options.

### Files Created
- `.workbench/aws-mcp-tooling/dev-notes.md` — this file.

### Key Decisions

**EDIT 1 — REPO_SRC override (line ~44):**
Placed immediately after the `REPO_SRC` assignment so that every subsequent reference to `REPO_SRC` in the script automatically resolves to the current checkout when `KIRO_LOCAL_INSTALL=1`. Uses `dirname "${BASH_SOURCE[0]}"` rather than `$0` or `pwd` so it works correctly when sourced or piped through `bash -s`.

**EDIT 2 — Three-way if/elif/else/fi clone block:**
Prepended a local-mode branch (`if [[ -n "${KIRO_LOCAL_INSTALL:-}" ]]`) in front of the existing `if [[ -d "${REPO_SRC}/.git" ]]` check, converting it to `elif`. The existing pull/reset body and the `else` clone body are untouched — the linter confirmed no regressions. The warning message includes `${REPO_SRC}` so the developer can confirm they are installing from the expected path.

**EDIT 3 — Re-exec guard skip:**
The re-exec block (`exec bash "${REPO_SRC}/install.sh"`) was designed to pull the freshest version of the script from `~/.kiro-src` after a clone/pull. In local mode there is no clone/pull, so re-exec would either be a no-op or, if the user's shell has a different `REPO_SRC` at that point, could silently switch back to the cached copy. Adding `&& -z "${KIRO_LOCAL_INSTALL:-}"` prevents both scenarios.

**README placement:**
The new subsection sits directly under "Updating or reconfiguring" in the macOS/Linux block — the most natural discovery point for developers iterating on the installer.

### Library Docs Consulted (Context7)
none — no third-party libraries touched; this is pure bash and markdown.

### Build & Test Results
- `bash -n install.sh` → SYNTAX OK (exit 0).
- No tests applicable (installer script, not run during verification per task spec).

### Open Issues
- `install.ps1` (Windows PowerShell installer) does NOT yet have equivalent `KIRO_LOCAL_INSTALL` support. This is a deliberate follow-up: the PowerShell script would need the same three changes adapted for PS syntax (`$env:KIRO_LOCAL_INSTALL`, `$PSScriptRoot`, and the re-exec guard). Track as a follow-up task.
