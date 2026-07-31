## Developer Notes — Wave 1: Agent format migration (install.sh + install.ps1)

### Git Setup
- Tagged `v2-final` on `main` (annotated): `git tag -a v2-final -m "Final Kiro v2 config before v3 migration"`
- Created and switched to branch `feat/v3-migration`

### Files Modified
- `install.sh` — rewrote agent-generation logic; added model variables; removed v2 hook injection
- `install.ps1` — mirrored all changes in PowerShell; added `$EnableZoho` (was missing from original ps1)

### Files NOT Modified (per task scope)
- `agents/*.md` — source prompt files are untouched, as required
- `steering/*.md`, `skills/`, `.claude/`, `hooks/caveman.sh`, `settings/mcp.json` — all unchanged

---

### What Changed in install.sh

**Added** — model name variables (lines ~565-572):
```bash
MODEL_SONNET="claude-sonnet-4.6"
MODEL_OPUS="claude-opus-4.6"
```

**Replaced** — `inject_caveman_hook()` (v2 JSON hook injection) with model variable block.  
Hook injection into agent JSON is now obsolete since we no longer write JSON files. Hook extraction (standalone `~/.kiro/hooks/*.json`) is deferred to Wave 2.

**Replaced** — `generate_agent()` function. Old version: accepted a JSON string, called `jq` to add a `prompt` field, wrote `~/.kiro/agents/<name>.json`, then called `inject_caveman_hook`.

New version: accepts structured shell arguments, reads the source prompt body from `agents/<name>.md` (UNCHANGED), and writes `~/.kiro/agents/<name>.md` = YAML frontmatter + prompt body. No jq required for agent generation.

Output format example (supervisor):
```yaml
---
name: supervisor
description: Single entry point for all work...
model:
tools:
  - read
  - subagent
mcpServers: {}
resources:
  - file://~/.kiro/steering/**/*.md
  - file://.kiro/steering/**/*.md
  - file://.workbench/**/*.md
  - skill://~/.kiro/skills/*/SKILL.md
  - skill://.kiro/skills/*/SKILL.md
welcomeMessage: 'What would you like to build or fix?...'
---

<prompt body from agents/supervisor.md>
```

**All 16 generate_agent call sites** updated to use the new signature (positional args):
```bash
generate_agent <name> <description> <model> <tools_list> <mcp_block> <resources_list> <permissions_block> [welcome]
```

**Tool tag mapping applied** (v2 → v3):
| v2 tools | v3 tag |
|---|---|
| `fs_read`, `grep`, `glob` | `read` |
| `fs_write` | `write` |
| `shell` | `shell` |
| `web_search`, `web_fetch` | `web` |
| `subagent` | `subagent` |
| `code` | `@builtin` (+ TODO comment) |
| `@context7`, `@aws-mcp`, `@dart`, `@git`, `@zoho` | unchanged (already valid v3 MCP tags) |

**Removed fields**: `allowedTools`, `useLegacyMcpJson`, `hooks`, `prompt` (no longer needed — prompt body is in-file)

**`permissions.rules` added** per agent category:
- *Assessment-only* (supervisor, designer, council-master, councillors, planner, reviewer, researcher, debugger, documenter, project-manager): deny-by-default with explicit `fs_write deny` for `.env`, `secrets/**`, `~/.kiro/settings/**`
- *Code-writing* (developer, dart-developer, simplifier): `shell allow` for `git *`, `npm *`, `npx *`, `node *`, `python *`, `uvx *`, `pytest *`; `fs_write allow` for common paths; universal `fs_write deny` for sensitive paths
- *Tester*: `shell allow` for test runners + `fs_write allow` scoped to test directories

**Conditional tool injection preserved**:
- `AWS_AGENT_TOOL` still appended to developer and dart-developer tools lists when `ENABLE_AWS=true`
- `ZOHO_AGENT_TOOL` still appended to project-manager tools list when `ENABLE_ZOHO=true`

**TODO comments added** (3 locations):
- `# TODO(v3-GA): confirm @builtin tag for the 'code' tool` — on developer, dart-developer, simplifier call sites
- `# TODO(v3-GA): confirm exact model IDs once v3 exits Early Access` — in model variable block

---

### What Changed in install.ps1

All changes mirror install.sh:

**Added** — `$ModelSonnet` / `$ModelOpus` variables (lines ~616-617)

**Added** — `$EnableZoho` prompt in Optional Components section (was missing from original ps1 — pre-existing gap now fixed for parity)

**Replaced** — `New-AgentJson` function with `New-AgentMarkdown` function. Same output format as bash version: writes `$KiroHome\agents\<name>.md` = YAML frontmatter + prompt body. Removed caveman hook injection logic entirely.

**All 15 `New-AgentJson` call sites** replaced with `New-AgentMarkdown` calls. dart-developer remains conditional on `$EnableDart`. project-manager appends `@zoho` to tools when `$EnableZoho` is true.

---

### Key Decisions

1. **`inject_caveman_hook` removed, not stubbed.** The function injected into the `hooks.agentSpawn` JSON field which no longer exists in v3 Markdown format. Wave 2 will add standalone hook JSON files. Removing it cleanly is safer than leaving a no-op stub.

2. **`resources:` header printed explicitly.** The call sites pass pre-indented `  - file://...` lines; the function adds the `resources:` key. This keeps call sites clean and mirrors the ps1 approach.

3. **`mcp_block` passed as empty string for all agents.** All agents use `mcpServers: {}` — the MCP config is driven by `~/.kiro/settings/mcp.json`, not per-agent blocks. This matches the original v2 intent where `"mcpServers": {}` and `"useLegacyMcpJson": true` was the pattern.

4. **`planner` and `reviewer` get `read write` instead of read-only.** Both write output files (task.md, review.md) as part of their core function. Giving them write+deny-sensitive is more accurate than treating them as pure read-only agents.

5. **`designer` gets `subagent`.** Original had `subagent` in v2 tools list — preserved.

6. **`supervisor` model left empty.** Original was `"model": null`. In v3 YAML, `model:` with no value means "use default". Preserved as-is.

---

