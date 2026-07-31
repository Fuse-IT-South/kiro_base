# Open Questions: v3-migration

| # | Question | Recommended Answer |
|---|----------|--------------------|
| 1 | Are the `.kiro/hooks/*.kiro.hook` files (IDE format) affected by v3, or does the Kiro IDE maintain its own hook schema independently? | Leave them as-is. The IDE has its own hook format. Only add CLI-format hooks for CLI sessions. |
| 2 | Does `kiro agent run <agent> "<task>"` survive in v3, or is TUI-only the entry point? | Assume it survives. Add a caveat in README noting this is unconfirmed in early-access docs. |
| 3 | What are the correct model IDs for v3? (`claude-sonnet-4` vs `claude-sonnet-4.6`) | Keep existing IDs. Add TODO comment to verify at GA. |
| 4 | Should agent `.md` files gain YAML frontmatter (self-contained) or keep separate JSON generation? | Option B — frontmatter. Canonical v3 format, simplifies install.sh, makes agents portable. |
| 5 | What is the v3 tag for the `"code"` tool used by developer/simplifier? | Check if `@builtin` covers it, or if it's automatically available and needs no listing. |
| 6 | Should install.sh maintain a `--v2` fallback flag? | Clean break. Tag `v2-final` before merging. |
