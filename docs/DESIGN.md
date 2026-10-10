# Design

Live canvas (8 screens, clickable): https://claude.ai/artifact/YE6UEs9E6hLEiLCDhzTcoe
Sources: `design/screens/*.dc.html` — read them for exact copy, sizes and spacing.

## Idea

A dark "asphalt" ground, one loud **signal yellow** that means *leave time* (like a bus-stop sign), and a **Tashkent-tile turquoise** for secondary accents. The leave countdown is the hero of the app: huge, chunky numerals readable at a glance on the way out the door.

Not Material defaults: no purple seed, no Roboto, no elevation shadows, no stock cards.

## Tokens

| Token | Value | Use |
| --- | --- | --- |
| `bg` | `#111311` | Screen background |
| `bgDeep` | `#0A0C0A` | Lock-screen / notification preview |
| `surface` | `#1C201C` | Cards, inputs, chips |
| `surfaceNav` | `#161916` | Bottom navigation |
| `border` | `#2B302B` | 1 px borders, dividers, off switches |
| `text` | `#F2F4EF` | Primary text |
| `textMuted` | `#A3ABA3` | Secondary text, labels |
| `signal` | `#FFD23F` | Leave time, primary buttons, selected state. Text on it is `bg` |
| `tile` | `#2EC4B6` | Secondary accent: bus badges, selected days, "granted", links |
| `onLight` | `#111311` | Text on `signal` / `tile` / light notification card |
| `alert` | `#FF8A3D` | Errors and warnings (added in code; the canvas's orange hero option) |

The home hero colour is a tweak on the canvas (`#FFD23F`, `#FF8A3D`, `#2EC4B6`, `#B8F35A`); yellow is the default.

## Type

| Role | Font | Size / weight |
| --- | --- | --- |
| Countdown hero | Unbounded | 88 / 800, letter-spacing −4 |
| Big times (08:20) | Unbounded | 40 / 800 |
| Screen title | Unbounded | 24–34 / 700–800 |
| Bus number badge, small times | Unbounded | 13–17 / 700 |
| Body | Golos Text | 15–17 / 400–600 |
| Labels | Golos Text | 13 / 600, uppercase section labels with letter-spacing 0.6 |

Both are Google Fonts, bundled as assets (the app must work offline): static cuts made by `tool/fonts/make_fonts.py`, which also gives Golos Text the ʻ glyph it lacks. Countdown and times use tabular figures.

## Shape and spacing

- Radii: hero card 28, cards 20–24, buttons/inputs 16–18, small badges 10–14, pills 999.
- Screen side padding 16 (20 for titles). Gaps 8 / 10 / 12 / 16.
- Primary button: height 56, `signal` fill, `onLight` text 17/700.
- Secondary button: height 48, 1.5 px border, transparent.
- Touch targets ≥ 44.
- Icons: thin stroke line icons (2–2.4 px), never emoji.
- Bottom nav: 3 tabs — Asosiy · Yo'nalishlar · Sozlamalar; active = `signal`.

## Screens

| # | File | What it does |
| --- | --- | --- |
| 1 | `01-kirish` | Promise ("Bekatda kutmang."), 3 steps, phone field + "Ro'yxatdan o'tmasdan boshlash", uz/ru switch |
| 2 | `02-ruxsatlar` | Notifications, exact alarm (highlighted until granted), location optional |
| 3 | `03-bosh-ekran` | Hero card for the next route: "8 daqiqadan keyin uydan chiqing", leave / walk / bus times, stop, buttons "Avtobus o'tdi" and "Chiqdim"; list of other routes; FAB "Yo'nalish qo'shish" |
| 4 | `04-eslatma` | Notification previews: first ("10 daqiqadan keyin chiqing", actions Chiqdim / Keyingi avtobus) and second ("Hozir chiqing", signal-coloured) |
| 5 | `05-bekat-va-avtobus` | Step 1/3: route name, map with stops, search, bus chips for the chosen stop. Built differently at Jahongir's request (2026-10-11): the map fills the step, search floats on it, the stop, its buses and the name are in a bottom panel (SPEC §7) |
| 6 | `06-yurish-vaqti` | Step 2/3: walking minutes stepper (big), buffer and reminder-lead steppers, live preview Eslatma → Chiqish → Avtobus |
| 7 | `07-vaqt-va-takrorlash` | Step 3/3: Bir marta / Har kuni / Ish kunlari / Tanlangan kunlar; date strip (once) or weekday chips; time mode switch; summary sentence of when we will remind |
| 8 | `08-sozlamalar` | Language, default buffer and lead, toggles (sound, second reminder, share "bus passed"), archive of one-time routes |
