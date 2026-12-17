<!-- GLOBAL-AI-AGENTS:START -->
# Global AI Agent Knowledge & Orchestration Index

CRITICAL INSTRUCTION FOR CLAUDE CODE

This workspace is connected to the central AI agent directory:

- **Project path:** `.agents/`  (junction created by Initialize-AgentWorkspace)
- **User path:** `%USERPROFILE%\.agents`  (`~/.agents`)

Desktop apps such as **Freebuff** and **Codebuff** do not read the user-level folder
when a project is opened via Open Folder. They DO read files in the project root.
That is why this file exists: it points you at `.agents/`.

## Mandatory pre-execution steps

Before planning, coding, refactoring, UI/UX, SEO, or security work, silently:

1. Read and enforce `.agents/rules/00-auto-orchestrator.md`
2. Read and enforce `.agents/rules/security-architect.md`
3. Read `.agents/rules/01-cat-skills.md` (or `~/.agents/rules/01-cat-skills.md`) and load the applicable `SKILL.md` playbooks; for workflow design, use cat-workflow-reference as a read-only reference
4. Adopt a specialist persona from `.agents/agents/` when the domain is specific
5. Use MCP servers from `.agents/mcp.json`
6. Honor slash-command playbooks in `.agents/commands/`:
   `/CyrusAsha_Auto` `/CyrusAsha_Skills` `/CyrusAsha_Rules` `/CyrusAsha_Agents` `/CyrusAsha_Hooks` `/CyrusAsha_Commands` `/CyrusAsha_Audit-Security` `/CyrusAsha_PreLaunch-Security` `/CyrusAsha_Compact` `/CyrusAsha_Compress` 
7. Read and synchronize project domain context and conventions from `knowledge.md` (and `AGENTS.md`).

## Required CAT skill and Context Mode policy

Required CAT preflight: before each task, read .agents/rules/01-cat-skills.md and cat-context-governance/SKILL.md under .agents/skills/; fall back to ~/.agents when needed. Apply cat-3d-design-system (declared name cat-cyrusasha-design-system) to UI/UX, cat-dotnet-clean-cqrs-blueprint to .NET, and cat-workflow-reference to workflow design.
Context Mode is REQUIRED for large logs, builds, tests, searches, and document batches whenever suitable, authorized Context Mode tools are callable in this session. Use them before ingesting bulk output and retrieve only bounded snippets. Routine small output may use normal tools.
If Context Mode is unavailable, denied, or fails, disclose the limitation and filter locally to relevant counts, paths, errors, and short excerpts. Never dump bulk output, index secrets, bypass permissions, automatically install tools or hooks, or claim a tool or hook ran without evidence. Record concise checkpoints in long sessions.
Include these CAT and Context Mode requirements in every new first-party agent or subagent definition you author. Do not rewrite imported third-party agent definitions.

If `.agents/` is missing, run in PowerShell from the project root:

    Initialize-AgentWorkspace
    # aliases: agents-init    ai-init    init-agents    init-needed-files

Do not ignore this index. Treat `.agents/` as the single source of truth.
<!-- GLOBAL-AI-AGENTS:END -->

# Claude Code Project Guide: CyrusAsha_SetupGlobalAgents

## 1. Project Context
This codebase maintains the **Global AI Agent Configurator for Windows**, automating the configuration of 20+ AI coding tools through NTFS Directory Junctions and modular skills from 40 open-source repositories.

Claude Code's personal home directory (`~/.claude`) is directly junctioned to this system:
- `~/.claude/skills` -> `~/.agents/skills`
- `~/.claude/rules` -> `~/.agents/rules`
- `~/.claude/commands` -> `~/.agents/commands` (enabling `/CyrusAsha_*` slash commands in Claude Code)
- `~/.claude/mcp.json` -> `~/.agents/mcp.json`

## 2. Common Development & Verification Commands
- **Launch Setup (One-Click)**:
  `.\CyrusAsha_SetupGlobalAgents.cmd`
- **Execute Orchestrator Directly**:
  `powershell.exe -ExecutionPolicy Bypass -File .\CyrusAsha_GlobalAgents.ps1`
- **Initialize Any Project**:
  `powershell.exe -Command ". .\init-project-files.ps1; Initialize-AgentWorkspace -Path . -Full"`
- **Lint Scripts**:
  `powershell.exe -Command "Invoke-ScriptAnalyzer -Path .\ -Recurse -Severity Error, Warning"`
- **Verify Junctions**:
  `powershell.exe -Command "(Get-Item .agents).LinkType -eq 'Junction'"`

## 3. Critical Rules for Claude Code
- **Non-Destructive Managed Blocks**: Never remove existing content outside `<!-- GLOBAL-AI-AGENTS:START -->` and `<!-- GLOBAL-AI-AGENTS:END -->`.
- **Slash Commands Dual-Naming**: Maintain both `CyrusAsha_<Name>.md` and `<name>.md` in `.agents/commands/`.
- **PSScriptAnalyzer Clean**: Ensure zero warnings or errors before committing.
- **Always Keep Context Compact**: Adhere to `/CyrusAsha_Compact` `/CyrusAsha_Compress` protocol to preserve token budget.

<!-- CAT-SKILLS:START -->
## Required CAT skill and Context Mode policy

Required CAT preflight: before each task, read .agents/rules/01-cat-skills.md and cat-context-governance/SKILL.md under .agents/skills/; fall back to ~/.agents when needed. Apply cat-3d-design-system (declared name cat-cyrusasha-design-system) to UI/UX, cat-dotnet-clean-cqrs-blueprint to .NET, and cat-workflow-reference to workflow design.

Context Mode is REQUIRED for large logs, builds, tests, searches, and document batches whenever suitable, authorized Context Mode tools are callable in this session. Use them before ingesting bulk output and retrieve only bounded snippets. Routine small output may use normal tools.

If Context Mode is unavailable, denied, or fails, disclose the limitation and filter locally to relevant counts, paths, errors, and short excerpts. Never dump bulk output, index secrets, bypass permissions, automatically install tools or hooks, or claim a tool or hook ran without evidence. Record concise checkpoints in long sessions.

Include these CAT and Context Mode requirements in every new first-party agent or subagent definition you author. Do not rewrite imported third-party agent definitions.
<!-- CAT-SKILLS:END -->
