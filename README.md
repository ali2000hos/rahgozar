![Rahgozar — Xray reverse proxy for OpenWrt](docs/assets/rahgozar.svg)

# رهگذر | Rahgozar

**نسخهٔ آزمایشی** · [نصب و بازگشت](docs/install.md) · [تنظیم سرور](docs/reverse-server.md) · [عیب‌یابی](docs/operations.md) · [توسعه](AGENTS.md) · [انتشار](RELEASE.md)

رهگذر یک رابط LuCI برای OpenWrt است. با انتخاب گره «پراکسی معکوس»، همان Xray روتر نقش Portal را می‌گیرد. سرور Bridge اتصال را به روتر آغاز می‌کند و ترافیک انتخاب‌شدهٔ دستگاه‌ها از سرور خارج می‌شود. برای این کار به اجرای Xray دوم روی روتر نیازی نیست.

**قبل از نصب** مطمئن شوید سرور می‌تواند به پورت TCP روتر برسد. سرویس برای پورت تونل روی WAN قانون ورودی می‌سازد. اگر پشت CGNAT هستید و مسیر ورودی ندارید، ابتدا مشکل دسترسی را حل کنید. برای این اتصال نیازی به باز کردن LuCI یا SSH روی اینترنت ندارید.

| بخش | وضعیت |
| --- | --- |
| روتر | مسیر نصب APK برای OpenWrt 25.12.7 مستند شده است |
| هسته | Xray 26.12.22 یا جدیدتر با پشتیبانی VLESS Reverse در هر دو سمت |
| رابط | فارسی و انگلیسی، کپی لینک یا تنظیم سرور، نمایش اتصال و آزمون مسیر |
| محدودیت | گره اصلی یا مقصد Shunt در نمونهٔ سراسری، بدون پشتیبانی از ACL مستقل و SOCKS جداگانه |

## شروع کار

۱. از تنظیمات پشتیبان بگیرید و [بسته‌های رهگذر](docs/install.md) را از سورس بسازید. به‌روزرسانی خود برنامه از داخل PassWall2 می‌تواند تغییرات رهگذر را بازنویسی کند.

۲. گره Xray از نوع Reverse بسازید. تنظیمات را طبق [راهنمای Bridge](docs/reverse-server.md) به سرور منتقل کنید. لینک تونل را مثل رمز عبور نگه دارید.

۳. گره را فعال کنید و از یک دستگاه LAN مسیر خروجی را بررسی کنید. کارت Core فقط اتصال تونل را نشان می‌دهد.

![کارت‌های وضعیت LuCI در محیط آزمایش با هسته خاموش](docs/assets/luci.png)

*محیط آزمایشی LuCI با هستهٔ خاموش. کارت‌ها وضعیت سایت‌های ایرانی، سرویس‌های محدودشده، گوگل و گیت‌هاب را جداگانه نشان می‌دهند.*

## English overview

Rahgozar is an experimental OpenWrt LuCI client. A remote Xray bridge connects to the router’s WAN listener. Selected LAN traffic exits through the bridge. Start with the [operator guide](docs/operations.md#english-quick-start). The APK retains the PassWall2 package name and replaces an existing installation. Hardware validation of WAN ingress, LAN forwarding, UDP and TProxy is pending.

Independently maintained by [ali2000hos](https://github.com/ali2000hos). Based on [PassWall2](https://github.com/Openwrt-Passwall/openwrt-passwall2) at `c3e93431`. No affiliation with the upstream project or 3X-UI. Report fork-specific problems in this repository with sanitized logs.

[GPL-3.0](LICENSE) · [Upstream branding notice](BRANDING.md) · [Security](SECURITY.md)
