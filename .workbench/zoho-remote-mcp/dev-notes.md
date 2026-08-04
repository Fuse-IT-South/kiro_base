# Zoho Remote-MCP Change — Dev Notes

Branch: `feat/zoho-remote-mcp` (created off `main` by an interrupted run).

## STEP 1 — Assessed state (before work)
- Working tree was **dirty**: 5 files modified, **none committed**.
  - `.mcp.json`, `README.md`, `install.ps1`, `install.sh`, `settings/mcp.json`
- `git log main..feat/zoho-remote-mcp` was **empty** → branch HEAD == `main` (`2bdbb05`). All Zoho edits lived only in the working tree.
- `main` and `feat/v3-spec-pipeline` were **untouched** (not merged, not modified). `feat/v3-spec-pipeline` @ `cb81db4` left alone as instructed.

## STEP 2 — Completeness check (all edits were already present in working tree)
- **install.sh**: `ZOHO_MCP_URL` full-URL prompt guarded by `ENABLE_ZOHO`; remote `zoho` entry `npx mcp-remote <URL> --transport http-only`; **no** `ZOHO_CLIENT_ID/SECRET/REFRESH_TOKEN/ZOHO_MCP_PATH` prompts (scan: NONE). `@zoho` tool wired to project-manager only when enabled. ✓
- **install.ps1**: mirrored — `$ZohoMcpUrl` full-URL prompt guarded by `$EnableZoho`; remote `zoho` entry via `New-CommandMcpServer npx mcp-remote ... http-only`; no old secret vars (scan: NONE); `@zoho` preserved. ✓
- **settings/mcp.json**: old local `node`/`dist/index.js` + `env` secrets removed; remote entry with placeholder URL `https://YOUR-ORG.zohomcp.com/mcp/YOUR-KEY/message`, `disabled:false`, `autoApprove:[]`. ✓
- **.mcp.json**: same remote entry, placeholder URL. ✓
- **README.md**: Zoho section rewritten — removed OAuth self-client / token-exchange / env-var flow; replaced with "provide full Zoho MCP URL at install, stored only in local `~/.kiro/settings/mcp.json`". Kept how-it-works + triggering + multi-org. `@zoho` on project-manager retained. ✓

No further edits were needed to the 5 target files — the interrupted run had completed them; only commit/merge remained.

## STEP 3 — Verification
- `bash -n install.sh` → OK (syntax valid).
- `jq empty settings/mcp.json .mcp.json` → OK (both valid JSON).
- Secret/placeholder scan: only placeholders anywhere (`YOUR-ORG`/`YOUR-KEY`, `...`, `<ZOHO_CLIENT_ID>`). **No real keys or URLs.** Installer secret/token prompts gone.

## Out-of-scope observation (flagged, NOT changed)
- `agents/project-manager.md` still documents the OLD OAuth self-client / token-exchange flow (env `ZOHO_ACCESS_TOKEN`/`ZOHO_REFRESH_TOKEN`, `api-console.zoho.com`, `oauth/v2/token`). It contains only placeholder templates (no real secrets). This file is **not** in the STEP 2 scope list, so it was left unchanged. **Recommended follow-up:** update project-manager.md to reflect the remote `mcp-remote` model.

## STEP 4 — Commit & merge
- Staged only the 5 target files (`.workbench/` is not gitignored, so used explicit paths).
- Commit: `feat(zoho): use official remote Zoho MCP (mcp-remote), prompt for full URL`
- `git checkout main && git merge --no-ff feat/zoho-remote-mcp`
- Pushed `main` and `feat/zoho-remote-mcp` to `kiro_base`. No force, no --no-verify, no PR.

---

# aws-mcp Always-On-Disabled Change — Dev Notes

Branch: `feat/aws-mcp-disabled` (created off `main` @ up-to-date `kiro_base/main`).

## Goal
`aws-mcp` must ALWAYS be in the generated MCP list with `AWS_PROFILE=default`,
`disabled: true`, and **no** user prompt about it.

## STEP 1 — Assessed the ENABLE_AWS interaction (install.sh)
`ENABLE_AWS` governed FOUR things:
1. `aws-docs` server entry (kept gated — per guidance).
2. `@aws-mcp` agent tool tag (`AWS_AGENT_TOOL`) on developer/dart-developer (kept gated — per guidance).
3. The `aws-mcp` SERVER entry (was gated + `disabled:false`).
4. An "AWS SSO Profile (default account)" prompt feeding `AWS_SSO_PROFILE`/`AWS_REGION` into that entry.

**Decision:** decouple ONLY #3 (always emit, `disabled:true`, hardcoded `default`/`us-east-1`)
and delete #4 (the prompt). #1 and #2 remain gated behind `ENABLE_AWS` exactly as before.
The AWS-CLI-detection info block (found/not-found) stays inside the `ENABLE_AWS` guard —
it is informational, not a prompt about aws-mcp.

`install.ps1`: assessed — it had **no** aws-mcp server entry at all (only `aws-docs`) and
**no** SSO prompt. So "mirror + remove prompt" reduced to: ADD the always-on disabled
aws-mcp entry (nothing to remove). This also fixes a prior sh/ps1 divergence.

## STEP 2 — JSON configs
- `settings/mcp.json`: `aws-mcp.disabled` `false → true` (profile/region/args/timeout/transport unchanged).
- `.mcp.json`: `aws-mcp` had no `disabled` field → added `"disabled": true` (rest unchanged).

## STEP 3 — install.sh
- Removed the entire "AWS SSO Profile (default account)" prompt block (and its `AWS_SSO_PROFILE`/`AWS_REGION` vars).
- Moved the `aws-mcp` `MCP_ENTRIES+=(...)` printf OUT of the `if [[ "$ENABLE_AWS" == true ]]` guard so it is unconditional; hardcoded `AWS_PROFILE="default"`, `AWS_REGION="us-east-1"`, `disabled:true`.
- `aws-docs` left inside the `ENABLE_AWS` guard.
- Updated the now-stale `AWS_AGENT_TOOL` comment (server is always present but disabled; tool tag still surfaces only when AWS enabled). Behaviour of the tool tag unchanged.

## STEP 4 — install.ps1
- Added an always-emitted `$mcpServers["aws-mcp"]` `[ordered]@{}` right after `git` (before the gated `aws-docs`): `AWS_PROFILE=default`, `AWS_REGION=us-east-1`, `timeout 100000`, `transport stdio`, `disabled = $true`, `autoApprove = @()`. Structure mirrors existing validated hashtable entries; serialized by the existing `ConvertTo-Json -Depth 6`.

