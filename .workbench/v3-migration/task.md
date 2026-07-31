# Task: Migrate Fuse IT Kiro v2 Config Bundle to Kiro v3

## User Request

Migrate the entire `kiro_base` repository — agents, installer scripts, hooks, settings, and documentation — from the Kiro CLI v2 agent/hook format to Kiro CLI v3, based on the breaking-change research in `researcher-v3-findings.md`.

## Codebase Summary

- **Stack**: Bash (install.sh), PowerShell (install.ps1), Markdown (agent prompts, steering docs, skills), JSON (MCP config, generated agent config). No application code — this is a **configuration repository**.
- **Structure**:
  - `agents/*.md` — prompt-only Markdown files (no YAML frontmatter); currently referenced by generated JSON
  - `install.sh` — ~1300-line Bash installer that generates `~/.kiro/agents/*.json` in v2 format
  - `install.ps1` — parallel PowerShell installer (Windows), same generation logic
  - `hooks/caveman.sh` — shell script injected as `agentSpawn` hook via `inject_caveman_hook()`
  - `settings/mcp.json` — static MCP template for project-level usage
  - `.mcp.json` — Claude Code MCP config (separate toolchain)
  - `steering/*.md` — 11 steering docs with YAML frontmatter (unchanged in v3)
  - `skills/` — 2 skills (cartography, sync-specs) (unchanged in v3)
  - `.kiro/hooks/*.kiro.hook` — 2 IDE-format hook files
  - `.claude/` — Claude Code layer (agents, rules, settings, skills)
  - `README.md`, `CLAUDE.md` — documentation
- **Conventions**: Install script generates all JSON from `.md` prompts + inline config objects; uses `jq` for JSON manipulation. `inject_caveman_hook()` post-processes every generated agent JSON to inject an `agentSpawn` hook.
- **Critical Findings**:
  - The v2→v3 agent format change is **structural**: `allowedTools` + per-tool IDs → tag-based `tools` + `permissions.rules`. Affects every `generate_agent` call (~15 agents in bash, ~15 in PowerShell).
  - Hooks embedded in agent JSON (`hooks.agentSpawn`) must become standalone files under `~/.kiro/hooks/`.
  - The `.kiro.hook` IDE files use a *third* schema (not v2 CLI, not v3 CLI) — may need dual maintenance or explicit decision on scope.
  - `kiro agent run` subcommand status in v3 is **unconfirmed** — the README workflow section may need a rewrite or caveat.
  - Model IDs (`claude-opus-4.6`, `claude-sonnet-4.6`) may need updating — v3 docs show `claude-sonnet-4`, `claude-opus`.

## Relevant Files

The developer should read these before making changes:

- `install.sh` (entire file — the primary deliverable)
- `install.ps1` (entire file — parallel Windows installer)
- `agents/*.md` (all 16 agent prompt files)
- `hooks/caveman.sh`
- `.kiro/hooks/fuseit-review-requirements-md.kiro.hook`
- `.kiro/hooks/fuseit-spec-alignment-check.kiro.hook`
- `settings/mcp.json`
- `README.md` (CLI workflow section, "Useful CLI Commands", "After Installation")
- `.workbench/v3-migration/researcher-v3-findings.md` (the v3 research)

## Execution Plan

---

### Wave 1: Agent format migration (install.sh + install.ps1)

These two files are independent (bash vs PowerShell) and can be worked on in parallel. This is the highest-impact change.

