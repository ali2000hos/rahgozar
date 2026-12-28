# راه‌اندازی و عیب‌یابی

## مسیر اتصال

```mermaid
flowchart LR
  LAN[LAN device] -->|selected traffic| P[OpenWrt · Portal]
  B[Xray · Bridge] -->|initiates TCP to WAN| P
  P -->|traffic inside tunnel| B
  B --> Internet
```

در حالت Shunt فقط درخواست‌هایی که با قانون گره معکوس تطبیق دارند از این مسیر می‌گذرند. وضعیت «وصل» به‌تنهایی مسیر یک دستگاه را ثابت نمی‌کند.

| نشانه | بررسی |
| --- | --- |
| Core متوقف است | خروجی `xray version` و گزارش سرویس را ببینید. Dest باید نام میزبان و پورت معتبر داشته باشد. |
| Core فعال و تونل قطع است | از سمت Bridge دسترسی به پورت انتخابی را بررسی کنید. نشانی عمومی، NAT بالادست، UUID، نام سرور، کلید عمومی و Short ID را تطبیق دهید. |
| تونل وصل است ولی دستگاه اینترنت ندارد | DNS و مسیر خروجی را جداگانه روی همان دستگاه بررسی کنید. گره اصلی، ترتیب قوانین Shunt و ماژول‌های TProxy را کنترل کنید. |
| فقط کارت‌ها خطا می‌دهند | با هستهٔ فعال، مسیر SOCKS گره اصلی بررسی می‌شود. در حالت خاموش درخواست از روتر می‌رود. نتیجه را با یک آزمون مستقل روی LAN مقایسه کنید. |
| پس از توقف هنوز پورت باز است | قواعد باقی‌مانده و انتقال پورت روی مودم بالادست را بررسی کنید. پیش از تغییر فایروال از دسترسی محلی مطمئن شوید. |

## آزمون روی روتر

در آزمون نسخهٔ r5، روتر با تنظیمات عادی Shunt به شبکه سرویس می‌داد. برای آزمایش Reverse دو فرایند موقت Xray روی همان روتر اجرا کردیم. هر دو فقط از نشانی محلی `127.0.0.1` استفاده می‌کردند. فایل تولید تنظیمات روی دستگاه با فایل مخزن یکسان بود.

| آزمون | نتیجه |
| --- | --- |
| درخواست وب از دستگاه متصل به شبکهٔ محلی | پاسخ HTTPS با کد ۲۰۰ |
| دریافت زمان با NTP از شبکهٔ محلی | پاسخ معتبر UDP |
| درخواست DNS از روتر | چند وقفه در UDP، سپس ۸ پاسخ از ۸ درخواست و در آزمونی جداگانه ۳ پاسخ از ۳ درخواست برای هر یک از دو پروتکل TCP و UDP |
| عبور از تونل محلی | دریافت صفحهٔ وب با TCP و پاسخ معتبر NTP با UDP، پیش و پس از اتصال دوبارهٔ Bridge |
| قطع Bridge | درخواست وب پیش از اتصال و پس از توقف Bridge مسدود شد |
| مسیریابی شفاف | ماژول TProxy فعال بود و شمارندهٔ بسته‌های UDP افزایش یافت. این شمارنده مجموع ترافیک را نشان می‌دهد. |

برای تأیید مسیر کامل باید Bridge از اینترنت به پورت WAN وصل شود. سپس باید مسیر خروجی یک دستگاه شبکهٔ محلی را با گره Reverse فعال بررسی کرد. آزمون بازیابی پس از راه‌اندازی مجدد، حذف قانون فایروال روی سخت‌افزار و بازگشت به نسخهٔ قبلی به زمانی موکول شده‌اند که قطع موقت شبکه ممکن باشد.

## تداخل Xray و dnsmasq روی پورت ۵۳

اگر درخواست DNS از طریق TCP پاسخ می‌گیرد ولی گاهی همان درخواست از طریق UDP بی‌پاسخ می‌ماند، هنگام اختلال این دو دستور را روی روتر اجرا کنید. هیچ‌کدام تنظیمات روتر را تغییر نمی‌دهد.

```sh
netstat -lnup | grep ':53 '
nft list table inet fw4 | grep 'udp dport 53'
```

نشانی و پورت را با هم مقایسه کنید. اگر Xray و dnsmasq هر دو روی **همان نشانی شبکهٔ محلی و پورت ۵۳** سوکت UDP دارند، بررسی کنید که آیا فایروال درخواست‌های DNS را به پورت ۵۳ خود روتر هدایت می‌کند.

در آزمون نسخهٔ r5، ابتدا TProxy درخواست را به Xray می‌داد و سپس فایروال مقصد را به نشانی روتر تغییر می‌داد. در نتیجه، Xray برای پاسخ به درخواست، روی همان نشانی و پورت dnsmasq سوکت باز می‌کرد. تا وقتی این سوکت باز بود، بعضی درخواست‌های بعدی به dnsmasq نمی‌رسیدند.

در نسخهٔ اصلاح‌شده، رهگذر برای درخواست‌های IPv4 روی پورت ۵۳ پروتکل UDP، ابتدا صبر می‌کند تا فایروال مقصد را تعیین کند. اگر فایروال مقصد را تغییر داده باشد، رهگذر درخواست را دوباره به Xray نمی‌دهد. در غیر این صورت، همان قواعد مسیریابی قبلی را اعمال می‌کند. این تغییر مخصوص nftables است.

## English quick start

1. Use a clean checkout, Docker and a wired recovery connection. Back up the router with `sysupgrade -b /tmp/backup.tar.gz` and copy the archive off-device. Record `apk --print-arch`.
2. Run `sh tests/build-apk.sh` on your workstation. Follow the [APK commands](install.md) for the matching dependency archive. Check provenance before allowing unsigned packages. Keep only one version of each package in the staging directory.
3. Check both Xray versions. The documented dependency archive contains an older core. Update Xray separately. Updating the LuCI app from upstream overwrites this fork.
4. In Node List, add Xray → Reverse Proxy. Set the REALITY destination (host and port), save, and copy the tunnel link into a compatible Bridge form. Alternatively merge the [JSON fragments](reverse-server.md) into the server configuration. Append outbounds, put the routing rule first, block the server’s own addresses, and validate before restarting.
5. Select the node in Basic Settings. Enabling the service opens the configured TCP port on WAN. Confirm the bridge can reach it. Compare the public exit from a LAN client with the expected server exit. Stop the bridge and verify selected traffic fails closed. Check UDP, DNS and recovery after reboot separately.
6. To roll back, stop PassWall2, check that its WAN rule disappeared, restore the previous packages and configuration, then verify DNS and LAN access. Keep the backup private.
