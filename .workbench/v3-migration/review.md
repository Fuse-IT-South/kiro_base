# Review — v3-migration

**Branch:** feat/v3-migration  
**Reviewer:** reviewer  
**Date:** 2026-07-30  
**Pass:** 2 (Correctness / Security / Architecture)

---

## ⚠️ Issues Requiring Fixes Before Merge

Two Critical issues must be resolved before this branch can be merged:

1. **[CRITICAL-1]** `generate_agent()` in `install.sh` — missing newline between `resources_list` and `perms_yaml` produces invalid YAML for all agents with a non-empty permissions block. (Confirmed by the verify wave.)
2. **[CRITICAL-2]** `settings/permissions.yaml` template uses wrong schema keys (`path:`, `command:`, `server:`) instead of `match:` — inconsistent with the v3 spec documented in `researcher-v3-findings.md` and inconsistent with the agent-embedded permissions blocks in `install.sh`/`install.ps1` which correctly use `match:`.

One Important issue should be fixed before merge:

3. **[IMPORTANT-1]** `HOOK_JSON_COUNT` is initialised only inside the `if [[ -d "$HOOKS_SRC" ]]` block in `install.sh`. If the hooks directory is absent, the variable is never set, and `set -euo pipefail` will abort at the summary `echo` on line 1261 with "unbound variable".

---

## Simplification Summary

No simplification changes applied — this is a configuration-generation repository with no application code. The shell and PowerShell scripts are already structured clearly after the migration rewrite. Pass 1 deferred entirely.

---

## Issues

### [CRITICAL] YAML boundary bug: missing newline between resources_list and perms_yaml

**File:** `install.sh`, `generate_agent()` write block, lines 877–878

The write block uses:
```bash
printf '%s' "${resources_list}"
printf '%s' "${perms_yaml}"
```

`resources_list` is populated via `$(printf '...\n  - ...\n')`. Bash command substitution (`$()`) strips all trailing newlines. When `permissions_block` is non-empty, the last resource list-item and `permissions:` are concatenated on the same line:
```
  - skill://.kiro/skills/*/SKILL.mdpermissions:
```

This produces invalid YAML. The `permissions:` key is consumed into the last resource list-item value; the entire permissions block is silently absent in the generated file. `yaml.safe_load` raises `ParserError: expected <block end>`.

**Affected agents:** All agents with a non-empty `permissions_block` — developer, dart-developer, reviewer, simplifier, tester, debugger, researcher, documenter, project-manager, and all three councillors via `_READONLY_PERMS`. Only supervisor, designer, planner, and council-master are unaffected (empty permissions block).

**Fix:** Insert `printf '\n'` between the two printf calls in the write block:
```bash
printf '%s' "${resources_list}"
printf '\n'
printf '%s' "${perms_yaml}"
```
Or ensure `resources_list` always ends with a newline by appending it at the call sites, but the printf separator is simpler and less error-prone.

**Note:** The equivalent PowerShell `New-AgentMarkdown` function is NOT affected — it builds a `$parts` array and joins with `"`n"`, which always produces a newline before `permsYaml`. Only the bash `generate_agent` is broken.

---

### [CRITICAL] settings/permissions.yaml uses wrong schema keys

**File:** `settings/permissions.yaml`

The v3 permissions schema documented in `.workbench/v3-migration/researcher-v3-findings.md` (sourced from `https://kiro.dev/docs/cli/v3/permissions`) uses `match:` as the value-selector key for ALL capability types:

```yaml
# Correct v3 schema (from researcher findings)
- capability: shell
  effect: allow
  match:
    - "git *"
- capability: fs_write
  effect: allow
  match:
    - "src/**"
- capability: mcp
  effect: allow
  match:
    - "context7/*"
```

The `settings/permissions.yaml` template uses three different keys instead:

| Line | Template uses | v3 spec says |
|------|--------------|--------------|
| shell rules | `command: "git *"` | `match:` with list |
| fs_write rules | `path: "src/**"` | `match:` with list |
| mcp rules | `server: context7` | `match: ["context7/*"]` |

The agent-embedded permission blocks in `install.sh` and `install.ps1` correctly use `match:` throughout, consistent with the v3 spec. The template is the outlier and will produce permissions files that fail or silently misbehave in v3.

Additionally, the researcher's CI example uses no `version:` key at the top level, but the template includes `version: v1`. This may be correct, but it was not in the researched spec examples — flag for v3-GA verification.