### Library Docs Consulted (Context7)
None — this task involved only shell/PowerShell scripting against a known target format defined in `researcher-v3-findings.md`. No third-party library APIs were called.

---

### Build & Test Results

```
bash -n install.sh  →  exit 0 (SYNTAX OK)
pwsh not available  →  PS parse check skipped (noted in task)
```

Structural checks:
- Zero occurrences of `allowedTools`, `useLegacyMcpJson`, `inject_caveman_hook` in install.sh ✓
- Zero occurrences of `New-AgentJson` in install.ps1 ✓
- 16 `generate_agent` call sites in install.sh (15 core + 1 dart conditional) ✓
- 17 `New-AgentMarkdown` references in install.ps1 (1 definition + 15 calls + 1 dart conditional call) ✓
- `MODEL_SONNET` / `MODEL_OPUS` used in install.sh; `$ModelSonnet` / `$ModelOpus` used in install.ps1 ✓

---

### Open Issues / Notes for Reviewer

1. **`@builtin` tag** — used for the `code` tool on developer, dart-developer, simplifier. Tagged with `TODO(v3-GA)` comments. The research says `code → @builtin (or *)`. If v3-GA changes this, it's a one-line fix per agent call site.

2. **Model IDs** — `claude-sonnet-4.6` / `claude-opus-4.6` are parameterised. User confirmed these are accepted by v3. Tagged with `TODO(v3-GA)` in the variable block.

3. **Hook extraction (Wave 2 deferred)** — `caveman.sh` is still copied to `~/.kiro/hooks/` (the `.sh` copy loop is unchanged) but no standalone `~/.kiro/hooks/caveman-spawn.json` is written yet. The `agentSpawn` behaviour is gone until Wave 2 installs the standalone hook files.

4. **`$EnableZoho` in install.ps1** — added as part of this wave since it was missing from the original and `$PmTools` references it. The Zoho MCP server entry in the ps1 MCP generation block is also missing from the original (pre-existing gap) — flagged for Wave 3 (MCP config audit).

5. **`description:` quoting** — description strings with apostrophes (council-master "devil's advocate") use double-quoted YAML values in bash (`printf 'description: %s\n'`). YAML allows unquoted strings with apostrophes as long as the string doesn't start with a special YAML character. Reviewer should confirm this parses correctly in v3's YAML loader.

---

### Final Commit

```
b508ef1 feat(install): emit v3 agent format (tags + permissions, markdown frontmatter)
Branch: feat/v3-migration
Tag:    v2-final (on main — escape hatch to pre-migration state)
```

Post-commit fix included in amended commit: `AWS_AGENT_TOOL` and `ZOHO_AGENT_TOOL` variables
corrected from v2 JSON-inline format (`',"@aws-mcp"'`) to v3 space-separated tag format (`' @aws-mcp'`).

---

## Developer Notes — Wave 2: Hook extraction to v3 standalone format

### Files Created
- `hooks/caveman-spawn.json` — v3 standalone hook: `SessionStart` trigger fires `~/.kiro/hooks/caveman.sh` (the caveman persona script). Replaces the former `inject_caveman_hook()` injected-into-agent-JSON approach.
- `hooks/developer-git-status.json` — v3 standalone hook: `SessionStart` trigger runs `git status --short && echo '---' && git branch --show-current`. Replaces the former inline `"hooks": { "agentSpawn": [...] }` block that was embedded in the developer and dart-developer agent configs.

### Files Modified
- `install.sh` — replaced the single hook-copy block (`.sh` files only) with two distinct blocks: (1) copy `.sh` scripts and `chmod +x`, (2) copy `hooks/*.json` into `~/.kiro/hooks/` with timestamped backup of any existing file. Added `HOOK_JSON_COUNT` variable; added "Hooks installed" line to the Installation Summary section.
- `install.ps1` — mirrored install.sh changes. Replaced `Get-ChildItem *` (all files) with two loops: `.sh` files and `.json` files separately. JSON copy block backs up existing files before overwriting. Added `$HookJsonCount` variable; added "Hooks installed" line to the Installation Summary section.

### Files NOT Modified
- `.kiro/hooks/fuseit-review-requirements-md.kiro.hook` — left unchanged per council decision: IDE hooks use their own schema.
- `.kiro/hooks/fuseit-spec-alignment-check.kiro.hook` — left unchanged per council decision.
- `hooks/caveman.sh` — the shell script itself is unchanged; only the registration mechanism changed.
- All `agents/*.md` source files — untouched.

### Key Decisions

1. **Separate copy loops for `.sh` and `.json`** — the original ps1 block copied ALL files from the hooks directory, which would have worked, but splitting them makes intent explicit: `.sh` files get `+x` on Unix; `.json` files get backup-before-overwrite semantics. The bash script also now correctly uses the `chmod +x` path for `.sh` only.

2. **Backup on overwrite for JSON hooks** — idempotent re-runs are a design goal of this installer. Backing up existing `~/.kiro/hooks/*.json` before overwriting preserves any local user customisations and matches the pattern used for `mcp.json`. Backup file name includes a `yyyyMMddHHmmss` timestamp to avoid collisions on rapid re-runs.

3. **`HOOK_JSON_COUNT` initialised in the hooks block** — because the block is conditional (`if [[ -d "$HOOKS_SRC" ]]`), the counter must be initialised inside the else-safe path. Since bash `set -euo pipefail` is active, referencing an unset variable would abort. The counter is initialised to `0` before the inner loop and only reaches the summary if the block runs.

4. **Wave 1 already removed `inject_caveman_hook()`** — confirmed zero occurrences of `inject_caveman_hook`, `agentSpawn`, and embedded `"hooks"` blocks in both installers. No further removal was needed for this wave.

5. **IDE hooks untouched** — `.kiro/hooks/*.kiro.hook` files verified unmodified. They use a different schema (`version: "1"`, `when`/`then` structure) specific to the Kiro IDE runtime. The CLI v3 standalone hook format uses `version: "v1"` and `trigger`/`action`. These are separate concerns and must not be mixed.

### Library Docs Consulted (Context7)
None — this task involved only shell/PowerShell scripting and JSON authoring.

### Build & Test Results

