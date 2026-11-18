# PLAN

Running task list. Update status and the journal as tasks start and finish.
Status: `[ ]` todo · `[~]` in progress · `[x]` done · `[?]` waits on Jahongir.
Behaviour rules live in `docs/SPEC.md` (§ numbers below point there).

**Why this order.** The product is worthless if the reminder doesn't fire on a Xiaomi with the app swiped away. So: pure logic first (cheap to get right), then prove notifications on real phones **before** building screens, then storage, screens, release. The stops list is a parallel track, not a gate: free-text stops let the pilot start before the list is complete.

## Phase 0 — Decisions before code

- [x] App name: **Vaqtida** (same in uz and ru)
- [x] applicationId **`uz.twivdev.vaqtida`** (org `uz.twivdev`, Dart package `vaqtida`). Permanent once published
- [x] "Keyingi avtobus": an optional per-route interval ("Avtobus har N daqiqada", default 15); the button moves only this trip's reminders by N (SPEC §3)
- [x] Stops source: OpenStreetMap seed + field check + free-text fallback (Phase 6); attribution per SPEC §7. Yandex stop and route data only through an official agreement later (the Masstransit API is closed; never scrape). The map display stays Yandex MapKit, last task of Phase 5
- [x] This computer is Jahongir's personal machine (the IP-risk mitigation in MVP-REJA holds)

