# Context Mode | راهنمای Context Mode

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
