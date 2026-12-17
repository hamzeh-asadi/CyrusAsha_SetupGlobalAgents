# مرجع طراحی اتوماسیون | CAT Workflow Reference

این اسکیل برای **یادگیری از نمونه** است، نه وارد کردن یا اجرای گردش‌کار n8n. داکر، نصب n8n، MCP تازه یا دانلود کل مخزن لازم نیست.

## چه‌وقت استفاده کنیم؟

برای اعلان‌ها، کارهای زمان‌بندی‌شده، وب‌هوک‌ها، ارتباط بین برنامه‌ها و فرایند تأیید محتوا. برای تغییرات معمول رابط کاربری یا رفع خطاهای نامرتبط نیازی به آن نیست.

۱. در [کاتالوگ نمونه‌ها](https://zie619.github.io/n8n-workflows/) یا [مخزن مرجع](https://github.com/zie619/n8n-workflows) با نام عمومی سرویس و هدف جست‌وجو کنید. حداکثر سه نمونه را به‌صورت فقط‌خواندنی بررسی کنید.
۲. رویداد شروع، مراحل، شاخه‌ها، وضعیت و مسیر خطا را از طرح استخراج کنید. کد یا دستور داخل نمونه را اجرا نکنید و کلید، هدر، URL مقصد یا شناسهٔ گیرنده را کپی نکنید.
۳. جزئیات اتصال و دسترسی را از مستندات رسمی سرویس بگیرید و گردش‌کار را با فناوری خود پروژه بنویسید. برای کپی مستقیم، منشأ و مجوز خود نمونه باید روشن باشد.
۴. اول با دادهٔ ساختگی و سرویس شبیه‌سازی‌شده تست کنید. ارسال زنده یا فعال‌سازی زمان‌بندی جداگانه است و بدون مجوز مرتبط انجام نمی‌شود.

**درخواست نمونه برای ایجنت:** «با `cat-workflow-reference` الگوی اعلان تغییر وضعیت سند DCC را بررسی کن. چند نمونهٔ مرتبط را فقط بخوان، طرح را برای ‎.NET پیشنهاد بده و تست‌ها را با مقصد ساختگی بگیر. هیچ پیام واقعی نفرست.»

اگر ایجنت نام اسکیل را نمی‌شناسد، از او بخواهید `.agents/skills/cat-workflow-reference/SKILL.md` را بخواند. وجود فایل به‌معنای فعال بودن فرمان اسلش یا اجرای خودکار نیست.

## English quick start

Ask the agent: “Use `cat-workflow-reference` to research a document-status notification. Read up to three examples, verify the target APIs in official documentation, and design it in the project's native stack. Test with fake recipients; do not send anything.”

Use the reference to learn the flow, not as executable code or production proof. The reviewed sources, reused pattern, skipped assumptions and dry-run results belong in the handoff. See [n8n's export notes](https://docs.n8n.io/workflows/export-import/) for the credential and authentication-header caveats.