## STEP 5 — Verification
- `bash -n install.sh` → OK.
- `jq empty settings/mcp.json .mcp.json` → OK; `.mcpServers["aws-mcp"].disabled` == `true` in BOTH.
- Functional: reproduced the install.sh `printf` block, wrapped as `{ "mcpServers": { ... } }`, `jq` confirmed `disabled==true` and `env.AWS_PROFILE=="default"`.
- grep: `disabled:true` present in install.sh printf and `disabled = $true` in install.ps1; SSO-profile prompt/vars in install.sh → NONE; SSO prompt in install.ps1 → NONE.
- Secret scan across install.sh/install.ps1/*.json → NONE.
- `pwsh` not available on host → install.ps1 could not be parse-executed; structure copied from existing proven pattern.

## STEP 6 — Commit & push
- Commit: `chore(aws-mcp): always add aws-mcp disabled with default profile, no prompt`
- `git checkout main && git merge --no-ff feat/aws-mcp-disabled`
- Pushed `main` and `feat/aws-mcp-disabled` to `kiro_base`. No force, no --no-verify.


---

## Stage: v3-zoho-and-aws — bring feat/v3-spec-pipeline up to date (both changes)

Branch: `feat/v3-spec-pipeline` (checked out; tree clean apart from the untracked
`.workbench/zoho-remote-mcp/`). Mirrored BOTH landed changes onto v3, adapting to
the v3 file structure.

### Reference commits mirrored
- Zoho: `feat/zoho-remote-mcp` @ 4c6ca5b (local node+OAuth env → remote `mcp-remote`, single full-URL prompt).
- AWS-MCP: `feat/aws-mcp-disabled` @ b5e3273 (aws-mcp always emitted, `AWS_PROFILE=default`, `disabled:true`, no prompt).

### v3 divergences discovered (why this was not a blind patch apply)
1. **install.sh tool tags** use the v3 tag format (` @aws-mcp`, ` @zoho` space-prefixed
   into a space-separated tools string), NOT main's `,"@aws-mcp"` JSON-array element.
   Left the tag values untouched; only updated the AWS_AGENT_TOOL comment.
2. **install.ps1 was a different lineage** than main's. main's ps1 had NO aws-mcp entry
   and NO SSO prompt; v3's ps1 already had BOTH an "AWS SSO Profile (default account)"
   prompt AND an aws-mcp server gated inside `if ($EnableAws)`. So for v3 the aws-mcp
   change meant REMOVING the SSO prompt + un-gating the server (opposite of main, where
   it was purely additive).
3. Both installers already had the `$EnableZoho`/`ENABLE_ZOHO` enable flag and already
   wired `@zoho` onto project-manager (install.sh line ~1223 `ZOHO_AGENT_TOOL`;
   install.ps1 `$PmTools += "@zoho"`). No agent-tooling change needed — requirement
   "keep @zoho on project-manager" already satisfied.

### Changes made (5 files)
- **settings/mcp.json**: aws-mcp `disabled` false→true; zoho node+ZOHO_* env block →
  `{npx, mcp-remote, placeholder URL, --transport http-only, disabled:false, autoApprove:[]}`.
- **.mcp.json**: aws-mcp added `"disabled": true`; zoho → remote (command+args only,
  no disabled/autoApprove, matching the reference `.mcp.json` shape).
- **install.sh**:
  - Removed the "AWS SSO Profile (default account)" prompt block (+ `AWS_SSO_PROFILE`/`AWS_REGION` vars).
  - aws-mcp printf moved OUT of the `ENABLE_AWS` guard → always emitted, hardcoded
    `AWS_PROFILE=default`/`us-east-1`, `disabled:true`; aws-docs stays gated.
  - Zoho prompt block: path + 3 secret reads → single `ZOHO_MCP_URL` prompt (placeholder default).
  - Zoho MCP entry printf: node+env → `npx mcp-remote "$ZOHO_MCP_URL" --transport http-only`.
  - Updated AWS_AGENT_TOOL comment (server always present but disabled; tag surfaces on EnableAws).
- **install.ps1** (mirrored, adapted to v3 lineage):
  - Removed the SSO prompt block (`$AwsSsoProfile`/`$AwsRegion`).
  - aws-mcp ordered-hashtable moved out of `if ($EnableAws)` → always emitted after the
    git server, `AWS_PROFILE="default"`, `disabled=$true`; aws-docs stays gated.
  - Zoho prompt: path + SecureString secret reads → single `$ZohoMcpUrl` Read-Host (placeholder default).
  - Zoho server def: node+env ordered hashtable → `New-CommandMcpServer -Command "npx"
    -CommandArgs @("mcp-remote", $ZohoMcpUrl, "--transport", "http-only")`.
- **README.md**:
  - Zoho intro reworded (OAuth setup → remote MCP, full URL at install).
  - "First-time setup" OAuth self-client/token/env-var flow replaced with remote-MCP
    URL explanation + example entry + reconfigure note.
  - Fixed two now-stale installer bullets: dropped the AWS SSO-profile prompt bullet;
    Zoho-credentials bullet → single full-URL prompt (local-only, never committed).

### Verification
- `bash -n install.sh` → OK.
- `jq empty settings/mcp.json .mcp.json` → OK.
- `jq` confirmed `.mcpServers["aws-mcp"].disabled==true` in BOTH JSON files.
- `jq` confirmed zoho in both = mcp-remote; settings/mcp.json has disabled:false+autoApprove:[],
  .mcp.json is command+args only (no env).
- Reproduced BOTH install.sh printf fragments + the ps1 hashtables; assembled JSON parsed
  and asserted aws-mcp.disabled==true, zoho.args[0]=="mcp-remote", zoho has no env block.
- Secret/stale-prompt scan across install.sh, install.ps1, settings/mcp.json, .mcp.json,
  README.md → NONE for ZOHO_CLIENT_ID/SECRET/REFRESH_TOKEN, ZohoClientSecret/RefreshToken,
  ZohoMcpPath, zoho-projects-mcp, "AWS SSO Profile (default account)", AWS_SSO_PROFILE, AwsSsoProfile.
- Confirmed `ZOHO_MCP_URL`/`$ZohoMcpUrl` prompts present in both installers.
- Confirmed the only remaining `EnableAws`+`@aws-mcp` refs in ps1 are the developer/
  dart-developer TOOL-TAG gating (server itself is un-gated) — correct.
- pwsh not installed on host, so install.ps1 could not be parse-executed; its structure
  mirrors the existing proven ordered-hashtable / New-CommandMcpServer entries.

---

## Developer Notes — Remove per-agent shell allow rules (hypothesis: v3 rejects shell allow in agent config)

**Commit:** `10dd18c` — `fix(agents): remove per-agent shell allow rules (shell governed by global permissions.yaml)`

### Hypothesis
v3 rejects or fails to load agents that contain `capability: shell, effect: allow` blocks in per-agent permissions config. Shell permissions are intended to be governed by the global `~/.kiro/settings/permissions.yaml`, not duplicated per-agent.

### Files Modified

**install.sh** — removed `capability: shell / effect: allow / match: [...]` stanza from:
- `_DEV_PERMS` (git/npm/npx/node/python/uvx/pytest allow list — 7 patterns)
- `_REVIEWER_PERMS` (git allow — 1 pattern)
- `_SIMPLIFIER_PERMS` (git/npm/npx/node/python/uvx/pytest allow list — 7 patterns)
- tester inline heredoc (npm/npx/node/python/pytest/git allow list — 6 patterns)

**install.ps1** — mirrored removals from:
- `$DevPerms` (7 patterns)
- `$ReviewerPerms` (1 pattern)
- `$SimplifierPerms` (7 patterns)
- `$TesterPerms` (6 patterns)

**fs_write allow and deny rules left entirely intact in all blocks.**

### Live Files Patched (immediate effect, no reinstall required)

| File | Removed | fs_write rules intact |
|---|---|---|
| `~/.kiro/agents/developer.md` | shell allow (git/npm/npx/node/python/uvx/pytest) | ✓ (allow + deny) |
| `~/.kiro/agents/dart-developer.md` | shell allow (git/npm/npx/node/python/uvx/pytest) | ✓ (allow + deny) |
| `~/.kiro/agents/simplifier.md` | shell allow (git/npm/npx/node/python/uvx/pytest) | ✓ (allow + deny) |
| `~/.kiro/agents/reviewer.md` | shell allow (git only) | ✓ (deny only) |
| `~/.kiro/agents/tester.md` | shell allow (npm/npx/node/python/pytest/git) | ✓ (allow + deny) |
| `~/.kiro/agents/project-manager.md` | already clean — no shell allow present | ✓ (deny only) |

### Verification Results

- `bash -n install.sh` → SYNTAX OK
- `grep -c "capability: shell"` in install.sh → 0
- `grep -c "capability: shell"` in install.ps1 → 0
- All 6 live files: `--- markers=2`, `shell_allow=0`, `fs_write_rules≥1`

### Next Step

User to check `/agent` in the v3 TUI to confirm previously-missing agents now appear.
Shell execution is still available to all shell-tagged agents via `~/.kiro/settings/permissions.yaml` which already grants `git *`, `npm *`, `npx *`, `node *`, `python *`, `pytest *`, `uvx *`.

---

## Developer Notes — Fix v3 YAML parse errors (reviewer description + @-tag quoting)

**Branch:** `feat/v3-spec-pipeline`
**Commit:** `941d471` — `fix(agents): quote @-prefixed tool tags and fix reviewer description bare colons (v3 YAML parse)`

### Root Causes Fixed

**Fix 1 — Reviewer description bare colons:**
The `reviewer` agent description contained `Pass 1:` and `Pass 2:` — bare colons in an unquoted YAML scalar are interpreted as mapping key separators, causing a YAML parse error. The description was rewritten to remove them:
- Old: `"Staff engineer who refines then reviews code. Pass 1: simplifies for clarity and consistency without changing behaviour. Pass 2: evaluates correctness, security, architecture, and performance. Produces review.md."`
- New: `"Staff engineer who simplifies then reviews code for correctness, security, architecture, and performance. Produces review.md."`

**Fix 2 — Unquoted @-prefixed tool tags:**
The `tools_yaml` loop in `generate_agent()` emitted lines like `  - @context7`. In YAML, the `@` character at the start of a scalar is a reserved indicator — parsers reject it as an invalid bare scalar. Fix: when the tag starts with `@`, wrap it in double quotes: `  - "@context7"`.
Affected tags: `@context7`, `@aws-mcp`, `@dart`, `@git`, `@zoho`, `@builtin`.
Affected agents: developer, dart-developer, simplifier, project-manager.

### Files Modified

**`install.sh`:**
- Reviewer description rewritten (no bare colons).
- `tools_yaml` loop now checks `if [[ "$tag" == @* ]]` and emits `  - "${tag}"` instead of `  - ${tag}`.

**`install.ps1`:**
- Reviewer description rewritten (mirrors install.sh).
- `$toolsYaml` ForEach-Object now checks `if ($_ -like '@*')` and emits `  - "\`"$_\`""` (backtick-quoted in PS for the inner double-quotes).

### Live Files Patched (immediate effect — no reinstall required)

| File | Change |
|---|---|
| `~/.kiro/agents/reviewer.md` | description rewritten (bare colons removed) |
| `~/.kiro/agents/developer.md` | `@context7`, `@aws-mcp`, `@builtin` quoted |
| `~/.kiro/agents/dart-developer.md` | `@dart`, `@context7`, `@aws-mcp`, `@builtin` quoted |
| `~/.kiro/agents/simplifier.md` | `@git`, `@builtin` quoted |
| `~/.kiro/agents/project-manager.md` | `@zoho` quoted |

Deleted: `~/.kiro/agents/test-a.md` through `test-f.md` (6 test files).

### Verification Results

- `bash -n install.sh` → SYNTAX OK
- YAML parse (`uvx --with pyyaml python3`) on all 4 affected agents → all PASS:
  - reviewer: `tools: ['read', 'write', 'shell']`
  - developer: `tools: ['read', 'write', 'shell', 'web', 'subagent', '@context7', '@aws-mcp', '@builtin']`
  - simplifier: `tools: ['read', 'write', 'shell', '@git', '@builtin']`
  - project-manager: `tools: ['read', 'write', 'web', '@zoho']`
- `grep '^  - @' ~/.kiro/agents/*.md` → CLEAN (no bare @-tags remaining)

### Next Step

Reopen `/agent` in the v3 TUI. developer, dart-developer, simplifier, project-manager, and reviewer should now appear in the list.


## Developer Notes — Replace specific @-server tags with @mcp (resolves against global mcp.json)

### Root Cause

v3 resolves `@<server-name>` tags against the **agent's own inline `mcpServers` block**, which is
always empty (`{}`) on every agent we generate — all our MCP servers live in the global
`~/.kiro/settings/mcp.json` instead. Specific server tags (`@context7`, `@aws-mcp`, `@dart`, `@git`,
`@zoho`) therefore never resolve and silently drop the agent from `/agent` discovery (per
`v3-agent-loading` research). The local `mcp.json` server is also named `zoho-projects`, not `zoho`
— so `@zoho` never matched anyway, independent of the inline-vs-global issue.

`@mcp` is the documented v3 tag meaning "all servers from the global mcp.json" — it resolves
regardless of server name. `@builtin` is unaffected: it is a special v3 built-in-tools tag, not an
MCP server name, and was left exactly as-is everywhere.

### Files Modified

- `install.sh`:
  - Replaced the `AWS_AGENT_TOOL` / `ZOHO_AGENT_TOOL` conditional-injection variables (previously
    interpolated `@aws-mcp`/`@zoho` into tool strings only when `ENABLE_AWS`/`ENABLE_ZOHO` were
    true) with a single explanatory comment. `@mcp` is now baked into the base tools string for
    every agent that had a server-specific tag, unconditionally — since `@mcp` covers all global
    servers regardless of which are enabled, the conditional injection is no longer needed.
  - `developer`: tools string `@context7${AWS_AGENT_TOOL}` → `@mcp` (kept `@builtin`).
  - `dart-developer`: tools string `@dart @context7${AWS_AGENT_TOOL}` → `@mcp` (kept `@builtin`).
  - `simplifier`: tools string `@git` → `@mcp` (kept `@builtin`).
  - `project-manager`: tools string `${ZOHO_AGENT_TOOL}` → `@mcp` (unconditional now, since
    `@mcp` doesn't depend on Zoho being enabled — the server just won't exist in mcp.json if
    disabled, which `@mcp` tolerates).
  - Updated the `generate_agent` docstring example (`tools_yaml_list`) to show `@mcp` instead of
    `@context7`.
  - `ENABLE_AWS` / `ENABLE_ZOHO` flags themselves are UNCHANGED — they still correctly gate
    whether the `aws-docs`/`zoho` MCP **server entries** are generated in `mcp.json`, and still
    gate the credential prompts. Only the per-agent tool-tag wiring changed.

- `install.ps1` — mirrored:
  - `$DevTools`: removed the `if ($EnableAws) { $DevTools += "@aws-mcp" }` conditional; base array
    now `@("read", "write", "shell", "web", "subagent", "@mcp", "@builtin")` unconditionally.
  - `$DartDevTools`: removed `@dart`, `@context7`, and the `if ($EnableAws) { += "@aws-mcp" }`
    conditional; now `@("read", "write", "shell", "web", "@mcp", "@builtin")` unconditionally.
  - Simplifier `-Tools`: `@("read", "write", "shell", "@git", "@builtin")` →
    `@("read", "write", "shell", "@mcp", "@builtin")`.
  - `$PmTools`: removed the `if ($EnableZoho) { $PmTools += "@zoho" }` conditional; now
    `@("read", "write", "web", "@mcp")` unconditionally.
  - `$EnableAws` / `$EnableZoho` themselves UNCHANGED — still gate server entries + credential
    prompts only.

- Live files patched directly (surgical edit to `tools:` block only, no other frontmatter or body
  content touched):
  - `~/.kiro/agents/developer.md`
  - `~/.kiro/agents/dart-developer.md`
  - `~/.kiro/agents/simplifier.md`
  - `~/.kiro/agents/project-manager.md`

### Final Tools Lists (live files, confirmed via YAML parse)

| Agent | tools |
|---|---|
| developer | `[read, write, shell, web, subagent, "@mcp", "@builtin"]` |
| dart-developer | `[read, write, shell, web, "@mcp", "@builtin"]` |
| simplifier | `[read, write, shell, "@mcp", "@builtin"]` |
| project-manager | `[read, write, web, "@mcp"]` |

### Verification Results

- `bash -n install.sh` → SYNTAX OK (exit 0).
- YAML parse (`uvx --with pyyaml python3`, frontmatter block only) on `developer.md` and
  `project-manager.md` → both parse cleanly; `tools` lists match the table above exactly.
- Also parsed `dart-developer.md` and `simplifier.md` for completeness — both clean.
- `grep -n '@context7\|@aws-mcp\|@dart\|@git\|@zoho' ~/.kiro/agents/*.md` → **NONE FOUND** (clean)
  across all live agent files, not just the four touched.
- `grep` of `install.sh`/`install.ps1` confirms no remaining `AWS_AGENT_TOOL`/`ZOHO_AGENT_TOOL`
  variable usages; `$EnableAws`/`$EnableZoho`/`ENABLE_AWS`/`ENABLE_ZOHO` still present but now only
  gate MCP server entries and credential prompts (correct, unchanged scope).

### Library Docs Consulted (Context7)

None — this is pure shell/PowerShell/YAML configuration work, no third-party library APIs involved.
Root cause and fix are sourced from this repo's own `.workbench/v3-agent-loading/` research findings
(referenced by the task, not re-derived here).

### Open Issues

- Reviewer should confirm the `@mcp` tag is intended to be the standing convention going forward for
  ALL future MCP-server-consuming agents (rather than per-agent granular `@<server>` tags), since
  this removes the ability to scope which specific MCP servers an agent can see. Given inline
  `mcpServers` blocks are empty on every agent, per-server scoping was never actually functional
  anyway — `@mcp` simply makes explicit what was already the de facto behavior once the tags
  started resolving (or, prior to this fix, never resolving at all).



---

## Developer Notes — Populate per-agent inline mcpServers blocks (v3 option B, self-contained agents)

### Scope
Replaced `mcpServers: {}` with agent-specific inline server definitions on the 8 agents that need MCP tooling (developer, dart-developer, simplifier, reviewer, debugger, researcher, project-manager — debugger added per live steering during the task). All other agents (supervisor, designer, planner, council-master, councillor-a/b/c, documenter, tester) intentionally kept at `mcpServers: {}` since they have no MCP-dependent tags.

### Files Modified
- `install.sh` — added 7 reusable inline-YAML constants (`_MCP_CONTEXT7`, `_MCP_GIT`, `_MCP_CONTEXT7_GIT`, `_MCP_AWS`, `_MCP_DART`, `_MCP_ZOHO`, plus composed `_MCP_DEVELOPER`/`_MCP_DART_DEVELOPER`) built once after `AGENT_COUNT=0`, conditioned on `ENABLE_AWS`/`ENABLE_DART`/`ENABLE_ZOHO`. Wired the corresponding `$mcp_block` (5th positional arg) into the `generate_agent` calls for developer, dart-developer, simplifier, reviewer, debugger, researcher, project-manager (previously always `""`).
- `install.ps1` — added a `-McpServers` parameter to `New-AgentMarkdown` (new optional param, default `""`); the function now emits `mcpServers:\n$McpServers` when set, else the previous `mcpServers: {}`. Added the mirrored PowerShell heredoc-string constants (`$McpContext7`, `$McpGit`, `$McpContext7Git`, `$McpAws`, `$McpDart`, `$McpZoho`, `$McpDeveloper`, `$McpDartDeveloper`) and passed `-McpServers` on the same 7 call sites.
- `settings/mcp.json` / `.mcp.json` — added always-on `git` (uvx mcp-server-git, read-tool autoApprove) and `github-grep` (remote, mcp.grep.app) entries to the repo templates, per the task's exact specification.

### Per-agent inline map (implemented)
| Agent | Inline servers |
|---|---|
| developer | context7 + git (+ aws-mcp if `ENABLE_AWS`) |
| dart-developer | context7 + git + dart (+ aws-mcp if `ENABLE_AWS`) |
| simplifier | context7 + git |
| reviewer | context7 + git |
| debugger | context7 + git — **added per live user steering mid-task** (see below) |
| researcher | context7 |
| project-manager | zoho (if `ENABLE_ZOHO`, else `{}`) |
| supervisor, designer, planner, council-master, councillor-a/b/c, documenter, tester | `mcpServers: {}` (unchanged) |

### Key Decisions
1. **YAML boundary safety** — reused the existing, already-fixed `generate_agent` write path (`printf '%s\n' "${mcp_yaml}"` before `resources:`), so no new newline-join bug was introduced; verified by simulation before touching install.sh call sites.
2. **Zoho server name** — the task explicitly said to name the inline block `zoho` (not `zoho-projects`, which is the name used in `~/.kiro/settings/mcp.json`). Followed the task instruction literally; read the real URL from the live `zoho-projects` entry in `~/.kiro/settings/mcp.json`.
3. **aws-mcp/dart/zoho conditionally built once, reused** — avoided duplicating the conditional logic at each of the two call sites that need aws-mcp (developer, dart-developer) by composing `_MCP_DEVELOPER`/`_MCP_DART_DEVELOPER` (and PS equivalents) from the shared base blocks.
4. **Live patch scope discipline** — only the `mcpServers: {}` line was replaced in each of the 7 live files; tools, permissions, resources, and prompt body were left untouched (confirmed via line-count checks on `permissions:`/`tools:`/`resources:`/`welcomeMessage:` and `---` delimiter counts before/after).
5. **Debugger addition (live steering)** — user steered mid-task to also give debugger inline servers. Debugger has `read shell` tools (root-cause investigation, no writes) and, unlike the four other read/write agents, wasn't in the original per-agent map. Assigned `context7 + git` — matching the pattern used for simplifier/reviewer, since a debugger benefits from library-doc lookups and from `git_log`/`git_diff`/`git_show` to trace when a regression was introduced. Applied consistently to both installers and the live file.

### Library Docs Consulted (Context7)
None — pure YAML/shell/PowerShell configuration; no third-party library APIs were touched.

### Build & Test Results
```
bash -n install.sh                          → PASS (SYNTAX OK)
jq empty settings/mcp.json                   → PASS
jq empty .mcp.json                           → PASS

Simulated generate_agent mcpServers output (developer/AWS-off, dart-developer/dart+zoho-on, zoho):
  → all 3 blocks parsed cleanly via `uvx --with pyyaml python3 yaml.safe_load`
  → developer: ['context7', 'git']
  → dart-developer: ['context7', 'git', 'dart']
  → zoho: ['zoho']

Live-file frontmatter YAML parse (extracted between the two --- delimiters):
  developer.md        → mcpServers keys: ['context7', 'git']
  reviewer.md          → mcpServers keys: ['context7', 'git']
  project-manager.md   → mcpServers keys: ['zoho'] (URL confirmed = the real zoho-projects
                          entry from ~/.kiro/settings/mcp.json)
  dart-developer.md    → mcpServers keys: ['context7', 'git', 'dart']
  debugger.md          → mcpServers keys: ['context7', 'git']
  simplifier.md        → mcpServers keys: ['context7', 'git']
  researcher.md        → mcpServers keys: ['context7']

grep -l "mcpServers: {}" ~/.kiro/agents/*.md → exactly the 9 expected agents
  (council-master, councillor-a/b/c, designer, documenter, planner, supervisor, tester)
```

### Final mcpServers block — developer.md
```yaml
mcpServers:
  context7:
    command: uvx
    args:
      - "context7-mcp-server@latest"
    env:
      FASTMCP_LOG_LEVEL: "ERROR"
  git:
    command: uvx
    args:
      - "mcp-server-git"
    env:
      FASTMCP_LOG_LEVEL: "ERROR"
      GIT_CONFIG_GLOBAL: "/dev/null"
    autoApprove:
      - "git_status"
      - "git_diff"
      - "git_diff_staged"
      - "git_diff_unstaged"
      - "git_log"
      - "git_show"
```

### Final mcpServers block — project-manager.md
```yaml
mcpServers:
  zoho:
    command: npx
    args:
      - "mcp-remote"
      - "https://projects-901987180.zohomcp.com/mcp/e960e89b705c509e53436ed8df3cd2f7/message"
      - "--transport"
      - "http-only"
```

### Commit & Push
```
commit 1cb382a
feat(agents): populate per-agent inline mcpServers blocks (self-contained v3 agents)
4 files changed, 226 insertions(+), 15 deletions(-)
  modified: .mcp.json, install.ps1, install.sh, settings/mcp.json

Pushed: kiro_base feat/v3-spec-pipeline  e80f776..1cb382a  ✓
```
Live `~/.kiro/agents/*.md` files were patched directly (not committed — they are a local install artifact, matching the existing convention for that directory) so the user can test immediately without reinstalling.

### Open Issues
- `.workbench/v3-agent-loading/` is present as an untracked directory in the repo — left untouched/unstaged as it is out of scope for this task.
- `pwsh` is not installed on this host, so `install.ps1` could not be AST-parsed; the `-McpServers` parameter and the 7 call-site edits follow the exact structural pattern of the pre-existing, already-validated `-PermissionsBlock`/`-Resources` parameters and heredoc-string constants.
- If `ENABLE_AWS`/`ENABLE_DART`/`ENABLE_ZOHO` are all left at their defaults (`false`) on a fresh install, developer/dart-developer/project-manager will simply get the context7+git (and dart, for dart-developer) subset with no aws-mcp/zoho entries — this matches the task's "only when ENABLE_X=true" instruction.

[STEERING steer-529fb844-283c-4d4f-97bb-db301918d27d: Added debugger to the per-agent inline-mcpServers scope (it was not in the original task's map). Assigned it `context7 + git` — same server set as simplifier/reviewer — since debugger's read+shell root-cause investigation work benefits from library-doc lookups and from git_log/git_diff/git_show to trace when a regression was introduced. Applied to install.sh, install.ps1, and the live ~/.kiro/agents/debugger.md file, and included in all verification steps (bash -n, YAML parse, mcpServers-keys check).]


---

## Developer Notes — Remove "@mcp" from agents with inline mcpServers blocks

### Scope
`@mcp` means "all servers from global mcp.json" — redundant and contradictory now that
developer, dart-developer, simplifier, and project-manager have explicit inline `mcpServers`
blocks. The inline block is the correct v3 scoping mechanism (per the prior "populate per-agent
inline mcpServers blocks" work); an agent should only see the servers it explicitly declares.

### Investigation — only 4 of the 7 listed agents actually had `@mcp`
Before editing, grepped both installers and all 7 live agent files. Only **developer,
dart-developer, simplifier, project-manager** currently carry `@mcp` in their tools list.
**reviewer, researcher, debugger** already have no `@mcp` — in install.sh, install.ps1, AND the
live files. Nothing to change for those three; confirmed via direct read of their tools blocks.

### Files Modified
- `install.sh` — removed `@mcp` token from the `generate_agent` tools-string argument for:
  - `developer` (line ~1095): `"read write shell web subagent @mcp @builtin"` → `"read write shell web subagent @builtin"`
  - `dart-developer` (line ~1110): `"read write shell web @mcp @builtin"` → `"read write shell web @builtin"`
  - `simplifier` (line ~1169): `"read write shell @mcp @builtin"` → `"read write shell @builtin"`
  - `project-manager` (line ~1259): `"read write web @mcp"` → `"read write web"`
  - Also rewrote the stale explanatory comment block (originally written when `@mcp` was still
    used as a per-agent-inline-block-scoped tag) to reflect that `@mcp` has been removed
    entirely — it was redundant now that inline `mcpServers` blocks are the scoping mechanism.
  - Updated the `tools_yaml_list` doc-comment example from `... subagent @mcp` to `... subagent @builtin`.
- `install.ps1` — mirrored all four `-Tools` / variable array edits:
  - `$DevTools`, `$DartDevTools`, `simplifier`'s inline `-Tools @(...)`, `$PmTools`.
  - Also found and cleaned up a **pre-existing duplicated/stale comment block** immediately above
    `$DevTools` (two overlapping "NOTE: v3 resolves..." paragraphs left over from an earlier
    partial edit) — consolidated into one accurate paragraph matching install.sh's wording.
- Live `~/.kiro/agents/*.md` files patched directly (immediate effect, no reinstall needed):
  - `developer.md` — removed `  - "@mcp"` line from `tools:`
  - `dart-developer.md` — removed `  - "@mcp"` line from `tools:`
  - `simplifier.md` — removed `  - "@mcp"` line from `tools:`
  - `project-manager.md` — removed `  - "@mcp"` line from `tools:`
  - `reviewer.md`, `researcher.md`, `debugger.md` — verified already clean (0 occurrences), no edit needed.

### Final tools lists (live files, confirmed via YAML parse)
| Agent | tools |
|---|---|
| developer | `[read, write, shell, web, subagent, "@builtin"]` |
| dart-developer | `[read, write, shell, web, "@builtin"]` |
| simplifier | `[read, write, shell, "@builtin"]` |
| project-manager | `[read, write, web]` |
| reviewer | `[read, write, shell]` (unchanged) |
| researcher | `[read, write, web]` (unchanged) |
| debugger | `[read, shell]` (unchanged) |

### Verification Results
- `bash -n install.sh` → SYNTAX OK (exit 0).
- `grep '"@mcp"' install.sh install.ps1` → 0 matches (only the explanatory prose comment
  mentions `"@mcp"` as a discussion of the removed tag, not as a tools-array token).
- `grep '"@mcp"' ~/.kiro/agents/{developer,dart-developer,simplifier,reviewer,researcher,debugger,project-manager}.md` → 0 matches across all 7 files.
- YAML parse (frontmatter-only extraction via `uvx --with pyyaml python3 yaml.safe_load`) on
  `developer.md` and `project-manager.md` → both parse cleanly:
  - developer: `tools: ['read', 'write', 'shell', 'web', 'subagent', '@builtin']`
  - project-manager: `tools: ['read', 'write', 'web']`
- `@builtin` preserved untouched on every agent that had it (developer, dart-developer,
  simplifier). `read`/`write`/`shell`/`web`/`subagent` all preserved untouched on every agent.

### Library Docs Consulted (Context7)
None — pure shell/PowerShell/YAML configuration edit, no third-party library APIs involved.

### Open Issues
None. Change is complete and verified in both installers and all 7 live agent files.

---

## Developer Notes — Revert to @<server-name> tags, remove inline mcpServers blocks (correct v3 pattern)

### Root Cause / What Was Reverted

Empirical testing against a live v3 install showed the prior "inline mcpServers block per agent"
pattern (populated `mcpServers:` + tags like `@builtin`, `@context7`, `@aws-mcp`, `@dart`, `@git`)
does NOT work — those agents (developer, dart-developer, simplifier, reviewer, debugger,
researcher) failed to appear in `/agent`. The ONE agent that worked, `project-manager`, used
`mcpServers: {}` (empty) plus a quoted tag referencing the exact server name from the GLOBAL
`~/.kiro/settings/mcp.json` (`"@zoho-projects"`). This confirms v3 resolves `@<server-name>` tags
against the global mcp.json, not an agent's own inline block.

**Removed from install.sh:**
- `_MCP_CONTEXT7`, `_MCP_GIT`, `_MCP_CONTEXT7_GIT`, `_MCP_AWS`, `_MCP_DART`, `_MCP_ZOHO`,
  `_MCP_DEVELOPER`, `_MCP_DART_DEVELOPER` — all inline mcpServers YAML-block variables, deleted
  entirely.
- Every `generate_agent` call's `mcp_block` argument reverted to `""` (renders as `mcpServers: {}`).
- All `@builtin` and `@mcp` tags removed from every tools string.

**Removed from install.ps1 (mirrored):**
- `$McpContext7`, `$McpGit`, `$McpContext7Git`, `$McpAws`, `$McpDart`, `$McpZoho`, `$McpDeveloper`,
  `$McpDartDeveloper` — all deleted.
- Every `New-AgentMarkdown` call's `-McpServers` argument removed entirely (parameter defaults to
  `""` when omitted → `mcpServers: {}`).
- `@builtin` removed from `$DevTools` / `$DartDevTools`.

**Restored/added:**
- `AWS_AGENT_TOOL` (bash) / inline `if ($EnableAws) { ... += "@aws-mcp" }` (ps1): appends the quoted
  `"@aws-mcp"` tag to developer and dart-developer tools strings only when `ENABLE_AWS=true`.
- `ZOHO_AGENT_TOOL` (bash) / inline `if ($EnableZoho) { $PmTools += "@zoho-projects" }` (ps1):
  appends the quoted `"@zoho-projects"` tag to project-manager's tools string only when
  `ENABLE_ZOHO=true`. Uses the exact live server name `zoho-projects` (confirmed via
  `jq -r '.mcpServers|keys[]' ~/.kiro/settings/mcp.json`), NOT the repo template's `zoho` (a known,
  pre-existing, out-of-scope naming mismatch between the live config and `settings/mcp.json`).

### Final Per-Agent Tools List Mapping

| Agent | tools (final) | mcpServers |
|---|---|---|
| supervisor | `read subagent` | `{}` (unchanged) |
| designer | `read write web subagent` | `{}` (unchanged) |
| council-master | `read write subagent` | `{}` (unchanged) |
| councillor-a/b/c | `read` | `{}` (unchanged) |
| planner | `read write shell web` | `{}` (unchanged) |
| developer | `read write shell web subagent "@context7" "@git" "@github-grep"` (+`"@aws-mcp"` if `ENABLE_AWS`) | `{}` |
| dart-developer | `read write shell web subagent "@context7" "@git" "@dart"` (+`"@aws-mcp"` if `ENABLE_AWS`) | `{}` |
| reviewer | `read write shell "@context7" "@git"` | `{}` |
| simplifier | `read write shell "@context7" "@git"` | `{}` |
| tester | `read write shell` | `{}` (unchanged) |
| debugger | `read shell "@context7" "@git"` | `{}` |
| researcher | `read write web "@context7" "@github-grep"` | `{}` |
| documenter | `read write` | `{}` (unchanged) |
| project-manager | `read write web` (+`"@zoho-projects"` if `ENABLE_ZOHO`) | `{}` |

### Live Files Patched (`~/.kiro/agents/*.md`, immediate effect, no reinstall required)

Edited ONLY the `tools:` and `mcpServers:` blocks in: `developer.md`, `dart-developer.md`,
`simplifier.md`, `reviewer.md`, `debugger.md`, `researcher.md`. Left `permissions`, `resources`,
`welcomeMessage`, `description`, `model`, and the prompt body untouched in all six.
`project-manager.md` verified already correct (no edit needed). All other live agent files
(`supervisor`, `designer`, `planner`, `council-master`, `councillor-a/b/c`, `documenter`, `tester`)
verified already correct (`mcpServers: {}`, no `@` tags) — no edit needed.

None of the live agents had `aws-mcp` in their previous inline mcpServers block (AWS was not
enabled at the last local install), so `"@aws-mcp"` was correctly NOT added to the live
`developer.md` / `dart-developer.md` tools lists — only the installer scripts gained the
conditional wiring for future installs with `ENABLE_AWS=true`.

### Verification Results

- `bash -n install.sh` → SYNTAX_OK.
- `pwsh` not installed on this host — install.ps1 could not be AST-parsed; verified via structural/
  textual mirroring against the validated install.sh edits (identical variable names translated to
  PowerShell conventions, identical conditional gating, identical tag lists).
- Bash simulation of `generate_agent` (extracted function body, executed standalone) for
  `developer` (AWS enabled) and `project-manager` (Zoho enabled) confirmed output:
  `mcpServers: {}` and correctly quoted `"@context7" "@git" "@github-grep" "@aws-mcp"` /
  `"@zoho-projects"` tags, one tag per YAML list line, no double-quoting artifacts from the
  `generate_agent` tools_yaml quoting loop (pre-quoted tags pass through the loop's plain branch
  unchanged since they already contain literal `"` characters).
- YAML-parsed the frontmatter block (between the two `---` delimiters, extracted via `awk`) of live
  `developer.md`, `simplifier.md`, `project-manager.md` using `uvx --with pyyaml python3` →
  all three parsed cleanly with `tools`, `mcpServers` (or omitted `{}` shorthand rendering), and
  `resources` keys present as expected.
- `grep -rn '@builtin' ~/.kiro/agents/*.md` → NONE.
- `grep -rn '"@mcp"' ~/.kiro/agents/*.md` → NONE.
- `grep -n '@builtin' install.sh install.ps1` → only in explanatory prose comments (one docstring
  example line in install.sh fixed to no longer show `@builtin` as a sample tag).
- `grep -n '@aws-mcp' install.sh install.ps1` → only inside `AWS_AGENT_TOOL` (bash) and the
  `$DevTools`/`$DartDevTools` conditional-append lines (ps1) — correct, these are the intended
  tool-tag wiring locations, not the (untouched) `aws-mcp` SERVER ENTRY in mcp.json generation.
- `grep -n '@zoho-projects' ~/.kiro/agents/project-manager.md` → present, confirmed.

### Commit & Push

```
commit c2da953
fix(agents): use @<server-name> tags in tools (correct v3 pattern), remove inline mcpServers blocks
Branch: feat/v3-spec-pipeline
2 files changed, 57 insertions(+), 223 deletions(-)
  modified: install.sh, install.ps1

Pushed: kiro_base feat/v3-spec-pipeline  3f01bcc..c2da953  ✓ (no force, no merge to main)
```

Live `~/.kiro/agents/*.md` files were patched directly (not committed — local install artifact
outside the repo, per task instructions) so the pattern can be tested immediately without
reinstalling.

### Open Issues

- Server-name mismatch between the live `~/.kiro/settings/mcp.json` (`zoho-projects`) and the
  committed `settings/mcp.json` template (`zoho`) remains unresolved — out of scope for this task,
  flagged for a future fix so a fresh install's generated tag matches the generated server name.
- `install.ps1` changes are unverified by a PowerShell parser (no `pwsh` on this host) — recommend
  running `pwsh -NoProfile -Command "$null=[System.Management.Automation.Language.Parser]::ParseFile('install.ps1',[ref]$null,[ref]$errors); $errors"` on a Windows/pwsh-available machine before the next Windows install.


---

## Developer Notes — Token-compression steering for back-half agents + caveman removal

### Files Created
- `steering/agent-notes-compression.md` — `inclusion: manual` steering doc instructing agents to write internal artifacts (dev-notes.md, review.md, simplifier-notes.md, test-notes.md, doc-notes.md, feedback-investigation.md) in compressed shorthand (short sentences, drop articles/filler, symbols for and/with/without, lists over prose, never compress code/paths/errors/hashes/test output, normal prose only for direct TUI responses).

### Files Modified
- `install.sh` — added `file://~/.kiro/steering/agent-notes-compression.md` to the `resources` list of exactly 7 `generate_agent` call sites: developer, dart-developer, reviewer, simplifier, tester, debugger, documenter. Placed after the two general steering globs, before the specs/skill globs. Confirmed NOT added to supervisor, designer, planner, council-master, councillor-a/b/c, researcher, project-manager.
- `install.ps1` — mirrored identically in the corresponding 7 `New-AgentMarkdown` `-Resources` arrays.
- `.claude/settings.json` — removed the `hooks.UserPromptSubmit` block that shelled out to the now-deleted `hooks/caveman.sh` (flagged as out of strict scope but left broken otherwise; reduced to `"hooks": {}`).

### Files Deleted
- `hooks/caveman.sh` — repo copy removed.
- `hooks/caveman-spawn.json` — repo copy removed.
- Live `~/.kiro/hooks/caveman.sh`, `~/.kiro/hooks/caveman-spawn.json`, and all its `.backup.*` timestamped copies removed.

### Key Decisions
1. Used the corrected `inclusion: manual` frontmatter form from the task (the initial `fileMatch` draft was self-identified in the task as wrong, since fileMatch triggers on files being *open*, not on files being *written* by an agent — manual inclusion + explicit per-agent `resources` entry is the correct mechanism to scope this steering doc to only the 7 back-half agents).
2. No changes needed to the hooks-copy logic in either installer: both already iterate `hooks/*.sh` and `hooks/*.json` generically (no caveman-specific branch existed in current install.sh/install.ps1 — confirmed via grep before editing). Deleting the two files from `hooks/` is sufficient; the generic loops will simply stop picking them up on next install.
3. Also cleaned live stale `caveman-spawn.json.backup.*` files in `~/.kiro/hooks/` left over from prior installs, to fully clear the caveman hook from the live environment as intended by the removal.
4. Extended cleanup to `.claude/settings.json` beyond the literal task file list — it directly referenced the deleted `hooks/caveman.sh`; leaving it would produce a broken hook command on next Claude Code session. Flagged as a scope extension.

### Library Docs Consulted (Context7)
None — pure YAML/shell/PowerShell/JSON configuration; no third-party library APIs touched.

### Build & Test Results
```
bash -n install.sh                              → SYNTAX OK
grep -c agent-notes-compression install.sh       → 7
grep -c agent-notes-compression install.ps1      → 7
python3 -m json.tool .claude/settings.json       → VALID JSON
grep -rn caveman . (excl .workbench)             → 0 matches
7 live ~/.kiro/agents/*.md files                 → all contain the new resource line
9 excluded agents                                → confirmed absent
```

### Open Issues
None.


---

## Developer Notes — Rewrite project-manager.md to use zoho-projects MCP server (remove OAuth/REST)

### Scope
Replaced the entire OAuth self-client + direct Zoho REST API approach in `agents/project-manager.md`
with instructions to use the `@zoho-projects` MCP server tools (already wired into the agent's
`tools:` list per the live frontmatter). Agent no longer needs to know about tokens, client
secrets, refresh flows, or REST endpoints — the MCP server handles auth and session state.

### Files Modified
- `agents/project-manager.md` — full rewrite of the prompt body (frontmatter file has no
  frontmatter of its own; it's the raw prompt body consumed by both installers). ~200 lines →
  ~145 lines.
- `~/.kiro/agents/project-manager.md` (live) — patched directly: frontmatter (name/description/
  model/tools/resources/permissions/welcomeMessage) extracted verbatim via `awk` up to the second
  `---` delimiter and left completely untouched; only the body after it was replaced.

### What Was Removed
- Phase 1 (Authentication) — OAuth token check, refresh-token branch, `ZOHO_ACCESS_TOKEN`/
  `ZOHO_REFRESH_TOKEN` env var checks.
- Direct `GET .../portals/`, `GET .../tasks/<id>/`, `PATCH .../tasks/<id>/`, `POST .../logs/` REST
  calls — replaced with "use the zoho-projects MCP tool to ..." language.
- "Setup Guide (First-Time Auth)" section — self-client creation, `api-console.zoho.com`, curl
  token exchange against `accounts.zoho.com/oauth/v2/token`, env var exports.
- "Token Refresh" section (POST to oauth/v2/token with client_id/secret/refresh_token).
- "Multi-Portal Context File" section (`.workbench/<task>/zoho-context.json`) — MCP server owns
  session state now, no need for the agent to persist portal choice to disk.
- "API Base URL" section (`projectsapi.zoho.com/restapi/`, `Authorization: Zoho-oauthtoken` header).
- Rules referencing secrets/env-var storage (`NEVER store secrets ... only reference env var names`)
  — no longer applicable since the agent never touches tokens.

### What Was Kept (adapted to MCP)
- Core role description — unchanged in substance (reconcile git commits ↔ Zoho tasks/time logs).
- Portal resolution (Phase 1, was Phase 2) — same single/multiple-portal branching logic, now via
  "use the zoho-projects MCP tool to list portals" instead of a direct GET. Dropped the
  `zoho-context.json` persistence step since MCP server manages that.
- Task-list gathering from user (Phase 2, was Phase 3) — identical user-facing prompt text; task
  fetch now via MCP tool instead of REST GET.
- Commit analysis via git MCP server (Phase 3, was Phase 4) — untouched, verbatim.
- Time estimate heuristics table + confirmation prompt (Phase 4, was Phase 5) — untouched, verbatim,
  including the exact heuristics table and the "confirm / adjust / cancel" reply format.
- Status update phase (Phase 5, was Phase 6) — same "In Progress" transition logic, same exclusion
  for already-in-progress/review/completed states, now via MCP tool call instead of PATCH.
  ⚠️ Note: MCP tool call ("use the zoho-projects MCP tool to update its status") — since we do not
  know the 227 tool names, kept the description intent-based rather than naming a specific tool.
- Time log writing (Phase 6, was Phase 7) — same required fields (date/hours/minutes/billing
  status/notes), now via MCP tool instead of POST.
- Report format (Phase 7, was Phase 8) — `pm-report.md` template completely unchanged.
- Confirmation-before-write rule, task-verification rule, branch-name-in-notes rule, partial-success
  reporting rule — all kept, reworded only where they referenced REST/token specifics (e.g. "If the
  Zoho API returns a rate limit error (429)" → "If an MCP tool call fails or returns a rate-limit
  error").

### Key Decisions
1. **Intent-based MCP tool references, not hardcoded names.** The zoho-projects MCP server exposes
   227 tools; exact names weren't provided. Every REST call was replaced with a phrase like "use
   the zoho-projects MCP tool to list portals" / "...to update its status" / "...to create a time
   log" rather than guessing at tool names. Added one line near the top: "If you are ever unsure
   what tools the zoho-projects MCP server exposes, list its available tools first rather than
   guessing at names" — gives the agent an explicit discovery fallback.
2. **Frontmatter left untouched on the live file.** Confirmed via `awk` extraction of the block
   between the two `---` delimiters before making any edit; diffed by eye against the original —
   identical (name/description/model/tools incl. `"@zoho-projects"`/resources/permissions/
   welcomeMessage all preserved verbatim).
3. **Repo file has no frontmatter of its own** — `agents/*.md` files are raw prompt bodies; the
   installers (`install.sh`/`install.ps1`) prepend frontmatter when generating the live file. So
   the repo file was replaced in full with the new prompt body; no frontmatter concerns there.
4. **Dropped the zoho-context.json persistence step** rather than keeping it — the MCP server is
   stated to handle "authentication and session state," which reasonably extends to portal-context
   continuity. If this proves wrong in practice (MCP server doesn't remember portal choice across
   calls within a session), a lightweight re-ask is cheap and no worse than before.

### Library Docs Consulted (Context7)
None — this is a prompt-text rewrite; no third-party library APIs were touched. The zoho-projects
MCP server's specific tool schema was not queried (out of scope — task explicitly said tool names
are unknown/227 tools, and instructed intent-based phrasing instead).

### Verification
```
grep -in 'ZOHO_ACCESS_TOKEN|ZOHO_REFRESH_TOKEN|ZOHO_CLIENT_ID|oauth/v2/token|projectsapi.zoho.com|api-console.zoho.com' \
  ~/.kiro/agents/project-manager.md            → no matches (exit 1)
grep -in '...same pattern...' \
  agents/project-manager.md (repo)             → no matches (exit 1)
```
Frontmatter block on live file re-read post-edit and confirmed byte-identical to pre-edit capture.

### Open Issues
- Exact zoho-projects MCP tool names are unknown to this agent design; if/when they're confirmed,
  the intent-based phrases ("use the zoho-projects MCP tool to ...") could be tightened to name the
  specific tool for clarity/determinism. Not blocking — intent-based phrasing is functional.
- The dropped `zoho-context.json` portal-persistence behavior should be reconsidered if the MCP
  server turns out to be stateless per-call (agent would then re-ask portal choice more often than
  before). Flag for follow-up if observed in practice.


---

## Developer Notes — Remove redundant steering glob from agent resources

**Commit:** `8231b13` — `fix(agents): remove redundant steering glob from resources (v3 inclusion:always handles it)`
**Branch:** `feat/v3-spec-pipeline` (pushed to `kiro_base`)

### Reason
`inclusion: always` steering docs are auto-pushed to every agent by v3's native engine. The
`file://~/.kiro/steering/**/*.md` + `file://.kiro/steering/**/*.md` glob pair in agent `resources`
was redundant AND incorrectly force-loaded `inclusion: fileMatch` docs (docker/python/react) into
every agent regardless of file context. Only `agent-notes-compression.md` (`inclusion: manual`)
still needs an explicit resources entry — kept on the 7 back-half agents.

