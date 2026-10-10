# Eslatma sinovi: telefonda tekshirish roʻyxati

3-bosqichning maqsadi bitta savolga javob berish: **ilova yopiq turganda eslatma oʻz vaqtida keladimi?** Ilovaning qolgan hamma qismi shunga bogʻliq. Sinov kamida uchta telefonda oʻtkaziladi:

| # | Telefon | Nega |
| --- | --- | --- |
| A | Xiaomi / Redmi / POCO (HyperOS yoki MIUI) | Fondagi ilovalarni eng qattiq toʻxtatadi, Oʻzbekistonda eng koʻp tarqalgan |
| B | Samsung | Ommabop; “uyqu rejimi”da ilovalarni toʻxtatadi |
| C | Tecno / Infinix / itel | Arzon segmentda koʻp; batareya boshqaruvi juda agressiv |

**Muvaffaqiyat sharti (PLAN, 3-bosqich):** uchala telefonda 2 soat oldin qoʻyilgan eslatma ilova yopilgan holatda ham, telefon qayta yoqilgandan keyin ham **1 daqiqa ichida** keladi.

## Tayyorgarlik

1. `app-release.apk` ni telefonga oʻtkazing (Telegram orqali yoki kabel bilan). Bitta fayl hamma ARM telefonlarga, 32-bitlilarga ham mos; yigʻish buyrugʻi `docs/RELEASE.md` 3-boʻlimida.
2. Ilovani oching va birinchi ekranlardan oʻting: **Roʻyxatdan oʻtmasdan boshlash**, ruxsatlar ekranida **Keyinroq** (ruxsatlar 3-qadamda beriladi). Keyin **Sozlamalar → Ilova haqida → Diagnostika** (sarlavhasi “Bildirishnoma sinovi”).
3. **Ruxsatlar** boʻlimi:
   - *Bildirishnomalar* “Bor” boʻlsin. “Yoʻq” boʻlsa, “Ruxsat berish”ni bosing.
   - *Aniq vaqtli signal* “Bor” boʻlsin. “Ruxsat berish” tizim sahifasini ochadi: u yerda Vaqtida’ni yoqing va orqaga qayting.
   - *Batareya cheklovi*: birinchi sinovlarda **oʻzgartirmang**. Oddiy foydalanuvchi telefonni aynan shu holatda ishlatadi; avval shuni tekshiramiz.
4. **Qurilma** qatoridagi yozuvni (model va Android versiyasi) natijalar jadvaliga koʻchiring.

Sinov eslatmasi haqiqiy eslatmaning oʻzi, faqat bekat nomi “Sinov”: avval “2 daqiqadan keyin chiqing” keladi (Chiqdim va Keyingi avtobus tugmalari bilan), 2 daqiqadan keyin esa “Hozir chiqing”.

## Sinovlar

Har sinovda: **Qachon** va **Rejim**ni tanlang, “Eslatma qoʻyish”ni bosing, ekranda yozilgan vaqtni jadvalga yozing. Keyin shartda aytilganidek ilovani yoping. Eslatma kelganda haqiqiy kelish vaqtini yozing; uni bildirishnomaning oʻzida ham koʻrish mumkin.

“Ilovani yopish” = soʻnggi ilovalar roʻyxatidan Vaqtida’ni yuqoriga surib tashlash.

