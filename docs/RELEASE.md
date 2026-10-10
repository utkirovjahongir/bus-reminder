# Reliz va pilot

7-bosqich uchun qoʻllanma: imzolash kaliti, versiya, APK yigʻish, pilot guruhi, foydalanuvchiga oʻrnatish yoʻriqnomasi, fikr soʻrovi va oʻlchovlar. Maxfiylik matni: `docs/PRIVACY.md`.

## 1. Imzolash kaliti (bir marta, oʻzingiz qilasiz)

Android ilovani faqat **oʻsha kalit** bilan imzolangan yangi APK bilan yangilaydi. Shuning uchun:

- kalit yoʻqolsa, pilot foydalanuvchilar ilovani oʻchirib (yoʻnalishlari bilan birga) qayta oʻrnatishi kerak boʻladi;
- kalit begona qoʻlga tushsa, u “yangilanish” niqobida boshqa ilova tarqata oladi.

Kalitni Claude yaratmaydi va parolni chatga yozmang.

1. Kalitni yarating (Git Bash). Papka repozitoriydan **tashqarida**:

   ```bash
   mkdir -p /c/Users/JeyKey/keys
   ```

   ```bash
   "/c/Users/JeyKey/AppData/Local/Programs/Android Studio/jbr/bin/keytool.exe" -genkeypair -v -keystore /c/Users/JeyKey/keys/vaqtida-release.jks -storetype PKCS12 -keyalg RSA -keysize 4096 -validity 10000 -alias vaqtida
   ```

   - Parol: kamida 16 belgi, parol menejeriga saqlang.
   - Ism: ismingiz; tashkilot: MChJ nomi; shahar: Toshkent; mamlakat kodi: `UZ`.
   - Kalit ~27 yil amal qiladi (10000 kun): Google Play kamida 2033-yilgacha talab qiladi.

2. `android/key.properties` faylini yarating (git-ignored, hech qachon commit qilinmaydi):

   ```properties
   storePassword=PAROL
   keyPassword=PAROL
   keyAlias=vaqtida
   storeFile=C:/Users/JeyKey/keys/vaqtida-release.jks
   ```

   PKCS12 kalitda ikkala parol bir xil. Yoʻlda `/` ishlating.

3. **Zaxira nusxa, kompyuterdan tashqarida ikki joyda:**
   - parol menejeri (Bitwarden, 1Password yoki KeePassXC): `.jks` fayl ilova sifatida, parol yonida;
   - shifrlangan fleshka yoki shifrlangan arxiv (7-Zip, AES-256, **boshqa** parol bilan) shaxsiy bulutda.

   Mumkin emas: git, Telegram (jumladan “Saqlangan xabarlar”), shifrlanmagan e-mail, `sfa-mobile` papkasi.

   Zaxirani tekshiring: nusxani vaqtinchalik papkaga tiklab, `keytool -list -v -keystore <nusxa>` bilan oching. SHA-256 pastdagi bilan bir xil boʻlsin.

4. Barmoq izini yozib qoʻying (bu ochiq maʼlumot, har bir APK ichida bor):

   ```bash
   "/c/Users/JeyKey/AppData/Local/Programs/Android Studio/jbr/bin/keytool.exe" -list -v -keystore /c/Users/JeyKey/keys/vaqtida-release.jks -alias vaqtida
   ```

   **SHA-256:** `kalit yaratilgach shu yerga yozing`

5. **Keyin, Google Play'ga chiqishda:** Play App Signing sozlanayotganda **shu kalitni** ilovaning imzolash kaliti sifatida yuklang (PEPK vositasi, “Use existing app signing key from Java keystore”), Play'ga yuklash uchun esa alohida upload kalit yarating. Aks holda Play'dagi ilova boshqa imzo bilan chiqadi va pilot foydalanuvchilar uni oʻchirib qayta oʻrnatishi kerak boʻladi.

`key.properties` boʻlmasa, release build debug kalit bilan imzolanadi va yigʻishda shunday ogohlantiradi: `Vaqtida: no android/key.properties, so this release build is signed with the debug key`. Bunday APK faqat oʻz telefoningizdagi sinov uchun, pilotga emas.

## 2. Versiya

`pubspec.yaml` dagi `version: 0.1.0+1` = `versionName+versionCode`.

