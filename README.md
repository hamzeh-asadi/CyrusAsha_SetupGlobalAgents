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
Network repository sync is optional and requires -SyncRepos and -Mode Apply. Existing cache junctions and the permanent SharedCache\repos directory under a managed CyrusAsha-AI-Agents installation root are detected without re-downloading. If neither exists, a managed root is preferred. Use -RepoCacheRoot or GLOBAL_AGENTS_REPO_CACHE for a custom permanent location. Conflicting or broken cache paths stop sync instead of silently making a duplicate on C or Temp.
Use -RepositoryNames to select specific entries for a narrow sync or preview; an existing repository is reused, not cloned again. Only skill source is fetched; repositories with local changes or mismatched
remotes are kept. No code is executed from fetched repositories.

Manifest: .agents\agents-manifest-v1.5.json (paths, names, conflicts; no MCP tokens).
The machine-local location record is .agents\cache-location.json. It contains
centralRoot, repositoryCacheRoot (physical path), repositoryCacheAlias, and
workspaceRoots. Apply and project initialization publish this local record;
Scan/Plan display the path without writing. Projects read the record through
their .agents junction, rather than committing an absolute path to AGENTS.md.
Set -WorkspaceRoots or GLOBAL_AGENTS_WORKSPACE_ROOTS (semicolon-separated) to
manage your own workspace folders. The location record persists those roots.
No fixed drive letter or author-specific workspace is required.
Tests: powershell -NoProfile -File tests\safe-global-agents.Tests.ps1

## فارسی

حالت پیش‌فرض فقط پیش‌نمایش است. Scan فقط مسیرها را می‌خواند، Plan تغییرات را
نشان می‌دهد و Apply صرفاً فایل‌های جدید را اضافه می‌کند. DeepScan ایجنت‌های
جدید را از نشانه‌های واقعی و مسیرهای نصب پیدا می‌کند؛ کاندیدهای ناشناخته فقط
گزارش می‌شوند و برای ادغام باید مسیرشان تأیید شود. هیچ MCP نصب یا اجرا
نمی‌شود و تنظیمات اختصاصی و رمزهای ایجنت‌ها حفظ می‌شوند. برای تغییر درایو
مرکزی ابتدا کپی تأییدشده تهیه کنید، سپس مسیر دائمی .agents را انتخاب کنید.

## Related documentation

- [Tool and skill directory](AI_Tool_Directory_v3.md) — informational catalog (not an install script).
- [Security policy](SECURITY.md), [threat model](THREAT-MODEL.md), [release checklist](SECURITY-CHECKLIST.md).
- [Contribution guide](CONTRIBUTING.md). License: [MIT](LICENSE).

Historical documentation is available through Git tags; it is intentionally not duplicated here.
