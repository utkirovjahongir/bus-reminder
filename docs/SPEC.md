# SPEC — behaviour rules

The rules the code and its tests follow. `docs/PLAN.md` points here by section number. When a rule changes, change this file first, then the code.

The app is called **Vaqtida**.

## 1. Time

- Every product time is Asia/Tashkent (UTC+05:00, no DST since 1992), whatever time zone the phone is set to. `lib/domain/` uses the fixed offset (`Tashkent`, `LocalDate`); the `timezone` package (`tz.getLocation('Asia/Tashkent')`) only hands instants to the notification plugin.
- A route's `busTime` is minutes after local midnight (0–1439).
- An **occurrence** is `(routeId, serviceDate)`; `serviceDate` is the local date **of the bus**.
- Instants are stored as UTC and converted only for display. Times shown are 24-hour (`08:20`).
- `now` is always injected (`package:clock`); code in `lib/domain/` never calls `DateTime.now()`.
- Alarms are absolute instants, so a phone time-zone or clock change does not move them. Reconcile on the next app start is enough; no TIME_SET / TIMEZONE_CHANGED receiver in the MVP.

## 2. Model

### Route

The Dart class is `BusRoute` (Flutter already has a `Route`). Limits live in `RouteLimits`; `validateRoute` returns the problems the wizard shows.

| Field | Rule |
| --- | --- |
| `id` | int, autoincrement, starts at 1 |
| `name` | 1–30 characters, required |
| `stopId` | nullable: null when the stop was typed by hand ("Roʻyxatda yoʻq") |
| `stopName` | copy of the stop name, required (a stops-data update never breaks a saved route) |
| `stopTowards` | nullable copy of the stop's direction ("Chorsu tomon") |
| `busNumber` | string, required (`51`, `17T`) |
| `patternId` | nullable (schema v7): the route pattern, i.e. this bus in one direction (§7). Null for free text or when the stops data has no pattern for this bus at this stop |
| `busTime` | 0–1439 |
| `walkMin` | 1–60 |
| `bufferMin` | 0–15, default from settings (2) |
| `leadMin` | 5–30, step 5, default from settings (10) |
| `intervalMin` | nullable, 5–60: "Avtobus har N daqiqada", optional in wizard step 3; null means 15 for "Keyingi avtobus" |
| `recurrence` | `Once(date)` · `Daily` · `Weekdays` · `Custom(Set<weekday>)` |
| `paused` | bool; a paused route schedules nothing |
| `archivedAt` | nullable; only `Once` routes get archived |
| `createdAt`, `updatedAt` | UTC |

- Changing a default in Settings affects new routes only.
- Weekdays are ISO: Monday = 1 … Sunday = 7. `Weekdays` = {1..5}.
- Recurrence is checked against the weekday of `serviceDate`, never of the reminder.
- In the wizard, tapping a day chip while in `Daily` or `Weekdays` switches to `Custom`, starting from the current set with that day toggled. `Custom` with an empty set cannot be saved ("Kamida bitta kunni tanlang").
- `Once`: the date strip starts at today. Saving a `Once` route whose bus time has already passed is an error ("Bu vaqt oʻtib ketgan").

### OccurrenceOverride

Per-occurrence changes, key `(routeId, serviceDate)`: `leftAt` (Chiqdim), `busShiftMin` (Keyingi avtobus, cumulative), `skipped` (later: "Bugun kerak emas"). Overrides older than 2 days are deleted during reconcile.

### Tap

`id`, `kind` (`busPassed` | `left`), `at` (UTC), `routeId?`, `serviceDate?`, `stopId?`, `patternId?` (schema v7), `stopName`, `busNumber`, `scheduledBusAt?`, `source` (`home` | `notification`). Kept locally; exported as CSV from Diagnostika. This is the seed of crowd data (§10). Crowd code reads only `at`, `stopId` and `patternId`: the Home button can attribute a late bus to the next trip's `serviceDate`.

### Settings (one row)

`language` (`uz` | `ru`; first run: `ru` if the phone is Russian, otherwise `uz`), `defaultBufferMin` 2, `defaultLeadMin` 10, `sound` true, `secondReminder` true (one global switch, as designed; no per-route flag), `onboardingDone`, `scheduleMode` (decided in PLAN Phase 3), `lastReconcileAt`, `lastReconcileReason`, `phone` (schema v2: the 9 digits after +998 from Kirish, null without signing up; kept on the phone only).