Settled in this review (don't reopen unless Jahongir does):

- minSdk **26** (yandex_maps_mapkit_lite; sfa-mobile uses 26 too), not 24. targetSdk is Flutter's default.
- `SCHEDULE_EXACT_ALARM` (user grants it), not `USE_EXACT_ALARM`: Play allows that one only for alarm-clock and calendar apps.
- Kirish keeps the phone field (Jahongir, 2026-10-10): "+998" is fixed and always shown, the user types the 9 digits ("90 123 45 67"), a pasted +998 number loses its prefix. No backend, so no SMS code: the number stays on the phone (`settings.phone`, schema v2) and the screen says so. "Roʻyxatdan oʻtmasdan boshlash" stays. The "Avtobus oʻtganini ulashish" toggle waits for Firebase.
- "Ikkinchi eslatma" is one global setting, as designed; no per-route flag.
- Dark theme only.
- Settings live in drift (one store that the notification background isolate can also reach), not shared_preferences.
- Routes keep a copy of the stop name and bus number, so a stops-data update never breaks a saved route.
- The map is the last screen task. The wizard works with search alone: offline, and without an API key.
- Pilot gets a release APK through a Telegram group; Play Store comes after the pilot.

## Phase 1 — Project setup

- [x] `git init` first; `docs/murojaat/` confirmed ignored; first commit holds docs and design only
- [x] `flutter create --project-name vaqtida --org uz.twivdev --platforms android .`; `.gitignore` merged (generated code and l10n output ignored, as in sfa-mobile)
- [x] Android Gradle: minSdk 26, Java 17, core library desugaring, compileSdk ≥ 36; dark window and launch background (no white flash)
- [x] Manifest: `POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`, `RECEIVE_BOOT_COMPLETED`, `VIBRATE`; the plugin's scheduled-notification, boot and action receivers. `INTERNET` moved to Phase 5 with the map: nothing else needs the network
- [x] Packages via `flutter pub add`: flutter_riverpod, go_router, drift, drift_flutter, flutter_local_notifications, timezone, clock, permission_handler, device_info_plus, package_info_plus, share_plus, intl, flutter_localizations, flutter_svg (the design's line icons, drawn from the same SVG paths); dev: build_runner, drift_dev, flutter_lints. Added with their phase: yandex_maps_mapkit_lite (5), workmanager (only if Phase 3 asks for it), flutter_launcher_icons and flutter_native_splash (7)
- [x] `analysis_options.yaml`: same rule set as sfa-mobile, written fresh; `dart format` at the default width, as in sfa-mobile
- [x] Folders: `lib/core/` (di/providers.dart, theme, time, router, l10n, settings, widgets) and `lib/features/<screen>/`. `lib/domain/`, `lib/data/`, `lib/notifications/` start with Phases 2–4
- [x] Theme from DESIGN.md tokens, no seed colour; `alert` token added for errors. Static cuts of Unbounded 500/700/800 and Golos Text 400/500/600/700, subset to Latin + Cyrillic (596 KB total), OFL licences on the licences page. **Golos Text had no ʻ (U+02BB)**: the cut maps it to Golos's own ‘ (`tool/fonts/make_fonts.py`). Tabular figures for times
- [x] l10n: `app_uz.arb` template + `app_ru.arb`, `generate: true`; Russian plurals; own date formatter for both languages (SPEC §9)
- [x] go_router skeleton: onboarding → 3-tab shell → wizard; redirect on `onboardingDone` (in memory until Phase 4)
- [~] **Done when:** `flutter analyze` is clean ✓, `flutter test` passes ✓ (6 tests), and the empty themed app opens on a phone from a release APK (waiting for a phone)

## Phase 2 — Core logic (pure Dart, fully unit-tested)

- [x] Models (`lib/domain/model/`): `BusRoute` (Flutter owns `Route`), `RouteLimits`, `Recurrence` (sealed: `Once`, `Daily`, `Weekdays`, `Custom`), `Occurrence`, `OccurrenceOverride`; `validateRoute` → `RouteProblem`s for the wizard. Settings stay in `lib/core/settings` until Phase 4; the planner reads `ReminderSettings`
- [x] Time (`lib/domain/time/`): `LocalDate` and `Tashkent` (fixed +05:00); `now` is always a parameter
- [x] `ReminderPlanner.plan` → sorted `PlannedNotification`s + `toArchive` (SPEC §3)
- [x] `resolveHomeState` → `NoActiveRoutes` / `NothingAhead` / `HeroTrip` with `Upcoming`, `TodayLater`, `LaterDay`, `LeaveNow`, `Late`, `OnTheWay`; `greetingAt` (SPEC §6)
- [x] `markLeft` (Chiqdim) and `nextBus` (Keyingi avtobus) build the trip override
- [x] `ArrivalSource` + `BusTimes` + `UserEnteredArrivalSource`, resolved before planning
- [x] `NotificationIds` and `NotificationPayload` (SPEC §4)
- [x] Tests: 88 in all, every listed case included; `lib/domain` coverage 97.8 %. A purity test keeps Flutter imports and `DateTime.now()` out of `lib/domain`. Two deliberately broken rules were each caught by their test
- [x] **Done when:** every example in SPEC §3 and §6 is a passing test.

## Phase 3 — Notification spike on real phones (gate)

Prove delivery before any screen. The lab screen stays and grows into Diagnostika (Phase 5); release APK.

- [x] `NotificationGateway` (`lib/notifications/`), plugin-free types; `LocalNotificationsGateway` on flutter_local_notifications falls back to inexact when exact alarms are not allowed; `FakeGateway` in tests
- [x] Channels (remind / leave_now, each with a silent twin, and service), monochrome `ic_stat_vaqtida`, `res/raw/keep.xml`; checked that the release APK keeps the icon
- [x] Reminder text and buttons from SPEC §4 in uz and ru (`reminder_content.dart`), tested against the design 04 wording
- [x] Notification lab (Settings → Bildirishnoma sinovi): permissions, phone, test trip in 1–120 min in any of the three modes, pending list, event log, "Hisobotni ulashish" for Telegram. Test trips use ids 100–899 and their own payload
- [x] Background handler (`onBackgroundNotificationResponse`): Chiqdim drops "Hozir chiqing", Keyingi avtobus moves the trip 15 min; both post a confirmation, so the result shows with the app closed. Event log shared through a file
- [x] `docs/TEST-CHECKLIST.md` (Uzbek): 10 tests, results table, battery settings per maker
- [x] Emulator run (Android 17, 2026-10-11): exact alarms set with `window=0`; a reminder arrives on the minute with the app killed; Chiqdim and Keyingi avtobus work from the notification; alarms survive an app update and a reboot without opening the app; times stay Tashkent when the phone is in another time zone
- [ ] Run the checklist on a Xiaomi/Redmi/POCO, a Samsung and a Tecno/Infinix (waiting for the phones): battery killers exist only on real phones
- [ ] Decide the schedule mode and whether a WorkManager daily top-up is needed; write the result in the journal
- **Done when:** on all three phones a reminder set 2 hours ahead arrives within a minute, with the app swiped away and after a reboot.

## Phase 4 — Storage and scheduler

- [x] drift schema v1 (`lib/data/db/`): `routes`, `stops`, `occurrence_overrides` (cascade on route delete), `taps` (outlive routes), `settings` (one row). Dates stored as ISO text. `build.yaml` wires `dart run drift_dev make-migrations`; `drift_schemas/app/drift_schema_v1.json` is the first dump (migration tests and steps are generated from the second version on)
- [x] `AppDatabase.open()` with `shareAcrossIsolates`; the background isolate opens the same database
- [x] Stops seeding by `dataVersion`; `assets/stops_tashkent.json` is an empty version 0 until Phase 6
- [x] Repositories: routes (save/pause/archive/restore/delete), overrides, taps (+ CSV), stops (search: Latin/Cyrillic/apostrophe folding, word-prefix), settings (language fixed from the phone on first run)
- [x] `ReminderScheduler.reconcile` (SPEC §5) and `TripService` (Chiqdim, Keyingi avtobus, Avtobus oʻtdi). Triggers wired: app start, resume, settings changes, notification buttons. Route create/edit/delete/pause call it from the Phase 5 controllers
- [x] `PermissionService` + `PhoneMaker` (Home banner priority, battery guide per maker)
- [x] `AppServices` builds the object graph once per isolate; Riverpod providers expose it; tests run the real graph on an in-memory database
- [x] **Done when:** scheduler tests with the fake gateway pass (idempotent, concurrent, settings changes, permission grant, archive) and data survives closing and reopening the database file. 153 tests.

## Phase 5 — Screens

Match `design/screens/`. Screens marked *new* have no design yet: build them from DESIGN.md tokens and show screenshots before moving on.

- [x] Shared widgets: primary, secondary and text-link buttons, chip, section label, surface card, step bar, status pill, icon tile, −/+ stepper, switch, bus badge, wizard top bar, dashed box, wheel time picker
- [x] 01 Kirish: icons, promise, 3 steps, phone with fixed +998, "Davom etish" / "Roʻyxatdan oʻtmasdan boshlash", uz/ru switch (saved, renames the notification channels). A scrolling list, so nothing is out of reach on small phones
- [x] 02 Ruxsatlar: notifications and exact alarm, granted pill or highlighted card with its button; refreshed on resume; "Keyinroq" when something is missing. Also opens later (Home banner). Location card arrives with the map
- [x] *new* Battery guide: per-maker steps (Xiaomi, Samsung, Tecno/Infinix/itel, Huawei/Honor, Oppo/Realme/Vivo), "Sozlamalarni ochish", a one-minute test reminder; shown after Ruxsatlar only when the maker needs it and the app is not exempt
- [x] 03 Bosh ekran: date and greeting (no avatar), one permission banner (notifications → exact → battery, the last dismissable), hero in every SPEC §6 state (`signal`; `alert` when late with "Keyingi avtobus"; `tile` on the way), facts row, "Avtobus oʻtdi" / "Chiqdim", other routes with their next leave, FAB. Live from drift streams plus a minute-boundary tick, refreshed on resume
- [x] *new* Empty Home (no routes) and "nothing ahead"
- [x] 05 Bekat va avtobus: name (empty → "Novza · 51"), offline stop search with direction and OSM credit, bus chips + "Boshqa", "Roʻyxatda yoʻq" free text (the only way until Phase 6 fills the stops). The map box waits for the Yandex key
- [x] 06 Yurish vaqti: big walk stepper, buffer and lead steppers, live Eslatma → Chiqish → Avtobus preview
- [x] 07 Vaqt va takrorlash: mode pills, 7-day date strip, weekday chips (a tap switches to custom), our wheel time picker, "Yetib borishim kerak" shown disabled ("tez orada"), "Avtobus har N daqiqada" (Bilmayman = 15), dashed summary including what happens today. The bus time starts empty: Saqlash waits for it
- [x] Edit route: same wizard, prefilled, at `/routes/:id/edit`; delete (long-press, confirmation sheet) and pause (switch) in the Yoʻnalishlar tab; each reconciles
- [x] *new* Yoʻnalishlar tab: every route, reminders switch, tap to edit, long-press to delete
- [x] 08 Sozlamalar (design 08): language segment (reconciles, renames channels), defaults in a stepper sheet, sound and second-reminder switches (reconcile), archive with count; plus "Ruxsatlar va batareya" and "Ilova haqida". Archive screen: restore for one of the next 7 days, long-press to delete. About: version, phone, OSM and font credits, licences
- [x] *new* Diagnostika = the notification lab, reached from About: permissions, phone, test trips, pending list, event log (includes every reconcile), shared report with the last reconcile and taps as CSV
- [x] Map stop picker (SPEC §7): yandex_maps_mapkit_lite, display only, key from git-ignored `secrets.json`. The map fills step 1 (changed from design 05 at Jahongir's request): search floats on it, a picked stop (search or marker) flies into view, its buses and the route name sit in a bottom panel; day/night button (settings schema v3), locate button with optional location, Ruxsatlar location card. Without a key the wizard is search only. Checked on the emulator with the real key, 2026-10-11
- [ ] On a real phone: the map with mobile data, the locate button outdoors, the day map in sunlight
- **Done when:** the whole flow works on a phone in uz and ru, with widget tests for wizard validation and Home states on a fake clock.

## Phase 6 — Stops data

- [ ] Ask the pilot users which stop and bus they actually use; their routes are field-checked first (Jahongir)
- [x] Import from OpenStreetMap (ODbL, not scraping): `dart run tool/stops/import_osm.dart --version N` (downloads from Overpass, or `--input` a saved answer). Pairs each stop position with its platform, keeps unnamed ones out, writes Latin bus numbers and Uzbek ʻ/ʼ. 2026-10-10: 1977 stops, 1745 with buses, 61 bus numbers, 450 KB (dataVersion 1). Hand fixes in `tool/stops/overrides.json` survive re-imports
- [ ] Field-check the pilot routes: names (175 stops have no Uzbek name in OSM and show the Russian one; some Russian names are wrong, e.g. "Abdulla Qodiriy bogʻi" = "Мечеть"), side of the road, bus numbers. Fix in overrides.json, or better in OSM itself
- [x] OpenStreetMap attribution where the stops are shown (stop search, About; the map label comes with the map)
- [ ] Ask ATTO / Toshshahartransxizmat for the official stop list as part of the open requests

## Phase 7 — Release and pilot

Everything a pilot needs is written down in `docs/RELEASE.md` (Uzbek); the open items are Jahongir's.

- [x] App icon: adaptive (the bus of design 01, asphalt on `signal`), monochrome for themed icons; Flutter's PNGs removed. Splash: asphalt with the icon (Android 12+ system splash, a layer-list before it)
- [x] Release signing from `android/key.properties` (git-ignored), falling back to the debug key with a warning on stderr; checked with a throwaway key and `apksigner`
- [ ] Create the keystore and back it up in two places off this machine (Jahongir; RELEASE §1). If it is lost, pilot users must uninstall to update. On Play later, upload this key as the app signing key so pilot installs keep updating
- [x] Version scheme (RELEASE §2): `+N` grows with every APK given out; `0.x` during the pilot. The pilot always gets one ARM APK (`--target-platform android-arm,android-arm64`, 39 MB), never split APKs, whose versionCodes are offset by 1000s
- [ ] Test the signed release APK on the three Phase 3 phones
- [x] Pilot guide (RELEASE §4–5): who, the Telegram group, update rule, an install text to paste (unknown sources, Play Protect, Xiaomi scan, permissions, battery guide)
- [ ] Create the Telegram group and the feedback form (questions and metric formulas in RELEASE §6)
- [x] Privacy note `docs/PRIVACY.md` (uz, ru). The release APK had no INTERNET permission until the map (2026-10-11); now only MapKit uses the network
- [x] Android backup and phone-to-phone transfer leave out the plugin's list of scheduled reminders (SPEC §5): restored on a new phone it would hide that nothing is scheduled
- [ ] Register in the Android Developer Console before Google's developer verification reaches all countries (2027; live in four countries since 2026-09-30). The free limited-distribution account covers 20 devices

## Phase 8 — Crowd arrivals (SPEC §7 Route patterns, §10)

Jahongir's choice (2026-11-17): users' "Avtobus oʻtdi" taps, shared, tell everyone further down the same bus line when it comes. Example: someone boards 87 at Beruniy towards Qoraqamish 2/4, taps once, and people waiting further along that direction see "87 passed Beruniy 2 min ago, at your stop in ~9 min". Pilot users should cluster on 2–3 buses, or no chain ever forms.

- [x] A. Route patterns from OSM: the importer keeps each relation's ordered stops, `from`/`to`, segment metres and `duration`; coverage report; `--save` cache; `replacedIds`. Stops dataVersion 3 (2026-11-17): 1897 stops, 116 patterns for 60 bus numbers, 56 of them both ways, 104 with a trip duration. Only 16, 20, 52 and 84 have one direction. To check by hand: 93's relations have 11 km and 4.5 km gaps, and 2, 20, 30 and 32 call at a stop twice. 5 stop ids vanished with nothing in their place (Doʻstlik metro platforms, Janubiy vokzal, Ул. Баку): check the pilot users' stops
- [x] A. App: `RoutePattern`, schema v7 (`route_patterns`, `stop_aliases`, `routes.pattern_id`, `taps.pattern_id`), `PatternRepository`, wizard "Qaysi tomonga?", taps carry the pattern
- [x] B. Estimator in `lib/domain/live/`: travel model, factor learning, chains, ETA with σ, the fallback order, leave advice; simulation test and parameter sweep
- [x] B. Ride recording in Diagnostika (tap per stop), kept as taps with source `ride`, in the report's CSV
- [ ] B. Ride recording by GPS (foreground, with consent): the phone notes each stop it passes. Then ride 87 (or a pilot bus) end to end a few times and compare with the formula and OSM's `duration`
- [ ] A. Show Jahongir the "Qaysi tomonga?" chips (no design for them)
- [x] C. Seam: `CrowdFeed`, a local feed from the user's own taps ("usually"), `LiveArrivals` (in AppServices, not on Home yet)
- [?] C. Backend: where it runs (Firebase or a server in Uzbekistan, see Later), consent toggle "Avtobus oʻtganini ulashish", PRIVACY.md first, Home shows live estimates
- Sources: only our own data. Live data from Yandex, 2GIS or ATTO's apps is not used, not even to tune the formula

## Later (not MVP)

- "Yetib borishim kerak" mode (needs the ride duration)
- Skip one day ("Bugun kerak emas"); public-holiday calendar
- Play Store: an organisation account needs a D-U-N-S number, which takes weeks, so start it during the pilot; a new personal account must first run a closed test with testers for 14 days. Needs a 512 px icon, screenshots and the privacy note at a public URL
- Firebase, phone login, shared "Avtobus oʻtdi": phone numbers are personal data, and Uzbekistan's personal-data law requires citizens' data to be stored on servers in Uzbekistan. Check before choosing Firebase
- Live `ArrivalSource` (ATTO, Ministry)
- Location: nearby stops, automatic walking time
- iOS (needs a Mac)

## Waiting on outside answers

- Ministry of Transport: on 2026-10-09 info@mintrans.uz asked for the appeal to be re-sent signed; signed and electronic versions are in `docs/murojaat/` (git-ignored)
- Ministry of Transport, follow-up: the first appeal was forwarded to the Digital Transport Centre and closed without an answer, so a follow-up asking for a real answer went to the Ministry through murojaat.gov.uz on 2026-11-17. Answer due in about 15 days, at most a month. Number, status code and sent text: `docs/murojaat/Murojaatlar_jurnali.txt`
- ATTO: request text prepared for the atto.uz/uz/carriers form; phone 78 140 0808

## Journal

- 2026-10-09: project folder created from the planning session (plan, design, letters). No code yet.
- 2026-10-09: plan reviewed. Added `docs/SPEC.md` (behaviour rules), Phase 0 decisions, the notification spike as a gate, storage for per-trip overrides, screens missing from the design, the OpenStreetMap stops source, release and pilot tasks. Decided: name Vaqtida; "Keyingi avtobus" = per-route interval; development stays on this (personal) computer.
- 2026-10-10: Phase 0 closed (`uz.twivdev.vaqtida`, stops from OSM). Phase 1 built: project, Android setup, packages, theme, fonts, l10n, router skeleton. Found that Golos Text lacks ʻ; fixed in our font cut.
- 2026-10-10: Phase 2 done: domain layer and its tests. SPEC refined while coding: Chiqdim drops both reminders of the trip, Keyingi avtobus clears Chiqdim, the Home countdown runs across midnight, "Hozir chiqing" shows for at least a minute when the buffer is 0, a "nothing ahead" Home state.
- 2026-10-10: Phase 3 code done (112 tests): gateway, channels, reminder text, notification lab, background buttons, test checklist. The release APK is ready for the phone tests; the gate stays open until they pass.
- 2026-10-10: Phase 4 done (153 tests): drift storage, repositories, reconcile, trip actions from notifications in the background isolate, permission service. A fake gateway that dropped payloads made reconcile look non-idempotent; the real plugin returns them, the fake now does too.
- 2026-10-10: Phase 5 done except the map (waits for the Yandex key): every designed screen plus the empty Home, Yoʻnalishlar, archive, About and Diagnostika, in uz and ru. Kirish keeps the phone field with a fixed +998, stored on the phone only.
- 2026-10-10: Phase 6 import done (217 tests): 1977 stops from OpenStreetMap. Field checks wait for the pilot users' routes.
- 2026-10-10: Phase 7 groundwork: icon, splash, key.properties signing, `docs/RELEASE.md`, `docs/PRIVACY.md`. Found while writing the privacy note that Android backup would restore the plugin's list of scheduled reminders onto a new phone, where reconcile would trust it and schedule nothing; that file is now excluded. What remains is on Jahongir's side: phone tests, keystore, Yandex key, pilot group.
- 2026-10-11: whole app checked on an Android 17 emulator. Fixed: the notification button was dead once Android stopped showing its dialog (denied twice, or Android 12 and older): it now opens the app's notification settings and says why; "bekati bekati" in names that already end in "bekati" (Home, wizard, reminder text); a garbled `--:--` before the bus time is picked; search rows with no buses and no direction (70 OSM stops mapped twice, dropped at import; stops with buses sort first); "kochasi" and Cyrillic letters in Latin names (stops dataVersion 2, 1907 stops).
- 2026-10-11: the map (Phase 5's last task) with the Yandex MapKit key: our OSM stops as markers, the camera follows the chosen stop, buses in a bottom panel, day/night remembered (settings schema v3, real migration), optional location. MapKit adds a 20–30 MB library per ABI; release builds now keep only the requested ABIs and compress native libraries, so the pilot APK stays at 40 MB.
- 2026-10-11: map polish at Jahongir's request: stops are bus-stop signs (22 dp `tile` squares with the bus glyph) instead of rings; the user is design 05's dot instead of MapKit's arrow; the map asks for location by itself once, on its first opening (settings schema v4, `locationAsked`), and opens where the user is.
- 2026-10-11: MapKit used as little as possible: editing opens without the map ("Boshqa bekat" loads it), a 100 MB tile cache, Yandex's own POIs and transit stops hidden by a map style, map openings counted (settings schema v5) and shown in Diagnostika and its report. Checked on the emulator. Found on the way: two event-log lines written at the same moment could land on the same offset and one was lost; writes now queue.
- 2026-10-11: reminder sounds at Jahongir's request: Telefon ovozi (default), Qoʻngʻiroqcha, Ding-dong, Signal, Arfa, picked in Settings with a ▶ preview; the app's four are synthesized by `tool/sounds/make_sounds.sh`. Each sound has its own channel pair; changing it reconciles and deletes the others (settings schema v6). Checked on the emulator: the channel carries the raw sound and a test reminder arrives on it. Also fixed: Settings', Routes' and the archive's bottom sheets opened under the tab bar, which covered their buttons; they now open above it.
- 2026-11-17: Phase 8 parts A and B and the seam of C.
  - Stops dataVersion 3 brings route patterns from OSM: each bus's stops in order, per direction. The wizard asks "Qaysi tomonga?" when a stop serves both ways, and taps carry the pattern (schema v7).
  - The live formula is in `lib/domain/live/` (SPEC §10). A simulation decided it: the first version learned speeds from chains, which only link taps near the prior's prediction. A line 1.4× slower than the prior was learned as 1.0, and estimates came out 25 % early.
  - Learning now takes the mode of all candidate pair ratios. In 200 simulated days, 81 % of estimates are within σ and 95 % within 2σ, phantoms are 2.6 %, and a bus due within 30 minutes is off by 4.7 minutes against 6.2 for the headway alone.
  - Diagnostika records rides (a tap per stop). The backend for sharing waits for the hosting decision.
