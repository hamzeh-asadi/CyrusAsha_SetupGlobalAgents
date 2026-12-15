<!-- GLOBAL-AI-AGENTS:START -->
# Global AI Agent Knowledge & Orchestration Index

CRITICAL INSTRUCTION FOR FREEBUFF / CODEBUFF DESKTOP AND CLI

This workspace is connected to the central AI agent directory:

- **Project path:** `.agents/`  (junction created by Initialize-AgentWorkspace)
- **User path:** central `.agents` on any drive (classic `%USERPROFILE%\.agents` is a junction to it)

Desktop apps such as **Freebuff** and **Codebuff** do not read the user-level folder
when a project is opened via Open Folder. They DO read files in the project root.
That is why this file exists: it points you at `.agents/`.

## Mandatory pre-execution steps

Before planning, coding, refactoring, UI/UX, SEO, or security work, silently:

1. Read and enforce `.agents/rules/00-auto-orchestrator.md`
2. Read and enforce `.agents/rules/security-architect.md`
3. Scan `.agents/skills/` and load the most relevant `SKILL.md` playbooks
4. Adopt a specialist persona from `.agents/agents/` when the domain is specific
5. Read the central declaration catalog; do not auto-install or start an MCP server.
6. Honor slash-command playbooks in `.agents/commands/`:
   `/CyrusAsha_Auto` `/CyrusAsha_Skills` `/CyrusAsha_Rules` `/CyrusAsha_Agents` `/CyrusAsha_Hooks` `/CyrusAsha_Commands` `/CyrusAsha_Audit-Security` `/CyrusAsha_PreLaunch-Security` `/CyrusAsha_Compact` `/CyrusAsha_Compress` 
7. Read and synchronize project domain context and conventions from `knowledge.md` (and `AGENTS.md`).

If `.agents/` is missing, run in PowerShell from the project root:

    Initialize-AgentWorkspace
    # aliases: agents-init    ai-init    init-agents    init-needed-files

Do not ignore this index. Treat `.agents/` as the single source of truth.
<!-- GLOBAL-AI-AGENTS:END -->

# Freebuff & Codebuff Knowledge Base: CyrusAsha_SetupGlobalAgents

## 1. System Knowledge & Purpose
`CyrusAsha_SetupGlobalAgents` is a unified Windows configuration framework designed to eliminate configuration fragmentation across 20+ AI coding environments. Freebuff and Codebuff open workspaces in project roots, where they inspect local files. This repository bridges project folders to the single global source of truth at `%USERPROFILE%\.agents` and synchronizes 51 curated open-source repositories.

---

## 2. Windows NTFS Junction Deep-Dive & OS Reinstall Recovery
- **What is a Junction?**: An NTFS Directory Junction is a filesystem reparse point redirecting directory requests to an alternate target on the same machine.
- **Physical Size**: A Junction in a project directory (`.agents/`) occupies **0 bytes of physical disk storage**.
- **Explorer size**: a junction may display the size of the target, but does not duplicate the target files.
- **Safe unlinking**: retain the original junction as a rollback copy; never recursively delete its target.
- **Windows OS Reinstall Resilience**: When Windows is reinstalled on `C:`, existing projects on secondary drives (`D:\`, `E:\`) retain old `.agents` reparse points that may point to missing user profiles or have stale SIDs. `Initialize-AgentWorkspace` automatically validates the health and target of `.agents`. If broken, dangling, or pointing to a previous installation, it safely removes the stale junction pointer and re-links it to the current user's `%USERPROFILE%\.agents`.

---

## 3. Current v1.5 Safe Orchestration Pipeline
1. **Scan**: resolve a permanent central .agents; detect known and new installations from actual metadata, resource markers, user folders, fixed drives, registry and runtime paths. Read only.
2. **Plan**: list potential additions, conflicts, native MCP declarations, and temporary project link repairs; no persistent changes.
3. **Apply**: copy missing skills, rules, agents/subagents, commands and hooks while retaining existing conflicting files. Import only safe portable MCP declarations into the central catalog. Native settings are preserved.
4. **Optional repo sync**: with -SyncRepos, fetch only the 51 declared source repositories into the central cache; no MCP installer or remote scripts run.
5. **Optional links**: -LinkAgents adds missing resource links in known profile homes; -RepairProjectLinks repairs confirmed temporary project targets with backups.
6. **Project initializer**: updates managed blocks and verifies the central .agents link; it does not use Temp or edit PowerShell profiles.
7. **Evidence**: save the v1.5 manifest locally and run tests/safe-global-agents.Tests.ps1 in an isolated fixture.

---

## 4. Recommended Companion Management Applications (Non-Skill / Non-Agent Software)
- **Paperclip** ([paperclipai/paperclip](https://github.com/paperclipai/paperclip)): Open-source web-based management platform for orchestrating AI agent swarms, tracking spend, and coordinating team workflows. It is recommended as a standalone companion application rather than an agent skill.

---

## 5. Supported Agents & Target Paths
| Agent / IDE | Path on Windows | Connection Method |
| :--- | :--- | :--- |
| **Hermes Agent** | `%USERPROFILE%\.hermes` | Directory Junction |
| **OpenCode** | `%USERPROFILE%\.config\opencode` | Directory Junction |
| **Antigravity** | `%USERPROFILE%\.antigravity` & `.gemini\antigravity` | Directory Junction |
| **Free-Pi CLI** | `%USERPROFILE%\.free-pi` & `.free-pi\agent` | Directory Junction |
| **VS Copilot** | `%USERPROFILE%\.copilot` | Directory Junction |
| **Freebuff / Codebuff** | `%USERPROFILE%\.freebuff` & `%APPDATA%\freebuff` | Directory Junction |
| **Claude Code** | `%USERPROFILE%\.claude` | Directory Junction |
| **Cursor** | `%USERPROFILE%\.cursor` | Directory Junction |
| **Codex CLI** | `%USERPROFILE%\.codex` | Directory Junction |
| **Gemini CLI** | `%USERPROFILE%\.gemini` | Directory Junction |
| **Windsurf / Codeium** | `%USERPROFILE%\.windsurf` & `%APPDATA%\Codeium` | Directory Junction |
| **Cline / Roo Code** | `%USERPROFILE%\.cline` & `%USERPROFILE%\.roo` | Directory Junction |
| **Continue.dev** | `%USERPROFILE%\.continue` | Directory Junction |
| **Trae / Junie / Goose** | `%USERPROFILE%\.trae` / `.junie` / `.goose` | Directory Junction |
| **Amazon Q / Aider** | `%USERPROFILE%\.amazonq` & `%USERPROFILE%\.aider` | Directory Junction |