## 3. Planner

```
busAt    = serviceDate at busTime  (+ busShiftMin from the override)
leaveAt  = busAt − walkMin − bufferMin
remindAt = leaveAt − leadMin
```

- **Example:** bus 08:20, walk 7, buffer 2, lead 10 → remind 08:01, leave 08:11; "Hozir chiqing" says the bus is 9 minutes away (walk + buffer).
- **After midnight:** bus 00:05, walk 7, buffer 2, lead 10 → leave 23:56 and remind 23:46 on the previous calendar day. The occurrence still belongs to the bus date, and the recurrence check uses the bus date.

`plan(routes, overrides, settings, now)` is pure and synchronous. Bus times come from `ArrivalSource`, resolved before planning.

1. Skip paused and archived routes.
2. For each route, walk `serviceDate` from today (Tashkent) forward, up to 28 days.
3. For each matching occurrence, emit:
   - `remind` at `remindAt`, if `remindAt > now + 5 s`;
   - `leaveNow` at `leaveAt`, if `secondReminder` is on and `leaveAt > now + 5 s`;
   - nothing for an occurrence that is skipped or already left (Chiqdim tapped early must not be followed by "10 daqiqadan keyin chiqing").
4. Save at 08:05 for the 08:20 bus (remind already past, leave not): only `leaveNow` at 08:11 is scheduled, and the summary says so. Both past: nothing today; Home handles it (§6).
5. Sort by fire time and stop at **400** notifications (Samsung caps an app at 500 alarms; keep headroom).
6. A `Once` route whose `busAt` has passed is reported as `toArchive`.
7. Output is deterministic: same input, same list.

**Keyingi avtobus:** `busShiftMin += intervalMin ?? 15` on that occurrence only, then reconcile that route; both its notifications move by the same amount, and a Chiqdim on that occurrence is cleared (the user missed the bus). The route itself does not change. Example: 08:20 bus, interval 15 → reminders for the 08:35 bus (remind 08:16, leave 08:26).

## 4. Notifications

### Channels

Android fixes a channel's sound and vibration once it is created, so the Sound switch moves between a pair of channels.

| Channel id | Name (uz) | Importance | Sound and vibration |
| --- | --- | --- | --- |
| `remind` | Chiqish eslatmasi | high | on |
| `remind_silent` | Chiqish eslatmasi (ovozsiz) | high | off |
| `leave_now` | Hozir chiqing | high | on |
| `leave_now_silent` | Hozir chiqing (ovozsiz) | high | off |
| `service` | Sinov va xizmat | default | on |
| `remind_<sound>`, `leave_now_<sound>` | as above | high | on, with that sound |

### Sounds (2026-10-11, Jahongir's request)

- Settings → "Eslatma ovozi" picks one sound for both reminders: **Telefon ovozi** (the phone's own notification sound, the default; channels `remind` / `leave_now`) or one of the app's: **Qoʻngʻiroqcha** (`bell`), **Ding-dong** (`chime`), **Signal** (`beeps`), **Arfa** (`harp`). Each is a short OGG in `res/raw/reminder_<id>.ogg`, synthesized by `tool/sounds/make_sounds.sh` (ffmpeg), so they are ours with no licence to track; `res/raw/keep.xml` keeps them from R8.
- A sound is fixed into its channel, so each app sound has its own pair `remind_<id>` / `leave_now_<id>`, created when first used. Changing the sound reconciles (the channel is in the payload hash, so every pending reminder moves to the new channel) and then deletes the channels of the other app sounds, so Android's notification settings list only the ones in use.
- The Sound switch still wins: off means the silent pair, whatever sound is chosen. The choice is kept in `settings.reminderSound` (schema v6, default `phone`).
- Each sound has a ▶ to hear it there and then (MainActivity plays it as a notification sound, so the ringer mode and volume apply as they will for the real reminder).

All: category `reminder`, lock-screen visibility public (design 04 shows the text on the lock screen), monochrome small icon kept from R8 with `res/raw/keep.xml`, colour `signal`, `timeoutAfter` = until `busAt` (a stale reminder removes itself).

### Content

| Kind | Title | Body | Actions |
| --- | --- | --- | --- |
| `remind` | `{lead} daqiqadan keyin chiqing` | `{bus}-avtobus {stop} bekatida {busTime} da boʻladi. Bekatgacha {walk} daqiqa yurasiz.` | Chiqdim · Keyingi avtobus |
| `leaveNow` | `Hozir chiqing` | `{bus}-avtobus {walk + buffer} daqiqada bekatda.` | — |

Text is built in Dart at scheduling time, in the app's language (not the phone's), through `lookupAppLocalizations`. A language change triggers a reconcile.

