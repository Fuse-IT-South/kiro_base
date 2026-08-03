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