- **`+N` (versionCode):** kimgadir berilgan har bir APK oldingisidan bittaga katta. Hech qachon takrorlanmaydi va kamaymaydi: Android kichik raqamli APK ni katta raqamlisining ustiga oʻrnatmaydi.
- **`0.MINOR.PATCH` (versionName):** pilot davri `0.x`. MINOR: yangi imkoniyatlar toʻplami; PATCH: faqat tuzatishlar. `1.0.0` = Google Play'dagi birinchi reliz.
- **Bitta shakl:** pilotga doim bitta universal ARM APK (`app-release.apk`) beriladi. `--split-per-abi` APK lar bilan aralashtirmang: Flutter ularning versionCode iga 1000 yoki 2000 qoʻshadi, shundan keyin universal APK “eskiroq” boʻlib qoladi va ustidan oʻrnatilmaydi.
- Har relizdan keyin git tegi: `git tag v0.1.0+1`. Pastdagi “Relizlar” jadvaliga qator qoʻshing.

## 3. Reliz yigʻish (har safar)

1. `pubspec.yaml` da versiyani oshiring (2-boʻlim).
2. Tekshirish va yigʻish:

   ```bash
   export PATH="/c/Users/JeyKey/dev/flutter/bin:$PATH"
   ```

   ```bash
   dart run build_runner build
   ```

   ```bash
   flutter analyze
   ```

   ```bash
   flutter test
   ```

   ```bash
   flutter build apk --release --target-platform android-arm,android-arm64 --dart-define-from-file=secrets.json
   ```

   Natija: `build/app/outputs/flutter-apk/app-release.apk` (2026-10-11 da xarita bilan 40 MB; Android 8.0 va yangi, ARM telefonlar). `secrets.json` (git-ignored, namunasi `secrets.example.json`) Yandex MapKit kalitini beradi; usiz build xaritasiz chiqadi va bekat faqat qidiruvdan tanlanadi. Kalitni hech qayerga yozmang va commit qilmang.

   Chiqishda “signed with the debug key” yozuvi boʻlsa, **toʻxtang**: `key.properties` topilmadi.

3. Imzoni tekshiring: SHA-256 1-boʻlimdagi bilan bir xil boʻlishi kerak.

   ```bash
   "/c/Users/JeyKey/AppData/Local/Programs/Android Studio/jbr/bin/java.exe" -jar /c/Users/JeyKey/AppData/Local/Android/Sdk/build-tools/36.0.0/lib/apksigner.jar verify --print-certs build/app/outputs/flutter-apk/app-release.apk
   ```

4. Faylni qayta nomlang: `Vaqtida-0.1.0-1.apk`.
5. Bitta telefonda **eski versiya ustidan** oʻrnating (oʻchirmasdan): yoʻnalishlar joyida, Diagnostika'da rejalashtirilgan eslatmalar bor.
6. **Faqat birinchi relizda:** sinov telefonlaridagi debug kalitli sinov versiyasini avval oʻchiring, aks holda “Ilova oʻrnatilmadi” chiqadi.
7. Git tegi va “Relizlar” jadvali.

## 4. Pilot: tarqatish

- **Kimlar:** har kuni belgilangan vaqtda avtobusga chiqadigan 5–20 kishi (ish, oʻqish). Oʻrnatishdan oldin bekati va avtobusini soʻrang: shu bekatlar birinchi boʻlib joyida tekshiriladi (6-bosqich).
- **Qayerda:** yopiq Telegram guruh. Qadab qoʻyilgan xabarda: oxirgi APK, 5-boʻlimdagi yoʻriqnoma, soʻrovnoma havolasi, `docs/PRIVACY.md` matni.
- **Yangi versiya:** APK va 2–3 qator “Nima yangi”, hamda “eskisini oʻchirmang, ustidan oʻrnating”.
- **Telefonlar:** har bir ishtirokchining telefon rusumini yozib boring (Diagnostika hisobotida bor). Xiaomi va Tecno/Infinix koʻproq boʻlsa yaxshi: eslatmani eng koʻp ular toʻxtatadi.
- **Google developer verification:** 2026-yil 30-sentyabrdan Braziliya, Indoneziya, Singapur va Tailandda sertifikatlangan telefonlarga faqat roʻyxatdan oʻtgan dasturchining ilovasi oddiy yoʻl bilan oʻrnatiladi; 2027-yilda bu butun dunyoga tarqaladi. Oʻzbekistonda hozircha yoʻq. 2027-yilgacha Android Developer Console'da roʻyxatdan oʻting (bepul “limited distribution” hisobi 20 tagacha qurilmaga ruxsat beradi, pilotga yetadi) yoki MChJ ning Play Console hisobi orqali. Oxirgi holat: developer.android.com/developer-verification.

## 5. Oʻrnatish yoʻriqnomasi (Telegram'ga nusxa koʻchirish uchun)