### Ids and payload

- `id = routeId × 1000 + (epochDay(serviceDate) mod 400) × 2 + kind` with `remind` = 0 and `leaveNow` = 1. Unique inside any 28-day window and fits a 32-bit int up to routeId 2 147 482.
- Ids below 1000 are reserved: `1` = test reminder.
- Payload: `{"v":1,"r":routeId,"d":"2026-10-09","k":"remind","h":"<content hash>"}`.

### Taps and actions

- Tap on the body opens the app on Home with that occurrence as the hero (also on a cold start, from the launch details).
- `left` (Chiqdim) and `next_bus` (Keyingi avtobus) have `showsUserInterface: false` and run in the background isolate (`@pragma('vm:entry-point')`): write the tap and override, reconcile that route, cancel the shown notification.

### Exact alarms

- Mode `exactAllowWhileIdle` or `alarmClock`, picked in the Phase 3 spike.
- Permission: `SCHEDULE_EXACT_ALARM`, granted by the user. Not `USE_EXACT_ALARM`: Google Play allows it only for alarm-clock and calendar apps.
- Not granted or revoked → schedule `inexactAllowWhileIdle` and show the Home banner "Eslatma kechikishi mumkin".

## 5. Reconcile

`ReminderScheduler.reconcile(reason)`:

1. Load routes, overrides and settings; resolve bus times through `ArrivalSource`.
2. `desired = planner.plan(...)`.
3. `pending = gateway.pending()` (ids and payloads).
4. Cancel pending ids that are not desired or whose hash changed; schedule desired ids that are missing or changed.
5. Archive finished `Once` routes; delete old overrides.
6. Save `lastReconcileAt` and `reason`.

Triggers: app start; resume (if the last run is over a minute old); route create, edit, delete, pause; settings change (language, sound, second reminder); notification tap or action; a permission change seen on resume; the WorkManager daily run if Phase 3 keeps it. After a reboot or an app update the plugin restores scheduled alarms natively; the next trigger tops them up.

Idempotent and safe to run twice at once (the background isolate may race the UI): ids are deterministic, so the last run wins with the same result. Within one isolate, runs queue behind each other.

- Only ids ≥ 1000 (`NotificationIds.firstRouteId`) are reconcile's; test trips and confirmations below that are never touched.
- The payload's hash covers time, text, buttons, channel and the **effective** schedule mode (the setting, downgraded to inexact without the permission). So granting the exact-alarm permission, a language change or the Sound switch all reschedule; nothing else does.
- A resume reconciles when the last run is over a minute old **or** the exact-alarm permission changed since it.
- Every run and every failed item go to the event log Diagnostika shows.
- `pending` is the plugin's own list (its `scheduled_notifications` shared preferences), not what Android's AlarmManager holds. Android backup and phone-to-phone transfer must therefore leave that file out (`res/xml/data_extraction_rules.xml`, `backup_rules.xml`): restored on a new phone, it would list alarms that phone never set, step 4 would skip them, and nothing would ring. Routes, settings and taps do move with the backup; on the new phone the first run schedules everything.

## 6. Home

**Hero** = among active routes, the occurrence with the earliest `leaveAt` among those whose `busAt > now`.

| State | When | Hero |
| --- | --- | --- |
| Upcoming | `now < leaveAt`, ≤ 99 min (also across midnight) | big `N` = minutes to leave, rounded up; "daqiqadan keyin uydan chiqing" |
| Today later | leave today, > 99 min | "Bugun 18:04 da chiqasiz" |
| Later day | leave not today, > 99 min | "Ertaga 08:11 da chiqasiz" / "Dushanba 08:11 da chiqasiz" |
| Leave now | `leaveAt ≤ now < leaveAt + max(buffer, 1 min)`, not left | "Hozir chiqing", the bus in X minutes |
| Late | `leaveAt + buffer ≤ now < busAt`, not left | "Shoshiling: avtobus X daqiqada" + "Keyingi avtobus" button (same rule as the notification action, §3) |
| Left | `leftAt` set, `now < busAt` | "Yoʻldasiz · avtobus 08:20 da" |