**Fix:** Rewrite `settings/permissions.yaml` to use `match:` lists for all rules, mirroring the agent-embedded blocks:
```yaml
version: v1

rules:
  - capability: shell
    effect: allow
    match:
      - "git *"
      - "npm *"
      - "npx *"
      - "node *"
      - "python *"
      - "python3 *"
      - "pytest *"
      - "uvx *"

  - capability: fs_read
    effect: allow
    match:
      - "**"

  - capability: fs_write
    effect: allow
    match:
      - "src/**"
      - "tests/**"
      - "test/**"
      - ".workbench/**"
      - ".kiro/specs/**"

  - capability: fs_write
    effect: deny
    match:
      - ".env"
      - ".env.*"
      - "secrets/**"
      - "~/.kiro/settings/**"

  - capability: mcp
    effect: allow
    match:
      - "context7/*"
      - "git/*"
      - "github-grep/*"
```

---

### [IMPORTANT] HOOK_JSON_COUNT unbound variable when hooks directory is absent

**File:** `install.sh`, lines 773–793 and 1261

`HOOK_JSON_COUNT` is initialised inside `if [[ -d "$HOOKS_SRC" ]]; then` at line 774. The `else` branch (hooks directory not found) skips this initialisation entirely. With `set -euo pipefail` active, the summary `echo` at line 1261 referencing `${HOOK_JSON_COUNT}` will abort with:
```
bash: HOOK_JSON_COUNT: unbound variable
```

This only triggers when `HOOKS_SRC` directory is absent (e.g. a bare install without the hooks directory), which is an edge case but still a script correctness issue.

The PowerShell equivalent correctly initialises `$HookJsonCount = 0` at line 639, unconditionally before any conditionals.

**Fix:** Initialise `HOOK_JSON_COUNT=0` before the `if [[ -d "$HOOKS_SRC" ]]` block:
```bash
# Install v3 standalone hook JSON files into ~/.kiro/hooks/.
log_blank; log_info "Installing standalone hook definitions..."
HOOK_JSON_COUNT=0   # ← add this line here
if [[ -d "$HOOKS_SRC" ]]; then
  for hook_json in ...
```

---

### [SUGGESTION] council-master missing subagent tag

**File:** `install.sh` and `install.ps1`, council-master call sites

`council-master`'s prompt (`agents/council-master.md`) explicitly states: "Invoke `councillor-a`, `councillor-b`, and `councillor-c` as subagents with identical context." The v3 agent config only lists `read write` — no `subagent` tag.

In v3, the `subagent` tag is required to spawn other agents. Without it, council-master cannot fulfil its core function of parallel councillor invocation.

Note: this was also missing in v2 (v2 tools list was `["fs_read","fs_write","grep","glob"]` — no `subagent`). If council-master worked in v2 without `subagent`, it may be that the CLI permitted subagent invocation regardless of the tool list. However, v3's stricter tag-based model may now enforce this. The dev notes did not investigate this.

