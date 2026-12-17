# GlobalAgents User Guide | راهنمای جامع کاربر

**CyrusAsha SetupGlobalAgents** is a Windows configuration and resource synchronizer. It is not an AI model, subscription, execution runtime, or replacement for the AI tools you already use. It connects them to a shared library. The optional Context Mode integration is covered in detail in [CONTEXT-MODE.md](CONTEXT-MODE.md).

## English — first installation

### 1. Prerequisites and preparation

- Windows with Windows PowerShell 5.1 or PowerShell 7. The supplied CMD launcher uses Windows PowerShell.
- Git for Windows on PATH, and internet access for the first repository sync.
- Node.js and npm for separately installed MCP runtimes; Context Mode v2 specifically requires Node 24.15+ and Git for Windows. Node is not needed merely to read a Markdown skill.
- At least one AI coding tool installed and configured separately. The script does not install every AI agent.
- Review the downloaded script and its source first. Save work, close agents that may change configuration during setup, and back up existing `%USERPROFILE%\.agents`, agent configuration and affected projects. Existing legacy sync can refresh files with identical names; do not assume that custom same-name files will always remain unchanged. Run only a trusted revision. Do not share config files containing secrets.

```powershell
git --version
node --version
npm --version
```

### 2. Download and run

Clone into a folder you choose (any accessible drive):

```powershell
git clone https://github.com/hamzeh-asadi/CyrusAsha_SetupGlobalAgents.git
Set-Location .\CyrusAsha_SetupGlobalAgents
.\CyrusAsha_SetupGlobalAgents.cmd
```

Alternatively, download a ZIP of the chosen release, extract all files, open a PowerShell terminal in that folder, and run the same CMD command. The .cmd launcher expects the adjacent .ps1 file; it unblocks that trusted downloaded script and uses a process-scoped execution-policy override, not a permanent system-wide policy change. You may also invoke the trusted PowerShell script directly where your execution policy permits:

```powershell
.\CyrusAsha_GlobalAgents.ps1
```

For first-time setup, an Administrator terminal may be needed to create links or modify protected installation directories. Use the same Windows user profile that will run your AI tools; do not run as another account. The script can take time depending on the number and size of repositories. It has no supported `-Mode Plan`, `-SyncRepos`, or `-DeepScan` command-line switches in this revision. Do not use instructions for a different release.

### 3. What happens during execution

| Console stage | What it does |
|---|---|
| START / OK | Prepares the shared user resource folders and managed rules |
| FETCH | Clones/pulls tracked sources into the normal user temporary directory |
| BUNDLED | Copies the CAT skills packaged under assets into the center |
| COLLECT | Gathers recognized resources from detected agent homes, including bounded multi-drive discovery |
| LINK | Creates/repairs applicable links; unsafe conflicts may be skipped |
| WORKSPACE / INIT | Initializes detected projects under built-in known roots |
| SUCCESS / DONE | The script reached its ending; inspect all previous warnings/errors, not just the final text |

The central folder is `%USERPROFILE%\.agents`. Project `.agents` junctions target that folder; agent resource junctions target the matched skills, agents and commands subfolders. A Junction is a filesystem link, not a copy or an installed runtime. Drive discovery has depth and directory-count bounds; a warning means it did not search everything. New, relocated, or conflicting agents may require manual integration. Do not redirect user configuration to temporary paths.

### 4. Connect a project

Close and reopen PowerShell after setup. Go to the actual project directory (the example is only a placeholder):

```powershell
Set-Location 'D:\YourProjects\MyProject'
Get-Command Initialize-AgentWorkspace
Initialize-AgentWorkspace -Path .
# equivalent:
ai-init
# optional extra compatible adapters:
Initialize-AgentWorkspace -Path . -Full
```