After `busAt` the hero moves to the next occurrence. Skipped occurrences are never the hero. Active routes with no bus in the next 28 days → "nothing ahead" (a `Once` route waiting to be archived, for example).

- **Chiqdim:** sets `leftAt`, cancels that occurrence's `leaveNow`, logs a tap.
- **Avtobus oʻtdi:** logs a tap with `scheduledBusAt`; short confirmation ("Belgilandi, rahmat").
- Ticks on each minute boundary and on resume; countdown digits use tabular figures so they don't jump.
- Header: date in the app language ("Juma, 9-oktabr") and a greeting by time of day (05–11 Xayrli tong, 11–17 Xayrli kun, 17–23 Xayrli kech, else Xayrli tun). No avatar in the MVP: there is no account.
- Banners, one at a time, in priority order: notifications off → exact alarms off → battery hint (dismissable).
- **Notifications off, asking again:** the first tap asks Android. If notifications are still off afterwards, every later tap (Ruxsatlar card, Home banner) opens the app's notification settings instead, and the Ruxsatlar card says why. Android shows its dialog at most twice and never before Android 13 or once notifications are switched off in settings, so a second request would do nothing (found on the emulator, 2026-10-11).
- No active routes: empty state with "Yoʻnalish qoʻshish".

## 7. Stops data

`assets/stops_tashkent.json` (values below are placeholders):

```json
{
  "dataVersion": 1,
  "generatedAt": "2026-10-09",
  "license": "ODbL-1.0, © OpenStreetMap contributors",
  "stops": [
    {
      "id": "osm:n123456789",
      "name": { "uz": "Novza", "ru": "Новза" },
      "towards": { "uz": "Chorsu", "ru": "Чорсу" },
      "lat": 41.29,
      "lng": 69.22,
      "buses": ["51", "67"]
    }
  ],
  "patterns": [
    {
      "id": "osm:r1234567",
      "ref": "51",
      "from": { "uz": "Chorsu", "ru": "Чорсу" },
      "to": { "uz": "Sergeli", "ru": "Сергели" },
      "stops": ["osm:n123456789", "osm:w234567"],
      "metres": [540],
      "durationMin": 55
    }
  ],
  "replacedIds": { "osm:n900": "osm:n901" }
}
```

