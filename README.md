# CyrusAsha SetupGlobalAgents v1.5 — safe discovery and additive sync

## Quick start (Windows PowerShell 5.1 / 7)

The default is deliberately **Plan**: no files, links, applications, or MCP servers are changed.

    .\CyrusAsha_SetupGlobalAgents.cmd -Mode Scan
    .\CyrusAsha_SetupGlobalAgents.cmd -Mode Scan -DeepScan -DiscoveryDepth 5
    .\CyrusAsha_SetupGlobalAgents.cmd -Mode Plan
    .\CyrusAsha_SetupGlobalAgents.cmd -Mode Apply -RepairProjectLinks -LinkAgents

Scan: read-only inventory. Plan: preview additive changes and conflicts. Apply: only
add missing files/declarations, write the inventory manifest, and update maintained
project-init scripts with backups. RepairProjectLinks repairs temporary .agents
junctions only, retaining the old junction. LinkAgents adds missing resource links
for recognized profile homes; it does not replace nonempty folders or existing links.

## Discovery

Discovery combines known user config paths with actual fixed-drive paths, moved
install folders, per-user AppData, registry installation locations, and an adaptive
marker scan (skills with SKILL.md, MCP JSON, agent directories plus configuration).
Use -DeepScan for fixed-drive search, -DiscoveryDepth / -DiscoveryLimit to control
cost, and -ScanRoots "D:\Portable;E:\AI" for a missing installation. It is purposely
not a forensic examination of every byte: system, cache, build, project and other
users' directories are skipped, and inaccessible folders may not be discovered.
A marker-only candidate is reported, not automatically trusted/imported.
Once it is confirmed, pass -ApprovedAgentHomes "D:\Portable\NewAgent" when applying.
Known/moved configuration homes are deduplicated by resolved physical path. Installed app candidates are listed separately from resource-capable homes using the managed installation root, registry, PATH, current executable locations and Appx metadata where accessible. Installer names are normalized and correlated to profile folders; a newly installed app can be detected even before it exposes any MCP or SKILL.md.

## Central store and changes

The default is the existing %USERPROFILE%\.agents. -CentralRoot or
GLOBAL_AGENTS_ROOT may select a pre-created permanent .agents folder on another
fixed drive. Relative aliases and junctions resolving to Temp are refused.
No existing central directory is relocated/deleted automatically. If switching
drives, first copy/verify the existing store; retain the original until all links
are tested. Do not set the central root to a test fixture.

Skills, agents/subagents, rules, commands and hooks: new files are copied;
conflicting files remain untouched and are reported. An existing native folder
remains in place. No recursive deletion, forced overwrite, or cache cleanup
occurs. Agent-specific settings and credentials stay in their original files.

MCP: the central mcp.json is a declaration catalog. The tool adds missing
portable JSON definitions only, preserves all existing keys/values, and uses a
backup + atomic replacement only when additions occur. Conflicts and definitions
with secrets stay at their source. Native TOML/YAML and existing agent-specific
JSON configs are inventoried, not silently overwritten or launched. A provider
with npx/uvx in its declaration may download when the agent itself starts it;
SetupGlobalAgents never runs the server, npm/pip/uv installs, or Playwright install.

The existing 51 repository references are preserved in GlobalAgents.Repositories.psd1.
Network repository sync is optional and requires -SyncRepos and -Mode Apply.
Only skill source is fetched; repositories with local changes or mismatched
remotes are kept. No code is executed from fetched repositories.

Manifest: .agents\agents-manifest-v1.5.json (paths, names, conflicts; no MCP tokens).
Tests: powershell -NoProfile -File tests\safe-global-agents.Tests.ps1

## فارسی

حالت پیش‌فرض فقط پیش‌نمایش است. Scan فقط مسیرها را می‌خواند، Plan تغییرات را
نشان می‌دهد و Apply صرفاً فایل‌های جدید را اضافه می‌کند. DeepScan ایجنت‌های
جدید را از نشانه‌های واقعی و مسیرهای نصب پیدا می‌کند؛ کاندیدهای ناشناخته فقط
گزارش می‌شوند و برای ادغام باید مسیرشان تأیید شود. هیچ MCP نصب یا اجرا
نمی‌شود و تنظیمات اختصاصی و رمزهای ایجنت‌ها حفظ می‌شوند. برای تغییر درایو
مرکزی ابتدا کپی تأییدشده تهیه کنید، سپس مسیر دائمی .agents را انتخاب کنید.

The earlier v1.4 documentation is retained as historical reference below.
Its installation/automatic-migration examples are superseded by v1.5 above.

---
<div align="center">
  <img src="assets/CyrusAsha-Banner.png" alt="CyrusAsha - Code. Intelligence. Order" width="350" />
</div>

# 🚀 Global AI Agent Configurator for Windows (v1.4.1 - Multi-Drive Discovery Edition)

