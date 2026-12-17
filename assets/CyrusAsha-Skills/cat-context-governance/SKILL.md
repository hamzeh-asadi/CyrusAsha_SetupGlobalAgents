---
name: cat-context-governance
description: Use for large tool outputs, logs, builds, tests, file searches, and long coding sessions. Require authorized Context Mode tools for bulk output when callable; use native hooks only on supported hosts.
author: Hamzeh Asadi (CyrusAsha Technology)
---

# CAT | Context Governance

This is a CyrusAsha orchestration policy, not a fork of Context Mode.

- Keep routine short outputs in the normal tool path. For large logs, builds, tests, search results and document reads, use the authorized Context Mode tools whenever callable in the current session: execute with a narrow intent, index approved data, and retrieve relevant snippets with ctx_search.
- Do not send complete logs, databases, sensitive files or credentials into the model. Use counts, errors, paths and bounded excerpts; retain enough evidence to verify results.
- Check runtime and host support independently. MCP registration alone is not hook enforcement. A host without native hooks must still use its callable, authorized Context Mode tools for bulk output. If they are unavailable, denied, or fail, disclose that and filter locally to bounded excerpts. Never claim hooks are running without evidence.
- Use the host's existing authorization and sandbox. Context Mode is not a permission bypass. Do not index secrets or use alternate tools to evade denied access.
- For long sessions, save concise work checkpoints; use ctx_resume only when supported. Do not treat the local index as a replacement for authoritative source files.
- Verify the optional runtime with context-mode doctor; use context-mode setup --list and --dry-run for planning. Native setup and hook trust are explicit user choices; never install or invoke them silently.
- See [upstream installation](https://github.com/mksglu/context-mode/blob/main/docs/install/README.md), [architecture](https://github.com/mksglu/context-mode/blob/main/docs/how-it-works.md), [license](https://github.com/mksglu/context-mode/blob/main/LICENSE).
- In a shared Junction, native ctx-doctor/ctx-stats/ctx-upgrade helper skills can differ across hosts despite identical names. Do not run setup for multiple hosts blindly; inspect the plan and use native hooks only after confirming no shared-file conflict.