The project initialization aliases include `agents-init`, `ai-init`, `init-agents`, and `init-needed-files`. The script updates managed instruction blocks and links the project to the center. For projects outside its built-in automatic scan roots, invoke the initializer manually. If the profile did not load, open a normal PowerShell session or, after reviewing the trusted helper, load it explicitly:

```powershell
. "$env:USERPROFILE\.agents\init-project-files.ps1"
Initialize-AgentWorkspace -Path .
```

Inspect the project link:

```powershell
Get-Item -LiteralPath .\.agents -Force | Select-Object FullName, LinkType, Target
Test-Path -LiteralPath .\.agents\skills
```

Keep project-local files under version control where appropriate; ignore the .agents junction rather than committing the central library or credentials.

### 5. Daily use

Restart the AI tool, open the initialized project, and request the relevant skill/role by name. Examples:

- UI/UX: use the CAT 3D design-system skill visible in the shared library.
- .NET development: use `cat-dotnet-clean-cqrs-blueprint`, read the project's conventions and run appropriate tests.
- Large logs, build/test output: use `cat-context-governance`; use Context Mode when actually available.

You can also ask the agent to read project `AGENTS.md` and use the relevant centralized skill. Not every host auto-discovers the same folders, frontmatter, slash-command names, MCP formats or hooks. Verify support and do not present simulated personas as independent running agents.

For automation, ask for `cat-workflow-reference`: inspect a few n8n examples without running them, verify official APIs, and implement in the project's existing language. Start with a dry run. [Workflow guide / راهنمای فارسی گردش‌کار](WORKFLOW-REFERENCE.md).

Generated agent instructions require Context Mode for large logs, builds, tests, searches and document batches when suitable tools are authorized and callable. Without those tools, the agent must disclose the limitation and filter locally. This is an instruction policy, not proof of automatic hook enforcement. Include the same block in any new first-party agent or subagent definition; leave imported personas unchanged.

در فایل‌های تولیدی ایجنت، استفاده از Context Mode برای خروجی حجیم وقتی ابزار مجاز و در دسترس باشد الزامی است. اگر در دسترس نباشد، ایجنت باید این را اعلام و خروجی را محلی محدود کند. این الزام جایگزین نصب یا مجوز نیست.

### 6. MCP and optional Context Mode

The central JSON is `%USERPROFILE%\.agents\mcp.json`. Add only the necessary authorized API keys locally. Some hosts read a separate native config (such as Codex TOML) and require their own MCP registration. Never paste the complete MCP JSON into a chat or publish it to Git. Context Mode entry is appended only if absent; a pre-existing custom entry is preserved.

For Context Mode, install the verified runtime separately, review the host-specific plan and enable the primary supported agent:

```powershell
npm install -g context-mode@2.2.20
context-mode setup --list
context-mode setup --dry-run --agents codex
context-mode setup --agents codex
context-mode doctor --agents codex
```

Restart the agent, then ask it to use `cat-context-governance` with large output. See the [complete Context Mode guide](CONTEXT-MODE.md) before enabling multiple hosts that share a Junction. The hosted Gateway is not required. GlobalAgents does not silently install Context Mode or trust host hooks on each run.