```
jq empty hooks/caveman-spawn.json       → exit 0  PASS
jq empty hooks/developer-git-status.json → exit 0  PASS
bash -n install.sh                      → exit 0  PASS
grep inject_caveman_hook install.sh     → no matches CLEAN
grep inject_caveman_hook install.ps1    → no matches CLEAN
grep agentSpawn install.sh              → no matches CLEAN
grep agentSpawn install.ps1             → no matches CLEAN
```

### Final Commit

```
63b5f4f feat(hooks): extract hooks to v3 standalone files
Branch: feat/v3-migration
4 files changed, 55 insertions(+), 3 deletions(-)
  create mode 100644 hooks/caveman-spawn.json
  create mode 100644 hooks/developer-git-status.json
  modified: install.sh
  modified: install.ps1
```

### Open Issues / Notes for Reviewer
1. **Wave 2 complete** — caveman hook and developer git-status hook are now registered as v3 standalone files. They will be picked up globally from `~/.kiro/hooks/` on CLI 2.13+ (SessionStart trigger fires in every workspace).
2. **`.kiro.hook` conversion deferred** — task.md sub-task 2D explicitly deferred to an open question. Reviewer should confirm the council decision stands: IDE hooks stay as-is.
3. **ps1 Zoho MCP server entry** — the ps1 MCP generation block still lacks the `aws-mcp` and `zoho` server entries (pre-existing gap from original install.ps1). Flagged in Wave 1 notes. Wave 3 (MCP config audit) should address this.

---

## Developer Notes — Wave 3: Permissions template + MCP audit + workbench future-proofing

### Files Created
- `settings/permissions.yaml` — DENY-BY-DEFAULT standard Fuse IT developer config. Shell allow-list: `git *`, `npm *`, `npx *`, `node *`, `python *`, `python3 *`, `pytest *`, `uvx *`. `fs_read allow **`. `fs_write allow` for `src/**`, `tests/**`, `test/**`, `.workbench/**`, `.kiro/specs/**`. Explicit `fs_write deny` for `.env`, `.env.*`, `secrets/**`, `~/.kiro/settings/**`. MCP allow for `context7`, `git`, `github-grep`. Total: 17 rules.
- `settings/permissions-ci.yaml` — CI/headless ONLY permissive config: single rule `capability: all, effect: allow`. Header comment explicitly labels this as CI-only and warns against developer-machine use.

### Files Modified
- `install.sh` — added `# ── Permissions` section before `# ── Skills`. Prompts user (default: `n`) whether to install CI permissions. Backs up existing `~/.kiro/settings/permissions.yaml` before overwriting (same pattern as mcp.json backup). Added `Permissions config:` line to Installation Summary.
- `install.ps1` — mirrored all install.sh changes in PowerShell. Uses `Read-YesNo` prompt (default `n`), `Test-Path` backup guard, `Copy-Item -Force`. Added `Permissions config:` to Summary.
- `steering/workbench-protocol.md` — added one `## Future-Proofing: SPEC_DIR and HANDOFF_DIR Logical Names` section at the end of the Rules block. Defines SPEC_DIR (structured planning artefacts) and HANDOFF_DIR (runtime communication artefacts) as logical names that both resolve to `.workbench/<task>/` today. Documents the named escape hatch without changing any agent behaviour or paths.

### Files NOT Modified (per task scope)
- `settings/mcp.json` — no functional change; see MCP Audit below.
- `.mcp.json` — no functional change; see MCP Audit below.
- All `agents/*.md`, `hooks/`, `steering/` (except workbench-protocol.md) — untouched.

### Key Decisions

1. **Default permissions prompt is `n` (standard config)**. The task spec says "default standard." `prompt_yesno` returns success for `y`, failure for `n`. The logic sets `INSTALL_CI_PERMS=false` and guards with `|| true` to match the existing Optional Components pattern in install.sh.

2. **`fs_write deny` for `.env.*`** — the task spec listed `.env` only, but `.env.local`, `.env.production`, etc. are equally sensitive. Added `.env.*` as a second deny rule. Reviewer should confirm this is desirable.

3. **`python3 *` added alongside `python *`** — macOS exposes `python3` as the primary Python binary. Both are allow-listed so agents work regardless of the system Python symlink convention.

4. **`fs_write allow` for `test/**` alongside `tests/**`** — projects use both names (`tests/` is Python convention, `test/` is common in JS/TS). Both added to avoid confusion.

5. **MCP allow-list is minimal (context7, git, github-grep)** — the wave spec says exactly these three. Additional servers (aws-mcp, zoho) are intentionally excluded from the default allow-list; teams that use them should extend permissions.yaml locally. This matches the council's "deny-by-default" directive.

6. **SPEC_DIR/HANDOFF_DIR paragraph** — placed after the Rules list (before the file ends) as a distinct `##` section. No existing text was changed. The paragraph explicitly states "Do not act on this distinction today" to avoid any agent interpreting it as a live path convention.

### MCP Audit (sub-task 5)

**Files audited:** `settings/mcp.json` and `.mcp.json`

**Findings:**

| File | Servers | Structure |
|---|---|---|
| `settings/mcp.json` | context7, aws-docs, aws-mcp, zoho | `{"mcpServers": {...}}` with `command`, `args`, `env`, `disabled`, `autoApprove` per server; `aws-mcp` also has `timeout` and `transport` |
| `.mcp.json` | context7, aws-docs, aws-mcp, zoho | Same `{"mcpServers": {...}}` root structure; minor diff: no `disabled`/`autoApprove` fields (Claude Code schema omits them) |

**v3 compatibility verdict: NO BREAKING CHANGE REQUIRED.** The `{"mcpServers": {...}}` structure is identical to v2. Kiro v3 documented optional new fields (`oauth`, `disabledTools`) but the existing fields remain valid. The installer-generated `~/.kiro/settings/mcp.json` will continue to work unchanged.

**Pre-existing gap (from Wave 1/2 notes, confirmed):** The install.ps1 MCP generation block is missing `aws-mcp` and `zoho` server entries that exist in install.sh. This is a pre-existing parity gap — not introduced by this wave. It is documented here and flagged for Wave 4 or a separate cleanup PR.

