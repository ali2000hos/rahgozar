![Rahgozar — Xray reverse proxy for OpenWrt](docs/assets/rahgozar.svg)

# رهگذر | Rahgozar

**نسخهٔ آزمایشی** · [نصب و بازگشت](docs/install.md) · [تنظیم سرور](docs/reverse-server.md) · [عیب‌یابی](docs/operations.md) · [توسعه](AGENTS.md) · [انتشار](RELEASE.md)

**رهگذر فورکی مستقل از [PassWall2](https://github.com/Openwrt-Passwall/openwrt-passwall2) برای روترهای OpenWrt است.** در این نسخه می‌توانید پراکسی معکوس Xray را از رابط وب LuCI تنظیم کنید.

با انتخاب گره «پراکسی معکوس»، روتر نقش Portal را می‌گیرد. سرور (Bridge) به روتر وصل می‌شود و ترافیکی را که در تنظیمات مسیریابی انتخاب کرده‌اید به اینترنت می‌فرستد. همان هستهٔ Xray روی روتر تونل را مدیریت می‌کند.

**پیش از نصب** مطمئن شوید که سرور به پورت TCP روتر دسترسی دارد. با فعال شدن سرویس، فایروال روتر پورت تونل را روی WAN باز می‌کند. اگر روتر پشت CGNAT است، ابتدا دسترسی ورودی را بررسی کنید. لازم نیست پورت LuCI یا SSH را روی اینترنت باز کنید.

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

## نتیجهٔ آزمون روی روتر

روی Google WiFi با OpenWrt 25.12.6، نسخهٔ r5 رهگذر و Xray 26.12.22، هر دو سمت تونل را روی خود روتر اجرا کردیم. درخواست‌های TCP و UDP از تونل گذشتند. با قطع Bridge، درخواست وب مسدود شد و پس از اتصال دوباره، هر دو آزمون موفق بودند.

در نسخهٔ r5، بعضی درخواست‌های DNS روی شبکهٔ محلی بی‌پاسخ ماندند. تداخل Xray و dnsmasq روی پورت ۵۳ را در محیط آزمایشی بازسازی کردیم. اصلاح کد در همان محیط آزموده شده است و هنوز روی روتر واقعی آزمایش نشده است. [جزئیات آزمون و موارد باقی‌مانده](docs/operations.md#آزمون-روی-روتر)

## English overview

Rahgozar is an independent fork of [PassWall2](https://github.com/Openwrt-Passwall/openwrt-passwall2) for OpenWrt. A remote Xray bridge connects to the router’s WAN listener. Selected LAN traffic exits through the bridge. Start with the [operator guide](docs/operations.md#english-quick-start). The APK retains the PassWall2 package name and replaces an existing installation. On Google WiFi, an isolated loopback test passed TCP and UDP over Reverse, bridge loss and reconnection. External WAN ingress, transparent LAN forwarding through Reverse and reboot recovery remain unverified.

Independently maintained by [ali2000hos](https://github.com/ali2000hos). Based on [PassWall2](https://github.com/Openwrt-Passwall/openwrt-passwall2) at `c3e93431`. No affiliation with the upstream project or 3X-UI. Report fork-specific problems in this repository with sanitized logs.

[GPL-3.0](LICENSE) · [Upstream branding notice](BRANDING.md) · [Security](SECURITY.md)
