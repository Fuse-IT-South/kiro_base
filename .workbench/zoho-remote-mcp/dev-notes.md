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
