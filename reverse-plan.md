# طرح تونل معکوس: ظاهر 2.9.1، هسته‌ی 26.12.22

این طرح فقط از خواندن کد درآمده است. هیچ چیزی ساخته یا اجرا نشده.

## نتیجه

- می‌شود تب Reverse نسخه‌ی 2.9.1 را نگه داشت: همان فهرست bridge و portal و همان پنجره‌ی افزودن و ویرایش.
- تنظیمی که این تب می‌سازد (`reverse` قدیمی) در هسته‌ی جدید رد می‌شود و کل هسته بالا نمی‌آید.
- پنل باید پشت صحنه همان فرم را به reverse جدید VLESS ترجمه کند.

## چه چیزی به چه چیزی ترجمه می‌شود

سرور A را کاربرها می‌بینند. سرور B اینترنت آزاد دارد و خودش به A وصل می‌شود.

| در 2.9.1 | در طرح جدید |
|---|---|
| برچسب portal روی A | برچسب روی یک کاربر VLESS مخصوص تونل |
| اتصال‌دهنده‌ی portal (inbound) | انتخاب inbound و ساخت کاربر تونل |
| ورودی‌های portal | قانون مسیریابی از inbound به برچسب، مثل قبل |
| برچسب bridge روی B | برچسب روی یک خروجی VLESS به سمت A |
| خروجی bridge | قانون از برچسب به خروجی مخصوص `reverse-exit` |
| فیلد دامنه | حذف می‌شود |

## ساخت تونل: خودکار، با دکمه‌ی «تنظیمات پیشرفته»

**حالت پیش‌فرض (خودکار):** فقط inbound را انتخاب می‌کنی. پنل کاربر تونل را می‌سازد (بدون حجم، انقضا و محدودیت IP، و محافظت‌شده در برابر حذف گروهی و ربات) و لینکی برای سرور B می‌دهد.

**دکمه‌ی «تنظیمات پیشرفته»** هم روی portal و هم روی bridge باز می‌شود:

| تنظیم | سمت | پیش‌فرض |
|---|---|---|
| ساخت دستی: برچسب، UUID و انتخاب کاربر یا خروجی موجود | A و B | خودکار |
| مقدار `flow` (خالی یا `xtls-rprx-vision`)، یکسان در دو طرف | A و B | بر اساس نوع inbound |
| تنظیم `sniffing`: روشن بودن، `destOverride`، `routeOnly`، `metadataOnly`، دامنه‌ها و IPهای مستثنا | B | روشن، با `routeOnly` |
| خروجی و قانون‌های `firewall` آن (اجازه و مسدودسازی) | B | `reverse-exit` با مسدود بودن شبکه‌ی داخلی |
| ویرایش مستقیم JSON همین تونل | A و B | بسته |

چند نکته:

- تنظیم `sniffing` در هسته فقط سمت B (خروجی bridge) پذیرفته می‌شود. روی کاربر تونل در A خطا می‌دهد. `sniffing` خودِ inbound در A جداست.
- انتخاب کاربر موجود با هشدار روشن همراه است: آن کاربر دیگر به‌عنوان کاربر معمولی کار نمی‌کند.
- حالت دستی هم قانون‌های ایمنیِ پایین را دور نمی‌زند. برچسب تکراری و خروجیِ بدون قانون اجازه رد می‌شوند. باز کردن شبکه‌ی داخلی ممکن است، ولی با تأیید جداگانه.
- تنظیم‌های دستی بعد از ویرایش دوباره‌ی تونل بازنویسی نمی‌شوند.

## چیزهایی که عین قبل نمی‌ماند

- تونل فقط با VLESS کار می‌کند.
- فیلد دامنه نداریم.
- لینک کاربر تونل باید از A کپی و در B وارد شود.
- کاربر تونل دیگر به‌عنوان کاربر معمولی کار نمی‌کند.
- برچسب portal را نمی‌شود عضو balancer کرد.

## قانون‌های ایمنی که پنل باید اجباری کند

1. **نشت از سرور A:** اگر برچسب portal داخل balancer باشد و تونل قطع باشد، کاربر از خود A خارج می‌شود.
2. **لو رفتن کاربر تونل:** اگر جایی از کد برچسب `reverse` را جا بیندازد، همان UUID یک کاربر آزاد و بدون محدودیت می‌شود. حذف portal هم باید کاربر را حذف یا UUIDاش را عوض کند.
3. **ترتیب قانون‌ها:** قانون‌های تونل باید بعد از قانون‌های api و مسدودسازی و قبل از بقیه بیایند، نه آخر فهرست.
4. **خروجی روی B:** خروجی مستقیم معمولی همه‌ی ترافیک تونل را بی‌صدا می‌بندد. خروجی مخصوص با قانون اجازه لازم است.
5. **دسترسی به داخل سرور B:** آدرس‌های خصوصی و IP عمومی خود B باید مسدود باشند.
6. **برچسب تکراری:** برچسبی هم‌نام `direct` یا خروجی دیگر ترافیک را از A خارج می‌کند.
7. **کاربر تونل:** حجم، انقضا و محدودیت IP نداشته باشد و عملیات گروهی و ربات نتوانند غیرفعالش کنند.

## کارهای لازم در کد

