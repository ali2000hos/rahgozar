# تنظیم سرور خارج (بریج)

روتر «پورتال» است و این سرور به آن وصل می‌شود. در 3x-ui از بخش تنظیمات پیشرفته‌ی Xray استفاده کن. نسخه‌ی Xray باید از Reverse Proxy روی VLESS پشتیبانی کند.

ساده‌ترین راه، اگر پنل تب Reverse دارد که لینک تونل می‌گیرد (مثل 3x-ui classic):

۱. در صفحه‌ی گره، دکمه‌ی «کپی لینک تونل» را بزن.
۲. در پنل: تنظیمات Xray، تب Reverse، افزودن، نوع Bridge. یک تگ دلخواه بنویس و لینک را بچسبان.
۳. اگر آدرس `ROUTER_IP` بود، آی‌پی عمومی روتر را جایش بنویس. ذخیره کن و Xray را ری‌استارت کن.

خروجی `reverse-exit` و قانون مسیریابی را خود پنل می‌سازد. اگر پنل آی‌پی عمومی سرور را تشخیص ندهد، هشدار می‌دهد که آن را به قانون block همان خروجی اضافه کنی.

بدون این تب (مثلا 3x-ui رسمی): دکمه‌ی «کپی تنظیم سرور» را بزن. متن آماده شامل هر سه تکه‌ی زیر است (`outbounds` و `routing.rules`). آن را محرمانه نگه دار.

برای پر کردن دستی، مقدارهای داخل `<>` را از فرم گره بردار. کلید عمومی را `xray x25519 -i <کلید خصوصی>` می‌دهد.

خروجی‌ها (اولین خروجی لیست نباشند):

```json
{ "tag": "to-router", "protocol": "vless",
  "settings": { "address": "<ROUTER_IP>", "port": 8443, "id": "<UUID>",
    "encryption": "none", "flow": "xtls-rprx-vision", "reverse": { "tag": "from-router" } },
  "streamSettings": { "network": "raw", "security": "reality",
    "realitySettings": { "serverName": "<HOST_OF_DEST>", "password": "<PUBLIC_KEY>",
      "shortId": "<SHORT_ID>", "fingerprint": "chrome" } } }
```

```json
{ "tag": "exit", "protocol": "freedom",
  "settings": { "firewall": [
    { "action": "block", "ip": ["0.0.0.0/8","10.0.0.0/8","100.64.0.0/10","127.0.0.0/8","169.254.0.0/16","172.16.0.0/12","192.168.0.0/16","::1/128","fc00::/7","fe80::/10"] },
    { "action": "allow", "network": "tcp,udp" } ] } }
```

اولین قانون مسیریابی:

```json
{ "type": "field", "inboundTag": ["from-router"], "outboundTag": "exit" }
```