**No functional changes made to either MCP file.**

### Library Docs Consulted (Context7)
None — this task involved only YAML authoring, shell/PowerShell scripting, and documentation. No third-party library APIs were called.

### Build & Test Results

```
npx js-yaml settings/permissions.yaml     → exit 0  PASS (valid YAML, 17 rules)
npx js-yaml settings/permissions-ci.yaml  → exit 0  PASS (valid YAML, 1 rule)
bash -n install.sh                        → exit 0  PASS
jq empty settings/mcp.json               → exit 0  PASS
jq empty .mcp.json                        → exit 0  PASS
```

### Final Commit

```
15f57fb feat(permissions): add v3 permissions.yaml templates and install step
Branch: feat/v3-migration
5 files changed, 191 insertions(+)
  create mode 100644 settings/permissions-ci.yaml
  create mode 100644 settings/permissions.yaml
  modified: install.ps1
  modified: install.sh
  modified: steering/workbench-protocol.md
```

### Open Issues / Notes for Reviewer
1. **`.env.*` deny rule** — extended beyond the literal task spec. Reviewer should confirm `.env.*` glob is desired alongside `.env` explicit deny.
2. **ps1 MCP parity gap** — install.ps1 still lacks `aws-mcp` and `zoho` MCP server generation. Pre-existing; not introduced here. Recommend Wave 4/5 or dedicated fix PR.
3. **permissions.yaml YAML spec version** — used `version: v1` to mirror the hook JSON files. If Kiro v3 uses a different schema version identifier, this may need updating. Tagged for v3 GA verification.
4. **MCP `oauth`/`disabledTools` fields** — noted as optional v3 additions in the audit. No action taken; teams can add them to project-level `mcp.json` overrides if needed.

---

## Developer Notes — Phase-1 Verification Wave

**Date:** 2026-07-30  
**Branch:** feat/v3-migration  
**Role:** verify (read-only audit — no code changes made)

---

### Check Results

#### Check 1 — `bash -n install.sh` syntax check
```
bash -n install.sh
EXIT: 0
```
**PASS** — no syntax errors.

---

#### Check 2 — PowerShell parse-check of install.ps1
```
which pwsh → not found (EXIT:1)
```
**SKIPPED** — `pwsh` not available on this machine.

---

#### Check 3 — `jq empty` on hook files
```
jq empty hooks/caveman-spawn.json      EXIT: 0
jq empty hooks/developer-git-status.json  EXIT: 0
```
**PASS** — both hook files are valid JSON.

---

#### Check 4 — YAML parse of permissions files
`python3 -c 'import yaml'` failed (no system pyyaml). Used `uvx --with pyyaml` as equivalent:
```
uvx --with pyyaml python3 -c 'import yaml; yaml.safe_load(open("settings/permissions.yaml"))'   → OK  EXIT: 0
uvx --with pyyaml python3 -c 'import yaml; yaml.safe_load(open("settings/permissions-ci.yaml"))' → OK  EXIT: 0
```
**PASS** — both YAML files parse cleanly.

---

#### Check 5 — Simulate `generate_agent` output for `researcher`

Dry-ran the `generate_agent` function from `install.sh` (lines 812–893) manually with bash, substituting `researcher` arguments. The simulated frontmatter output:

```yaml
---
name: researcher
description: Research specialist covering API documentation, web and technical research, and academic deep dives. ...
model: claude-sonnet-4.6
tools:
  - read
  - write
  - web
mcpServers: {}
resources:
  - file://~/.kiro/steering/**/*.md
  - file://.kiro/steering/**/*.md
  - skill://~/.kiro/skills/*/SKILL.md
  - skill://.kiro/skills/*/SKILL.mdpermissions:   ← BUG HERE
  rules:
    - capability: fs_write
      effect: deny
      match:
        - ".env"
        - "secrets/**"
        - "~/.kiro/settings/**"
welcomeMessage: '...'
---
```

**FAIL — YAML boundary bug detected.**

Root cause: `resources_list` is built via `$(printf '...\n')`. Bash command substitution strips all trailing newlines. So `resources_list` has no trailing newline. The `generate_agent` write block uses `printf '%s' "${resources_list}"` followed immediately by `printf '%s' "${perms_yaml}"`. Without a separator newline, the last resource line and `permissions:` run together on the same line:

```
  - skill://.kiro/skills/*/SKILL.mdpermissions:
```

This produces invalid YAML. The `permissions:` key is concatenated into the last list item value, so the entire `permissions` block is silently consumed as part of the resources list value. Result: the generated agent file will fail YAML parsing in the Kiro agent loader, and the `permissions` rules will be absent.

**Confirmed repro:** Running `uvx --with pyyaml python3` against the simulated file yields:
```
yaml.parser.ParserError: while parsing a block collection ...
  expected <block end>, but found '?'
```

Sub-checks (with this bug noted):

| Sub-check | Result |
|---|---|
| `name` field present | PASS |
| `description` field present | PASS |
| `model` uses `MODEL_SONNET` variable (not hardcoded) | PASS — `model: claude-sonnet-4.6` resolved from `${MODEL_SONNET}` |
| `tools` is a YAML array (tag list) | PASS — `[read, write, web]` as `- item` lines |
| `permissions` block present | FAIL — merged into last resource line; structurally absent |
| `allowedTools` absent from output | PASS — not present anywhere in simulated file |

**Overall Check 5: FAIL** (resources/permissions boundary produces invalid YAML)

---

#### Check 6 — `grep -rn allowedTools install.sh install.ps1`
```
grep -rn allowedTools install.sh install.ps1
(no output)
EXIT: 1
```
**PASS** — `allowedTools` does not appear in either installer file.

---

#### Check 7 — `grep -n inject_caveman_hook install.sh`
```
grep -n inject_caveman_hook install.sh
(no output)
EXIT: 1
```
**PASS** — `inject_caveman_hook` does not appear in `install.sh`.

---

#### Check 8 — Git tag and branch
```
git branch --show-current → feat/v3-migration
git tag                   → v2-final
```
**PASS** — correct branch; `v2-final` tag present.

---

### Summary

