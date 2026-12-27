# تنظیم سرور خارج (بریج)

روتر «پورتال» است و این سرور به آن وصل می‌شود. در 3x-ui از بخش تنظیمات پیشرفته‌ی Xray استفاده کن. نسخه‌ی Xray باید از Reverse Proxy روی VLESS پشتیبانی کند.

مقدارهای داخل `<>` را از فرم نود Reverse بردار. کلید عمومی همان جفت‌کلیدی است که با `xray x25519` ساختی.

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