- حفظ فیلد `reverse` در مدل کاربر، فرم‌های JS، فهرست فیلدهای مجاز `web/service/xray.go:151` و تابع `AddUser` در `xray/api.go`.
- حفظ `reverse` در سمت سرور وقتی درخواست ویرایش آن را نمی‌فرستد.
- حذف `reverse` از «تست خروجی»، وگرنه پنل آزمایشی مثل یک bridge دوم به A وصل می‌شود.
- حذف کلید `reverse` قدیمی از تنظیمات ذخیره‌شده، حتی اگر خالی باشد.
- به‌روز کردن کتابخانه‌ی xray-core و Go، و تبدیل قالب قدیمی خروجی‌ها (`vnext` و `servers`).

## ایرادهای تب 2.9.1 (از روی کد)

- ردیف‌های bridge و portal کلید یکسان می‌گیرند.
- portal بدون inbound انتخاب‌شده قانونی می‌سازد که هسته رد می‌کند.
- برچسب تکراری بررسی نمی‌شود.
- ویرایش با بیش از دو قانون مرتبط، قانون تکراری می‌سازد.
- حذف portal قانون‌های دستیِ همان برچسب را هم پاک می‌کند.

## تست قبولی (دو سرور یا دو کانتینر)

1. هر دو تنظیم از `xray run -test` رد شوند.
2. ترافیک TCP، UDP و DNS کاربر با IP سرور B خارج شود.
3. با خاموش بودن B یا تازه ری‌استارت شدن A، درخواست‌ها شکست بخورند و IP سرور A هیچ‌وقت دیده نشود.
4. کاربر تونل بعد از ساخت، ویرایش، ریست ترافیک، تمدید، محدودیت IP و ری‌استارت هنوز به‌عنوان کاربر معمولی رد شود.
5. از سمت کاربر، `127.0.0.1`، شبکه‌ی محلی و IP خود B در دسترس نباشند.
6. قطع ده دقیقه‌ای شبکه و ری‌استارت هر طرف، تونل خودش برگردد.
7. دو سرور B روی یک برچسب: با خاموش شدن یکی، ترافیک ادامه پیدا کند.
8. دیتابیس واقعی 2.9.1 با reverse قدیمی، بعد از ارتقا هسته را بالا بیاورد.

## نمونه‌ی تنظیمات

این‌ها تکه‌هایی برای ادغام با تنظیمات پنل‌اند.

سرور A:

```json
{
  "inbounds": [{
    "tag": "inbound-443", "port": 443, "protocol": "vless",
    "settings": { "decryption": "none", "clients": [
      { "id": "TUNNEL_UUID", "email": "tunnel-B", "flow": "xtls-rprx-vision", "reverse": { "tag": "portal-B" } },
      { "id": "USER_UUID", "email": "user1", "flow": "xtls-rprx-vision" }
    ] },
    "streamSettings": { "network": "raw", "security": "reality", "realitySettings": {
      "target": "www.example.com:443", "serverNames": ["www.example.com"],
      "privateKey": "A_PRIVATE_KEY", "shortIds": ["0123abcd"] } },
    "sniffing": { "enabled": true, "destOverride": ["http", "tls", "quic"], "routeOnly": true }
  }],
  "outbounds": [
    { "tag": "direct", "protocol": "freedom", "settings": {} },
    { "tag": "blocked", "protocol": "blackhole", "settings": {} }
  ],
  "routing": { "domainStrategy": "AsIs", "rules": [
    { "type": "field", "inboundTag": ["api"], "outboundTag": "api" },
    { "type": "field", "ip": ["geoip:private"], "outboundTag": "blocked" },
    { "type": "field", "protocol": ["bittorrent"], "outboundTag": "blocked" },
    { "type": "field", "inboundTag": ["inbound-443"], "outboundTag": "portal-B" }
  ] }
}
```

سرور B:

```json
{
  "outbounds": [
    { "tag": "direct", "protocol": "freedom", "settings": {} },
    { "tag": "blocked", "protocol": "blackhole", "settings": {} },
    { "tag": "tunnel-A", "protocol": "vless",
      "settings": { "address": "A_IP", "port": 443, "id": "TUNNEL_UUID", "encryption": "none",
        "flow": "xtls-rprx-vision",
        "reverse": { "tag": "bridge-A", "sniffing": { "enabled": true, "destOverride": ["http", "tls", "quic"], "routeOnly": true } } },
      "streamSettings": { "network": "raw", "security": "reality", "realitySettings": {
        "serverName": "www.example.com", "publicKey": "A_PUBLIC_KEY", "shortId": "0123abcd", "fingerprint": "chrome" } } },
    { "tag": "reverse-exit", "protocol": "freedom", "settings": { "firewall": [
      { "action": "block", "ip": ["geoip:private", "B_PUBLIC_IP"] },
      { "action": "allow" }
    ] } }
  ],
  "routing": { "domainStrategy": "AsIs", "rules": [
    { "type": "field", "inboundTag": ["api"], "outboundTag": "api" },
    { "type": "field", "ip": ["geoip:private"], "outboundTag": "blocked" },
    { "type": "field", "protocol": ["bittorrent"], "outboundTag": "blocked" },
    { "type": "field", "inboundTag": ["bridge-A"], "outboundTag": "reverse-exit" }
  ] }
}
```
