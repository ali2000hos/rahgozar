# نصب روی روتر (OpenWrt 25.12 و جدیدتر)

این دستورها روی OpenWrt 25.12.7 در کانتینر تست شده‌اند، نه روی روتر واقعی. ری‌استارت، خود دانلود Xray و دستگاه‌های پشت روتر تست نشده‌اند.

اگر PassWall2 رسمی از قبل نصب است، همین مراحل را برو. نسخه‌ی ما جایش می‌نشیند و تنظیمات می‌ماند. اگر PassWall قدیمی (نسخه‌ی ۱) روشن است، اول خاموشش کن.

## ۱. پشتیبان و معماری

روی روتر:

```sh
sysupgrade -b /tmp/backup.tar.gz
apk --print-arch
```

فایل پشتیبان را روی کامپیوتر خودت هم کپی کن، چون `/tmp` با ری‌استارت پاک می‌شود.

## ۲. آماده کردن فایل‌ها

روی کامپیوتر، در پوشه‌ی پروژه، دو بسته‌ی خودمان را بساز (خروجی در `dist/`):

```sh
sh tests/build-apk.sh
```

از [انتشار رسمی PassWall2](https://github.com/Openwrt-Passwall/openwrt-passwall2/releases/tag/26.12.1-1) فایل `packages_apk_<معماری>.zip` را دانلود کن و داخل `dist/` باز کن. بعد همه را بفرست روی روتر:

```sh
scp -O -r dist root@192.168.1.1:/tmp/rahgozar
```

## ۳. نصب

روی روتر:

```sh
apk update
cd /tmp/rahgozar
apk add --allow-untrusted ./luci-app-passwall2-*.apk ./luci-i18n-passwall2-fa-*.apk \
  ./tcping-*.apk ./geoview-*.apk ./v2ray-geoip-*.apk ./v2ray-geosite-*.apk \
  ./xray-core-*.apk ./chinadns-ng-*.apk
apk add --cache-predownload dnsmasq-full kmod-nft-tproxy kmod-nft-socket kmod-nft-nat
reboot
```

گزینه‌ی `--allow-untrusted` لازم است، چون بسته‌های خودمان امضا ندارند.

گزینه‌ی `--cache-predownload` را حذف نکن. نصب `dnsmasq-full` جای `dnsmasq` را می‌گیرد. با این گزینه اول همه چیز دانلود می‌شود و اگر دانلود قطع شود، DNS روتر سر جایش می‌ماند.

## ۴. به‌روز کردن Xray

تا این مرحله انجام نشود تونل بالا نمی‌آید: کاشی Core «متوقف شده» و «تونل قطع است» نشان می‌دهد و در گزارش می‌نویسد `this config must be run on version 26.12.22 or higher`.

بسته‌ی Xray داخل فایل زیپ نسخه‌ی 26.11.9 است و تونل ریورس 26.12.22 یا بالاتر می‌خواهد. در رابط وب به تب «به‌روزرسانی برنامه» برو و فقط **Xray** را به‌روز کن.

اگر GitHub از روتر باز نشد، فایل `Xray-linux-*.zip` را روی کامپیوتر بگیر، فایل `xray` داخلش را به روتر بفرست و جای `/usr/bin/xray` بگذار.

**خود PassWall2 را از همان تب به‌روز نکن.** نسخه‌ی رسمی را نصب می‌کند و تغییرهای این پروژه پاک می‌شود.

دستور `apk upgrade` به بسته‌هایی که از فایل نصب کرده‌ای دست نمی‌زند.

## ۵. راه‌اندازی تونل

1. در «لیست گره‌ها» گزینه‌ی «افزودن»، بعد نوع Xray و پروتکل «پراکسی معکوس» را انتخاب کن.
2. فقط «Dest» را پر کن (کلیدها خودکار ساخته می‌شوند)، ذخیره کن، دکمه‌ی «کپی تنظیم سرور» را بزن و متن را طبق [reverse-server.md](reverse-server.md) در سرور خارج بگذار.
3. در «تنظیمات پایه» همین گره را انتخاب و سوئیچ اصلی را روشن کن.
4. کاشی Core باید «تونل وصل است» نشان بدهد. پورت روی WAN خودکار باز می‌شود.

## برگشت

```sh
/etc/init.d/passwall2 stop
apk del luci-i18n-passwall2-fa luci-app-passwall2
```

تنظیمات در `/etc/config/passwall2` می‌ماند.
