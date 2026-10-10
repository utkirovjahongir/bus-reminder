# Avtobus eslatma ilovasi — MVP rejasi

2026-yil 9-oktabr · Jahongir O'tkurov

Asl jonli hujjat: https://claude.ai/code/artifact/956eb29a-2ebc-4c57-beb3-513a190e94cb
Dizayn konsepsiyasi (8 ekran): https://claude.ai/artifact/YE6UEs9E6hLEiLCDhzTcoe

## Maqsad va muammo

Ilova yo'lovchiga uydan qachon chiqish kerakligini aytadi, shunda u bekatda kutmaydi va avtobusni o'tkazib yubormaydi. Toshkentda tirbandlik paytida ayrim hududlarda avtobus kutish 35–40 daqiqagacha cho'ziladi ([Anhor.uz](https://anhor.uz/uzl/news/toshkentda-240-ta-avtobus/)).

Mavjud ilovalar (Yandex, 2GIS, ATTO) avtobus qayerdaligini ko'rsatadi, lekin foydalanuvchi o'zi tekshirib turishi kerak. Bizning farq: ilova yurish vaqtini hisobga olib, "chiqish vaqti keldi" deb o'zi eslatadi.

- **Asosiy foydalanuvchi:** har kuni bir xil yo'nalishda avtobusda ishga yoki o'qishga qatnaydigan odam.
- **Birinchi shahar:** Toshkent (169 yo'nalish, 1927 avtobus).

## MVP doirasi

MVP bitta vazifani yaxshi bajaradi: saqlangan yo'nalish bo'yicha "chiqish vaqti" eslatmasi. Jonli GPS ma'lumoti hali yo'q, shuning uchun MVP jadval asosida ishlaydi.

| Kiradi (MVP) | Kirmaydi (keyinroq) |
| --- | --- |
| Bekat va avtobus raqamini tanlash | Jonli avtobus joylashuvi (ma'lumot kelgach) |
| Yo'nalishni saqlash (masalan, "Uy → Ish") | Marshrut qurish, ko'chib o'tishlar |
| Vaqt va takrorlash: bir martalik (sana), har kuni, ish kunlari yoki tanlangan kunlar | Metro, marshrutka |
| Uydan bekatgacha yurish vaqtini foydalanuvchi o'zi kiritadi | Toshkentdan boshqa shaharlar |
| "Chiqish vaqti" push-eslatmasi | To'lov, obuna |
| Avtobus o'tganini belgilash tugmasi (ma'lumot yig'ish) | Ijtimoiy funksiyalar |
| O'zbek va rus tillari | iOS (Android'dan keyin) |

## Foydalanuvchi oqimi va ekranlar

Birinchi sozlash 1 daqiqadan oshmasligi kerak; keyin ilova har kuni o'zi ishlaydi.

1. **Kirish** — telefon raqami orqali (yoki ro'yxatdan o'tmasdan, faqat qurilmada).
2. **Ruxsatlar** — bildirishnomalar, aniq vaqtli signal; joylashuv ixtiyoriy.
3. **Yo'nalish qo'shish** — nom ("Uy → Ish"), bekat (xaritadan yoki qidiruvdan), avtobus raqami.
4. **Yurish vaqti** — bekatgacha necha daqiqa, bekatda zaxira, eslatma necha daqiqa oldin.
5. **Vaqt va takrorlash** — qaysi avtobusga chiqaman yoki qachon yetib borishim kerak; takrorlash: bir martalik (sana tanlanadi, safardan keyin yo'nalish arxivga tushadi), har kuni, ish kunlari yoki tanlangan kunlar.
6. **Bosh ekran** — saqlangan yo'nalishlar, eng yaqinida katta "N daqiqadan keyin chiqing".
7. **Eslatma** — "10 daqiqadan keyin chiqing: 51-avtobus Novza bekatida 08:20 da bo'ladi", keyin "Hozir chiqing".
8. **Sozlamalar** — til, standart zaxira va eslatma vaqti, ovoz, ikkinchi eslatma, arxiv.

## Hisoblash mantig'i

```
T_chiqish = T_avtobus − T_yurish − T_zaxira
T_eslatma = T_chiqish − 10 daqiqa (sozlanadi)
```

- **T avtobus** — avtobusning bekatga kelish vaqti. MVP'da foydalanuvchi kiritadi, keyin jonli GPS'dan.
- **T yurish** — bekatgacha piyoda yurish vaqti; MVP'da foydalanuvchi o'zi kiritadi (masalan, 7 daqiqa), avtomatik hisoblash keyin talabga qarab qo'shiladi.
- **T zaxira** — bekatda kutish uchun zaxira, masalan 2 daqiqa (foydalanuvchi o'zgartiradi).

**Misol:** avtobus 08:20 da keladi, yurish 7 daqiqa, zaxira 2 daqiqa. Chiqish vaqti 08:11, eslatma 08:01 da keladi.

**Agar chiqish vaqti allaqachon o'tgan bo'lsa:** ilova keyingi avtobusni taklif qiladi.

## Ma'lumot manbalari

MVP jonli GPS'siz ishga tushadi; jonli ma'lumot ATTO yoki vazirlik javobiga bog'liq.

| Ma'lumot | MVP manbasi | Keyingi manba | Holati |
| --- | --- | --- | --- |
| Bekatlar va yo'nalishlar | Qo'lda yig'ilgan ro'yxat (Toshkent, avval 10–20 mashhur yo'nalish) | Rasmiy ma'lumot (ATTO, Toshshahartransxizmat) | Yig'ish kerak |
| Avtobus jadvali / interval | Foydalanuvchi kiritadi | Jonli GPS | Ochiq savol |
| Avtobusning jonli joylashuvi | Yo'q | ATTO / vazirlik orqali | Murojaat yuborildi |
| Piyoda yurish vaqti | Foydalanuvchi kiritadi | Xarita API (pullik) | — |
| Foydalanuvchi joylashuvi | Telefon GPS (ixtiyoriy) | — | Tayyor |

Yandex Masstransit API tashqi foydalanuvchilar uchun yopiq ([GitHub](https://github.com/OwlSoul/YandexTransportProxy)). Uni skreyping qilish ishlatilmaydi: barqaror emas va shartlarga zid bo'lishi mumkin.

Yandex MapKit: bepul litsenziya 25 ming MAU gacha, faqat xarita ko'rsatish. Piyoda marshrut Full/Advanced litsenziyada, so'rovlar bo'yicha pullik ([narxlar](https://yandex.com/maps-api/products/mapkit)). Shuning uchun MVP'da MapKit faqat xarita va bekat tanlash uchun.

## Texnologiyalar

| Qism | Tanlov | Nega |
| --- | --- | --- |
| Mobil ilova | Flutter (avval Android) | SFA loyihasidagi stek bilan bir xil |
| Holat va navigatsiya | Riverpod, go_router | SFA bilan bir xil |
| Lokal ma'lumot | drift | Yo'nalishlar, bekatlar, tarix |
| Xarita | yandex_maps_mapkit_lite, faqat xarita | Bepul litsenziya doirasida |
| Eslatma | Lokal bildirishnoma + aniq vaqtli alarm | Serversiz, internetsiz ham o'z vaqtida |
| Backend | MVP'da shart emas; keyin Firebase | "Avtobus o'tdi" ma'lumotini yig'ish kerak bo'lganda |

## Bosqichlar

1. **Tayyorgarlik** — bekatlar ro'yxati, ekran eskizlari, xarita tanlash. O'tish sharti: bekatlar tayyor.
2. **MVP (Android)** — yo'nalish saqlash, yurish vaqti, chiqish eslatmasi. O'tish sharti: eslatma aniq ishlaydi.
3. **Pilot sinov** — 20–50 tanish yo'lovchi, eslatma aniqligi, fikr yig'ish. O'tish sharti: ma'lumotga ruxsat.
4. **Jonli ma'lumot** — ATTO/vazirlik bilan, jonli kelish vaqti, iOS versiyasi.

## Pul topish

Boshida bepul. Pullik funksiyalar faqat funksionallik yetarli bo'lib, auditoriya yig'ilgandan keyin (masalan, freemium: jonli GPS asosidagi aniq eslatma va ko'p yo'nalish obuna orqali, to'lov Click/Payme).

## Xavflar

| Xavf | Ta'siri | Yechim |
| --- | --- | --- |
| Jonli GPS ma'lumoti berilmaydi | Eslatma noaniq | Jadval + "avtobus o'tdi" belgilari; muzokarani davom ettirish |
| Toshkent avtobuslarining aniq jadvali yo'q | MVP asosi kuchsiz | Foydalanuvchi o'z tajribasidan kiritadi |
| Android fonda ilovani to'xtatadi | Eslatma kelmaydi | Aniq vaqtli alarm ruxsati, batareya sozlamalari bo'yicha ko'rsatma |
| Ish joyidagi shartnoma (intellektual mulk) | Huquqiy muammo | Shartnomani tekshirish; faqat shaxsiy kompyuterda, ishdan tashqari |

## Ochiq savollar

- [ ] Toshkentning qaysi 10–20 yo'nalishidan boshlaymiz?
- [x] Ilova nomi: **Vaqtida** (2026-10-09). Bundle id `uz.twivdev.vaqtida`
- [ ] "Yetib borishim kerak" rejimi uchun avtobusda yurish vaqti qayerdan olinadi?
- [ ] Ma'lumot so'rovlari va shartnomalarni mavjud MChJ nomidan rasmiylashtirish
- [ ] ATTO va vazirlik javobini kuzatish