> **Vaqtida'ni oʻrnatish** (Android 8 va yangi)
>
> 1. Shu yerdagi `Vaqtida-….apk` faylini bosing, yuklanib boʻlgach yana bosing.
> 2. Telefon “nomaʼlum manbadan oʻrnatish” haqida soʻrasa: **Sozlamalar** → Telegram uchun **Ruxsat berish** → orqaga qayting.
> 3. **Oʻrnatish**ni bosing.
>    - Google Play Protect ogohlantirsa: **Batafsil** → **Baribir oʻrnatish**.
>    - Xiaomi, Redmi, POCO: xavfsizlik tekshiruvi oynasi chiqsa, kuting va **Baribir oʻrnatish**ni bosing.
> 4. Vaqtida'ni oching va **Roʻyxatdan oʻtmasdan boshlash**ni bosing (telefon raqami shart emas). Keyingi ekranda ikkala ruxsatni bering: **Bildirishnomalar** va **Aniq vaqtli signal** (telefon sozlamalarida “Signallar va eslatmalar” deb yozilgan boʻlishi mumkin), soʻng **Boshlash**.
> 5. Telefoningiz batareyani tejash uchun ilovalarni toʻxtatsa (Xiaomi, Tecno, Infinix, Samsung va boshqalar), ilova oʻzi koʻrsatma ochadi. Undagi qadamlarni bajaring va **Sinab koʻrish**ni bosing: bir daqiqada sinov eslatmasi kelishi kerak.
> 6. **Yoʻnalish qoʻshish**: bekat, avtobus, bekatgacha yurish vaqti va avtobus vaqti.
>
> **Yangilash:** yangi faylni xuddi shunday oʻrnating. Eskisini **oʻchirmang**: yoʻnalishlaringiz saqlanib qoladi.
>
> **Eslatma kelmasa yoki kechiksa:** Sozlamalar → Ilova haqida → Diagnostika → **Hisobotni ulashish** → shu guruhga yuboring va bir gap bilan yozing: qaysi yoʻnalish, eslatmani qachon kutgandingiz.

## 6. Fikr soʻrovi va oʻlchovlar

Soʻrovnomani (Google Forms yoki Telegram soʻrovnomalari) oʻzingiz yaratasiz; savollar:

**1-kun** (birinchi yoʻnalishdan keyin)

1. Telefon rusumi.
2. Birinchi yoʻnalishni saqlash qancha vaqt oldi? (1 daqiqadan kam / 1–3 daqiqa / 3 daqiqadan koʻp)
3. Nimada qiynaldingiz? (erkin javob)

**7-kun va 14-kun**

4. Shu hafta eslatmalar: hammasi oʻz vaqtida / 1–2 marta kelmadi yoki kechikdi / koʻp marta.
5. Ilovaga qarab uydan chiqdingizmi? (har kuni / baʼzan / yoʻq)
6. Avtobus siz kiritgan vaqtga nisbatan qachon keldi? (odatda shu vaqtda / ±5 daqiqa / undan koʻp farq)
7. Doʻstingizga tavsiya qilasizmi? (0–10)
8. Nima yetishmayapti? (erkin javob)

Oʻlchovlar (`docs/SPEC.md` §8):

| Oʻlchov | Maqsad | Qanday hisoblanadi |
| --- | --- | --- |
| Ishonchlilik | ≥ 95 % eslatma oʻz vaqtida | Kelmagan yoki kechikkan eslatmalar (Diagnostika hisobotlari va 4-savol) ÷ kutilgan eslatmalar (faol yoʻnalishlar × sayohat kunlari) |
| Foydalilik | 14 kundan keyin ≥ 60 % da faol yoʻnalish bor | 14-kuni Diagnostika hisoboti: rejalashtirilgan eslatmalar soni > 0 |
| Sozlash | birinchi yoʻnalish < 1 daqiqa | 2-savol; 2–3 kishining oʻrnatishini yonida turib kuzating |
| Maʼlumot | “Avtobus oʻtdi” bosishlari | Hisobotdagi `taps.csv`: `bus_passed` qatorlarida `at − scheduled_bus_at` |

Har bir kelmagan eslatmaga hisobot soʻrang: telefon rusumi, ruxsatlar va jurnal sababini koʻrsatadi.

## 7. Relizlar

| Versiya | Sana | Nima | Kimga |
| --- | --- | --- | --- |
| 0.1.0+1 | — | Birinchi pilot: telefon sinovlari (`docs/TEST-CHECKLIST.md`) oʻtgach | — |
