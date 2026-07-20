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