- Named `lat` / `lng` keys, never an array; the MapKit `Point` conversion lives in one mapper.
- Ids stay stable across data versions. Seeding runs again when `dataVersion` grows and never touches routes.
- The two sides of a road are separate stops; the picker shows `towards` so the user picks the right one.
- Search normalisation: lowercase; `'` `’` `` ` `` `ʻ` `ʼ` folded into one form; Cyrillic transliterated to Latin, so "новза" and "novza" both find Novza; prefix match on any word.
- Free-text fallback ("Roʻyxatda yoʻq"): `stopId` null, `stopName` and `busNumber` as typed.
- Built by `tool/stops/import_osm.dart` from OSM bus routes: a stop position followed by its platform counts as the platform (where people stand); a route that lists only the stop position joins the platform another route paired with it; unnamed stops are dropped; `towards` is the most common `to` of the routes calling there (ties: first by name); bus refs are upper-case Latin ("9Т" → "9T"); Uzbek names get ʻ after o/g and ʼ elsewhere. `tool/stops/overrides.json` (`remove`, `set`, `add`) is applied last.

### Route patterns (dataVersion 3, schema v7)

A pattern is one bus in one direction: the stops it calls at, in order. Live arrivals (§10) need the order.

- **Import:** one pattern per OSM `route=bus` relation with a `ref`. Its stops are the relation's stop and platform members in order, with the same pairing as the stops list. Members whose stop is not in the list (unnamed, removed by an override) are skipped. A stop repeated next to itself counts once. A relation with fewer than 2 stops gives no pattern. `overrides.remove` may also name patterns (`osm:r…`). The stops list stays exactly what it would be without patterns.
- **Fields:**
  - `from` / `to`: the relation's tags (Uzbek through the same spelling fixes as stop names), else the first / last stop's name.
  - `metres[k]`: straight line from stop k to stop k+1 × 1.3 (a detour factor), rounded. Road geometry may replace it later.
  - `durationMin`: the relation's `duration` tag (`MM`, `HH:MM` or `HH:MM:SS`), absent when missing.
- **Replaced ids:** when a re-import loses a stop id, a new stop with the same Uzbek name within 60 m is its replacement. `replacedIds` keeps every such pair across versions, and the app follows it when it looks up a saved route's stop.
- **A route's pattern:**
  - The candidates are the patterns of the route's bus that call at its stop. A pattern whose only call there is its last stop is not one: nobody boards at the terminus to ride on.
  - Same-direction variants (same `to`) count as one choice; the one with the most stops wins.
  - One choice: picked silently. Two or more: the wizard asks "Qaysi tomonga?" with chips "<to> tomon". None: `patternId` stays null and everything works as before.
  - Seeding never rewrites routes. If a saved `patternId` is missing from a newer data version, the route's pattern is found again the same way whenever it is read.

### Map (step 05)

- **When:** only in a build with `YANDEX_MAPKIT_API_KEY` (`--dart-define-from-file=secrets.json`, git-ignored) and with stops bundled. Without the key (tests, a build without secrets) step 05 is the search list as before; free-text mode ("Roʻyxatda yoʻq") leaves the map for the typed form.
- **What:** `yandex_maps_mapkit_lite`, display only: no routing, no Yandex search or geocoder. The markers are our stops (OSM), not Yandex's. MapKit starts lazily the first time the map is shown, with the app language as locale; `onStart`/`onStop` follow the map and the app lifecycle. Rotation and tilt are off.
- **Layout (changed from design 05 at Jahongir's request, 2026-10-11):** the map fills step 1. The search field floats at the top (with a shadow, so it reads on a day map) and lists results over the map while typing. A panel at the bottom says "Bekatni xaritadan bosing yoki nomini qidiring" with "Roʻyxatda yoʻq?" until a stop is picked; then it holds the stop (name, direction, ✕ to unpick), its bus chips and the route name. Typing in search hides the panel. The map keeps the chosen stop centred between the search field and the panel and puts its own things above the panel: Yandex logo bottom-right (it must stay visible), "© OpenStreetMap" bottom-left, a day/night button and a locate button on the right.
- **Day / night:** night by default (the screen is dark); the sun/moon button switches it and `settings.mapNight` (schema v3) remembers it.
- **Camera:** a picked stop, from search or the map, flies there (zoom 16, or closer if the user already was). Opening: the chosen stop (editing); else the user's position when location is already allowed; else Tashkent centre (41.3111, 69.2797) at zoom 12.
- **Stops:** shown from zoom 14: those inside the visible region, nearest the centre first, at most 150, refreshed when the camera stops. Below zoom 14 the map says "Bekatlarni koʻrish uchun yaqinlashtiring". Marker: a bus-stop sign, a 22 dp `tile` rounded square (radius 6, 1.5 dp asphalt edge so it reads on both map modes) with the bus glyph in `onLight` (changed from design 05's rings at Jahongir's request, 2026-10-11); the chosen stop: the same sign, 30 dp in `signal`, with its name in a `signal` pill above it.
- **Tap a marker** = pick that stop, exactly like a search result (name and direction in the app language, its buses). Both sides of a road are markers; the panel shows `towards`.
- **Location (optional):** the map asks for "while using the app" location by itself once, the first time it ever opens (`settings.locationAsked`, schema v4; asking from the Ruxsatlar card counts too); after that only the locate button asks. Allowed: the map opens at the user's position (unless editing a route, which opens at its stop) and the locate button flies there (zoom 16). The user is a 14 dp `text` dot with a 3 dp `tile` ring (design 05) and a faint `tile` accuracy circle, not MapKit's arrow. Denied, or no fix in 10 s after a tap: a one-line note, nothing else changes. The position is never stored. Ruxsatlar shows the same permission as an optional card, only in builds with the map.
- **APK:** MapKit adds a 20–30 MB native library per ABI, so release builds keep only the ABIs `--target-platform` names and store native libraries compressed (the pilot APK with the map: 40 MB).
- **Using MapKit as little as possible (2026-10-11):**
  - Editing a route opens step 1 without the map: the stop, its buses and the name, as without a key. "Boshqa bekat" opens the map at the current stop. Most edits (time, days) never load MapKit.
  - The tile cache is raised to 100 MB (`StorageManager.setMaxTileStorageSize`), so an area seen once is not downloaded again.
  - A map style hides Yandex's own POIs and transit stops (`tags: poi, transit_stop`): the only stops on the map are ours, and nothing Yandex-specific is there to tap.
  - Every map opening is counted (`settings.mapOpens`, schema v5) and written to the event log; Diagnostika and its shared report show the count, to compare with the key's limits in the Yandex developer console during the pilot.

### OpenStreetMap attribution

The OSMF guidelines want the credit visible where the data is shown, without a tap; an About screen alone is not enough. The text is "© OpenStreetMap", linked to `https://www.openstreetmap.org/copyright`.