The [Context Mode creator](https://github.com/mksglu/context-mode#benchmarks) reports about **99% less tool-output data entering context**. In our use, it has worked well on large outputs and helps reduce input-token use. We have not independently benchmarked the savings.

طبق [گزارش سازندهٔ Context Mode](https://github.com/mksglu/context-mode#benchmarks)، حجم خروجی ابزارِ واردشده به کانتکست حدود **۹۹٪** کمتر شده است. در تجربهٔ ما هم برای خروجی‌های حجیم خوب عمل کرده و به کاهش مصرف توکن ورودی کمک می‌کند. بنچمارک مستقل نگرفته‌ایم. [راهنمای Context Mode](CONTEXT-MODE.md)

### 7. Updates, troubleshooting and rollback

- Pull the reviewed repository revision and rerun the CMD when you want to synchronize resources. A daily rerun is not required simply to use the shared skills. Native runtimes and hooks are updated separately; recheck status after upgrades.
- “Command not recognized”: use the `.\` prefix for a script in the current directory, or open a newly initialized PowerShell for `ai-init`.
- Repository fetch error: check internet/Git access, the specified repository origin and disk space. Do not delete unknown existing folders to force a clone.
- Link warning or conflicting local resource: keep the local files; inspect the target and resolve conflicts/backup manually before replacing links.
- Context Mode missing: check `Get-Command context-mode`, Node version, `context-mode doctor --agents codex`, and the supported-host guide; do not use generic hooks on an incompatible agent.
- Older checkout: select a known good Git commit or release for the source. Source rollback does not itself restore local configs. Restore your pre-install backups if needed, or use the upstream Context Mode remove procedure for the specific host. Review each change first; do not delete the shared .agents folder or junction targets recursively.
- If a script prints SUCCESS but reports warnings, the warnings still matter. Report the exact stage, revision, agent version, drive and safe redacted logs (never credentials).

---

## فارسی — نصب، راه‌اندازی و استفاده

### ۱. پیش‌نیازها
ویندوز، PowerShell 5.1 یا 7، Git for Windows و اینترنت برای همگام‌سازی اولیه. برای MCPهایی که با Node اجرا می‌شوند Node/npm لازم است؛ Context Mode نسخه ۲ به Node 24.15 یا بالاتر و Git for Windows نیاز دارد. خود ایجنت‌های هوش مصنوعی جداگانه نصب می‌شوند.

قبل از اجرا، سورس نسخه موردنظر را بازبینی کنید و از تنظیمات شخصی ایجنت‌ها، پوشه مرکزی و پروژه‌های مهم پشتیبان بگیرید. همگام‌سازی قدیمی ممکن است فایل‌های هم‌نام را به‌روزرسانی کند. فایل‌های دارای کلید API را خصوصی نگه دارید.

### ۲. نصب اسکریپت اصلی
از GitHub مخزن را Clone یا ZIP نسخه موردنظر را استخراج کنید. در PowerShell وارد پوشه خود پروژه شوید و دستور زیر را اجرا کنید:

```powershell
git clone https://github.com/hamzeh-asadi/CyrusAsha_SetupGlobalAgents.git
Set-Location .\CyrusAsha_SetupGlobalAgents
.\CyrusAsha_SetupGlobalAgents.cmd
```

پیشوند `.\` ضروری است؛ PowerShell فایل‌های پوشه فعلی را بدون آن پیدا نمی‌کند. لانچر فایل PowerShell هم‌مسیر را اجرا می‌کند. در صورت نیاز به ساخت لینک یا دسترسی مسیرهای محافظت‌شده، نخستین اجرا را با حساب کاربر صحیح و Terminal Administrator انجام دهید. تنظیم سیاست اجرای کل سیستم را دائماً تغییر ندهید. این نسخه حالت Plan یا پارامتر DeepScan جداگانه ندارد.

### ۳. نتیجه اجرا و مسیرها
مراحل FETCH، BUNDLED، COLLECT، LINK و WORKSPACE را در خروجی ببینید. در پایان SUCCESS/DONE نشان‌دهنده رسیدن به انتهای اجراست، نه تضمین کامل بودن تمام اسکن‌ها. هشدار محدودیت اسکن درایوهای مختلف یا تعارض منابع را جدی بگیرید. مخازن موقت در Temp عادی کاربر و منابع نهایی در پوشه `%USERPROFILE%\.agents` هستند؛ مسیر هر کاربر می‌تواند متفاوت باشد.

### ۴. اتصال پروژه جدید
PowerShell را ببندید و دوباره باز کنید. وارد پوشه واقعی پروژه خودتان شوید و یکی از دستورهای زیر را اجرا کنید:

```powershell
Initialize-AgentWorkspace -Path .
ai-init
Initialize-AgentWorkspace -Path . -Full
```

هر سه دستور برای هدف مشخص توضیح داده شده‌اند: دو اولی روش معمول و معادل‌اند، سومی آداپترهای اضافی قابل پشتیبانی را اضافه می‌کند. برای پروژه‌ای خارج از مسیرهای اسکن خودکار، همین روش دستی را انجام دهید. پوشه `.agents` پروژه باید Junction به مرکز باشد، نه کپی مستقل.

### ۵. استفاده در ایجنت‌ها
ایجنت را دوباره باز کنید و پروژه‌تان را در آن باز کنید. از ایجنت بخواهید ابتدا `AGENTS.md` و دستورالعمل پروژه را بخواند و فقط اسکیل مرتبط با همان کار را فعال کند. مثلاً برای کار UI/UX اسکیل طراحی CAT، برای ASP.NET Core اسکیل معماری .NET CAT، و برای مدیریت خروجی‌های طولانی `cat-context-governance`.

اسکیل یا فایل MCP مشترک به معنی اجرای Hook در همه ایجنت‌ها نیست. هر میزبان ممکن است فرمت تنظیمات و امکان اجرای اسکیل متفاوتی داشته باشد.

### ۶. نصب Context Mode
این قابلیت اختیاری است. پس از اجرای GlobalAgents، برای نصب مستقل Runtime و فعال‌سازی ایجنت سازگار، بخش انگلیسی بالا و [راهنمای کامل فارسی و انگلیسی Context Mode](CONTEXT-MODE.md) را دنبال کنید. این راهنما شامل نصب، تشخیص ایجنت، پیش‌نمایش تغییرات، Hook، Doctor، تست واقعی، عیب‌یابی و حذف ایمن است.

### ۷. به‌روزرسانی و مشکلات متداول
برای همگام‌سازی منابع نسخه جدید، سورس بازبینی‌شده را دریافت و دوباره لانچر را اجرا کنید. نیازی به نصب مجدد MCPها در هر اجرا نیست. اگر `ai-init` شناخته نشد PowerShell جدید باز کنید. اگر لینک سالم نیست یا فایل هم‌نام متفاوت دارد، فایل اصلی را حذف نکنید؛ مقصد و نسخه پشتیبان را بررسی کنید. در صورت مشکل، نسخه، مرحله وقوع و خطای پاک‌سازی‌شده از اطلاعات محرمانه را گزارش کنید. برای بازگشت، سورس Git و پشتیبان تنظیمات محلی را جداگانه در نظر بگیرید.

<a id="optional-mcp-key-manager"></a>
## Optional MCP key manager / مدیریت اختیاری کلیدها

Setup copies the two public launchers beside the central `mcp.json`. It does not open the menu, move credentials, or rewrite an existing MCP binding.

| What | Where on Windows |
| --- | --- |
| Installer and public launchers in the repository | `CyrusAsha_SetupGlobalAgents.cmd`, `McpKeys.cmd`, `McpKeys.ps1` |
| Shared MCP configuration and installed launchers | `%USERPROFILE%\.agents\mcp.json`, `%USERPROFILE%\.agents\McpKeys.cmd`, `%USERPROFILE%\.agents\McpKeys.ps1` |
| Shared skills, agent definitions and guidance | `%USERPROFILE%\.agents\skills`, `%USERPROFILE%\.agents\agents`, and the instruction files at the root of `.agents` |
| Encrypted MCP values | `%LOCALAPPDATA%\CyrusAsha\GlobalAgents\McpKeys\*.dpapi` (created when a key is saved; outside Git and `.agents`) |

1. Run the setup CMD from the repository. If both public launchers are already installed, skip setup and open `McpKeys.cmd` directly.
2. Select a supported server. The manager reads its declared environment fields from mcp.json and prompts once per field, with identifiers before secrets. Enter cancels at any empty field without saving any of them. For Search Console, paste the private_key JSON value on one line with literal backslash-n line breaks. Saving updates the selected server’s binding, not unrelated entries. Reconnect or restart the MCP client. The menu returns after each action. Use B then Enter to go back, or press Q from the main menu to quit. The confirmation for removal applies only to the selected server.
3. To upgrade an old `CyrusAsha_McpKeys.ps1` binding, keep the old script until you re-save its key with the new central launcher and confirm the client works. Setup does not replace a customized central copy.

The menu supports local stdio servers configured as `npx -y <package>` with environment keys. Remote headers, OAuth, CLI-token arguments and other runtimes use the host’s native configuration. Removing a local key does not revoke it at the provider. Rotate any exposed token there.

Windows DPAPI protects the stored value under your Windows user account; it does not isolate it from software running as that same user. Re-enter keys on another machine/account. Do not publish your installed `mcp.json` or share credentials in chat. See the [separate-account read-only GitHub pilot](pilots/github-readonly/README.md) for an optional experiment; normal setup does not enable it.

### فارسی

بعد از انتخاب سرور، منو فیلدهایش را از `mcp.json` می‌خواند. تعداد مرحله‌ها ثابت نیست: اول شناسه‌ها و بعد کلیدها. برای Google Search Console ابتدا `GSC_CLIENT_EMAIL` و بعد `GSC_PRIVATE_KEY` را وارد کن؛ مقدار `private_key` را از JSON در یک خط با `\n`های اصلی بچسبان. اگر مرحله‌ای را خالی بگذاری، هیچ‌کدام ذخیره نمی‌شوند. بعد از ذخیره به منوی اصلی برمی‌گردی. `B` و سپس Enter برای برگشت است و `Q` در منوی اصلی بلافاصله خارج می‌شود.

- **داخل سورس:** `CyrusAsha_SetupGlobalAgents.cmd` نصب را اجرا می‌کند. `McpKeys.cmd` منوی ورود کلید را باز می‌کند و `McpKeys.ps1` اسکریپت همراه آن است.
- **داخل پوشهٔ مشترک:** هر دو فایل `McpKeys` کنار `%USERPROFILE%\.agents\mcp.json` قرار می‌گیرند. اگر فایل‌ها موجودند، برای ورود کلید نیازی به اجرای دوبارهٔ Setup نیست. اسکیل‌ها و تعریف ایجنت‌ها در `skills` و `agents` همین پوشه‌اند.
- **محل کلیدها:** بعد از اولین ذخیره، فایل‌های رمزنگاری‌شدهٔ `*.dpapi` در `%LOCALAPPDATA%\CyrusAsha\GlobalAgents\McpKeys` قرار می‌گیرند، نه در `.agents`، نه در Git. رمزنگاری ویندوز برای حساب فعلی است و برنامه‌هایی را که با همین حساب اجرا می‌شوند از کلید جدا نمی‌کند.
- **نحوهٔ استفاده:** `McpKeys.cmd` را باز کن، سرور و متغیر را انتخاب کن، کلید را در ورودی مخفی وارد کن و اتصال MCP را دوباره باز کن. فقط ورودی انتخاب‌شده تغییر می‌کند. نصب عادی نه منو را باز می‌کند و نه کلیدهای قبلی را خودکار جابه‌جا می‌کند. اگر تنظیم قدیمی به `CyrusAsha_McpKeys.ps1` اشاره می‌کند، فایل قدیمی را تا ذخیرهٔ دوبارهٔ همان کلید و تأیید اتصال نگه دار.
- **پاکسازی:** کل `.agents` را حذف نکن. `mcp.json`، اسکیل‌ها، تعریف ایجنت‌ها، دستورالعمل‌ها، هوک‌ها و جانکشن‌ها را نگه دار. فقط فایل‌های آرشیویِ شناسایی‌شده را به پشتیبان منتقل کن. حذف کلید محلی، آن را در سرویس اصلی لغو نمی‌کند.