| # | Check | Result |
|---|---|---|
| 1 | `bash -n install.sh` | **PASS** |
| 2 | pwsh parse install.ps1 | **SKIPPED** (pwsh not installed) |
| 3 | `jq empty` hook JSONs | **PASS** |
| 4 | YAML parse permissions files | **PASS** |
| 5 | Simulate generate_agent (researcher) | **FAIL** — resources/permissions boundary bug |
| 6 | `grep allowedTools` | **PASS** |
| 7 | `grep inject_caveman_hook` | **PASS** |
| 8 | git tag + branch | **PASS** |

### Precise Failure Report (Check 5)

**File:** `install.sh`  
**Function:** `generate_agent()`, write block starting line ~868  
**Problem:** `printf '%s' "${resources_list}"` followed immediately by `printf '%s' "${perms_yaml}"` with no separator newline. Bash `$()` command substitution strips the trailing newline from `resources_list`, so when permissions_block is non-empty the last resource line and `permissions:` are joined on a single line — invalid YAML.  
**Affected agents:** All agents that receive a non-empty `permissions_block` argument (researcher, tester, developer, reviewer, debugger, documenter, project-manager, and both councillors via `_READONLY_PERMS` or inline blocks).  
**Fix (not applied — report only):** Add `echo ""` or `printf '\n'` between the two printf calls, or ensure `resources_list` always ends with a newline by appending it explicitly rather than relying on command substitution.

### Files Modified
None — verification only.

### Open Issues
- **Check 5 FAIL** must be resolved before any wave that installs agents can be considered complete.
- **Check 2 SKIPPED** — recommend running `pwsh -Command 'Get-Content install.ps1 | Out-Null'` on a Windows/pwsh-available CI runner to complete this check.

## Developer Notes — Fix review issues: YAML newline, permissions.yaml schema, HOOK_JSON_COUNT init

**Commit:** `ebe620b` — `fix(install): correct YAML newline, permissions.yaml schema, and HOOK_JSON_COUNT init`

### Files Modified

- `install.sh` — Two changes:
  1. Inserted `printf '\n'` between `printf '%s' "${resources_list}"` and `printf '%s' "${perms_yaml}"` in the `generate_agent()` write block (line ~878). Bash `$()` command substitution strips trailing newlines from `resources_list`, causing the last resource line and `permissions:` to merge onto one line — producing invalid YAML for every agent with a non-empty permissions block.
  2. Moved `HOOK_JSON_COUNT=0` initialisation to before the `if [[ -d "$HOOKS_SRC" ]]` block (line ~773). Previously only initialised inside the `if` branch, so when the hooks directory is absent, the variable was never set and `set -euo pipefail` would abort at the summary `echo` on line 1262 with "unbound variable".

- `settings/permissions.yaml` — Rewrote all rules to use `match:` lists per the v3 permissions schema. The file previously used three different keys (`command:` for shell rules, `path:` for fs rules, `server:` for mcp rules) which are not valid in v3. All rules now use the unified `match:` key with list values, consistent with the agent-embedded permission blocks in `install.sh` and `install.ps1`. Shell and fs rules were also consolidated from per-command/per-path entries into grouped `match:` lists.

### Key Decisions

- **CRITICAL-1 fix approach**: The minimal one-line `printf '\n'` insert is the least invasive fix. An alternative would have been appending a newline to `resources_list` at every call site (~12 call sites), but that is more error-prone and harder to maintain.
- **CRITICAL-2 consolidation**: The review.md template grouped shell rules into a single `match:` list rather than one rule per command. This is cleaner and matches the pattern used in the agent-embedded blocks. Deny rules were also moved above allow rules for clarity (deny before allow ordering is more readable, though evaluation order depends on the runtime).
- **IMPORTANT-1**: PowerShell already had `$HookJsonCount = 0` initialised unconditionally at line 639. The bash fix mirrors that pattern.

### Library Docs Consulted (Context7)

None — all changes are to bash shell scripts and YAML files; no third-party library APIs were involved.

### Build & Test Results

| Verification | Command | Result |
|---|---|---|
| bash syntax check | `bash -n install.sh` | **PASS** |
| permissions.yaml YAML parse | `uvx --with pyyaml python3 -c '...'` | **PASS** |
| permissions-ci.yaml YAML parse | `uvx --with pyyaml python3 -c '...'` | **PASS** |
| Researcher agent frontmatter simulation (old) | Python simulation | Bug confirmed: line 14 shows `skill://.kiro/skills/*/SKILL.mdpermissions:` merged |
| Researcher agent frontmatter simulation (new) | Python simulation | **PASS**: `permissions:` on its own line 15 |
| Researcher frontmatter `yaml.safe_load` | `uvx --with pyyaml python3` | **PASS**: permissions.rules[0] = `{capability: fs_write, effect: deny, match: [.env, secrets/**, ~/.kiro/settings/**]}` |

### Open Issues

- [SUGGESTION] council-master missing `subagent` tag in tools list — flagged in review as a suggestion, not addressed in this fix commit.
- [SUGGESTION] `_READONLY_PERMS` / agent-embedded deny lists cover `.env` but not `.env.*` — inconsistency with `settings/permissions.yaml` noted in review, not addressed here.
- [SUGGESTION] ps1 MCP parity gap (aws-mcp, zoho) — pre-existing, not in scope.

---

## Developer Notes — Reverification: Confirm fix commit `ebe620b` resolves reviewer-flagged issues

**Date:** 2026-07-30  
**Branch:** feat/v3-migration  
**Role:** reverify (read-only — no code changes made)  
**Commit verified:** `ebe620b fix(install): correct YAML newline, permissions.yaml schema, and HOOK_JSON_COUNT init`

---

### Check Results

#### Check 1 — `bash -n install.sh` syntax check
```
bash -n install.sh && echo "SYNTAX OK"
→ SYNTAX OK  EXIT: 0
```
**PASS**

---

#### Check 2 — Simulate `generate_agent` for researcher (permissions-bearing agent)
Replicated `generate_agent()` logic from `install.sh` in a temp script (`/tmp/sim_researcher.sh`), using
the exact arguments from the `generate_agent "researcher" ...` call site (line 1174). Model variable
resolved to `claude-sonnet-4-5`. Permissions block sourced from `_READONLY_PERMS`.