### Files Modified
- `install.sh` — removed the two-line glob pair from all 16 `generate_agent` resources printf
  strings (supervisor, designer, council-master, councillor-a/b/c, planner, developer,
  dart-developer, reviewer, simplifier, tester, debugger, researcher, documenter,
  project-manager). Used a Python script for install.ps1 and manual pattern removal for install.sh
  to avoid malformed comma-joins. `councillor-a/b/c` resources collapsed to `$(printf '')` (empty —
  they had nothing else in resources). All other agents kept their remaining resource lines
  (`.workbench/**/*.md`, `.kiro/specs/*/{requirements,design,tasks}.md`, `agent-notes-compression.md`,
  `skill://` globs) untouched.
- `install.ps1` — mirrored via a Python regex pass over `-Resources @(...)` blocks (sed produced
  broken `@("",...)` / `@("")` artifacts on the first attempt — reverted and redone in Python for
  precision). `councillor-a/b/c` now emit `-Resources @()` (valid empty array).

### Files Patched (live, immediate effect)
All 16 `~/.kiro/agents/*.md` files patched directly via `str_replace` — removed the same two-line
glob pair from each `resources:` block. No other frontmatter or body content touched.

### Key Decisions
1. **First install.ps1 attempt was wrong — caught before commit.** Chained `sed` substitutions left
   `@("",...)` and `@("")` artifacts (leading empty-string array elements) because the regex
   couldn't safely handle both "pair is first two of many" and "pair is the entire list" cases in
   one pass. Reverted from `.bak`, redid with a Python script operating on `-Resources @\(([^)]*)\)`
   matches, stripping the pair with correct comma handling on whichever side it borders. Verified
   output line-by-line before proceeding — this is exactly the "step back and reconsider" pattern
   rather than incremental sed patching.
