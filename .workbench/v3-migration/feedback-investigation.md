# v3-migration — Investigation (read-only)

**Date:** 2026-07-30
**Scope:** Diagnose why `kiro agent run supervisor "test"` reports `agent "supervisor" not found, using "default"`.
**Constraint:** Investigate only — nothing in `~/.kiro` was modified, `install.sh` was NOT run.

---

## TL;DR — Single most likely root cause

**Format / target-tool mismatch.** The migrated `install.sh` emits **Kiro IDE v3** agent files (Markdown + YAML frontmatter) into `~/.kiro/agents/<name>.md`. But the agent runner on this machine is **`kiro-cli` v2.15.2** (the Amazon Q Developer CLI fork), which only discovers **JSON** agent configs (`<name>.json`). `kiro-cli` scans `~/.kiro/agents` but silently ignores every `.md` file, finds no `supervisor`, and falls back to the built-in default.

The Markdown+frontmatter files themselves are well-formed — they are just the wrong format for this CLI.

---

## Evidence

### 1. What's actually in `~/.kiro/agents/`

Only `.md` files exist — **no `.json` agents**. All 17 were written **today at 13:55** (the new installer HAS been run):

```
council-master.md  councillor-a.md  councillor-b.md  councillor-c.md
dart-developer.md  debugger.md      designer.md      developer.md
documenter.md      planner.md       project-manager.md researcher.md
reviewer.md        simplifier.md    supervisor.md    tester.md
(all -rw-r--r-- ... Jul 30 13:55)
```

So point 3 of the brief ("only old .json → installer never run") does **not** apply. The new installer ran successfully and wrote v3 `.md` files.

### 2. `supervisor.md` frontmatter — well-formed (for the IDE), but wrong tool/format for the CLI

```yaml
---
name: supervisor
description: Single entry point for all work. Handles discovery conversation, classifies requests, and orchestrates all other agents. The only agent you need to call directly.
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
welcomeMessage: 'What would you like to build or fix? ...'
---
```

- Valid YAML. `name`/`description`/`tools`/`resources` present.
- `model:` is intentionally empty (installer default → falls back to default model).
- Tool tags are IDE-style (`read`, `subagent`). The CLI uses different names (`fs_read`, `execute_bash`, …).

### 3. The runner sees the files but does NOT load them

`kiro-cli agent list`:

```
Error: user defined default supervisor not found. Falling back to in-memory default
Workspace: ~/Developer/fuseit/kiro_base/.kiro/agents
Global:    ~/.kiro/agents

* kiro_default    (Built-in)    Default agent
  kiro_help       (Built-in)    Help agent ...
  kiro_planner    (Built-in)    Specialized planning agent ...
```

- It scans the correct global path (`~/.kiro/agents`) — but lists **only 3 built-in agents**. None of the 17 `.md` files appear.
- The explicit `user defined default supervisor not found` comes from `~/.kiro/settings/cli.json`:
  ```json
  { "chat.defaultAgent": "supervisor", ... }
  ```
  `set-default supervisor` was run previously, but the CLI can't resolve a `supervisor` agent because there is no `supervisor.json`.

### 4. The CLI's native agent format is JSON, not Markdown

`kiro-cli agent create testfmt` produced a **JSON** file:

```json
{
  "name": "testfmt",
  "description": "",
  "prompt": null,
  "mcpServers": {},
  "tools": ["*"],
  "toolAliases": {},
  "allowedTools": [],
  "resources": [],
  "toolsSettings": {},
  "includeMcpJson": true,
  "model": null
}
```

Existing CLI agent (`~/.aws/amazonq/agents/default.json`) uses the same schema with CLI tool names (`fs_read`, `execute_bash`, `fs_write`, `use_aws`, …). `kiro-cli agent validate` also requires `--path` to a JSON config; it has no concept of `.md` frontmatter agents.

### 5. `kiro` is the IDE, not the CLI

```
/usr/local/bin/kiro -> /Applications/Kiro.app/Contents/Resources/app/bin/code   (Kiro IDE, v1.0.242)
/Users/danieduplessis/.local/bin/kiro-cli                                         (kiro-cli 2.15.2)
```

- `kiro --version` → `1.0.242` (the IDE/VS Code-fork launcher — `kiro agent run …` does not invoke the agent CLI at all).
- `kiro-cli --version` → `kiro-cli 2.15.2` (the actual agent runner; internally `kiro-cli-chat`, an Amazon Q Developer CLI derivative).
- Neither reports "v3". The **IDE** is on the v3 agent format (Markdown+frontmatter); the **CLI** is on the Q-derived v2 JSON format.

### 6. Intended-vs-actual (installer trace)

`install.sh` `generate_agent()` (lines ~812–890) writes exactly the frontmatter block shown in §2 — `---` + `name/description/model/tools/mcpServers/resources/[permissions]/welcomeMessage` + `---` + the prompt body from `agents/<name>.md`. Intended output == actual output on disk. The installer is doing what it was rewritten to do; the mismatch is that its target format is the IDE's, not the CLI's.

---

## Conclusion

- **Are v3-format agent files present in `~/.kiro/agents/`?** Yes — all 17, freshly written today.
- **Is the frontmatter well-formed?** Yes, valid YAML for the Kiro IDE v3 agent format.
- **Why does the CLI fail?** `kiro-cli` v2.15.2 only loads **JSON** agent configs. It ignores the `.md` files, finds no `supervisor`, and — because `chat.defaultAgent: supervisor` is set in `~/.kiro/settings/cli.json` — emits `user defined default supervisor not found`, falling back to the built-in default.

### Direction for a fix (not applied)

Two divergent targets share `~/.kiro/agents`:
- **Kiro IDE (v3):** Markdown + frontmatter, tool tags `read/write/subagent/...` — current installer output is correct here.
- **kiro-cli (v2.15.2):** JSON schema (`name/description/prompt/tools/allowedTools/resources/mcpServers/model`), CLI tool names (`fs_read/fs_write/execute_bash/use_aws/...`).

To make `kiro-cli agent run supervisor` work, the installer must **also** emit per-agent JSON configs in the CLI schema (mapping the `.md` prompt body into the JSON `prompt` field and translating tool tags to CLI tool names), or the workflow must be driven through the IDE. Confirm which target(s) must be supported before implementing.