| Sub-task | Agent | Details |
|----------|-------|---------|
| 1A. Rewrite `generate_agent()` in `install.sh` to emit v3 format | developer | **File:** `install.sh` (lines ~780–1080). **What changes:** (1) Replace `"tools"` and `"allowedTools"` per-tool arrays with tag-based arrays (`["read", "write", "shell", "web", "subagent", "@mcp"]` etc). (2) Remove `"allowedTools"` field entirely. (3) Remove `"useLegacyMcpJson": true` if no longer needed in v3. (4) Add `"permissions": { "rules": [...] }` block per agent where appropriate (e.g. developer gets shell allow patterns for git/npm/npx/node). (5) Map each agent's tool set to the correct v3 tags per the mapping table in the research. **Why:** v3 rejects old `allowedTools`/per-tool format. **Tool mapping table:** `fs_read,grep,glob` → `read`; `fs_write` → `write`; `shell` → `shell`; `web_search,web_fetch` → `web`; `subagent` → `subagent`; `code` → `@builtin` or remove (confirm); `@context7,@aws-mcp,@dart,@git,@zoho` → `@mcp` (all) or `@<server>` (specific). |
| 1B. Rewrite agent generation in `install.ps1` to emit v3 format | developer | **File:** `install.ps1` (lines ~645–870). **What changes:** Mirror all changes from 1A in PowerShell syntax. Same tag mapping, same permissions blocks. Same removal of `allowedTools`. **Why:** Parity with bash installer. |

**Design decision for agent format output:**

The install scripts currently emit **JSON** files. Two options:

- **Option A (conservative):** Keep emitting JSON but use v3 schema (tags, permissions). JSON is still valid in v3 per the research.
- **Option B (preferred, forward-looking):** Emit **Markdown with YAML frontmatter** — the canonical v3 format. Each agent becomes fully self-contained. The prompt is already in `agents/*.md`; frontmatter just needs to be prepended.

**Recommendation:** Option B. This eliminates the need for separate `.json` files entirely — each `~/.kiro/agents/<name>.md` is both the prompt and the config. The `generate_agent()` function becomes a frontmatter-prepending function that reads the prompt from `agents/<name>.md` and writes a combined file. `jq` dependency is reduced (only needed for `mcp.json` validation).

---

### Wave 2: Hook extraction (depends on Wave 1 — agents must no longer embed hooks)