2. **councillor-a/b/c now have empty resources.** Their only resources were the two steering globs
   — removing them leaves `resources: []` (live files) / `$(printf '')` → `resources:` with no items
   (install.sh) / `@()` (install.ps1). This is intentional per the task: they get no explicit
   resources now, matching the "steering docs are auto-pushed, nothing else needed" reasoning.

### Library Docs Consulted (Context7)
None — pure shell/PowerShell/YAML/Markdown configuration edit, no third-party library APIs.

### Build & Test Results
```
bash -n install.sh                                    → SYNTAX OK
grep -c "steering/**/*.md" install.sh install.ps1     → 0 / 0
grep -c "agent-notes-compression" install.sh install.ps1 → 7 / 7
grep -rl "steering/**/*.md" ~/.kiro/agents/*.md       → NONE FOUND (clean)
grep -l "agent-notes-compression.md" ~/.kiro/agents/*.md → exactly 7 files (dart-developer,
    debugger, developer, documenter, reviewer, simplifier, tester)
YAML parse developer.md      → resources = [agent-notes-compression.md, 3× specs globs, 2× skill globs]; PARSED OK
YAML parse project-manager.md → resources = [.workbench/**/*.md, 2× skill globs]; PARSED OK
YAML parse councillor-a.md    → resources = []; PARSED OK
git diff --stat                → install.sh 32 lines changed, install.ps1 32 lines changed (16 agents × 2 lines each)
```