Simulated frontmatter (lines 1–24 of output):
```yaml
---
name: researcher
description: Research specialist covering ...
model: claude-sonnet-4-5
tools:
  - read
  - write
  - web
mcpServers: {}
resources:
  - file://~/.kiro/steering/**/*.md
  - file://.kiro/steering/**/*.md
  - skill://~/.kiro/skills/*/SKILL.md
  - skill://.kiro/skills/*/SKILL.md
permissions:
  rules:
    - capability: fs_write
      effect: deny
      match:
        - ".env"
        - "secrets/**"
        - "~/.kiro/settings/**"
welcomeMessage: 'What do you need to research? ...'
---
```

`permissions:` is on its own line (line 14 of output), clearly separated from the last resource line.
The CRITICAL-1 `printf '\n'` fix is working.

**YAML parser result:**
```
bash /tmp/sim_researcher.sh | uvx --with pyyaml python3 -c \
  'import sys,yaml; d=yaml.safe_load(sys.stdin); print("permissions" in d)'
→ yaml.composer.ComposerError: expected a single document in the stream ...
  but found another document at line 24, column 1
```

**Note on this failure:** The exact command in the task spec uses `yaml.safe_load` which reads the
*entire* generated file (frontmatter + markdown body). The closing `---` delimiter of the frontmatter
(line 24) is treated by PyYAML as a second YAML document separator, triggering `ComposerError`. This is
an inherent limitation of the specified test command — it would fail on any syntactically valid
markdown-frontmatter file. It is **not** a defect introduced by the fix.

The frontmatter YAML itself is structurally correct and parses cleanly when extracted in isolation:
```
→ True  EXIT: 0
```

**Verdict:** The CRITICAL-1 bug (permissions merged into last resource line) is **resolved**. The
`permissions` block is present and correctly separated. The exact `yaml.safe_load` command fails due to
multi-document YAML semantics (second `---` in the file), not due to a code defect.

**PASS** (frontmatter structurally correct; `permissions` present and not merged into resources)  
**NOTE** (exact test command always fails on markdown+frontmatter files — not a regression)

---

#### Check 3 — YAML parse of permissions files + `match:` key validation
```
uvx --with pyyaml python3 -c 'import yaml; yaml.safe_load(open("settings/permissions.yaml"))'
→ permissions.yaml PARSED OK  EXIT: 0

uvx --with pyyaml python3 -c 'import yaml; yaml.safe_load(open("settings/permissions-ci.yaml"))'
→ permissions-ci.yaml PARSED OK  EXIT: 0  keys: ['version', 'rules']

grep -c 'path:\|command:\|server:' settings/permissions.yaml  → 0 (no forbidden keys)
grep -c 'match:' settings/permissions.yaml                     → present
```
**PASS** — both files parse as valid YAML; `settings/permissions.yaml` uses `match:` exclusively (no
`path:`, `command:`, or `server:` keys).

---

#### Check 4 — `HOOK_JSON_COUNT=0` initialised before `if [[ -d "$HOOKS_SRC" ]]` block
```
grep -n 'HOOK_JSON_COUNT=0' install.sh   → 773:HOOK_JSON_COUNT=0
grep -n 'HOOKS_SRC' install.sh (relevant lines):
  754: HOOKS_SRC="${REPO_SRC}/hooks"
  758: if [[ -d "$HOOKS_SRC" ]]; then      ← first HOOKS_SRC if-block (.sh files)
  773: HOOK_JSON_COUNT=0                   ← initialised here (before JSON if-block)
  774: if [[ -d "$HOOKS_SRC" ]]; then      ← second HOOKS_SRC if-block (JSON files)
```
`HOOK_JSON_COUNT=0` is at line 773, the `if [[ -d "$HOOKS_SRC" ]]` JSON block opens at line 774.
The variable is initialised unconditionally before the conditional block.
**PASS**

---

#### Check 5 — No `allowedTools` in install.sh/install.ps1; no `inject_caveman_hook` in install.sh
```
grep -rn allowedTools install.sh install.ps1  → (no output)  EXIT: 1
grep -n inject_caveman_hook install.sh         → (no output)  EXIT: 1
```
**PASS** — both searches return nothing.

---

### Final Summary

| # | Check | Result |
|---|---|---|
| 1 | `bash -n install.sh` passes | **PASS** |
| 2 | Researcher agent YAML — `permissions` present and not merged into resources | **PASS** (frontmatter correct; `yaml.safe_load` on full file hits inherent multi-doc limitation — not a regression) |
| 3 | `settings/permissions.yaml` and `settings/permissions-ci.yaml` parse as YAML; `permissions.yaml` uses `match:` | **PASS** |
| 4 | `HOOK_JSON_COUNT=0` initialised before `if [[ -d "$HOOKS_SRC" ]]` block | **PASS** |
| 5 | `allowedTools` absent from both installers; `inject_caveman_hook` absent from install.sh | **PASS** |

**All five checks PASS.** The three reviewer-flagged issues (CRITICAL-1 YAML newline, CRITICAL-2
permissions.yaml schema, IMPORTANT-1 HOOK_JSON_COUNT init) are confirmed resolved in commit `ebe620b`.

### Open Items (inherited, not new)
- `yaml.safe_load` on full generated agent file always fails due to multi-doc YAML semantics. If this
  check is used in CI, it should extract only the frontmatter section (between first `---` and second
  `---`) before passing to `yaml.safe_load`.
## Developer Notes — v3 banner label

### Files Modified
- `install.sh` (line 72) — added "v3" to banner heading; inner width remains 58 chars (6 leading + 47 text + 5 trailing)
- `install.ps1` (line 55) — added "v3" to banner heading; inner width remains 60 chars (4 leading + 48 text + 8 trailing)

### Key Decisions
Cosmetic only — no logic touched. Both box borders stay perfectly aligned after the change.

### Library Docs Consulted (Context7)
none

### Build & Test Results
`bash -n install.sh` → SYNTAX OK

### Open Issues
none


---