| Sub-task | Agent | Details |
|----------|-------|---------|
| 2A. Extract caveman hook to standalone file + update install.sh | developer | **Files:** `install.sh` — remove `inject_caveman_hook()` function and all calls to it. Create new template file `hooks/caveman-spawn.json` in the repo with v3 format: `{ "version": "v1", "hooks": [{ "name": "caveman-spawn", "trigger": "SessionStart", "action": { "type": "command", "command": "~/.kiro/hooks/caveman.sh" }, "timeout": 30, "enabled": true }] }`. Update `install.sh` to copy this JSON to `~/.kiro/hooks/caveman-spawn.json` instead of injecting into each agent. **Why:** v3 standalone hooks replace embedded `hooks.agentSpawn`. Global `~/.kiro/hooks/` fires in all sessions (v3 / CLI 2.13+). |
| 2B. Extract developer git-status hook to standalone file | developer | **Files:** Create `hooks/developer-git-status.json` in the repo: `{ "version": "v1", "hooks": [{ "name": "developer-git-status", "trigger": "SessionStart", "action": { "type": "command", "command": "git status --short && echo '---' && git branch --show-current" }, "timeout": 15, "enabled": true }] }`. Update `install.sh` to install this file. Remove the inline `"hooks": { "agentSpawn": [...] }` from the developer and dart-developer agent configs in the install scripts. **Why:** Same extraction rationale. The git-status hook was embedded in developer/dart-developer only. |
| 2C. Mirror hook changes in `install.ps1` | developer | **File:** `install.ps1`. Remove caveman injection logic. Add copy of `hooks/*.json` to `$KiroHome\hooks\`. Remove embedded `hooks` blocks from agent generation. **Why:** Parity with bash. |
| 2D. Convert `.kiro.hook` files to v3 CLI format (or leave as IDE-only) | developer | **Files:** `.kiro/hooks/fuseit-review-requirements-md.kiro.hook`, `.kiro/hooks/fuseit-spec-alignment-check.kiro.hook`. **Decision needed:** These use the **Kiro IDE hook format** which is a different schema from both v2 CLI hooks and v3 CLI hooks. If the IDE migrates to v3 format, convert them. If the IDE keeps its own schema, leave them alone. **See Open Question #1.** If converting: create `.kiro/hooks/fuseit-review-requirements-md.json` with `trigger: "PostFileSave"`, `action: { "type": "agent", "prompt": "..." }`, and `matcher: "**/requirements.md"`. Create `.kiro/hooks/fuseit-spec-alignment-check.json` with `trigger: "Manual"`. Remove old `.kiro.hook` files. |

---

### Wave 3: Permissions template + MCP config (independent of Wave 2 — no dependency)

| Sub-task | Agent | Details |
|----------|-------|---------|
| 3A. Create `settings/permissions.yaml` template | developer | **File (new):** `settings/permissions.yaml`. Content: a recommended permissions config for the Fuse IT workflow (shell allow for git/npm/npx/node/python/uvx, fs_read allow all, fs_write allow for src/tests/.workbench, mcp allow for context7/git/github-grep). Also create a separate `settings/permissions-ci.yaml` with `capability: all, effect: allow` for CI/headless use. **Why:** v3 replaces `--trust-all-tools` / supervised mode with declarative permissions. Users need a template to copy to `~/.kiro/settings/`. |
| 3B. Update install.sh to install permissions.yaml | developer | **File:** `install.sh`. Add a step that copies `settings/permissions.yaml` to `~/.kiro/settings/permissions.yaml` (with backup of existing). Prompt user whether to install permissive (CI) or standard permissions. **Why:** Without this, v3 will prompt for every tool use. |
| 3C. Update install.ps1 to install permissions.yaml | developer | **File:** `install.ps1`. Mirror 3B in PowerShell. |
| 3D. Audit MCP config for optional v3 fields | developer | **Files:** `settings/mcp.json`, the MCP generation block in `install.sh`. **What changes:** No breaking changes — structure is identical. Optionally add comments in the generation logic noting new `oauth`, `disabledTools` fields. No functional change needed. **Why:** Confirm no action required; document awareness. |

---

### Wave 4: Documentation update (depends on Waves 1–3 being designed, can reference final format)

| Sub-task | Agent | Details |
|----------|-------|---------|
| 4A. Update README.md for v3 | developer | **File:** `README.md`. **Changes:** (1) Add "v3 Migration" section noting opt-in via `kiro-cli --v3`, session backup warning, and that v2 support is dropped by this config. (2) Update "Useful CLI Commands" — if `kiro agent run` survives, keep it; if not, document TUI-based workflow (see Open Question #2). (3) Update "After Installation — Kiro CLI" section to reference `permissions.yaml` instead of `--no-interactive`. (4) Note that non-TUI/classic mode is not available in v3. (5) Mention the `/upgrade-agent` command for users who want to auto-migrate existing installs before re-running install.sh. **Why:** Users reading the README after migration need accurate v3 instructions. |
| 4B. Add `MIGRATION.md` one-time migration guide | developer | **File (new):** `MIGRATION.md`. Content: step-by-step instructions for existing users — back up sessions, run `/upgrade-agent`, re-run install.sh, verify agents with `kiro agent list`, verify hooks. Include rollback instructions (checkout previous commit, re-run old install.sh). **Why:** One-time migration path for the team. |

---

### Wave 5: .claude/ layer assessment (independent — can run alongside Wave 4)

| Sub-task | Agent | Details |
|----------|-------|---------|
| 5A. Confirm .claude/ layer is NOT affected | reviewer | **Files:** `.claude/agents/*.md`, `.claude/settings.json`, `.claude/rules/*`, `CLAUDE.md`, `.mcp.json`. **Assessment:** The Claude Code layer is a **completely separate toolchain**. It uses Claude Code's own agent format (YAML frontmatter with `name`, `description`, `model` — which is coincidentally similar to v3 Kiro format but is NOT the same toolchain). `.claude/settings.json` uses Claude Code's own hook format (`"hooks": { "UserPromptSubmit": [...] }`) which is unrelated to Kiro hooks. `.mcp.json` is shared between Claude Code and Kiro IDE but uses the same JSON structure that is unchanged in v3. **Verdict:** No changes needed to the `.claude/` directory or `CLAUDE.md` for the Kiro v3 migration. These files serve Claude Code only and are not processed by the Kiro CLI. Note: the `.claude/settings.json` hook format (`UserPromptSubmit`, PascalCase) is coincidentally the same naming convention as v3 Kiro hooks, but this is Claude Code's own format — not related. |

---

### Wave 6: Verification (depends on all previous waves)

| Sub-task | Agent | Details |
|----------|-------|---------|
| 6A. Syntax validation of install.sh | developer | **Command:** `bash -n install.sh` — verify no syntax errors after rewrite. |
| 6B. Syntax validation of install.ps1 | developer | **Command:** `pwsh -NoProfile -Command "& { \$null = [System.Management.Automation.Language.Parser]::ParseFile('install.ps1', [ref]\$null, [ref]\$errors); \$errors }"` — verify no parse errors (if pwsh available). |
| 6C. JSON validation of hook files | developer | **Commands:** `jq empty hooks/caveman-spawn.json`, `jq empty hooks/developer-git-status.json`. Verify valid JSON and correct v3 schema fields (`version`, `hooks[].trigger`, `hooks[].action`). |
| 6D. YAML frontmatter validation of agent .md files (if Option B chosen) | developer | **Command:** For each `agents/*.md`, verify the YAML frontmatter parses correctly. Can use `head -n $(grep -n '^---$' file.md | sed -n '2p' | cut -d: -f1) file.md | tail -n +2 | python3 -c "import sys,yaml; yaml.safe_load(sys.stdin)"` or a simpler grep-based check for required fields (`name:`, `tools:`). |
| 6E. Dry-run install.sh in local mode | developer | **Command:** `KIRO_LOCAL_INSTALL=1 bash install.sh` — interactive but confirms no crashes. Can be partially automated by pre-filling stdin. |
| 6F. Smoke test: verify generated agent files load in v3 | developer | **Command:** After installation, run `kiro-cli --v3` and execute `/upgrade-agent diagnostics` — should report 0 warnings for all agents. Alternatively, validate the generated files structurally with jq/yq. |
| 6G. Validate MCP config unchanged | developer | **Command:** `jq empty ~/.kiro/settings/mcp.json` — confirm still valid JSON post-migration. |

---

## Files Expected to Change

### Modified

| File | Nature of Change |
|------|-----------------|
| `install.sh` | Major rewrite of `generate_agent()`, removal of `inject_caveman_hook()`, addition of permissions.yaml install, hook file copy logic |
| `install.ps1` | Mirror of all install.sh changes in PowerShell |
| `agents/*.md` (all 16) | Add YAML frontmatter (name, description, model, tools, permissions, resources, welcomeMessage) if Option B chosen |
| `README.md` | v3-specific documentation, CLI workflow updates, permissions guidance |
| `settings/mcp.json` | No functional change (possibly add comments about v3 optional fields) |

### Created

| File | Purpose |
|------|---------|
| `hooks/caveman-spawn.json` | v3 standalone hook replacing embedded `inject_caveman_hook()` |
| `hooks/developer-git-status.json` | v3 standalone hook replacing embedded developer `agentSpawn` |
| `settings/permissions.yaml` | Standard permissions template for Fuse IT developers |
| `settings/permissions-ci.yaml` | Permissive permissions for CI/headless mode |
| `MIGRATION.md` | One-time migration guide for existing users |

### Potentially Modified (depends on Open Question #1)

| File | Nature of Change |
|------|-----------------|
| `.kiro/hooks/fuseit-review-requirements-md.kiro.hook` | Convert to v3 JSON or leave as IDE-only |
| `.kiro/hooks/fuseit-spec-alignment-check.kiro.hook` | Convert to v3 JSON or leave as IDE-only |

### Explicitly NOT Changed

| File/Directory | Reason |
|----------------|--------|
| `.claude/` (entire directory) | Separate toolchain (Claude Code) — not affected by Kiro v3 |
| `CLAUDE.md` | Claude Code context file — not affected |
| `.mcp.json` | Claude Code MCP config — same JSON format, unchanged in v3 |
| `steering/*.md` | Confirmed identical format in v3 |
| `skills/*/SKILL.md` | Confirmed unchanged in v3 |
| `skills/cartography/scripts/cartographer.py` | Not affected |

---

## Backward Compatibility

### V2 support is DROPPED by this migration

Once the install scripts emit v3-format agents and standalone hooks, the generated `~/.kiro/` output will **not work with Kiro CLI v2**. This is intentional — v3 is the target.

**Mitigation options:**

1. **Git tag `v2-final`** before merging — anyone who needs v2 can check out that tag and re-run install.sh.
2. **Branch strategy**: Keep a `v2-maintenance` branch if critical patches are needed during the v3 transition period.
3. **Installer flag**: Optionally add a `--v2` flag to install.sh that emits old format (low priority — only if the team has members who cannot yet upgrade to v3).

**Recommendation:** Tag `v2-final`, merge v3 to `main`, and do not maintain dual-format output. v3 is opt-in via `kiro-cli --v3` so users control when they switch their CLI. The config repo should lead.

---

## Open Questions

| # | Question | Recommended Answer | Impact if Unresolved |
|---|----------|--------------------|---------------------|
| 1 | Are the `.kiro/hooks/*.kiro.hook` files (IDE format) affected by v3, or does the Kiro IDE maintain its own hook schema independently? | **Recommend: leave them as-is.** The IDE has its own hook format and runtime. The CLI v3 hook format is for CLI sessions only. These `.kiro.hook` files are IDE-specific and should remain unchanged. Only add CLI-format hooks where we need CLI behaviour. | Blocking for sub-task 2D. If wrong, two hooks will stop working in the IDE. |
| 2 | Does `kiro agent run <agent> "<task>"` survive in v3, or is TUI-only the entry point? | **Recommend: assume it survives** (it's a core API pattern; early-access docs just don't focus on it). Add a caveat in README that this is unconfirmed in v3 early-access docs and may change at GA. | Blocking for sub-task 4A. If removed, the entire README "CLI Workflow" section needs rewriting. |
| 3 | What are the correct model IDs for v3? The research shows `claude-sonnet-4` and `claude-opus` as examples, but this repo currently uses `claude-opus-4.6` and `claude-sonnet-4.6`. | **Recommend: keep existing model IDs** (`claude-sonnet-4.6`, `claude-opus-4.6`) until v3 GA confirms the accepted values. These are likely runtime-resolved aliases. Add a TODO comment noting this should be verified. | Non-blocking. Wrong model ID would cause agent load failure, but likely backward-compatible. |
| 4 | Should the agent `.md` files gain YAML frontmatter (Option B — self-contained), or should install.sh continue generating separate JSON (Option A — conservative)? | **Recommend: Option B (frontmatter).** This is the canonical v3 format, eliminates JSON generation complexity, makes agents portable (copy the .md and you're done), and reduces `jq` dependency. | Blocking for Wave 1. Determines the entire shape of the `generate_agent()` rewrite. |
| 5 | The `"code"` tool appears in developer, dart-developer, and simplifier agent configs. What is its v3 equivalent tag? | **Recommend: check if `@builtin` or simply omit it.** The research mapping shows `code → @builtin (or *)`. If `code` is a Kiro-specific tool (inline code block evaluator), it may map to `@builtin`. If it's an alias for the built-in code navigation tool, it may be automatically available and not need listing. | Non-blocking for structure, but incorrect mapping means developer agents lose a capability. |
| 6 | Should install.sh maintain a `--v2` fallback flag, or is a clean break acceptable? | **Recommend: clean break.** Tag the repo `v2-final` before merging. Users who need v2 check out that tag. Dual-format logic adds maintenance burden for a temporary transition. | Non-blocking. Affects only users who cannot yet upgrade to v3. |