- **Step 05, stop search:** one small `textMuted` line under the results: "Bekatlar: © OpenStreetMap".
- **Map:** "© OpenStreetMap" in the bottom-left corner, apart from the Yandex logo (bottom-right): the basemap is Yandex, only the stop markers are OSM.
- **About in Settings:** full credit and a note that the stops file is under ODbL.
- Not needed on Home or in notifications: there the stop is the user's own saved route.
- The stops file inside the APK is a derived database, so it stays under ODbL and is shared on request.

## 8. Pilot metrics (proposed targets)

- **Reliability:** reminders that pilot users report as on time ≥ 95 %; every miss comes with a Diagnostika report.
- **Usefulness:** pilot users who still have an active route after 14 days ≥ 60 %.
- **Setup:** first route saved within 1 minute (the MVP-REJA promise).
- **Data:** number of "Avtobus oʻtdi" taps and their offset from the entered bus time.

## 9. Copy

- Uzbek Latin first. `oʻ` and `gʻ` use ʻ (U+02BB); the tutuq belgisi (`maʼlumot`) uses ʼ (U+02BC); never an ASCII `'` in UI strings.
- Uzbek nouns after numbers stay singular ("8 daqiqa"); Russian uses ICU plurals (минута / минуты / минут).
- Dates use our own formatter in both languages ("Juma, 9-oktabr", "Пятница, 9 октября"; `lib/core/time/date_text.dart`): plain Dart with no `intl` date-symbol setup, so the notification isolate can use it.
- Fonts: Golos Text has no ʻ glyph of its own; the bundled cut adds one (`tool/fonts/make_fonts.py`). Never swap in fonts downloaded straight from Google Fonts.

## 10. Live arrivals (Phase 8, 2026-11-17)

When will the next bus of a route reach the user's stop, from "Avtobus oʻtdi" taps shared by users (crowd) and our own ride recordings. The code is pure Dart in `lib/domain/live/`, so a server can run the same code. Every number below lives in `LiveParams` and is tuned by the simulation.

- **Sources:** only data we collect ourselves: users' taps and our own ride recordings. Never live data from Yandex, 2GIS or ATTO, not even to tune the formula.
- **Sighting:** a bus of pattern P seen at stop index i at time t (UTC), with a weight: 1.0 when the phone said it was near the stop, 0.6 when unknown. On the wire a sighting carries `stopId` and `dataVersion`, never an index. The index is looked up in the pattern; on a loop, the first call that is not the terminus.
- **Time bins:** by Tashkent time of departure from stop i: 05–07, 07–10, 10–16, 16–20, 20–05; day type weekday or weekend (open for a Saturday type if data asks for one).
- **Travel time:** the sum over the segments from i to j of metres ÷ v(bin) × f(P, bin), in minutes. Each segment uses the bin the bus is in when it starts that segment, so a bus leaving at 06:55 slows down when the peak begins.
  - v: 13 km/h in the peaks (07–10, 16–20), 17 km/h midday, 20 km/h early and late. A pattern with a `durationMin` runs at its own speed (total metres ÷ duration) scaled by the same peak/midday ratio; an own speed outside 6–40 km/h is a mapping error and ignored.
  - f is learned, 1 when nothing is known, and recomputed from scratch from the last 28 days on every call (stateless, order-free).
    - Every pair of sightings that could be one bus gives a ratio r = time taken ÷ prior time. To count, the later sighting is further along the pattern, the pair is at most 60 minutes apart, the prior time is 6–40 minutes, and r is within [0.5, 2.5]. Short pairs are left out because a tap a minute off ruins a short ratio.
    - Pairs of one bus agree, while pairs of two different buses scatter. So f is the mode of the ratios' weighted density in log space (Gaussian kernel, width 0.12), per bin, from at least 8 pairs.
    - Chains are not used for learning. They link only sightings near the prior's prediction, which kept a slow line looking like the prior: in the simulation, a chain-based EWMA learned 1.0 for a line 1.4× slower.
