# Context Mode | راهنمای Context Mode

## تجربهٔ استفاده | In practice

[سازندهٔ Context Mode](https://github.com/mksglu/context-mode#benchmarks) کاهش حدود **۹۹٪ در حجم خروجی ابزارِ واردشده به کانتکست مدل** را گزارش کرده است. در تجربهٔ ما، این قابلیت برای لاگ‌ها و خروجی‌های حجیم خوب عمل کرده و با فرستادن فقط بخش‌های مرتبط به مدل، به کاهش مصرف توکن ورودی کمک می‌کند. ما بنچمارک مستقل نگرفته‌ایم و درصدی برای کاهش کل توکن‌ها اعلام نمی‌کنیم.

The [Context Mode creator](https://github.com/mksglu/context-mode#benchmarks) reports about **99% less tool-output data entering model context** in their benchmark. In our use, it has worked well for bulky logs and tool output, helping reduce input-token use by keeping only relevant excerpts in context. We have not run an independent benchmark and do not claim a percentage for total token savings.

## What GlobalAgents does

- Tracks [Context Mode](https://github.com/mksglu/context-mode) as a reference-only Git repository. No upstream hooks, code, or installer is copied into the central configuration.
- Appends the `context-mode` server to `%USERPROFILE%/.agents/mcp.json` only if missing. Existing settings and secrets remain unchanged; repeated runs do not duplicate the entry. It runs the locally installed command (no implicit npx download).
- Distributes `cat-context-governance` via the existing central skills folder and teaches the managed orchestration rule to use it for large outputs.
- Does not silently install or update runtime packages, approve native hook trust, or alter adapter-specific settings on ordinary GlobalAgents runs.

## Install once, enable the intended host

Windows: Node 24.15+ and Git for Windows are required for Context Mode v2. Example verified package release: [2.2.20](https://github.com/mksglu/context-mode/releases/tag/v2.2.20). Check the current official release before upgrading.

```powershell
npm install -g context-mode@2.2.20
context-mode --version
context-mode setup --list
context-mode setup --dry-run --agents codex
context-mode setup --agents codex
context-mode doctor --agents codex
```

The official setup backs up affected configuration files. Choose only an actually installed agent, review the dry-run and approve its native hooks. A CLI found by directory alone may be a placeholder created by GlobalAgents. The supported-host list and version-specific procedure are in [upstream installation](https://github.com/mksglu/context-mode/blob/main/docs/install/README.md).

**Shared Junction safeguard:** native setup can write `ctx-doctor`, `ctx-stats`, and `ctx-upgrade` with host-specific content into the same junctioned skills folder. Installing multiple adapters can therefore make the other adapter's doctor report a mismatch. On a shared root, activate the primary supported host first (e.g. Codex); do not apply another host's setup blindly. Preserve the Junction. If a second host is needed, plan isolated host-specific utility skills or a supported adapter arrangement before enabling it. MCP registration, native hook configuration, hook trust, and a successful live tool call are separate checks.

## Use in a project

Open a new session in a connected project, then request: “Use cat-context-governance; route large test, build, log and search output through Context Mode. Keep small outputs direct and verify conclusions against source.” The host can invoke its Context Mode MCP functions, including `ctx_execute`, `ctx_index`, `ctx_search` and `ctx_stats`, when available. Use `/ctx-doctor` or the CLI doctor for diagnostics; verify routing using non-sensitive synthetic data. Native hook coverage depends on the host; a skill alone cannot enforce behavior. Never use context tools to bypass permission or sandbox rules.

## Update or rollback

Review upstream release notes, explicitly upgrade the installed package, and run doctor for the chosen host. Do not reinstall on every GlobalAgents run. Codex may require fresh trust after a hook update. For a setup-managed host, inspect the official removal procedure (`context-mode setup --remove --agents codex`) before removing. Do not remove the shared .agents directory. Local SQLite indexes are kept outside Git in `~/.context-mode` and may contain output: do not expose them, index credentials, or assume they are safe to publish. The hosted Gateway is a separate optional service and is not enabled by GlobalAgents.

The local plugin is source-available under [Elastic License 2.0](https://github.com/mksglu/context-mode/blob/main/LICENSE). Preserve upstream notices. GlobalAgents does not redistribute the upstream runtime as CAT-owned code.

## راهنمای فارسی

۱. ابتدا GlobalAgents را اجرا کنید تا تعریف MCP و اسکیل مرکزی CAT به‌روزرسانی شوند. اجرای آن خودش بسته یا Hook جدید Context Mode نصب نمی‌کند.
۲. دستورهای PowerShell بالا را یک‌بار اجرا کنید. `setup --list` صرفاً شناسایی اولیه است؛ `--dry-run` نشان می‌دهد دقیقاً چه فایل‌هایی تغییر می‌کنند.
۳. فقط ایجنت واقعاً نصب‌شده را انتخاب کنید. برای Codex، راه‌اندازی بومی، بررسی اعتماد Hook و `doctor` لازم است. ایجنتی که Hook ندارد ممکن است فقط MCP و دستورالعمل مرکزی را پشتیبانی کند.
۴. در نشست جدید پروژه، از اسکیل `cat-context-governance` بخواهید خروجی حجیم را مدیریت کند. هنگام تست، خروجی کوچک، لاگ بلند ساختگی، جست‌وجو و صحت نتیجه را جداگانه بررسی کنید.
۵. **نکته Junction:** نمونه‌های رسمی سه اسکیل کمکی فوق ممکن است در هر میزبان متفاوت باشند؛ نصب هم‌زمان آداپترهای مختلف روی یک پوشه مشترک بدون بررسی باعث اختلاف می‌شود. پوشه مرکزی را حذف یا جدا نکنید. هیچ تضمینی درباره اجرای Hook در Perch، WorkBuddy، QwenWork یا سایر میزبان‌های تأییدنشده وجود ندارد.
۶. داده‌های Context Mode در SQLite محلی ذخیره می‌شوند؛ اطلاعات محرمانه را ایندکس نکنید. سرویس Gateway ابری جداگانه است و لازم نیست.

## Windows validation (16 December 2026)

Context Mode 2.2.20, Node 26.13.0 and Codex CLI 0.174.0: official doctor PASS including hook-seen; all four native hook registrations verified. A 56,538-byte synthetic log was processed in a real read-only ephemeral Codex session with ctx_resume and ctx_execute, returning the correct sentinel at physical line 988. Existing user MCP entries were preserved. VS Code adapter setup was tested and reverted because its native helper skills conflict with Codex on the shared Junction; no claim of active Copilot hooks. This is a functional smoke test, not a measured token-savings benchmark.

## Host support and useful prompts

The official v2 installer recognizes the following selectors. Verify your installed version and use the matching upstream documentation; this table does **not** claim every adapter is tested on Windows or in GlobalAgents.

| Host | Setup selector | Native integration |
| --- | --- | --- |
| Codex | codex | MCP in TOML, trusted hooks, helper skills |
| Claude Code | claude-code | Marketplace plugin and package hooks |
| Gemini CLI | gemini | Extension and hooks |
| Qwen Code | qwen | Extension and hooks |
| Copilot CLI | copilot-cli | CLI MCP and host-specific hooks |
| VS Code / Copilot | vscode | User-profile MCP and Copilot hooks |
| OpenCode | opencode | Native plugin/MCP |
| Pi | pi | In-process plugin |
| OMP | omp | Native plugin |
| Kiro | kiro | Host settings and hooks |
| ZCode | zcode | Host config and hooks |

For any one chosen installed host, first substitute its selector in `context-mode setup --dry-run --agents <selector>`. Review the plan; only then run the equivalent setup command and its doctor. Qwen Code CLI is not automatically the same product as QwenWork Desktop; Perch and WorkBuddy do not have a verified native hook adapter in this guide. Do not trust or enable unsupported hooks merely because an agent has a folder in .agents.

Optional MCP JSON shape (merge only this entry into a compatible existing host configuration, never replace the full file):

```json
{
  "mcpServers": {
    "context-mode": {
      "command": "context-mode",
      "args": []
    }
  }
}
```

This is the GlobalAgents shared catalog format; use the official native adapter for hosts whose schema differs. A bare local command requires the installed compatible version on PATH. For Codex, use its native setup rather than manually copying this JSON into TOML.

Examples to paste into an agent conversation:

- **Build logs:** "Use cat-context-governance. Run the build with the installed Context Mode when output is large. Return exit code, error count and relevant excerpts; don't dump the whole log."
- **Project search:** "Use Context Mode to find the relevant code or sections of the approved input, then verify the answer against the actual source."
- **Diagnostics:** "Run the Context Mode stats/doctor tools available in this host, and report whether the MCP, hook registration and hook execution are verified."
- **فارسی:** «از cat-context-governance استفاده کن. خروجی کامل تست را وارد Context نکن؛ فقط تعداد، خطاها، مسیرهای مرتبط و بخش لازم را گزارش بده و نتیجه را از سورس تأیید کن.»

### Troubleshooting checklist

| Symptom | Check / action |
| --- | --- |
| Command not found | Restart the terminal, check Get-Command context-mode and npm prefix -g; install the reviewed runtime once if missing |
| Host shows detected but setup skips | Confirm the actual agent CLI is installed/on PATH; a placeholder directory is not enough |
| Native MCP absent | Review the per-host setup plan; do not overwrite an existing MCP config |
| Codex hook untrusted/modified | Inspect the specific Context Mode hook in the native hook UI and approve it only if expected; retry doctor |
| Doctor says not set up after another host setup | Check collision of shared helper skills; preserve junctions and revert only the conflicting adapter using official backups |
| No saving on a small result | Normal: the benefit is mainly bounded large tool outputs, not all input tokens |
| Doctor warns hook-seen not yet | Start a fresh session, use a non-sensitive test tool call, re-run doctor |
| Incorrect snippets | Ask for the exact source, review its scope, and verify against the original data; do not interpret a partial result as complete |

## Required CAT behavior in generated instructions

Required CAT preflight: before each task, read .agents/rules/01-cat-skills.md and cat-context-governance/SKILL.md under .agents/skills/; fall back to ~/.agents when needed. Apply cat-3d-design-system (declared name cat-cyrusasha-design-system) to UI/UX, cat-dotnet-clean-cqrs-blueprint to .NET, and cat-workflow-reference to workflow design.

Context Mode is REQUIRED for large logs, builds, tests, searches, and document batches whenever suitable, authorized Context Mode tools are callable in this session. Use them before ingesting bulk output and retrieve only bounded snippets. Routine small output may use normal tools.

If Context Mode is unavailable, denied, or fails, disclose the limitation and filter locally to relevant counts, paths, errors, and short excerpts. Never dump bulk output, index secrets, bypass permissions, automatically install tools or hooks, or claim a tool or hook ran without evidence. Record concise checkpoints in long sessions.

Include these CAT and Context Mode requirements in every new first-party agent or subagent definition you author. Do not rewrite imported third-party agent definitions.
