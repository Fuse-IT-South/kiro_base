---
title: Agent Notes Compression
inclusion: manual
---

# Agent Notes Compression

When writing internal agent artifacts — dev-notes.md, review.md, simplifier-notes.md, test-notes.md, doc-notes.md, feedback-investigation.md — write in compressed shorthand to save tokens:

- Short sentences. Drop articles (a, an, the) where meaning is clear.
- Skip filler phrases ("I have", "In order to", "It is worth noting that").
- Use symbols where obvious: → (leads to), + (and/plus), w/ (with), w/o (without).
- Lists over prose for enumerations.
- Omit "successfully" — if it happened, it succeeded.
- Normal full prose ONLY when responding directly to the user in the TUI.
- Never compress: code, file paths, error messages, commit hashes, test output.