- **Chains (one chain = one bus):**
  - Sightings of the last 90 minutes on a pattern, in time order.
  - Taps at one stop within 3 minutes are one sighting at their weighted mean time.
  - A sighting at stop k joins the chain whose last sighting (i, t), with i < k, fits best: the smallest |t_k − (t + T(i→k))| ÷ tol, where tol = 2 + 0.25·T(i→k) minutes and T(i→k) ≤ 40 minutes. Nothing fits: a new chain.
- **ETA at stop j:**
  - Each sighting m of a chain, at stop i_m < j, predicts t_m + T(i_m→j) with σ_m = 1 + 0.2·T(i_m→j).
  - The predictions combine weighted by w_m ÷ σ_m²: σ = 1 ÷ √Σ(w_m ÷ σ_m²), at least 1 minute.
  - A chain whose last sighting is at or after j has passed. So has one whose ETA is before now − 1 minute, or whose newest sighting is older than 60 minutes.
  - Confidence: high when the chain's weight is at least 1.6 and it is under 20 minutes old; medium from weight 1.0; else low.
- **Fallback order** (each estimate says its kind):
  1. **live**: a chain heading to j.
  2. **usually**: past sightings at j (or projected to j) on the same day type over 28 days, clustered by clock time within ±5 minutes. Kept only when a cluster spans 3 or more days and its gap to the neighbouring clusters is more than twice its spread. A frequent bus fails this and falls to headway, which is right for it.
  3. **headway**: the route's `intervalMin`; else the lower quartile of gaps of 4 minutes or more between passes at j in that bin, with at least 10 gaps. Sparse taps miss buses, so raw gaps are multiples of the headway. A time ("last pass + n·H") only when the last pass is less than 2H ago; otherwise just "every ~H minutes".
  4. **entered**: the route's own bus time (today's behaviour).
- **Leave advice:**
  - leaveAt = ETA − k·σ − walk − buffer. k is 1.0 when the headway is 12 minutes or more and 0.5 at 8 minutes or less: missing a bus costs a wait of H. The buffer is already a margin, and the two add up.
  - When leaveAt is already past, advise the next bus the user can still catch. The estimator returns the upcoming buses in order, not one.
- **Live estimates never move alarms.** Alarms are planned ahead and must fire offline with the app killed (§5). Home may show a live estimate next to today's trip (Phase 8 part C); `ArrivalSource` stays the planning source.
- **Simulation (the evidence for the numbers):**
  - Setup: 200 seeded days; buses every 10–15 minutes with noisy speeds; 1–3 users tapping sparsely; 3 % bogus taps.
  - It must show:
    - error within σ in at least 65 % of live estimates and within 2σ in at least 92 %;
    - phantom buses (built on a bogus tap) at most 5 %;
    - for a bus due within 30 minutes, a smaller mean error than the headway alone gives for the next bus.
  - `tool/live/simulate.dart` sweeps the parameters.
  - **Chosen 2026-11-17** (`LiveParams` defaults, 200 days, seed 1): within σ 81 %, within 2σ 95 %, phantoms 2.6 %, mean error 4.7 minutes for a bus due within 30 minutes against 6.2 for the headway; seeds 2–4 within σ 72–78 % and within 2σ 94–96 %.
    - Without learning, only 35 % fall within σ: learning matters most.
    - σ = 1 + 0.2·T is a little wide (a normal error would give 68 %), which errs on the side of leaving early.
    - The made-up line is harder than most real ones: 30 stops, ±30 % noise per segment, taps up to 45 s late.
- **Ride recording (Diagnostika → Yoʻl yozish):**
  - The user picks one of their routes that has a pattern, then taps "Shu yerda" at each stop as the bus passes; GPS comes later.
  - Each press is an "Avtobus oʻtdi" tap with source `ride`, the route's pattern and that stop. So it stays on the phone, feeds learning and "usually", and goes into the report's taps CSV (which now has a `pattern_id` column).