| # | Sozlama | Nima qilinadi | Kutilgan natija |
| --- | --- | --- | --- |
| 1 | 2 daqiqa, exactAllowWhileIdle | Ilova ochiq qoladi | Ikkala eslatma vaqtida keladi |
| 2 | 5 daqiqa, exactAllowWhileIdle | Ilovani yoping, ekranni oʻchiring | Ikkalasi vaqtida |
| 3 | 60 daqiqa, exactAllowWhileIdle | Ilovani yoping, telefonni zaryadsiz stolga qoʻying, tegmang | Ikkalasi vaqtida (telefon “chuqur uyqu”ga kiradi) |
| 4 | **120 daqiqa**, exactAllowWhileIdle | 3-sinovdek | **Asosiy sinov**: ≤ 1 daqiqa kechikish |
| 5 | 15 daqiqa, exactAllowWhileIdle | Qoʻygach telefonni **oʻchirib yoqing**, ilovani ochmang | Eslatma baribir keladi |
| 6 | 5 daqiqa, istalgan rejim | Ilovani yoping. Birinchi eslatmada **Chiqdim**ni bosing | “Chiqdim belgilandi…” xabari chiqadi, “Hozir chiqing” **kelmaydi** |
| 7 | 5 daqiqa, istalgan rejim | Ilovani yoping. Birinchi eslatmada **Keyingi avtobus**ni bosing | “Keyingi avtobus: eslatma HH:MM ga koʻchirildi” chiqadi va oʻsha vaqtda yangi eslatma keladi |
| 8 | 60 daqiqa, **alarmClock** | 3-sinovdek | 3-sinov kechikkan boʻlsa, bu rejim yordam beradimi? (status satrida budilnik belgisi chiqadi) |
| 9 | 5 daqiqa, exactAllowWhileIdle | Avval tizim sozlamalarida *Aniq vaqtli signal*ni oʻchiring | Ekranda “oddiy rejimda qoʻyildi” ogohlantirishi; eslatma necha daqiqa kechikkanini yozing |
| 10 | 15 daqiqa, exactAllowWhileIdle | Qoʻygach, yangi APK ni ustidan oʻrnating (ilova yangilanishi) | Eslatma oʻchib ketmaydi |

Kompyuterda `adb` boʻlsa, 3-sinovni tezlashtirish mumkin: telefon ekranini oʻchirib, quyidagini bering.

```bash
adb shell dumpsys deviceidle force-idle
```

## Eslatma kechiksa yoki kelmasa

1. Diagnostika ekranida **Hisobotni ulashish**ni bosing va hisobotni Telegram’da yuboring: unda telefon, ruxsatlar, kutilayotgan eslatmalar va jurnal boʻladi.
2. Keyin batareya cheklovini olib tashlab, oʻsha sinovni takrorlang. “Ilova sozlamalarini ochish” ilovaning tizim sahifasini ochadi. Menyu nomlari telefonga qarab farq qiladi:
   - **Xiaomi:** Avtomatik ishga tushirish → yoqish; Batareya tejash → Cheklovsiz.
   - **Samsung:** Batareya → Cheklanmagan; Sozlamalar → Batareya → “Foydalanilmayotgan ilovalarni uyqu rejimiga oʻtkazish” roʻyxatidan chiqarish.
   - **Tecno / Infinix:** Phone Master (yoki Batareya) → Ilovalarni avtomatik boshqarish → Vaqtida uchun oʻchirish; Avtomatik ishga tushirish → yoqish.
3. Cheklovsiz ishlasa, qaysi sozlama yordam berganini yozing: bu 5-bosqichdagi “batareya boʻyicha koʻrsatma” ekranining matni boʻladi.

## Natijalar

Har telefon uchun bitta jadval toʻldiriladi. Farq = kelgan − kutilgan.

**Telefon:** ______ · **Android:** ______ · **Sana:** ______

| # | Qoʻyilgan vaqt | Kutilgan | Kelgan (1-eslatma) | Kelgan (2-eslatma) | Farq | Izoh |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | | | | | | |
| 2 | | | | | | |
| 3 | | | | | | |
| 4 | | | | | | |
| 5 | | | | | | |
| 6 | | | | — | | |
| 7 | | | | | | |
| 8 | | | | | | |
| 9 | | | | | | |
| 10 | | | | | | |

## Natijadan keyin qaror

Natijalarga qarab `docs/PLAN.md` jurnaliga quyidagilar yoziladi:

- **Rejim:** exactAllowWhileIdle yetarli boʻlsa, shu qoladi. Biror telefonda faqat alarmClock ishlasa, haqiqiy eslatmalar alarmClock’da qoʻyiladi (status satridagi budilnik belgisi shu ishonchlilikning narxi).
- **WorkManager kerakmi:** qayta yuklashdan va yangilanishdan keyin eslatmalar saqlansa, kerak emas. Saqlanmasa, ularni har kuni qayta qoʻyib turadigan fon vazifasi qoʻshiladi.
- **Batareya koʻrsatmasi:** qaysi telefonda qaysi sozlama kerak boʻlgani.
