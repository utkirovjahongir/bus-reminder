# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A bus-departure reminder app for Tashkent commuters. The user saves a route (stop + bus number + time + how often), enters how many minutes they walk to the stop, and the app tells them **when to leave home**, with a notification shortly before. Existing apps (Yandex Maps, 2GIS, ATTO) show where a bus is; none of them tell you when to walk out the door. That is the whole product.

This is Jahongir's personal side project, owned by his own MChJ. It is **not** a Hippo/SFA product: never copy code, assets, keys or data from `../sfa-mobile`. It may borrow the same stack and conventions, written fresh.

Read first: `docs/MVP-REJA.md` (product plan, Uzbek), `docs/DESIGN.md` (look and screens), `docs/PLAN.md` (task list; update it as tasks start and finish), `docs/SPEC.md` (behaviour rules: planner, notifications, Home states, stops data; change it before changing the code).

## Status

Phases 1, 2, 4 and 5 are built, the Yandex stop map included (step 1 of the wizard; `lib/features/route_wizard/stop_map/`, tested through a fake map via `stopMapBuilderProvider`); Phase 3 code is in and checked on an emulator. Package `uz.twivdev.vaqtida`, Dart package `vaqtida`. Layers: `lib/domain/` (pure Dart), `lib/data/` (drift, repositories), `lib/notifications/` (gateway, reconcile, trip actions), `lib/core/di/app_services.dart` (object graph), `lib/features/` (screens). Widget tests that pump the app use `appTest` (test/support/test_services.dart). Stops are imported from OpenStreetMap (Phase 6), with route patterns (each bus's stops in order per direction; stops dataVersion 3, schema v7). Phase 8 (crowd arrivals) has its formula in `lib/domain/live/` (pure Dart, proven by `tool/live/sim.dart` and `test/domain/live/simulation_test.dart`; SPEC §10), a local feed from the user's own taps and Diagnostika's ride recording; the backend that shares taps waits for a hosting decision. Release and pilot steps are in `docs/RELEASE.md`, the privacy note in `docs/PRIVACY.md`. Open, all on Jahongir's side: the Phase 3 phone tests (`docs/TEST-CHECKLIST.md`), the release keystore, pilot users and their stops.

## Toolchain (same machine as sfa-mobile)

The Flutter SDK is **not on PATH**. In Git Bash:

```bash
export PATH="/c/Users/JeyKey/dev/flutter/bin:$PATH"
flutter pub get
dart run build_runner build      # drift code; the old --delete-conflicting-outputs flag is gone
dart run drift_dev make-migrations  # after any schema change, with a schemaVersion bump
flutter analyze        # must stay clean
flutter test
flutter run --dart-define-from-file=secrets.json   # the map needs the MapKit key from secrets.json
flutter build apk --release --target-platform android-arm,android-arm64 --dart-define-from-file=secrets.json   # the pilot APK (docs/RELEASE.md)
```

- Bash tool quirks on this machine: a command longer than about 8 KB is silently cut off, and `\\` collapses even inside quoted heredocs. Write large Dart or ARB files, and anything containing a backslash, with the Write tool.
- What goes on a phone: a release APK, never `app-debug.apk` or an emulator build. Signed with the key from `android/key.properties` (git-ignored); without it the build warns and uses the debug key. Never split APKs for the pilot: their versionCodes would block later updates.
- Secrets live in git-ignored `secrets.json` (shape in `secrets.example.json`), passed with `--dart-define-from-file=secrets.json`: `YANDEX_MAPKIT_API_KEY` (a **separate key** from the SFA one) and `YANDEX_GEOCODER_API_KEY` (not used yet). Never paste them into code, docs or commits. Without the file the app builds and runs, with search instead of the map.
- Stops in `assets/stops_tashkent.json` are built by `dart run tool/stops/import_osm.dart --version N` from OpenStreetMap only (bump N on every change; hand fixes in `tool/stops/overrides.json`).
- Reminder sounds in `android/app/src/main/res/raw/reminder_*.ogg` are synthesized by `bash tool/sounds/make_sounds.sh` (ffmpeg with libvorbis), so they are ours; `res/raw/keep.xml` keeps them from R8. Each app sound has its own channel pair (`docs/SPEC.md` §4, Sounds).
- Fonts in `assets/fonts/` are built by `tool/fonts/make_fonts.py` (needs `pip install fonttools`). Don't replace them with files straight from Google Fonts: Golos Text has no ʻ glyph, and the script adds it.

## Stack (decided)

Flutter, Android first (iOS later; it needs a Mac). Mirrors sfa-mobile so Jahongir works in one style:

- **State/DI:** Riverpod. Repositories and services are plain constructor-injected classes with no Riverpod inside (testable without a `ProviderScope`); screens are a `Notifier` controller plus a screen widget; one `core/di/providers.dart` holds the object graph.
- **Navigation:** go_router.
- **Local data:** drift. Routes, stops, history of "bus passed" taps. Schema changes need a real migration from day one.
- **Notifications:** `flutter_local_notifications` with exact alarms (`SCHEDULE_EXACT_ALARM`; handle the Android 14+ permission flow and the "battery optimisation" hint). Reminders must fire with no network and with the app killed, and stay correct after reboot and after time/timezone changes (alarms are absolute instants restored by the plugin on boot; the app tops them up on every reconcile, see `docs/SPEC.md` §5). Never `USE_EXACT_ALARM`: Play restricts it to alarm-clock and calendar apps.
- **Map:** `yandex_maps_mapkit_lite`, **map display and stop picking only**. Walking routes are in the paid MapKit tier: do not call routing APIs. MapKit is `Point(lat, lng)`; keep any `[lng, lat]` conversion in one mapper.
- **Localization:** uz (template) and ru ARB files, `generate: true`. All UI copy is Uzbek Latin first; use `ʻ` (U+02BB) in oʻ/gʻ in user-facing strings.
- **Backend:** none yet. Stops and route patterns ship as a bundled asset (`assets/stops_tashkent.json`). Sharing "bus passed" taps (Phase 8 C) needs one; where it runs (Firebase, or a server in Uzbekistan for the personal-data law) is undecided, so the app talks to a `CrowdFeed` interface (`lib/domain/live/crowd_feed.dart`).
- **Time:** Asia/Tashkent, fixed +05:00. Days and weekdays are local.

## The core logic (get this exactly right; unit-test it)

```
leaveAt  = busAt − walkMinutes − bufferMinutes
remindAt = leaveAt − leadMinutes          (lead default 10, buffer default 2)
```

- Example: bus 08:20, walk 7, buffer 2 → leave 08:11, remind 08:01.
- A second notification "Hozir chiqing" fires at `leaveAt` (setting, on by default).
- **Recurrence:** `once` (a single date; after the trip the route moves to the archive, it is not deleted), `daily`, `weekdays` (Mon–Fri), `custom` (any set of weekdays). Tapping a day while in daily/weekdays switches to custom.
- If `remindAt` is already past when a route is saved or the app opens, schedule the next occurrence; for today, say so on the home screen ("next bus" fallback).
- Two time modes are designed: "I take the bus at HH:MM" (MVP) and "I must arrive by HH:MM". The second needs the ride duration, which we do not have yet: keep it in the UI disabled or ask the user before building it.
- Walking time is **entered by the user** in the MVP. Auto-calculation from location is a later feature.
- "Avtobus o'tdi" (bus passed) and "Chiqdim" (I left) taps are stored locally with timestamps; they are the seed of crowd data later.

## Data rules

- There is **no live bus data** yet. Yandex's Masstransit API is closed to third parties. **Never scrape Yandex, 2GIS or ATTO** — not as a prototype, not "temporarily".
- Live data is being requested officially (Ministry of Transport, ATTO). Design the arrival-time source behind an interface (`ArrivalSource`) so a live feed can replace user-entered times without touching the reminder logic. Crowd estimates are a separate `LiveEstimate` (SPEC §10) and never move alarms. They come only from data we collect ourselves: users' taps and our own ride recordings.
- No accounts in the MVP: phone login on the design is optional ("Ro'yxatdan o'tmasdan boshlash" must work fully offline).

## Product decisions (settled; don't reopen unless the user does)

- Free. No paywall, ads or subscriptions until the product works well and has an audience.
- Tashkent only, buses only (no metro, no marshrutka) in the MVP.
- Location permission is optional; notifications and exact alarms are the ones that matter.

## Design

- The design is **intentionally not default Material**. Jahongir dislikes apps that all look the same: never fall back to the stock Material palette, purple seed colors, Roboto or default card styles. Use the tokens in `docs/DESIGN.md`.
- Screen sources are in `design/screens/*.dc.html` (HTML with inline styles; read them for exact sizes, spacing and copy; their links between files are broken and they are not meant to run). Live canvas: https://claude.ai/artifact/YE6UEs9E6hLEiLCDhzTcoe
- Sample stops and buses in the designs (Novza, 51, 67, 89) are placeholders, not real data.

## Repository conventions

- `docs/murojaat/` holds official letters with personal data: it is git-ignored and must never be committed or pushed.
- Commit messages in English, short imperative subject.