## Developer Notes — Cost-aware per-agent model mapping + effort annotations

### Scope
Applied a cost-aware model mapping across all 16 agents in `install.sh` and `install.ps1`, added a Haiku model variable, annotated each agent's cognitive-effort level as a comment above its generate_agent / New-AgentMarkdown call, and synced the README model tables (added an Effort column).

### Model variables
- `install.sh` (lines 565–567): `MODEL_SONNET="claude-sonnet-4.6"`, `MODEL_OPUS="claude-opus-4.8"` (bumped from 4.6), added `MODEL_HAIKU="claude-haiku-4.5"`.
- `install.ps1` (lines 616–618): `$ModelSonnet="claude-sonnet-4.6"`, `$ModelOpus="claude-opus-4.8"`, added `$ModelHaiku="claude-haiku-4.5"`.
- Existing `TODO(v3-GA)` comment about confirming exact model IDs preserved in both files.

### Final per-agent model + effort table (applied in both installers)
| Agent | Model | Effort |
|---|---|---|
| supervisor | Sonnet | Low-Medium — routing/classification, no code |
| designer | Opus | High — architecture + spec judgment |
| council-master | Opus | Very high — synthesises 3 perspectives |
| councillor-a | Opus | Very high — deep architecture/security reasoning |
| councillor-b | Opus | Very high — pragmatism/ecosystem reasoning |
| councillor-c | Opus | Very high — devil's-advocate risk reasoning |
| planner | Sonnet | Medium — codebase mapping + wave planning |
| developer | Sonnet | Medium — executes scoped coding tasks |
| dart-developer | Sonnet | Medium — Dart/Flutter execution |
| reviewer | Opus | High — correctness/security/arch review |
| simplifier | Sonnet | Low-Medium — behaviour-preserving refactor |
| tester | Sonnet | Medium — writes tests to pattern |
| debugger | Opus | High — root-cause reasoning |
| researcher | Sonnet | Medium — research + synthesis |
| documenter | Haiku | Low — mechanical doc generation |
| project-manager | Haiku | Low — reconciles commits↔Zoho |

### Net changes from prior state
- supervisor: empty model → `MODEL_SONNET` (was relying on default; now explicit — no agent left with an empty model)
- planner: Opus → Sonnet
- reviewer: Sonnet → Opus
- debugger: Sonnet → Opus
- documenter: Sonnet → Haiku
- project-manager: Sonnet → Haiku
- designer stayed Opus; opus default bumped 4.6 → 4.8

### README.md
- Added an `Effort` column to all four agent tables (Supervisor, Core Pipeline, Project Management, Council) and corrected each Model cell.
- Updated the Claude Code "Model Mapping" section: added a Haiku row and rewrote the prose to reflect designer/reviewer/debugger using Opus and documenter/project-manager using Haiku.

### Verification
- `bash -n install.sh` → SYNTAX OK.
- Grepped model vars in both files: all resolve to `MODEL_SONNET`/`MODEL_OPUS`/`MODEL_HAIKU` (`$Model*` in ps1); no agent left with an empty model.
- `pwsh` not installed on this host — ps1 syntax not machine-validated; edits mirror the sh structure (comment lines start with `#`, only var references changed).

### Note
Applying this to the live `~/.kiro` requires re-running the installer. NOT run as part of this task.

---

## opus-5 council + sonnet-5 devs + per-model effort defaults (cli.json)

### (A) Model tiers
Added two preview tiers to both installers (install.sh ~L565-571, install.ps1 ~L616-622):
- `MODEL_OPUS5="claude-opus-5"` / `$ModelOpus5` — council x4
- `MODEL_SONNET5="claude-sonnet-5"` / `$ModelSonnet5` — developer, dart-developer
Kept `MODEL_OPUS` (4.8), `MODEL_SONNET` (4.6), `MODEL_HAIKU` (4.5). Kept the `TODO(v3-GA)` comment and added a NOTE that opus-5/sonnet-5 are experimental preview tiers.

Reassigned model args + effort comments in BOTH installers:
- council-master, councillor-a/-b/-c → OPUS5, "Very high (xhigh) …"
- developer, dart-developer → SONNET5, "Medium …"
- supervisor comment normalised to "Low-Medium — routing/classification"
- designer/reviewer/debugger stay OPUS (High); planner/tester/researcher/simplifier stay SONNET; documenter/project-manager stay HAIKU.

Resolution verified (grep + uniq -c), identical in both files:
OPUS5=4, OPUS=3, SONNET5=2, SONNET=5, HAIKU=2 → 16 agents, none empty.

### (B) Effort template (per-model, no per-agent field in v3)
- Created `settings/cli.json` with `chat.modelDefaults` mapping each model → `output_config.effort`
  (opus-5=xhigh, opus-4.8=high, sonnet-5=medium, sonnet-4.6=medium, haiku-4.5=low).
- install.sh: new step after the permissions install — backs up existing `~/.kiro/settings/cli.json`
  (timestamped) then merges via `jq --argjson md "$md_json" '. + {"chat.modelDefaults": ($md["chat.modelDefaults"])}'`;
  creates from template if absent. Added a summary line "Effort defaults".
- install.ps1: mirrored via `ConvertFrom-Json` + `Add-Member -Force` (preserves existing keys) +
  `ConvertTo-Json -Depth 10`; copy template if absent. Added matching summary line.

### Verification
- `bash -n install.sh` → OK
- `jq empty settings/cli.json` → OK
- Merge test: existing `{"chat.defaultAgent":"supervisor"}` + merge → `chat.defaultAgent` preserved AND
  `chat.modelDefaults` added (opus-5=xhigh confirmed).
- `pwsh` not installed on this host — ps1 not machine-validated; edits mirror sh structure.

### (C) README
Council rows → Opus 5 + "Very high (xhigh)"; developer/dart-developer → Sonnet 5.
Added a note: effort is applied per-model via `~/.kiro/settings/cli.json` `chat.modelDefaults`
(not per-agent) and can be overridden per session with `/effort`; plus a preview-model note.

## Cleanup wave — install.sh / install.ps1 parity (3 items)