[![Platform](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-0078D6?logo=windows)](https://microsoft.com/windows)
[![PowerShell](https://img.shields.io/badge/Shell-PowerShell%205.1%2B%20%7C%207%2B-5391FE?logo=powershell)](https://microsoft.com/powershell)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Supported Agents](https://img.shields.io/badge/Agents-20%2B%20AI%20IDEs%20%26%20CLIs-success)]()
[![Integrated Repos](https://img.shields.io/badge/Repos-51%2B%20Open--Source-blueviolet)]()

---

یک اسکریپت جامع، خودکار و یکپارچه **PowerShell (نسخه ۱.۳.۱ - Enterprise Edition)** برای ساخت و پیکربندی پوشه مرجع مرکزی `C:\Users\<Username>\.agents` در ویندوز.

این پروژه تمامی **اسکیل‌ها (Skills)**، **سرورهای MCP**، **قوانین خودکار (Rules)**، **دستورات اسلش (Slash Commands)**، **هوک‌ها (Hooks)** و **ایجنت‌های تخصصی (Sub-Agents)** را از **بیش از ۵۱ مخزن برتر متن‌باز دنیا** یک‌جا دانلود و تنظیم کرده و از طریق **لینک پوشه (Junction / Symbolic Link)** به بیش از ۲۰ ایجنت هوش مصنوعی روی سیستم شما متصل می‌کند.

---

## English

### 🎯 What problem this solves

If you use multiple AI coding agents and development environments simultaneously (such as **Cursor, Claude Code, OpenCode, Antigravity, Copilot, Hermes, Freebuff, Codex, Gemini, Windsurf, Cline**, and more), you would otherwise have to copy and configure rules, skills, and MCP servers separately for each one.

By running this script:

1. **Single Source of Truth:** The folder `C:\Users\<Username>\.agents` becomes the only reference for managing your AI agents.
2. **Instant sync via Junction / Symbolic Link:** When you add or edit any skill, rule, or MCP server in `.agents`, all connected agents recognize it immediately without re-copying.
3. **Full autonomous orchestration (`00-auto-orchestrator.md`):** Agents automatically load skills and relevant personas from the central folder before answering any question.
4. **Non-destructive:** No file is deleted or fully overwritten. Only the clearly marked block between two comment markers is updated; your content remains untouched.

---

## فارسی

### 🎯 مشکل اینکه این اسکریپت چه حل می‌کند؟

اگر هم‌زمان از چندین ایجنت و محیط کدنویسی هوش مصنوعی (مانند **Cursor, Claude Code, OpenCode, Antigravity, Copilot, Hermes, Freebuff, Codex, Gemini, Windsurf, Cline** و ...) استفاده می‌کنید، مجبور خواهید بود برای هر کدام به صورت جداگانه قوانین (Rules)، مهارت‌ها (Skills) و سرورهای MCP را کپی و پیکربندی کنید.

با اجرای این اسکریپت:

1. **مدیریت از یک نقطه مرکزی (Single Source of Truth):** پوشه `C:\Users\<Username>\.agents` تبدیل به تنها مرجع مدیریت ایجنت‌های شما می‌شود.
2. **همگام‌سازی آنی با Junction / Symlink:** با اضافه کردن یا ویرایش هر اسکیل، قاعده یا سرور MCP در پوشه `.agents`، تمام ایجنت‌ها بلافاصله و بدون نیاز به کپی مجدد آن را شناسایی می‌کنند.
3. **ارکستراسیون کاملاً خودکار (`00-auto-orchestrator.md`):** ایجنت‌ها قبل از پاسخ به هر سوالی، به صورت خودکار مهارت‌ها و شخصیت مرتبط را از پوشه مرکزی بارگذاری می‌کنند.
4. **غیرمخرب بودن:** هیچ فایلی پاک یا بازنویسی کامل نمی‌شود. فقط بلوک مشخص‌شده بین دو مارکر کامنتی آپدیت می‌شود و محتوای شما دست‌نخورده می‌ماند.

---

## 🔄 Resource Collection & Linking Architecture / architektور جمع‌آوری و لینک‌سازی منابع

### How it works / چگونه کار می‌کند

When you run `CyrusAsha_GlobalAgents.ps1`, the script performs a **two-phase collection and linking** process:

**Phase 1 — Collect (گام ۱ — جمع‌آوری):**
The script scans all known AI agent home directories on your system (Freebuff, Codebuff, Claude Code, Cursor, Codex, Gemini CLI, Windsurf, Cline, Roo Code, Continue.dev, Trae, Junie, Amazon Q, Hermes, OpenCode, Antigravity, Copilot, and more). It copies all `skills/`, `rules/`, `agents/`, `commands/`, `hooks/`, `mcp.json`, and instruction files (`knowledge.md`, `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `CODEX.md`) from each agent's home into the central **`%USERPROFILE%\.agents\`** folder.

**Phase 2 — Link (گام ۲ — لینک‌سازی):**
The script then creates **Junction / Symbolic Link** connections from each agent's home subfolders back to the central `.agents\` subfolders. For example:
- `C:\Users\<Username>\.cursor\skills` → `C:\Users\<Username>\.agents\skills`
- `C:\Users\<Username>\.claude\rules` → `C:\Users\<Username>\.agents\rules`
- `C:\Users\<Username>\.codex\agents` → `C:\Users\<Username>\.agents\agents`

This means **every skill installed once in `.agents\skills\` is instantly available to all 20+ supported agents** — no duplicate copying, no configuration drift.

**When you install a new skill / When a new SKILL.md appears:**
1. Drop the skill folder into `%USERPROFILE%\.agents\skills\` (or let the script sync it from GitHub)
2. All connected agents see it immediately through their linked `skills` folder
3. Run `/CyrusAsha_Skills` in any agent chat to load and use it

---

## فارسی

### چگونه کار می‌کند / How it works

هنگامی که اسکریپت `CyrusAsha_GlobalAgents.ps1` اجرا می‌شود، فرآیند **دوگانه جمع‌آوری و لینک‌سازی** انجام می‌شود:

**گام ۱ — جمع‌آوری (Collect):**
اسکریپت تمامی پوشه‌های خانگی ایجنت‌های هوش مصنوعی شناخته‌شده روی سیستم شما (Freebuff, Codebuff, Claude Code, Cursor, Codex, Gemini CLI, Windsurf, Cline, Roo Code, Continue.dev, Trae, Junie, Amazon Q, Hermes, OpenCode, Antigravity, Copilot, Free-Pi CLI و ...) را اسکن می‌کند و تمامی محتویات پوشه‌های `skills/`, `rules/`, `agents/`, `commands/`, `hooks/`, `mcp.json` و فایل‌های راهنما (`knowledge.md`, `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `CODEX.md`) را از هر یک از خانه‌های ایجنت‌ها کپی می‌کند و در پوشه مرکزی **`%USERPROFILE%\.agents\`** قرار می‌دهد.

**گام ۲ — لینک‌سازی (Link):**
اسکریپت سپس اتصال‌های **Junction / Symbolic Link** را از زیرپوشه‌های خانه هر ایجنت به زیرپوشه‌های مربوطه در `.agents\` ایجاد می‌کند. به عنوان مثال:
- `C:\Users\<Username>\.cursor\skills` → `C:\Users\<Username>\.agents\skills`
- `C:\Users\<Username>\.claude\rules` → `C:\Users\<Username>\.agents\rules`
- `C:\Users\<Username>\.codex\agents` → `C:\Users\<Username>\.agents\agents`
- `C:\Users\<Username>\.free-pi\skills` → `C:\Users\<Username>\.agents\skills`

این بدان معناست که **هر اسکیل یکبار در `.agents\skills\` نصب شود، برای کلیه ۲۰+ ایجنت پشتیبانی‌شده در لحظه در دسترس است** — بدون کپی تکراری، بدون اختلاف پیکربندی.

**وقتی یک اسکیل جدید نصب می‌شود / When a new SKILL.md appears:**
1. پوشه اسکیل را در `%USERPROFILE%\.agents\skills\` قرار دهید (یا از طریق سینک گیت‌هاب اسکریپت به آن دسترسی پیدا کند)
2. کلیه ایجنت‌های متصل بلافاصله از طریق پوشه `skills` لینک‌شده خود آن را می‌بینند
3. دستور `/CyrusAsha_Skills` را در چت هر ایجنت اجرا کنید تا اسکیل بارگذاری و استفاده شود.

---

| AI Agent / IDE | Connection Path on Windows | Support Status |
|:---|:---|:---:|
| Hermes Agent | `C:\Users\<Username>\.hermes` | ✅ Full |
| OpenCode | `C:\Users\<Username>\.config\opencode` | ✅ Full |
| Antigravity | `C:\Users\<Username>\.antigravity` & `.gemini\antigravity` | ✅ Full |
| Free-Pi CLI *(جدید)* | `C:\Users\<Username>\.free-pi` & `.free-pi\agent` | ✅ Full |
| VS Copilot | `C:\Users\<Username>\.copilot` | ✅ Full |
| Freebuff / Codebuff | `C:\Users\<Username>\.freebuff` and `%APPDATA%\freebuff` | ✅ Full |
| Claude Code | `C:\Users\<Username>\.claude` | ✅ Full |
| Cursor | `C:\Users\<Username>\.cursor` | ✅ Full |
| OpenAI Codex CLI | `C:\Users\<Username>\.codex` | ✅ Full |
| Google Gemini CLI | `C:\Users\<Username>\.gemini` | ✅ Full |
| Windsurf | `C:\Users\<Username>\.windsurf` | ✅ Full |
| Cline (VS Code) | `C:\Users\<Username>\.cline` | ✅ Full |
| Roo Code (VS Code) | `C:\Users\<Username>\.roo` | ✅ Full |
| Continue.dev | `C:\Users\<Username>\.continue` | ✅ Full |
| Trae | `C:\Users\<Username>\.trae` | ✅ Full |
| JetBrains Junie | `C:\Users\<Username>\.junie` | ✅ Full |
| Amazon Q Developer | `C:\Users\<Username>\.amazonq` | ✅ Full |
| Goose | `C:\Users\<Username>\.goose` | ✅ Full |
| Aider | `C:\Users\<Username>\.aider` | ✅ Full |
| Codeium | `%APPDATA%\Codeium\Windsurf` | ✅ Full |

| ایجنت / IDE | مسیر اتصال در ویندوز | وضعیت پشتیبانی |
|:---|:---|:---:|
| **Hermes Agent** | `C:\Users\<Username>\.hermes` | ✅ کامل |
| **OpenCode** | `C:\Users\<Username>\.config\opencode` | ✅ کامل |
| **Antigravity** | `C:\Users\<Username>\.antigravity` و `.gemini\antigravity` | ✅ کامل |
| **Free-Pi CLI** *(جدید)* | `C:\Users\<Username>\.free-pi` و `.free-pi\agent` | ✅ کامل |
| **VS Copilot** | `C:\Users\<Username>\.copilot` | ✅ کامل |
| **Freebuff / Codebuff** | `C:\Users\<Username>\.freebuff` و `%APPDATA%\freebuff` | ✅ کامل |
| **Claude Code** | `C:\Users\<Username>\.claude` | ✅ کامل |
| **Cursor** | `C:\Users\<Username>\.cursor` | ✅ کامل |
| **OpenAI Codex CLI** | `C:\Users\<Username>\.codex` | ✅ کامل |
| **Google Gemini CLI** | `C:\Users\<Username>\.gemini` | ✅ کامل |
| **Windsurf** | `C:\Users\<Username>\.windsurf` | ✅ کامل |
| **Cline (VS Code)** | `C:\Users\<Username>\.cline` | ✅ کامل |
| **Roo Code (VS Code)** | `C:\Users\<Username>\.roo` | ✅ کامل |
| **Continue.dev** | `C:\Users\<Username>\.continue` | ✅ کامل |
| **Trae** | `C:\Users\<Username>\.trae` | ✅ کامل |
| **JetBrains Junie** | `C:\Users\<Username>\.junie` | ✅ کامل |
| **Amazon Q Developer** | `C:\Users\<Username>\.amazonq` | ✅ کامل |
| **Goose** | `C:\Users\<Username>\.goose` | ✅ کامل |
| **Aider** | `C:\Users\<Username>\.aider` | ✅ کامل |
| **Codeium** | `%APPDATA%\Codeium\Windsurf` | ✅ کامل |

---

## 💾 Multi-Drive Discovery & Zero-Duplication (v1.4.0) / کشف چنددرایو و حذف فضای تکراری

> **Problem:** If your `C:` drive is full and you moved all agents to another drive (`D:`, `E:`, ...), the old version only looked under `C:\Users\<Username>\` and could not coordinate them. New agents appear every day, so a hardcoded list is never enough.
>
> **مشکل:** اگر درایو `C:` پر شده و همه Agentها را به درایو دیگری (`D:`، `E:` و ...) منتقل کرده باشید، نسخه قبلی فقط زیر `C:\Users\<Username>\` را می‌گشت و نمی‌توانست آن‌ها را هماهنگ کند. هر روز Agent جدید می‌آید، پس فهرست ثابت کافی نیست.

**How v1.4.0 fixes it (same method as `CyrusAsha_UniversalRTL`'s Electron-app detection):**

1. **Marker-based discovery on EVERY fixed drive** — an agent home is any folder containing markers (`skills/`, `rules/`, `agents/`, `commands/`, `hooks/`, `mcp.json`, `AGENTS.md`, ...). The script scans every drive 2 levels deep, `Users\<name>\` profiles, AppData, the registry uninstall keys, and extra roots from `$env:CYRUSAHA_SCAN_ROOTS` (like UniversalRTL's `RTL_UNIVERSAL_SCAN_ROOTS`). Results are deduped by resolved path and written to `<central>\agents-manifest.json`. **Tomorrow's new agent is found automatically — no list to update.**
2. **Central store on the drive with space** — resolved by priority: `$env:GLOBAL_AGENTS_ROOT` → existing central found on any drive → freest drive when the profile drive is nearly full → classic `%USERPROFILE%\.agents`. The old `C:` copy is migrated and replaced by a **0-byte junction**, so old paths keep working.
3. **Zero extra space** — collect *migrates* (copy → SHA-256 verify → replace source with a junction, or a directory symlink when crossing volumes) instead of duplicating; repo clones live in `<central>\.cache\repos` instead of `%TEMP%` on `C:`; identical files are never rewritten; `.git` internals are never copied into the central tree. Cross-volume symlinks may require Developer Mode or an elevated shell on Windows; if creation is denied, the original data is retained and migration is skipped.
4. **A `%TEMP%` central is refused** — Windows cleanup and reboots wipe `%TEMP%`, so a central store there disappears silently (and takes every junction with it). `-CentralRoot`, `GLOBAL_AGENTS_ROOT`, `CYRUSAHA_CENTRAL_ROOT`, a junction target and the scanned candidates are all rejected if they resolve under `%TEMP%`; the script falls back to `%USERPROFILE%\.agents` and prints a warning.
5. **Declares, never installs** — the script writes `mcp.json` once and then only reports what is declared. It does not add servers to an existing `mcp.json` and does not download Playwright browsers; it prints whether Chromium is present and leaves the install decision to the agent.

**Quick commands:**

```powershell
# Just discover and list (no changes):
.\CyrusAsha_GlobalAgents.ps1 -ListAgents

# Force the central store onto a drive with space:
$env:GLOBAL_AGENTS_ROOT = 'D:\Agents\.agents'
.\CyrusAsha_GlobalAgents.ps1

# Portable installs on other drives:
$env:CYRUSAHA_SCAN_ROOTS = 'E:\Portable;F:\AI'
.\CyrusAsha_GlobalAgents.ps1

# Skip the 50+ repo clones / drop the clone cache to reclaim space:
.\CyrusAsha_GlobalAgents.ps1 -SkipRepoSync
.\CyrusAsha_GlobalAgents.ps1 -CleanupCache
```

---

## 📦 Integrated Repositories (51 Open-Source Tools) / فهرست ۵۱ مخزن ادغام‌شده

The script automatically clones (or updates via `git pull` on subsequent runs) the following 51 repositories and places their contents into the central `.agents` folder:

این اسکریپت در هنگام اجرا، ۵۱ مخزن زیر را به صورت خودکار کلون (یا در اجراهای بعدی `git pull` و آپدیت) کرده و محتوای آن‌ها را در پوشه مرکزی `.agents` جای‌گذاری می‌کند:

### 🧩 Frameworks, Harnesses & Multi-Agent Systems / فریم‌ورک‌ها، هارنس‌ها و سیستم‌های چند-ایجنتی

| Repository | GitHub | Description / کاربرد |
|:---|:---|:---|
| `everything-claude-code` | [WorldFlowAI/everything-claude-code](https://github.com/WorldFlowAI/everything-claude-code.git) | Comprehensive toolkit including specialized agents, slash commands, skills, rules, and automation hooks. |
| `ruflo` | [ruvnet/ruflo](https://github.com/ruvnet/ruflo.git) | Harness framework for agent swarms, adaptive memory, and intelligent model routing. |
| `agency-agents` | [msitarzewski/agency-agents](https://github.com/msitarzewski/agency-agents.git) | Complete collection of specialized agents (frontend architect, backend, project manager, security, marketing, ...). |
| `deer-flow` | [bytedance/deer-flow](https://github.com/bytedance/deer-flow.git) | Super-agent and harness framework by ByteDance for deep research, coding, and automation. |
| `ECC` *(جدید)* | [affaan-m/ECC](https://github.com/affaan-m/ECC.git) | Agent harness performance optimization system, memory, instincts, and research-first workflows. |
| `awesome-harness-engineering` | [yenanjing/awesome-harness-engineering](https://github.com/yenanjing/awesome-harness-engineering.git) | Directory and reference for harness engineering, architecture patterns, and agent evaluation. |

### 🛠️ Software Engineering, Coding & QA / مهندسی نرم‌افزار، کدنویسی، تست و تضمین کیفیت

| Repository | GitHub | Description / کاربرد |
|:---|:---|:---|
| `claude-skills` *(جدید)* | [Jeffallan/claude-skills](https://github.com/Jeffallan/claude-skills.git) | 67 specialized full-stack engineering skills with progressive disclosure architecture saving 50% tokens. |
| `agent-skills` *(جدید)* | [addyosmani/agent-skills](https://github.com/addyosmani/agent-skills.git) | Production-grade software engineering lifecycle skills (Plan, Build, Verify, Review) by Addy Osmani. |
| `qa-skills` *(جدید)* | [petrkindlmann/qa-skills](https://github.com/petrkindlmann/qa-skills.git) | 50+ enterprise QA and automated testing skills (Playwright, Cypress, Unit, Chaos, Performance). |
| `ponytail` *(جدید)* | [DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail.git) | Senior developer minimalism mindset: anti-bloat, native stdlib preference, zero-unnecessary-code. |
| `one-skill-to-rule-them-all` *(جدید)* | [rebelytics/one-skill-to-rule-them-all](https://github.com/rebelytics/one-skill-to-rule-them-all.git) | Autonomous task observer meta-skill that analyzes sessions, captures friction, and evolves skills. |
| `superpowers` *(جدید)* | [obra/superpowers](https://github.com/obra/superpowers.git) | Agentic skills framework with TDD methodology, isolated Git worktrees, and parallel review agents. |
| `vibe-building-skills` *(جدید)* | [sanky369/vibe-building-skills](https://github.com/sanky369/vibe-building-skills.git) | 40 modular agent skills for SaaS, marketing systems, creative assets, and frontend design architecture. |
| `elephant-goldfish-model` *(جدید)* | [google/elephant-goldfish-model](https://github.com/google/elephant-goldfish-model.git) | Google's spec-first software design & review framework with deep Elephant context and fresh-eyed Goldfish reviewers. |
| `CyrusAsha-Skills` *(بسته داخلی)* | `assets/CyrusAsha-Skills` | مجموعه مهارت‌های بومی و اختصاصی پروژه شامل ۴۱ اسکیل استخراج‌شده از [300 Claude Skills & Prompts (Notion)](https://app.notion.com/p/300-Claude-Skills-Prompts-c357bda2535782d0b81501d86697adf4) همراه با ذکر منبع و شناسنامه. |
| `pre-launch-security-checklist` *(اسکیل داخلی)* | `assets/CyrusAsha-Skills/pre-launch-security-checklist` | Synthesized pre-launch production security audit from AI QA Monkey, Kalit AI, and Vibe-Eval 2026 for database RLS, auth, rate-limiting, and AI boundaries. |

### 🔒 Cybersecurity & Pentesting / امنیت سایبری، ممیزی و مهندسی معکوس

| Repository | GitHub | Description / کاربرد |
|:---|:---|:---|
| `Anthropic-Cybersecurity-Skills` | [mukul975/Anthropic-Cybersecurity-Skills](https://github.com/mukul975/Anthropic-Cybersecurity-Skills.git) | 817+ structured security skills based on MITRE ATT&CK, NIST CSF 2.0, and D3FEND. |
| `security-audit-skill` *(جدید)* | [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill.git) | Multi-phase source code security audit skill with machine-readable findings and independent validation. |
| `strix` | [usestrix/strix](https://github.com/usestrix/strix.git) | AI Pentester intelligent agent for discovering code, web, and API vulnerabilities with PoC generation. |
| `rea` *(جدید)* | [morluto/rea](https://github.com/morluto/rea.git) | Reverse-engineer application behavior and native binaries without original source code. |

### 🔍 SEO, AEO & AI Engine Optimization / سئو، AEO و بهینه‌سازی موتورهای هوش مصنوعی

| Repository | GitHub | Description / کاربرد |
|:---|:---|:---|
| `Claude-Code-SEO-skills` | [VibeWithClaude/Claude-Code-SEO-skills](https://github.com/VibeWithClaude/Claude-Code-SEO-skills.git) | Collection of specialized skills and sub-agents for complete SEO, schema, sitemap, and content optimization. |
| `claude-seo` | [AgriciDaniel/claude-seo](https://github.com/AgriciDaniel/claude-seo.git) | Comprehensive package of 26 sub-skills and 19 sub-agents for technical SEO, E-E-A-T, backlink analysis, llms.txt, and reporting. |
| `geo-optimizer-skill` | [Auriti-Labs/geo-optimizer-skill](https://github.com/Auriti-Labs/geo-optimizer-skill.git) | Website optimization for citation in AI answer engines (ChatGPT, Perplexity, Gemini, AI Overviews). |
| `open-seo` *(جدید)* | [every-app/open-seo](https://github.com/every-app/open-seo.git) | Open-source, serverless alternative to Ahrefs and Semrush integrated via MCP. |

### 🎨 Design, UI/UX & 3D / طراحی رابط کاربری، فرانت‌اند و گرافیک

| Repository | GitHub | Description / کاربرد |
|:---|:---|:---|
| `hallmark` | [nutlope/hallmark](https://github.com/nutlope/hallmark) | Theme-based frontend design and anti-slop audits, with accessibility and visual checks. (MIT) |
| `impeccable` | [pbakaus/impeccable](https://github.com/pbakaus/impeccable) | Frontend design, critique, polish and accessibility playbooks with an optional detector. (Apache-2.0) |
| `taste-skill` | [Leonxlnx/taste-skill](https://github.com/Leonxlnx/taste-skill.git) | Enhances agent design taste, art direction selection, credible images, and visual browser testing. |
| `ui-ux-pro-max-skill` | [nextlevelbuilder/ui-ux-pro-max-skill](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill.git) | UI/UX knowledge base including 79 styles, 192 product types, color palettes, and standard typography. |
| `tastecode` | [vishalx0707/tastecode](https://github.com/vishalx0707/tastecode.git) | Frontend coding quality improvement layer and adherence to aesthetic principles in components. |
| `skills-emilkowalski` | [emilkowalski/skills](https://github.com/emilkowalski/skills.git) | Specialized skills for smooth web animations, React Native/Expo, Swift, and Apple design principles. |
| `diagram-design` | [cathrynlavery/diagram-design](https://github.com/cathrynlavery/diagram-design.git) | Professional architecture diagrams, flowcharts, and sequences in standalone HTML+SVG files. |
| `awesome-claude-design` | [VoltAgent/awesome-claude-design](https://github.com/VoltAgent/awesome-claude-design.git) | Ready-made design systems (`DESIGN.md`) for generating modern user interfaces with a single prompt. |
| `img2threejs` | [img2threejs/img2threejs](https://github.com/img2threejs/img2threejs.git) | Converts 2D reference images into interactive and animated 3D scenes and models with Three.js. |
| `imagegen-skills` *(جدید)* | [Leonxlnx/imagegen-skills](https://github.com/Leonxlnx/imagegen-skills.git) | Elite image-first website design-to-code workflow (`image-to-code`, `brandkit`) eliminating repetitive AI UI slop and nested card anti-patterns. |
| `extract-design-system` *(جدید)* | [arvindrk/extract-design-system](https://github.com/arvindrk/extract-design-system.git) | Reverse-engineers design tokens (colors, typography, spacing, radius, shadows) from public websites into JSON & CSS via Playwright. |

**Hallmark & Impeccable sync:** Setup copies only `skills/hallmark` and the shared `.agents/skills/impeccable` build to `%USERPROFILE%\.agents\skills`. These are skill files, not full upstream installations: hooks, provider-specific commands and subagents are not registered. Existing files with the same names are updated; unrelated local files remain. As with the other synced repos, upstream versions are not pinned; review them before use. Use `/hallmark` or `/impeccable` where supported, or ask the agent to use the skill. Availability and invocation depend on the agent.

Hallmark requires Node 18+ for its scripts; browser rendering additionally requires Chrome and `puppeteer-core` (see its [install instructions](https://github.com/nutlope/hallmark#install)). Impeccable's launcher can download a verified engine binary on first use; its optional detector and hooks require the [upstream installation](https://github.com/pbakaus/impeccable#installation). Setup does not execute either installer or enable hooks. Review third-party code and permissions before running it.

**نصب مهارت‌ها:** فقط فایل‌های مهارت در پوشه مرکزی کپی می‌شوند؛ هوک‌ها و نصب‌کننده‌های اصلی خودکار اجرا نمی‌شوند. فایل‌های هم‌نام به‌روزرسانی و فایل‌های محلی دیگر حفظ می‌شوند. مخازن به نسخه مشخصی قفل نشده‌اند؛ پیش از اجرا کد و دسترسی‌های آن‌ها را بررسی کنید. برای قابلیت‌های اضافی و پیش‌نیازها، راهنمای دو مخزن را ببینید.

### 🧠 Memory & Context Management / حافظه بلندمدت و مدیریت کانتکست

| Repository | GitHub | Description / کاربرد |
|:---|:---|:---|
| `claude-mem` *(جدید)* | [thedotmack/claude-mem](https://github.com/thedotmack/claude-mem.git) | Persistent context across sessions for every agent; captures sessions, compresses with AI, and injects context into future runs. Works with Claude Code, Cursor, Codex, Gemini, Hermes, Copilot, OpenCode. |
| `Agent-Memory` | [Threesided-Studios/Agent-Memory](https://github.com/Threesided-Studios/Agent-Memory.git) | Persistent memory system combining keyword search, vector search, and knowledge graph for agents. |
| `OpenViking` | [volcengine/OpenViking](https://github.com/volcengine/OpenViking.git) | Self-completing context database for memory integration, RAG systems, and agent skills. |
| `mex` *(جدید)* | [mex-memory/mex](https://github.com/mex-memory/mex.git) | Git-native team & project memory shared across engineering teams and coding agents. |
| `codebase-memory-mcp` *(جدید v3)* | [DeusData/codebase-memory-mcp](https://github.com/DeusData/codebase-memory-mcp.git) | Local code intelligence & structural knowledge graph for 150+ languages; reduces token consumption up to 99%. |

### 🌐 Browser & Web Automation / اتوماسیون مرورگر، وب‌گردی و اسکرپینگ

| Repository | GitHub | Description / کاربرد |
|:---|:---|:---|
| `browser-use` | [browser-use/browser-use](https://github.com/browser-use/browser-use.git) | Powerful tool to give agents web browsing, clicking, form filling, and real page interaction capabilities. |
| `agent-reach` | [Panniantong/Agent-Reach](https://github.com/Panniantong/Agent-Reach.git) | Canonical upstream CLI giving agents eyes across the entire web: Twitter/X, Reddit, YouTube, GitHub, Bilibili, XiaoHongShu with zero API fees. |
| `Scrapegraph-ai` | [ScrapeGraphAI/Scrapegraph-ai](https://github.com/ScrapeGraphAI/Scrapegraph-ai.git) | Intelligent graph- and LLM-based scraping for extracting structured data from websites and documents. |

### 🏛️ Official Tech Ecosystems & Hardware Integration / اسکیل‌های رسمی اکوسیستم‌های فناوری

| Repository | GitHub | Description / کاربرد |
|:---|:---|:---|
| `claude-plugins-official` *(جدید)* | [anthropics/claude-plugins-official](https://github.com/anthropics/claude-plugins-official.git) | Official Anthropic directory of plugins, LSPs, and workflow setups (`claude-code-setup`, `feature-dev`, `commit-commands`). |
| `skills-google` *(جدید)* | [google/skills](https://github.com/google/skills.git) | Official Google Agent Skills for Google Cloud, Gemini API, Developer Tools, Analytics, and Identity. |
| `skills-nvidia` *(جدید)* | [NVIDIA/skills](https://github.com/NVIDIA/skills.git) | Official NVIDIA skills for Physical AI, robotics, CUDA-X, simulation, and enterprise RAG. |
| `skills-huggingface` *(جدید)* | [huggingface/skills](https://github.com/huggingface/skills.git) | Deep Hugging Face integration: models, datasets, Spaces, and cloud training pipelines. |
| `skills-anthropic` *(جدید)* | [anthropics/skills](https://github.com/anthropics/skills.git) | Official public standard and foundational agent skills from Anthropic. |
| `awesome-copilot` *(جدید)* | [github/awesome-copilot](https://github.com/github/awesome-copilot.git) | Community-driven official collection of custom instructions, skills, and agents for GitHub Copilot. |
| `obsidian-skills` *(جدید)* | [kepano/obsidian-skills](https://github.com/kepano/obsidian-skills.git) | Official agent skills by Steph Ango (Kepano) for Obsidian vaults, CLI, and JSON Canvas. |
| `vercel-agent-skills` *(جدید)* | [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills.git) | Official Vercel Labs collection: web design guidelines, React 19 composition patterns, React View Transitions, and Next.js optimization. |

### 💻 Terminal Coding Agents / ایجنت‌های خط فرمان

| Repository | GitHub | Description / کاربرد |
|:---|:---|:---|
| `free-pi-cli` *(جدید)* | [dennisonbertram/free-pi-cli](https://github.com/dennisonbertram/free-pi-cli.git) | Free open terminal coding agent client with private context routing and zero ads in model prompt. |

### 📈 Marketing, Positioning & Business Frameworks / بازاریابی، جایگاه‌سازی برند و چارچوب‌های کسب‌وکار

| Repository | GitHub | Description / کاربرد |
|:---|:---|:---|
| `wondelai-skills` *(جدید)* | [wondelai/skills](https://github.com/wondelai/skills.git) | 66 skills and 14 guided journeys built from bestselling marketing, sales, product, UX and software architecture books. The 7 marketing skills from the Instagram reel: `obviously-awesome` (positioning), `storybrand-messaging` (brand message), `contagious` and `made-to-stick` (attention), `scorecard-marketing` and `predictable-revenue` (lead generation), `hundred-million-offers` (offer design). |

**Note on `wondelai-skills`:** every skill is a standard folder with `SKILL.md`, so the setup copies each skill into `%USERPROFILE%\.agents\skills` by folder name. A few names (`clean-code`, `clean-architecture`, `technical-documentation`, `continuous-discovery`) can match skills from other synced repositories; the last copied version wins. MIT license, no installers or hooks are run. / هر اسکیل یک پوشه استاندارد با `SKILL.md` است و با نام پوشه در پوشه مرکزی کپی می‌شود. چند نام با اسکیل‌های مخازن دیگر یکسان است؛ نسخه‌ای که دیرتر کپی شود جایگزین می‌شود. لایسنس MIT و هیچ نصب‌کننده یا هوکی اجرا نمی‌شود.

---

## 🖥️ Recommended AI Management Applications / نرم‌افزارهای مستقل پیشنهادی مدیریت ایجنت‌ها

> [!NOTE]
> ابزارهای زیر نرم‌افزارهای اجرایی و پلتفرم‌های مستقل مدیریتی (Application) هستند، نه اسکیل یا شخصیت ایجنت (Agent Prompt). این نرم‌افزارها برای ارکستراسیون، مانیتورینگ متمرکز و مدیریت تیمی ایجنت‌ها پیشنهاد می‌شوند:

| Application | Repository / Site | Category | Description / کاربرد |
|:---|:---|:---|:---|
| **Paperclip** | [paperclipai/paperclip](https://github.com/paperclipai/paperclip) | Agent Management & Ops GUI | The open-source web application everyone uses to manage AI agents at work. Provides centralized team orchestration, multi-agent task dispatch, usage budgeting, and unified dashboard visibility for enterprise agent swarms. |

*نرم‌افزار Paperclip یک داشبورد متن‌باز و سازمانی تحت وب است که به تیم‌ها امکان می‌دهد ایجنت‌های متعددی را در محیط‌های مختلف کاری رصد، بودجه‌بندی و هدایت کنند.*

---

## 🔌 MCP Servers Configured in `mcp.json` (9 Servers) / سرورهای MCP پیکربندی‌شده در `mcp.json` (۹ سرور)

The file `C:\Users\<Username>\.agents\mcp.json` is automatically created with the following 9 useful servers and linked to all agents:

فایل `C:\Users\<Username>\.agents\mcp.json` به صورت خودکار با ۹ سرور کاربردی زیر ساخته و به تمام ایجنت‌ها لینک می‌شود:

| # | MCP Server | Package / Command | Main Use / کاربرد اصلی |
|---|:---|:---|:---|
| 1 | GitHub | `@modelcontextprotocol/server-github` | Manage repositories, PRs, Issues, and read/write code on GitHub. |
| 2 | Filesystem | `@modelcontextprotocol/server-filesystem` | Direct and secure agent access to your project folders (`C:\Projects`). |
| 3 | Brave Search | `@modelcontextprotocol/server-brave-search` | Live and instant web search. |
| 4 | Supabase | `@supabase/mcp-server-supabase@latest` | Direct connection to Supabase database, table creation, SQL queries, and RLS configuration. |
| 5 | DuckDB | `@modelcontextprotocol/server-duckdb` | Fast data analysis and SQL queries on local database (`C:\Data\local_database.duckdb`). |
| 6 | Google Search Console | `@aminforou/mcp-gsc` | Real SEO data analysis, keywords, clicks, and impressions directly from agent chat. |
| 7 | Playwright | `@playwright/mcp@latest` | Official Microsoft browser automation, End-to-End testing, and live UI accessibility inspection. |
| 8 | Codebase Memory *(جدید)* | `codebase-memory-mcp` | Local code intelligence & structural knowledge graph for 150+ languages; reduces tokens by up to 99%. |
| 9 | DESIGNmd *(جدید)* | `designmd-mcp` | Search, browse and download 1,000+ DESIGN.md design systems (colors, typography, tokens) straight into the agent, with no browser and only ~2K tokens of context. |

> **Note:** The `mcp.json` file is created **only once** and your API tokens/keys are **never overwritten** on re-runs. The script **does not add or install MCP servers** into an existing `mcp.json` — it only reports which servers are declared and which suggested ones are missing. Installing a server or its browser binaries is the agent's decision, not the installer's.

> **نکته:** فایل `mcp.json` فقط **یک‌بار** ساخته می‌شود و توکن‌ها/کلیدهای API شما هرگز بازنویسی نمی‌شوند. اسکریپت هیچ سرور MCP جدیدی به `mcp.json` موجود اضافه یا نصب نمی‌کند؛ فقط اعلام می‌کند چه سرورهایی تعریف شده‌اند و کدام سرورهای پیشنهادی غایب‌اند. نصب سرور یا باینری‌های مرورگر تصمیم خود ایجنت است، نه نصب‌کننده.

> **DESIGNmd API key:** searching and browsing work without a key, but downloading, viewing, uploading or deleting `DESIGN.md` files needs a free key from [designmd.ai/api-keys](https://designmd.ai/api-keys). Replace `YOUR_DESIGNMD_API_KEY_HERE` in `mcp.json` with it. / جست‌وجو و مرور بدون کلید کار می‌کند، اما دانلود، مشاهده، آپلود و حذف فایل‌های `DESIGN.md` نیاز به کلید رایگان دارد.

### 💻 Fast CLI Installation Commands for MCPs / دستورات نصب سریع سرورهای MCP در ترمینال

اگر می‌خواهید سرورهای MCP را مستقیماً از طریق CLI به کلاینت‌های سازگار مانند **Claude Code** یا **Antigravity** اضافه کنید:

```powershell
# ۱. سرور Codebase Memory (ساخت خودکار گراف ساختاری و هوش کد محلی)
claude mcp add codebase-memory -- npx -y codebase-memory-mcp

# ۲. سرور Playwright (اتوماسیون رسمی مایکروسافت بر پایه درخت دسترسی‌پذیری)
claude mcp add playwright -- npx -y @playwright/mcp@latest
# اگر خودتان باینری کرومیوم را می‌خواهید (اسکریپت نصب نمی‌کند):
npx -y playwright install chromium

# ۳. سرور Google Search Console (اتصال به سرچ کنسول گوگل)
claude mcp add gsc -- npx -y @aminforou/mcp-gsc

# ۴. سرور OpenSEO (تحلیل بک‌لینک و کلمات کلیدی)
claude mcp add --transport http --scope user openseo https://app.openseo.so/mcp

# ۵. سرور GitHub
claude mcp add github -- npx -y @modelcontextprotocol/server-github

# ۶. سرور DESIGNmd (جست‌وجو و دانلود دیزاین‌سیستم‌های DESIGN.md)
claude mcp add designmd -e DESIGNMD_API_KEY=dk_your-key-here -- npx -y designmd-mcp
```

---

## ⚡ Automatic Rules & Slash Commands / قوانین خودکار و دستورات اسلش

### 🧠 Global Rules (`~/.agents/rules/` / قوانین سرتاسری)

* **`00-auto-orchestrator.md`** (Autonomous Orchestration & Discovery Protocol): Named with `00-` prefix so it is always the first rule the agent reads. It automatically loads skills, adopts expert personas, leverages MCP tools, and enforces continuous chat and command compression.
* **`compress-communication.md`** (Mandatory Chat & Command Compression Protocol): Mandates high-density, zero-fluff, telegraphic technical output from all agents. Commands and responses are compressed to preserve context budget and reduce token latency.
* **`security-architect.md`** (Senior Security & Software Architecture Lead): Obliges the agent to inspect the code repository and audit or generate the 5 key security and governance files (`SECURITY.md`, `AGENTS.md`, `.env.example`, `THREAT-MODEL.md`, `SECURITY-CHECKLIST.md`).

### 📜 Slash Commands (`~/.agents/commands/` / دستورات اسلش)

You can use these 10 commands in the chat of any of your agents:

در محیط چت هر کدام از ایجنت‌های خود می‌توانید از این ۱۰ دستور استفاده کنید:

| Slash Command | Function / عملکرد |
|:---|:---|
| `/CyrusAsha_Auto` | **Fully autonomous pipeline:** Breaks goals into technical tasks, runs `/CyrusAsha_Agents`, `/CyrusAsha_Skills`, and `/CyrusAsha_Rules` logic in parallel, implements code, and performs security checks. |
| `/CyrusAsha_Skills` | Scans all `SKILL.md` files in `~/.agents/skills/`, matches against user prompt, and loads 1–3 primary skills (and up to 5 in multi-phase tasks based on each phase needs). |
| `/CyrusAsha_Rules` | Scans all rules in `~/.agents/rules/`, audits current codebase, and refactors code for 100% architecture compliance. |
| `/CyrusAsha_Agents` | Scans specialist personas in `~/.agents/agents/`, selects the best expert (e.g., database architect or frontend specialist), and delegates the task. |
| `/CyrusAsha_Audit-Security` | Performs a full security audit on the repository, provides a status table, and creates/completes the 5 standard files. |
| `/CyrusAsha_PreLaunch-Security` | Pre-launch production security audit synthesizing AI QA Monkey, Kalit AI, and Vibe-Eval 2026 guidelines (Database RLS, Secrets, Auth/IDOR, Rate limits, AI input boundaries, Security headers). |
| `/CyrusAsha_Compact` | Runs `pre-compact.ps1` hook, summarizes session state, saves checkpoint to `~/.agents/session-state.md`, and frees context window. |
| `/CyrusAsha_Compress` | Forces immediate compression of context, removes chat fluff and pleasantries, and enforces compact diff-only mode. |
| `/CyrusAsha_Hooks` | Scans, checks status, and manually tests lifecycle scripts in `~/.agents/hooks/`. |
| `/CyrusAsha_Commands` | Displays a cheat-sheet table of all available slash commands and suggests the best command for the current task. |

| دستور اسلش | عملکرد و کارایی دقیق |
|:---|:---|
| **`/CyrusAsha_Auto`** | **اجرای پایپ‌لاین کاملاً خودکار:** شکستن هدف به تسک‌های فنی، اجرای هم‌زمان منطق `/CyrusAsha_Agents`، `/CyrusAsha_Skills` و `/CyrusAsha_Rules`، پیاده‌سازی کد و بررسی امنیتی. |
| **`/CyrusAsha_Skills`** | اسکن تمام فایل‌های `SKILL.md` در `~/.agents/skills/`، تطبیق با درخواست کاربر و بارگذاری ۱ تا ۳ اسکیل اصلی (و حداکثر تا ۵ اسکیل در وظایف چندمرحله‌ای بر اساس نیاز هر فاز). |
| **`/CyrusAsha_Rules`** | اسکن تمام قوانین موجود در `~/.agents/rules/`، ممیزی کدهای فعلی پروژه و ریفکتور کردن کدها برای انطباق ۱۰۰٪ با استانداردهای معماری. |
| **`/CyrusAsha_Agents`** | اسکن شخصیت‌های تخصصی در `~/.agents/agents/`، انتخاب بهترین متخصص (مثلاً معمار دیتابیس یا متخصص فرانت‌اند) و واگذاری تسک به او. |
| **`/CyrusAsha_Audit-Security`** | اجرای ممیزی کامل امنیتی روی پروژه، ارائه جدول وضعیت و ساخت/تکمیل ۵ فایل استاندارد (`SECURITY.md`, `AGENTS.md`, `.env.example`, `THREAT-MODEL.md`, `SECURITY-CHECKLIST.md`). |
| **`/CyrusAsha_PreLaunch-Security`** | چک‌لیست و ممیزی امنیتی قبل از لانچ نهایی (تلفیق استاندارد‌های AI QA Monkey، Kalit AI و Vibe-Eval 2026 برای امنیت دیتابیس RLS، سکرت‌ها، اعتبارسنجی IDOR، ریت‌لیمیت و مرزهای هوش مصنوعی). |
| **`/CyrusAsha_Compact`** | اجرای هوک `pre-compact.ps1`، خلاصه‌سازی وضعیت جلسه، ذخیره چک‌پوینت در `~/.agents/session-state.md` و آزادسازی حافظه چت (Context Window). |
| **`/CyrusAsha_Compress`** | فشرده‌سازی فوری کانتکست چت، حذف احوال‌پرسی‌ها و زوائد متنی، و وادار کردن ایجنت به پاسخ‌های کاملاً تلگرافی، ساختاریافته و مبتنی بر diff. |
| **`/CyrusAsha_Hooks`** | اسکن، بررسی وضعیت و تست دستی اسکریپت‌های چرخه حیات موجود در `~/.agents/hooks/`. |
| **`/CyrusAsha_Commands`** | نمایش جدول راهنما (Cheat-Sheet) از تمامی دستورات اسلش موجود و پیشنهاد بهترین دستور برای تسک فعلی. |

---

## 🛠️ Installation Prerequisites / پیش‌نیازهای نصب

Make sure the following tools are installed on your Windows:

مطمئن شوید ابزارهای زیر روی ویندوز شما نصب هستند:

1. **Windows 10 / 11**
2. **PowerShell** (version 5.1 or 7+)
3. **Git** (installed and available in system `PATH` for cloning 51 repositories)
4. **Node.js (v18+)** (for `npx` command to run MCP servers)
5. **Python (v3.10+)** (recommended for some skills and scraping/auditing tools)

---

## 🚀 Installation & Execution / راهنمای نصب و اجرا

### Step 1: Fix Script Signing (Execution Policy) / گام اول: حل مشکل امضای اسکریپت

If you encounter the following error:

```
.\CyrusAsha_GlobalAgents.ps1 : File ... cannot be loaded.
The file ... is not digitally signed.
You cannot run this script on the current system.
```

This is due to PowerShell security restrictions. Open PowerShell as **Run as Administrator** and run:

```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
```

Then run the file again without needing to change the policy.

اگر با خطای زیر مواجه شدید:

```
.\CyrusAsha_GlobalAgents.ps1 : File ... cannot be loaded.
The file ... is not digitally signed.
You cannot run this script on the current system.
```

این به دلیل محدودیت‌های امنیتی پاورشل است. پاورشل را به صورت **Run as Administrator** باز کنید و دستور زیر را اجرا کنید:

```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
```

سپس فایل را دوباره اجرا کنید.

### Step 2: Run the Script / گام دوم: اجرای اسکریپت

1. Save the complete code in the file **`CyrusAsha_GlobalAgents.ps1`**.
2. Open PowerShell as **Run as Administrator** (needed for Junction / Symbolic Link creation on first run).
3. Navigate to the file path and run:

```powershell
Set-ExecutionPolicy RemoteSigned -Scope Process -Force
.\CyrusAsha_GlobalAgents.ps1
```

> **Note:** Junctions (folder links) usually do not require Administrator privileges, but the first setup run is recommended with elevated privileges to create central directories and PowerShell profile. Subsequent runs are completely safe and non-destructive.

1. کد کامل موجود در فایل **`CyrusAsha_GlobalAgents.ps1`** را ذخیره کنید.
2. پاورشل را به صورت **Run as Administrator** باز کنید (برای ساخت Junction / Symbolic Link در اولین اجرا).
3. به مسیر فایل بروید و دستور زیر را اجرا کنید:

```powershell
Set-ExecutionPolicy RemoteSigned -Scope Process -Force
.\CyrusAsha_GlobalAgents.ps1
```

> **نکته:** junctions (لینک پوشه) معمولاً نیازی به دسترسی Administrator ندارند، اما اولین اجرایsetup برای ایجاد دایرکتوری‌های مرکزی و پروفایل پاورشل بهتر است با دسترسی بلند انجام شود. اجراهای بعدی کاملاً امن و غیرمخرب هستند.

### Alternative: Run with `CyrusAsha_SetupGlobalAgents.cmd` / گزینه جایگزین: اجرای با فایل `CyrusAsha_SetupGlobalAgents.cmd`

Instead of typing PowerShell commands manually, you can use the **`CyrusAsha_SetupGlobalAgents.cmd`** file located next to the script. This file automatically:

1. Removes the "downloaded from internet" mark via `Unblock-File`.
2. Runs with `-ExecutionPolicy Bypass` (no need to change system policy).
3. Passes any additional parameters to the script.

```cmd
CyrusAsha_SetupGlobalAgents.cmd
```

> **Recommendation:** For the first run, open Terminal or CMD as **Run as Administrator** to ensure necessary permissions for creating Junctions and central directories.

به جای تایپ دستورات پاورشل به صورت دستی، می‌توانید از فایل **`CyrusAsha_SetupGlobalAgents.cmd`** که در کنار اسکریپت قرار دارد استفاده کنید. این فایل به صورت خودکار:

1. فایل اسکریپت را از علامت "دانلود شده از اینترنت" (`Unblock-File`) آزاد می‌کند.
2. با `-ExecutionPolicy Bypass` اجرا می‌شود (لذا نیازی به تغییر Policy سیستم نیست).
3. هر پارامتر اضافه‌ای را به اسکریپت می‌پردازد.

```cmd
CyrusAsha_SetupGlobalAgents.cmd
```

> **توصیه:** برای اولین اجرا توصیه می‌شود ترمینال یا CMD را به صورت **Run as Administrator** باز کنید تا دسترسی‌های لازم برای ساخت Junction و دایرکتوری‌های مرکزی فراهم شود.

### Step 3: Reopen PowerShell / گام سوم: باز کردن دوباره پاورشل

Open a **new** PowerShell window so aliases and functions from `$PROFILE` are loaded.

یک پنجره **جدید** PowerShell باز کنید تا aliasها و توابع از `$PROFILE` بارگذاری شوند.

---

## 📁 Central Folder Structure / ساختار پوشه مرکزی

```text
%USERPROFILE%\.agents\
├── skills\                    # Specialized playbooks (SKILL.md) / اسکیل‌های تخصصی
├── rules\                     # Architecture & security rules / قوانین معماری و امنیت
├── agents\                    # Specialist sub-agent personas / Personaهای ساب‌ایجنت
├── commands\                  # Slash commands (/CyrusAsha_Auto, /CyrusAsha_Skills, /CyrusAsha_Rules, ...) / دستورات اسلش
├── hooks\                     # Lifecycle scripts (pre-compact.ps1) / اسکریپت‌های چرخه زندگی
├── mcp.json                   # MCP config (created once, never overwritten; the script only reports it) / پیکربندی MCP
├── agents-manifest.json       # Discovered agent homes on every drive / فهرست ایجنت‌های کشف‌شده روی همه درایوها
├── .cache\repos\              # Repo clone cache (kept off C:, never copied into the tree) / کش مخازن
├── knowledge.md               # Freebuff / Codebuff index / اندیس Freebuff / Codebuff
├── AGENTS.md                  # Universal agent index / اندیس سراسری ایجنت‌ها
├── CLAUDE.md                  # Claude Code index / اندیس Claude Code
├── GEMINI.md                  # Gemini CLI index / اندیس Gemini CLI
├── CODEX.md                   # OpenAI Codex index / اندیس OpenAI Codex
└── init-project-files.ps1     # Defines Initialize-AgentWorkspace and aliases / تعریف دستور و نام‌های مستعار
```

---

## ⚙️ After Running the Script / پس از اجرای اسکریپت

### 1. Add API Keys to `mcp.json` / قرار دادن کلیدهای API در فایل `mcp.json`

Open the central MCP config file in PowerShell:

```powershell
notepad "$env:USERPROFILE\.agents\mcp.json"
```

Replace the default values with your personal keys:

فایل تنظیمات مرکزی MCP را باز کنید:

```powershell
notepad "$env:USERPROFILE\.agents\mcp.json"
```

سپس کلیدهای شخصی خود را جایگزین مقادیر پیش‌فرض نمایید:

* **`GITHUB_PERSONAL_ACCESS_TOKEN`**: Your GitHub personal access token. / توکن دسترسی شخصی گیت‌هاب شما.
* **`BRAVE_API_KEY`**: Brave Search API key. / کلید API موتور جستجوی Brave.
* **`YOUR_SUPABASE_PAT_TOKEN_HERE`**: Supabase access token (starts with `sbp_`). / توکن دسترسی Supabase (که با `sbp_` شروع می‌شود).
* **`GSC_CLIENT_EMAIL` & `GSC_PRIVATE_KEY`**: Google Cloud Service Account credentials for Google Search Console connection. / مشخصات Service Account گوگل کلود برای اتصال به Google Search Console.

### 2. Restart Agents / راه‌اندازی مجدد ایجنت‌ها

Close and reopen your coding environments or agent terminals (**Freebuff, Codebuff, Claude Code, Cursor, Codex, Gemini, Windsurf, Cline, Roo, Continue, Trae, Junie, Amazon Q**, and others) so Junctions and new rules are loaded.

یک بار محیط‌های کدنویسی یا ترمینال ایجنت‌های خود را ببندید و مجدداً باز کنید تا Junctionها و قوانین جدید بارگذاری شوند.

### 3. Periodic Ecosystem Update / بروزرسانی دوره‌ای کل اکوسیستم

Whenever you want to update all 51 repositories and skills to the latest GitHub versions, simply run `CyrusAsha_GlobalAgents.ps1` again. The script does not touch your `mcp.json` or tokens; it only `git pull`s and updates the repositories.

هر زمان که خواستید تمامی ۵۱ مخزن و اسکیل‌ها به آخرین نسخه گیت‌هاب بروزرسانی شوند، کافی است مجدداً اسکریپت `CyrusAsha_GlobalAgents.ps1` را اجرا کنید. اسکریپت به فایل `mcp.json` و توکن‌های شما دست نمی‌زند و صرفاً مخازن را `git pull` و آپدیت می‌کند.

---

## 📝 Version History / تاریخچه نسخه‌ها

| Version | Date | Highlights |
|:---|:---|:---|
| **1.4.0** | 2026-12-14 | Multi-drive discovery (UniversalRTL-style marker scan on every fixed drive + registry + `CYRUSAHA_SCAN_ROOTS`); central store auto-relocates to the drive with space (`GLOBAL_AGENTS_ROOT`); collect now migrates to junctions (zero duplicates); repo clones moved off `C:` into `<central>\.cache`; `-ListAgents` / `-SkipRepoSync` / `-CleanupCache` / `-NoMigrate` switches; `agents-manifest.json`; multi-drive tests in CI. |
| **1.4.1** | 2026-12-15 | **A `%TEMP%` central store is refused** (`Test-IsTempPath` guards `-CentralRoot`, both env overrides, junction targets and scanned candidates) — a central under `%TEMP%` is wiped by Windows cleanup and takes every agent junction with it. **The script no longer installs anything**: Playwright Chromium is reported, not downloaded; an existing `mcp.json` is never modified (no auto-added servers, no legacy upgrade) — it only lists declared vs. missing servers. Regression test for the temp guard. |
| **1.3.1** | 2026-12-12 | Added `wondelai/skills` (66 book-based marketing, sales, product, UX and architecture skills + 14 guided journeys) as repository #51; README, tool directory and agent knowledge counts updated to 51. |
| **1.3.0** | 2026-12-05 | Curated design-skill sync: `hallmark` + `impeccable` via new `Copy-CuratedSkill` (skill files only — no upstream installers/hooks, local files preserved); bundled `dotnet-clean-cqrs-blueprint` skill (v2.3.0); repo count now 50; Pester-free sync tests for Windows PowerShell 5.1 & PowerShell 7 added to CI. |
| 1.2.0 | 2026-11-10 | `vercel-agent-skills`, `imagegen-skills`, `extract-design-system` integrations (48+ repos). |
| 1.1.0 | 2026-10-29 | v3 tool directory, `codebase-memory-mcp`, compression protocol. |
| 1.0.x | — | Initial Enterprise releases. |

---

## 🤝 Contributing / مشارکت در پروژه

If you know a new skill, MCP server, or AI agent that can strengthen this ecosystem:

اگر اسکیل، سرور MCP یا ایجنت جدیدی می‌شناسید که می‌تواند این اکوسیستم را قوی‌تر کند:

1. **Fork** this repository. / از این مخزن **Fork** بگیرید.
2. Add the new repository URL or settings to `$ReposList` or `$AgentsList`. / آدرس مخزن یا تنظیمات جدید را به لیست `$ReposList` یا `$AgentsList` اضافه کنید.
3. Submit a **Pull Request**. / یک **Pull Request** ثبت نمایید.

---

## 📄 License / لایسنس

This project is released under the open-source **MIT License** and is free to use, modify, and distribute for everyone.

این پروژه تحت مجوز متن‌باز **MIT License** منتشر شده است و استفاده، ویرایش و انتشار آن برای همگان آزاد است.