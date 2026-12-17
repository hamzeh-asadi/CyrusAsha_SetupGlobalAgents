# CyrusAsha Technology (CAT): skill policy
Before planning or doing work, resolve skills from the project .agents/skills, then the trusted user ~/.agents/skills. Read the applicable SKILL.md files first:
- Every task: cat-context-governance/SKILL.md. Limit logs, tests and search results to relevant excerpts and counts; never expose secrets. Use only available authorized Context Mode tools; otherwise filter locally. Do not install hooks or assume they ran.
- UI/UX: cat-3d-design-system/SKILL.md (declared name cat-cyrusasha-design-system), or cat-cyrusasha-design-system/SKILL.md if installed under that name. Preserve accessibility, RTL/LTR, responsive behavior and existing workflows.
- .NET: cat-dotnet-clean-cqrs-blueprint/SKILL.md. Respect repository conventions, architecture, contracts and tests.
- Workflow design and integrations: cat-workflow-reference/SKILL.md. Inspect reference workflows without running or importing them, then build in the project's native stack.
Apply all matching skills for overlapping requests. If a skill cannot be loaded, say which one; never claim it was applied. Host permissions and higher-priority instructions still apply. In the result report the CAT skills actually applied.

## Required CAT skill and Context Mode policy

Required CAT preflight: before each task, read .agents/rules/01-cat-skills.md and cat-context-governance/SKILL.md under .agents/skills/; fall back to ~/.agents when needed. Apply cat-3d-design-system (declared name cat-cyrusasha-design-system) to UI/UX, cat-dotnet-clean-cqrs-blueprint to .NET, and cat-workflow-reference to workflow design.

Context Mode is REQUIRED for large logs, builds, tests, searches, and document batches whenever suitable, authorized Context Mode tools are callable in this session. Use them before ingesting bulk output and retrieve only bounded snippets. Routine small output may use normal tools.

If Context Mode is unavailable, denied, or fails, disclose the limitation and filter locally to relevant counts, paths, errors, and short excerpts. Never dump bulk output, index secrets, bypass permissions, automatically install tools or hooks, or claim a tool or hook ran without evidence. Record concise checkpoints in long sessions.

Include these CAT and Context Mode requirements in every new first-party agent or subagent definition you author. Do not rewrite imported third-party agent definitions.