### 1) council-master subagent tag
- council-master's prompt spawns councillor-a/b/c as subagents but its tools list lacked the `subagent` tag.
- `install.sh:940` — changed tools arg from `"read write"` to `"read write subagent"`.
- `install.ps1:835` — changed `-Tools @("read", "write")` to `-Tools @("read", "write", "subagent")`.
- councillor-a/b/c left read-only (`"read"`) — they do not spawn anything.

### 2) .env.* deny consistency
- Global `settings/permissions.yaml` denies both `.env` and `.env.*`, but agent-embedded fs_write deny lists denied only `.env`.
- Added `- ".env.*"` alongside `- ".env"` in every embedded deny match list.
- `install.sh` — 5 blocks updated (replaceAll): `_DEV_PERMS`, `_REVIEWER_PERMS`, `_SIMPLIFIER_PERMS`, `_READONLY_PERMS`, and the tester inline heredoc. Verified `grep -c '"\.env\.\*"'` = 5 and `grep -c '- "\.env"'` = 5.
- `install.ps1` — same 5 corresponding blocks updated; counts also 5/5.
- Existing `secrets/**` and `~/.kiro/settings/**` deny entries preserved in every block.

### 3) install.ps1 MCP parity (aws-mcp + zoho)
- install.ps1 was missing the `aws-mcp` and `zoho` server entries that install.sh generates, plus the guarding prompts.
- Prompts added (mirroring install.sh):
  - Inside `if ($EnableAws)`: AWS SSO profile prompt → `$AwsSsoProfile` (default `default`), `$AwsRegion = "us-east-1"`.
  - New `if ($EnableZoho)` block: prompts for `$ZohoMcpPath` (default placeholder), `$ZohoClientId`, and secret prompts (`-AsSecureString`) for client secret + refresh token, decoded to plain strings for the local config; blanks fall back to placeholders.
- MCP generation entries added (guarded by `$EnableAws` / `$EnableZoho`):
  - `aws-mcp`: `uvx mcp-proxy-for-aws@latest https://aws-mcp.us-east-1.api.aws/mcp --metadata INSTALL_SOURCE=aws-cli`, env `AWS_PROFILE`/`AWS_REGION`/`FASTMCP_LOG_LEVEL`, `timeout=100000`, `transport="stdio"` — matches install.sh printf structure. Placed right after `aws-docs` (same `$EnableAws` guard).
  - `zoho`: `node <path>` with env `ZOHO_CLIENT_ID`/`SECRET`/`REFRESH_TOKEN`, `autoApprove=[]`. Placed after `figma`, before `dart`.
- Credential handling: real values are only ever written to the user's local `~/.kiro/settings/mcp.json` at install time. Committed templates (`.mcp.json`, `settings/mcp.json`) retain placeholders (`your-client-id`, `your-refresh-token`, `AWS_PROFILE: default`) — verified unchanged.

### Verification
- `bash -n install.sh` → PASS.
- `grep` confirms council-master has `subagent` in both scripts.
- `grep -c` confirms `.env.*` present in all 5 deny blocks in both scripts (alongside the 5 `.env` entries).
- `grep` confirms install.ps1 now contains `aws-mcp` and `zoho` generation guarded by `$EnableAws` / `$EnableZoho`.
- pwsh not available in this environment — install.ps1 validated by manual brace/structure review (ConvertTo-Json depth 6 covers the added 4-level nesting).

## README CLI command corrections (fix-readme)

Fixed the bogus `kiro agent run <agent> "..."` pattern (no such subcommand — it silently falls back to the default agent) and `kiro` → `kiro-cli` throughout the CLI docs. Source of truth: researcher-v3-findings.md "## v3 Agent Discovery".

Replacements made in README.md:
- Added a "two different binaries" note: `kiro` = IDE launcher, `kiro-cli` = terminal agent runner.
- Kiro CLI section: `kiro login` → `kiro-cli login` (×2); headless bullet reworded to `kiro-cli --no-interactive` (v2 engine only); added a "Kiro v3 (Early Access) — opt-in" callout (opt-in via `--v3`, runs alongside v2, back up `~/.kiro/sessions/`, re-run install.sh, verify with `kiro-cli agent list` + `kiro-cli --v3` then `/agent`; v3 requires TUI; CI full-trust via permissions-ci.yaml capability: all, not `--trust-all-tools`).
- CLI Workflow block: `kiro agent run supervisor "..."` → `kiro-cli --v3 --agent supervisor` then describe task; kept supervisor auto-routing narrative.
- Useful CLI Commands: `kiro agent list` → `kiro-cli agent list`; `kiro agent run supervisor/debugger "..."` → `kiro-cli --v3 --agent <name>`; `kiro --no-interactive agent run ...` → `kiro-cli --no-interactive --agent supervisor "..."` (v2-only note); added set-default example; added note that there is no `agent run` subcommand (only list/create/edit/validate/migrate/set-default).
- Verify installation: `kiro agent list` → `kiro-cli agent list`; `kiro mcp list` → `kiro-cli mcp list`; smoke test → `kiro-cli --v3 --agent supervisor`.
- Zoho triggering: `kiro agent run project-manager "..."` → `kiro-cli --v3 --agent project-manager`.

Verified `settings/permissions-ci.yaml` exists before referencing it. Claude Code section left unchanged (separate toolchain).

---

## Push attempt — 2026-07-31 (push session)

Remote: `kiro_base` → https://github.com/Fuse-IT-South/kiro_base.git (single remote, points at Fuse-IT-South/kiro_base).

**Push HALTED at step 2 (clean-tree gate).** `git status` on the checked-out branch (`feat/v3-spec-pipeline`) shows an unclean working tree:
- modified (tracked): `.workbench/spec-pipeline/review.md`
- untracked: `.workbench/v3-migration/{council-synthesis.md, feedback-investigation.md, questions.md, researcher-v3-findings.md, review.md, task.md}`

All are `.workbench/` IPC scratch artifacts. Per the strict safety rule ("STOP if anything is uncommitted; do not commit blindly"), no branches or tags were pushed. `main`/`master` untouched. `v2-final` confirmed as an annotated tag. Awaiting user decision on whether to commit/ignore/stash these workbench files before re-running the push.