**Suggested fix:** Add `subagent` to council-master's tools list in both installers:
```bash
# install.sh
"read write subagent" \
```
```powershell
# install.ps1
-Tools @("read", "write", "subagent") `
```

This was a pre-existing gap in v2; flagging as a Suggestion rather than Important because v2 behaviour is unknown but carry-over risk is real in v3.

---

### [SUGGESTION] _READONLY_PERMS label is misleading — debugger has shell tag

**File:** `install.sh` and `install.ps1`

The variable `_READONLY_PERMS` (bash) / `$ReadonlyPerms` (ps1) is applied to `debugger`, `researcher`, `documenter`, and `project-manager` — but the comment says "assessment-only agents." Three of those four agents have non-read tools:
- `debugger`: `read shell` — has shell, no shell allow rules in `_READONLY_PERMS`
- `researcher`: `read write web` — has write, only fs_write deny in `_READONLY_PERMS`
- `documenter`: `read write` — has write, only fs_write deny in `_READONLY_PERMS`

The result is that `debugger` can invoke shell commands (via the `shell` tag) but without explicit allow rules, every shell command will prompt or be denied by default in v3 — which may or may not be the intended UX.

This is not a security problem (deny rules are present for sensitive paths), but it is an architectural inconsistency. If the intent is "shell is available but requires manual approval every time," that should be documented. If the intent is "debugger gets git read-only shell access," add a shell allow rule for `git *`.

**Suggested fix (if explicit allow is desired):** Give `debugger` a dedicated permissions block with `shell allow` for `git *` and `git log *` only — matching its investigation-only role.

---

### [SUGGESTION] .env.* deny in agent permissions but not in embedded developer block

**File:** `install.sh`, `_DEV_PERMS` heredoc (around line 982); `settings/permissions.yaml`

Wave 3 added `.env.*` as a deny rule in `settings/permissions.yaml`, beyond the literal task spec (which only listed `.env`). However, the agent-embedded `_DEV_PERMS`, `_REVIEWER_PERMS`, `_SIMPLIFIER_PERMS`, `_READONLY_PERMS`, and the tester inline block all deny only `.env` — not `.env.*`. The `.env.local`, `.env.production`, `.env.test` etc. files are not covered by the agent-level deny rules.

The dev notes flagged this for reviewer confirmation. **Recommendation:** extend all agent-level deny lists to include `.env.*` for consistency with the global template.

---

### [SUGGESTION] ps1 MCP parity gap (pre-existing, not introduced here)

**File:** `install.ps1`, MCP generation block

The PowerShell installer is still missing `aws-mcp` and `zoho` MCP server entries in its MCP generation block. This was a pre-existing gap documented in Wave 1, 2, and 3 dev notes. Flagged here for tracking; Wave 4 or a dedicated fix PR should address it.

---

## Checklist Against Review Focus

| # | Focus | Result |
|---|-------|--------|
| (a) | v3 agent frontmatter format correct per research | **PASS** — `name`, `model`, `tools`, `mcpServers`, `resources`, `permissions`, `welcomeMessage` fields all present and structured correctly per researcher findings. |
| (b) | `allowedTools` fully removed | **PASS** — Zero occurrences in install.sh, install.ps1 (confirmed by verify wave and manual grep). |
| (c) | Tag mapping correct | **PASS** — `fs_read/grep/glob → read`, `fs_write → write`, `shell → shell`, `web_search/web_fetch → web`, `subagent → subagent`. MCP tags (`@context7`, `@dart`, `@git`, `@zoho`, `@aws-mcp`) preserved unchanged. `code → @builtin` with TODO(v3-GA) comment. |
| (d) | Permissions deny-by-default, no agent got capability:all | **PASS** — No agent has `capability: all`. All agents have explicit `fs_write deny` for `.env`, `secrets/**`, `~/.kiro/settings/**`. Only `permissions-ci.yaml` has `capability: all`, clearly labelled CI-only. |
| (e) | Hooks extracted correctly, inject_caveman_hook fully removed | **PASS** — Zero occurrences of `inject_caveman_hook`, `New-AgentJson`, `agentSpawn`, embedded `"hooks"` blocks. `hooks/caveman-spawn.json` and `hooks/developer-git-status.json` are valid v3 standalone hook files. |
| (f) | Model names parameterized | **PASS** — `MODEL_SONNET`/`MODEL_OPUS` in bash, `$ModelSonnet`/`$ModelOpus` in ps1. All agent call sites reference variables, not hardcoded strings. |
| (g) | install.sh / install.ps1 parity | **MOSTLY PASS** — All agent configs, permissions blocks, hook installation, and summary output are mirrored. Known pre-existing gap: ps1 MCP block missing aws-mcp and zoho server entries (predates this branch). |
| (h) | Agent PROMPT content unchanged, .workbench runtime files untouched | **PASS** — `git diff v2-final...feat/v3-migration -- agents/` is empty. `.workbench/` is not in the diff. |
| (i) | No secrets committed | **PASS** — Grep of diff for `api_key`, `secret`, `password`, `token`, `private_key`, `credential` shows only deny-rule path strings (`secrets/**`), not actual secret values. |

---

## Verdict

**Requires fixes.**

Address CRITICAL-1 (YAML newline bug in `generate_agent`), CRITICAL-2 (`settings/permissions.yaml` schema keys), and IMPORTANT-1 (`HOOK_JSON_COUNT` unbound variable) before merge. The rest of the migration is well-structured, parity between bash and PowerShell is solid, and the security posture (deny-by-default with explicit allow-lists, no `capability:all` in agent configs, secrets protected) meets the council's requirements.

---

## Review — tidy commit `9cf5dad` (post-tidy verification)

**Reviewer:** reviewer  
**Date:** 2026-07-30  
**Scope:** Only the diff introduced by commit `9cf5dad` (`install.sh`, `install.ps1`; `dev-notes.md` doc-only).

**Verdict: PASS — no Critical or Important issues. All four checks verified independently.**

### (1) council-master `subagent` tag — PASS
- `install.sh:940` → `"read write subagent"`.
- `install.ps1:835` → `-Tools @("read", "write", "subagent")`.
- Councillors left read-only: `councillor-a/b/c` all `"read"` in install.sh (lines 948/959/970 → tools arg `"read"`) and `-Tools @("read")` in install.ps1 (lines 844/853/862).
- Sanity grep: no `subagent` token anywhere near any councillor definition (NONE).

### (2) `.env.*` deny parity — PASS
Every agent-embedded `fs_write` deny block now denies `.env`, `.env.*`, `secrets/**`, `~/.kiro/settings/**`. Counts: `.env.*` = 5 and `.env` = 5 in **both** files. Blocks checked (full 4-entry context confirmed for each):
- **install.sh:** `_DEV_PERMS`, `_REVIEWER_PERMS`, `_SIMPLIFIER_PERMS`, `_READONLY_PERMS`, tester inline heredoc (lines 1026, 1071, 1114, 1139, 1178).
- **install.ps1:** `$DevPerms`, `$ReviewerPerms`, `$SimplifierPerms`, `$ReadonlyPerms`, `$TesterPerms` (lines 911, 957, 998, 1020, 1051).
Existing `secrets/**` and `~/.kiro/settings/**` entries preserved in all blocks.

### (3) install.ps1 MCP parity + no hardcoded creds — PASS
- `aws-mcp` entry guarded by `if ($EnableAws)` (line 618); args/env/timeout(100000)/transport(stdio)/disabled/autoApprove([]) match install.sh:705 exactly.
- `zoho` entry guarded by `if ($EnableZoho)` (line 638); node + `$ZohoMcpPath` args, `ZOHO_CLIENT_ID/SECRET/REFRESH_TOKEN` env, autoApprove([]) — matches install.sh:720.
- Credential prompts guarded (AWS SSO profile under `EnableAws`; Zoho secrets via `-AsSecureString` under `EnableZoho`).
- Placeholder-only fallbacks: `your-client-id`, `your-client-secret`, `your-refresh-token`, `/path/to/zoho-projects-mcp/dist/index.js`. Secret scan (`1000.<hex>`, `AKIA…`, long hex) across both installers → **no real credentials found**.

### (4) `bash -n install.sh` — PASS (syntax OK).

**Minor / non-blocking:** none.

---

## README.md CLI-command review (commit ac832bf)

**Verdict: CLEAN — approved. No Critical or Important issues.**

Verified against `git diff HEAD~1 HEAD -- README.md` and grep:

1. **`kiro agent run`** — grep: 0 matches. ✅ Bogus command fully removed (was in CLI Workflow, Useful CLI Commands x2, Verify installation, Zoho triggering).
2. **Agent-launch examples** — all use documented real commands per researcher-v3-findings.md §"v3 Agent Discovery": `kiro-cli --v3 --agent <name>`, `kiro-cli --agent <name>`, `kiro-cli chat --agent <name>`, `kiro-cli agent set-default`, `/agent swap`. ✅ An explicit note (L240) states there is no `agent run` subcommand and lists the real ones (list/create/edit/validate/migrate/set-default).
3. **`kiro-cli` vs bare `kiro`** — grep `kiro agent list`: 0; `kiro mcp list`: 0. Both now `kiro-cli agent list` / `kiro-cli mcp list`. Grep for backtick-wrapped `kiro <subcommand>`: 0 matches. Remaining bare `kiro` references are intentional (IDE-launcher disambiguation note L128, IDE workflow prose). ✅
4. **v3 requires TUI / no headless v3** — present at L175 ("v3 requires the TUI … `--no-interactive` … not supported by the v3 engine — headless runs use v2"). `--no-interactive` occurrences (3) all correctly tagged v2-only (L153, L175, L232). No remaining claim that `--no-interactive` uses v3. ✅
5. **Claude Code section** — intact; diff does not touch it. Heading present at L620; intro link at L130. ✅

Also confirmed: `settings/permissions-ci.yaml` referenced for CI full-trust (`capability: all`), `--trust-all-tools` correctly noted as removed in v3.