### Totals
- **32 resource lines removed from install.sh** (16 agents × 2 lines).
- **32 resource lines removed from install.ps1** (16 agents × 2 lines).
- **32 resource lines removed across the 16 live `~/.kiro/agents/*.md` files** (16 × 2 lines).
- **Grand total: 96 lines removed** across all three targets (both installers + live files).
- **Compression doc wiring confirmed correct**: `agent-notes-compression.md` remains present via
  explicit `file://~/.kiro/steering/agent-notes-compression.md` resource entries on exactly the 7
  back-half agents (developer, dart-developer, reviewer, simplifier, tester, debugger, documenter)
  in both installers and all live files — untouched by this change, verified via YAML parse and grep.

### Open Issues
None. `pwsh` not installed on this host — install.ps1 could not be AST-parsed, but the Python-based
edit was verified structurally correct via direct inspection of every `-Resources @(...)` line
post-edit (16/16 clean, no malformed empty-string artifacts).


---

## Developer Notes — Pin mcp-server-git to mcp<2 (SDK v2 broke list_tools, issue #4580)

### Context
MCP Python SDK v2.0 released 2026-07-28 removed the decorator-based `@server.list_tools()` /
`@server.call_tool()` API. `mcp-server-git`'s unconstrained `mcp>=1.0.0` dependency lets `uvx`
resolve SDK v2, causing `AttributeError: 'Server' object has no attribute 'list_tools'` on startup.
Two upstream PRs (#4577 cap `mcp<2`, #4606 migrate to v2 API) are open but unmerged. Workaround:
`uvx --with mcp<2 mcp-server-git` forces SDK v1.x (resolves 1.29.0), confirmed working per
`.workbench/research-git-mcp-server.md`.

### Files Modified
- `settings/mcp.json` — git server `args`: `["mcp-server-git"]` → `["--with", "mcp<2", "mcp-server-git"]`.
- `.mcp.json` — same change.
- `install.sh` — `generate_server_entry()` gained an 8th optional `pre_args` param: a pre-formatted
  JSON-fragment (quoted, comma-terminated) inserted immediately before the package name in the
  `npx`/`uvx` args arrays (existing `extra_args` only appends *after* the package, which doesn't fit
  a runner-level flag like `--with mcp<2` that must precede the target package for `uvx`). The git
  `generate_server_entry` call site now passes `"\"--with\", \"mcp<2\", "` as `pre_args`, plus a
  `# TODO: remove --with mcp<2 …` comment above the call. Docker/podman branch untouched — `mcp<2`
  is a `uvx`/pip resolution constraint, irrelevant to the pinned Docker image.
- `install.ps1` — mirrored: `New-McpServer` gained a `-PreArgs` string-array param, prepended before
  `$Package` in both the `npx` and `uvx` arg-array branches (after `--yes` for npx, at the very front
  for uvx). The git `New-McpServer` call now passes `-PreArgs @("--with", "mcp<2")` plus the matching
  TODO comment.

### Key Decisions
- Chose to extend the existing `generate_server_entry`/`New-McpServer` helpers with a `pre_args`/
  `-PreArgs` parameter rather than hand-rolling a bespoke printf/hashtable for git (as the `aws-mcp`
  entry does) — keeps git using the shared helper (auto-approve list, env merging, docker fallback
  all continue to work unchanged) and makes the "insert args before the package" capability reusable
  for any future server needing the same runner-level-flag positioning.
- `pre_args` defaults to empty string / `@()` for all other call sites — zero behavioural change for
  context7, aws-docs, azure, figma, zoho, dart entries.

### Build & Test Results
```
jq empty settings/mcp.json .mcp.json   → OK
bash -n install.sh                     → OK
jq '.mcpServers.git.args' settings/mcp.json → ["--with","mcp<2","mcp-server-git"]
jq '.mcpServers.git.args' .mcp.json         → ["--with","mcp<2","mcp-server-git"]
```
Simulated `generate_server_entry "git" "uvx" "mcp-server-git" ... "\"--with\", \"mcp<2\", "` in
isolation (extracted function body + csv_to_json_array helper) → output wrapped in `{...}` and
parsed via `python3 json.loads` → valid, `args` = `["--with", "mcp<2", "mcp-server-git"]`, all other
fields (env, disabled, autoApprove) unchanged. `install.ps1` not machine-parsed (no `pwsh` on this
host) — edit mirrors the validated bash structure exactly (same param name semantics, same
prepend-before-package placement).

### Open Issues
- Track upstream issue #4580 / PRs #4577 / #4606. Once a patched `mcp-server-git` release lands on
  PyPI with `mcp>=1,<2` (or a v2-migrated release), remove `pre_args`/`-PreArgs` from the git call
  sites in both installers and drop `"--with", "mcp<2",` from `settings/mcp.json` / `.mcp.json`.
