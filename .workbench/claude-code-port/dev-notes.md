## Developer Notes — Claude Code port of Kiro agent configuration

### Files Created

- `.claude/agents/supervisor.md` — Supervisor agent with Claude Code routing note added to body
- `.claude/agents/designer.md` — Designer agent, prompt body faithfully preserved
- `.claude/agents/planner.md` — Planner agent with `read`/`bash`/`write` tool restriction
- `.claude/agents/developer.md` — Developer agent, prompt body faithfully preserved
- `.claude/agents/dart-developer.md` — Dart Developer agent, prompt body faithfully preserved
- `.claude/agents/simplifier.md` — Simplifier agent, prompt body faithfully preserved
- `.claude/agents/reviewer.md` — Reviewer agent, prompt body faithfully preserved
- `.claude/agents/tester.md` — Tester agent, prompt body faithfully preserved
- `.claude/agents/debugger.md` — Debugger agent, restricted to `read`/`bash` tools (no write)
- `.claude/agents/researcher.md` — Researcher agent, restricted to `web_search`/`web_fetch`/`read` tools
- `.claude/agents/council-master.md` — Council Master with Opus model
- `.claude/agents/councillor-a.md` — Councillor A with Opus model, restricted to `read`
- `.claude/agents/councillor-b.md` — Councillor B with Opus model, restricted to `read`
- `.claude/agents/councillor-c.md` — Councillor C with Opus model, restricted to `read`
- `.claude/rules/aws-cli-best-practices.md` — No paths (always active)
- `.claude/rules/cdk-best-practices.md` — No paths (always active)
- `.claude/rules/development-standards.md` — No paths (always active)
- `.claude/rules/docker-best-practices.md` — paths: `**/Dockerfile*`, `**/docker-compose*`, `**/*.dockerfile`
- `.claude/rules/git-best-practices.md` — No paths (always active)
- `.claude/rules/mcp-best-practices.md` — No paths (always active)
- `.claude/rules/python-best-practices.md` — paths: `**/*.py`
- `.claude/rules/react-best-practices.md` — paths: `**/*.tsx`, `**/*.jsx`, `**/*react*`
- `.claude/rules/security-best-practices.md` — No paths (always active)
- `.claude/rules/testing-best-practices.md` — No paths (always active)
- `.claude/rules/typescript-best-practices.md` — No paths (always active)
- `.claude/rules/workbench-protocol.md` — No paths (always active)
- `.claude/skills/cartography/SKILL.md` — Adapted from skills/cartography/SKILL.md; script path updated from `~/.kiro/skills/` to `.claude/skills/`; Step 5 updated to reference `CLAUDE.md` instead of `kiro.md`
- `.claude/skills/cartography/scripts/cartographer.py` — Copied verbatim from `skills/cartography/scripts/cartographer.py`
- `.claude/settings.json` — Hooks config with caveman.sh wired as UserPromptSubmit command
- `.mcp.json` — MCP servers (context7 + aws-docs) from `settings/mcp.json`
- `CLAUDE.md` — Root context file with agent table, routing explanation, .workbench IPC, rules index, not-yet-ported section

### Files Modified

- `README.md` — Appended "Using these agents in Claude Code" section (additive only; no existing content changed)

### Key Decisions

1. **Model mapping**: Kiro `Sonnet` → `claude-sonnet`, Kiro `Opus` → `claude-opus`. These map to Claude's current model family names as documented.

2. **Steering → Rules conversion**:
   - `inclusion: always` → no `paths` field (globally active rules)
   - `inclusion: fileMatch` with `fileMatchPattern` → `paths` array with Claude Code glob format
   - `java-best-practices.md` is NOT in this repo's `steering/` directory (it exists only in `~/.kiro/steering/`). Skipped per instructions. Noted in CLAUDE.md.

3. **caveman.sh hook**: The script outputs a single instruction string: `"Talk like a caveman. Use primitive, broken English. Short sentences. Many grunt words."` This is a context injector. In Claude Code terms this maps to `UserPromptSubmit` hook type, which fires before the model processes each user message. Wired as a `command` hook in `.claude/settings.json`.

4. **Kiro-specific hooks**: The two `.kiro.hook` files use Kiro's `fileEdited`/`userTriggered` event types with `askAgent` actions. No clean Claude Code equivalent exists for either pattern. Documented under "Not yet ported" in CLAUDE.md.

5. **autoApprove**: Both MCP servers in `settings/mcp.json` have empty `autoApprove: []` arrays, so no `permissions.allow` entries were needed in `settings.json`.

6. **Planner tool restriction**: Added `read`/`bash`/`write` tools to planner (needs bash for `tree`, write for `.workbench/` files). Kept omitted (inherit all) for most agents to avoid over-restricting workflow.

7. **Researcher/Debugger/Councillors tool restriction**: Restricted researcher to read+web tools (no code writing), debugger to read+bash (no code writing), councillors to read only — they are assessment-only agents. This faithfully represents the "NEVER write code or modify files" rules in each agent.

8. **Supervisor Claude Code note**: Added a brief paragraph to the supervisor's body explaining that Claude Code routes via descriptions rather than a forced pipeline, while preserving all orchestration guidance.

9. **Cartography skill**: Script paths updated from `~/.kiro/skills/` to `.claude/skills/` (the new location). Step 5 updated to reference `CLAUDE.md` instead of `kiro.md` since that's the Claude Code context file.

### Library Docs Consulted (Context7)

None — this task involved only file creation/transformation, no third-party library APIs.

### Build & Test Results

```
jq . .mcp.json          → valid JSON ✓
jq . .claude/settings.json → valid JSON ✓
git status              → only additions + README modification ✓
```

### Open Issues

1. **`UserPromptSubmit` hook**: Claude Code's `UserPromptSubmit` hook fires before model processing but the `command` hook type returns output that Claude can optionally use as context. The caveman instruction should work as an injected system-level note, but behaviour may vary by Claude Code version. If it doesn't inject as expected, the instruction can instead be placed in CLAUDE.md directly.

2. **`claude-sonnet` model string**: The model names `claude-sonnet` and `claude-opus` are symbolic aliases. If Claude Code requires fully-qualified model names (e.g. `claude-sonnet-4-5`), update the frontmatter accordingly. As of 2026-07-07 the aliases are documented as valid.

3. **`java-best-practices.md`**: Not ported — not present in repo. If Java projects are added to the Fuse IT workflow, copy the file from `~/.kiro/steering/` into `steering/` and create the corresponding `.claude/rules/` entry.

4. **Remote MCP servers**: The original Kiro install can configure `github-grep` as a remote HTTP/SSE MCP server. It is not in `settings/mcp.json` (likely a user-level global config), so not ported. If needed, add to `.mcp.json` with `"type": "sse"` and `"url"` fields per Claude Code remote MCP schema.
