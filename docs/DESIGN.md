# ZMEN Design Spec

> **The PNG wins.** If this document and a PNG in `ui/` disagree, build what the PNG shows and fix this document.
> Every value marked **(est.)** was estimated from the PNGs, not taken from the design tool. The PNGs were exported from Figma, so exact values can replace the estimates once someone shares the Figma file.

Status: **conflicts decided and estimated values accepted by the product owner, 2026-10-10** (P1-2b, ELE-6). The sampled colors and the estimates below are the spec; the PNG still wins where it shows a value more clearly. Colors were sampled pixel by pixel from the PNGs; sizes, spacing and fonts are estimates.

## 1. Design tokens

### 1.1 Color

The palette is a Material 3 tonal scheme with a teal seed. Build it as a `ColorScheme`, so components pick up the right roles automatically.
Hex values below are **sampled** from the PNGs (exact pixel values, anti-aliasing excluded).

| Token (M3 role) | Hex | Seen on |
|---|---|---|
| `primary` | `#005E55` | Directions button, active chip, progress bar, toggle, concentration bar, icon tint |
| `primaryAction` (custom) | `#0E796D` | Test FAB, Capture, Call Telehealth, Today date circle, Test Now card |
| `onPrimary` | `#FFFFFF` | Text on primary buttons |
| `primaryContainer` | `#9AF3E3` | "Normal" pill, TODAY chip, PRE-TEST PROTOCOL chip, badge circle, range bar fill |
| `onPrimaryContainer` | `#005048` | Text on the pills above |
| `primarySoft` (custom) | `#E6EFEE` | Call / Verified Patient icon background |
| `surface` / page background | `#F9F9FF` | Page background |
| `surfaceContainerLowest` | `#FFFFFF` | Cards |
| `surfaceContainerLow` | `#F0F3FF` | Icon circles, Call button, info notes |
| `surfaceContainer` | `#E7EEFF` | Inactive chips, Step chips, Card Guide Help |
| `surfaceContainerHigh` | `#DEE8FF` | Inactive progress segments |
| `surfaceContainerHighest` | `#D8E3FB` | Range bar track, unchecked checkbox |
| `onSurface` | `#111C2D` | Titles, body, avatar placeholder |
| `onSurfaceVariant` | `#3E4947` | Secondary body text |
| `navInactive` (custom) | `#586965` | Inactive bottom-nav icon and label |
| `error` | `#BA1A1A` | Critical chip fill, Log Out text |
| `errorContainer` | `#FFDAD6` | "BPH Flagged" pill |
| `onErrorContainer` | `#93000A` | Text on BPH Flagged |
| `errorSoft` (custom) | `#FBECEF` | Log Out button background |
| `tertiary` | `#804400` | Viscosity icon, hospital icon, star |
| `tertiaryContainer` | `#FFDCC3` | Testing Kit icon background (Call a Doctor uses `#FFEADB` (est.)) |
| `secondary` | `#3B4CD1` | Video-visit icon, Nearest Clinic plus icon |
| `secondaryContainer` | `#EFF0FF` | Distance chip ("1.2 mi"), video icon background |
| `chartPh` (custom) | `#5B55DB` | pH trend line and dot |
| `chartOutlier` (custom) | `#C25E25` | Out-of-range chart point ("8.1") |
| `statusOk` (custom) | `#059669` on `#ECFDF5` | Home "Normal" / "Optimal" chips |
| `online` (custom) | `#10B981` | Avatar presence dot |
| `calendarPast` (custom) | `#FE4949` | Home calendar circle for a past test day ("27") |

**Decided (2026-10-10, ELE-29):** Home uses Tailwind-style emerald (`#059669`, `#ECFDF5`) for its status chips, while History and Reports use the M3 `primaryContainer` pill. Every screen uses the M3 pill (`StatusPill`). `statusOk` is not used for status chips.

Contrast check before sign-off: `#0E796D` with white text is about 5.3:1 (passes AA). `#586965` on white is about 5.9:1 (passes).

### 1.2 Typography (est.)

| Style | Size / weight (est.) | Example |
|---|---|---|
| Display | 64 / 800 | Home "4" (Last Check). "Today" in its place uses the same family and weight at 40 (user decision 2026-10-26, ELE-136), still on one line and never broken inside the word |
| Headline L | 26 / 700 | "Before You Begin", "Direct Clinical Consultation" |
| Headline M | 22 / 600 | "Normal Screening Result", "Privacy Policy & Terms of Service" |
| Title (app bar) | 20 / 600 | "Find A Hospital", "Reports" |
| Title S (card) | 18 / 600 | Hospital name, reminder titles |
| Body | 15 / 400 | Card descriptions |
| Label | 14 / 600 | Buttons, chips |
| Caption | 12 / 400 | Distances, helper text, disclaimers |
| Overline | 11 / 700, uppercase, letter-spacing ~0.5 | "CARE & SERVICES", "ON-DEMAND CARE" |
| Metric | 40 / 700 | "7.4", "42" on Reports |

Font families (est.): headings look like **Plus Jakarta Sans**, body like **Inter**. The current app pins Roboto. Confirm the families from Figma before adding fonts (see §6).

### 1.3 Spacing, radii, shadows (est.)

The PNGs are 402-461 px wide with an outer frame margin of about 8 px, so the device frame is about 390 wide (the app's reference frame is 393x852, `USER_FLOWS.md`).

| Token | Value (est.) |
|---|---|
| Page gutter | 20 |
| Card padding | 16 |
| Gap between cards | 16 |
| Gap inside a card | 8-12 |
| Section gap (heading to content) | 24 |
| Card radius | 24 (Find a Hospital, History); 16 for inner panels |
| Button radius | Full pill (height 48-52) |
| Chip radius | Full pill (height 28-32) |
| Icon circle | 40-48 diameter |
| Card shadow | Very soft: y 4, blur 16, `#111C2D` at about 5% |
| App bar | 64 dp, page color `#F9F9FF`, soft fade shadow about 6 px below; dark `#111C2D` back arrow, chevron or close X (per PNG), title left-aligned at 68 dp (ELE-72) |

### 1.4 Icons

Material Symbols, **outlined**, 20-24 px, tinted with the role colors above. The Test FAB uses a flask icon.

### 1.5 Logo and app icon (ELE-137)

The mark is concept A from the user's logo concepts (chosen 2026-10-26): a white "Z" whose bottom stroke waves off to the right, with a `primaryContainer` (`#9AF3E3`) oval head.
It sits on a square tile with a linear gradient from `#14907F` (top left) to `primary` `#005E55` (bottom right).
Source: `zmen-mark.svg`, 108 unit viewBox.

- **In-app lockup** (`ZmenLogo`, `lib/core/widgets/zmen_logo.dart`): the mark tile (`ZmenMark`, drawn with a `CustomPainter`, no image asset) beside an upright "ZMEN" in Plus Jakarta Sans ExtraBold (800), `primary`.
  Proportions follow the concepts' lockup: tile 48/46 of the word size, corner radius a quarter of the tile, gap 16/46, letter-spacing 2/46.
  The tile grows with the system text size, and the lockup scales down instead of overflowing on a narrow phone.
  Login and Sign Up use it at 34.
  It replaces the italic wordmark with an underline.
- **Launcher icon**: the app name is "ZMEN".
  The legacy `mipmap-*/ic_launcher.png` files (48-192 px) are the exported PNGs.
  Android 8+ uses the adaptive icon `mipmap-anydpi-v26/ic_launcher.xml`: a gradient background vector, the mark as the foreground vector scaled 0.8 about the centre so it stays inside the 66 dp safe zone, and a one-colour monochrome layer for themed icons.
  The 512 px Play Store icon is not an app resource.

## 2. Screen inventory (P1-2)

| PNG | Route / widget | Change |
|---|---|---|
| `ui/main/Home.png` | `HomePage` | **Changed**: greeting + avatar, week calendar strip, "Last Check N days ago", Test Now / Buy Testing Kit (disabled, neutral, one-line title, "coming soon" semantics; ELE-101 supersedes the ELE-94 tap target), Consult a Doctor card, pH and concentration trend charts |
| `ui/main/History.png` | `HistoryPage` | **Changed**: entries grouped by date, each card shows time, verdict pill, pH, sperm count, viscosity, View report |
| `ui/main/Reports.png` | `TestResultPage` (also used by `HistoryDetailPage`) | **Changed**: verdict header, Biomarker Breakdown with range bars, Recommended Actions with nearest clinic |
| `ui/main/Account Settings.png` | `AccountSettingsPage` | **Changed**: profile card, grouped settings sections, Log Out pill |
| `ui/others/Account Settings.png` | same | Byte-identical duplicate of the file above |
| `ui/others/Edit Profile.png` | `EditProfilePage` | **Changed**: photo, name, email, DOB, sex, address, insurance |
| `ui/others/Call a Doctor.png` | (removed) | **Retired by user decision (2026-10-25, ELE-109).** The page and its Nearby Doctors strip no longer exist. The **Care** tab is Find a Hospital itself, with no back arrow |
| `ui/others/Find a Hospital.png` | `FindHospitalPage` | **Changed**: search, filter chips, embedded map, Verified Centers list, info note |
| `ui/others/Privacy and Terms.png` | **New** `PrivacyTermsPage` | **Replaces** `PrivacyPage` + `TermsPage` (Settings now has one "Privacy & Terms" row) |
| `ui/others/Verify Email.png` | `VerifyEmailScreen` | **Changed** (ELE-135, ELE-141): centred, upper third: a 128 px `primarySoft` circle (104 px below 720 px of height) with a filled envelope in `primaryAction` at 55% and a 22 px `calendarPast` badge with a white "1", then "Verify your email" (`heading`, `onSurface`), the body in `onSurfaceVariant`, then (40 px below, 24 px in compact mode) a full-width `primaryAction` "Open my email app" pill and a `primary` "Resend email" text button. **Deviations:** colours and type from the tokens, not the PNG's pink and light title; sentence case, not capitals; the app's pill button, not the PNG's rounded rectangle; the body keeps the ELE-130 meaning and shows the address ("Open the link in the email we sent to <email>. This page continues on its own."); no "Waiting for verification" spinner or hint (ELE-141, user decision; it reverses ELE-130), and the automatic check runs silently; "Use a different email? Sign out" is a quiet caption line at the bottom (user decision). Open my email app launches the default email app (`MainActivity` channel `zmen/email_app`); with none, a notice says "No email app found. Open your email in a browser." |
| `ui/test/Reminders.png` | `StartTestPage` | **Changed**: four reminder cards with chips, confirmation checkbox, "I'm Ready to Start" |
| `ui/test/Phase 1.png` | `PhTestPage` | **Changed**: 3-segment progress, instruction card, camera viewport, Capture, Card Guide Help |
| `ui/test/Phase 2.png` | `SemenTestPage` | **Changed**, same layout. The PNG copy is placeholder text; keep the current copy |
| `ui/test/Phase 3.png` | `ViscosityTestPage` | **Conflict**: the PNG shows a camera capture; the app uses a manual slider (no viscosity model exists). See §7 |

Screens with no PNG keep their current layout and get the new tokens only: `LoginPage`, `SignUpPage`, `FinishedTestPage`, `HelpPage`.

### Navigation

The bottom bar becomes **Home · History · [Test FAB] · Care · Settings** (Care replaces Maps).
Care is `FindHospitalPage` itself (ELE-109). Settings → "Find a Hospital & Clinics" and Reports → "Find Nearby Urologists & Clinics" select the Care tab (ELE-110) instead of pushing a second copy.

## 3. Components

| Component | Variants and states |
|---|---|
| `PrimaryButton` | Filled `primary` or `primaryAction`, pill, optional leading icon. States: default, pressed (darken ~8%), disabled (38% opacity), loading (spinner, label hidden; announced as "<label>, loading", ELE-93) |
| `PrimaryButton.outlined` | White pill, `primary` outline and text, same states as `PrimaryButton` ("Buy Testing Kit", "Find Nearby Urologists & Clinics"; added 2026-10-10, ELE-29) |
| `TonalButton` | `surfaceContainerLow` fill, `primary` text ("Call", "Card Guide Help") |
| `DangerTonalButton` | `errorSoft` fill, `error` text (Log Out) |
| `AppCard` | White, radius 24, soft shadow, padding 16 |
| `IconCircle` | 40-48 circle, container color + role-tinted icon |
| `StatusPill` | Normal (`primaryContainer` + check icon), BPH Flagged (`errorContainer` + warning icon), Unknown (assumed: `surfaceContainer` + help icon) |
| `Chip` | Filter chip: selected = `primary` fill with white text and check icon; unselected = `surfaceContainer`. Tag chip: small, `surfaceContainer` or `error` (Critical) |
| `AppTopBar` | Back arrow (or close X in the test flow) + left-aligned title, optional trailing action |
| `BottomNav` | 4 items + raised circular Test FAB (`primaryAction`), active = `primary` icon + label, inactive = `navInactive` |
| `SettingsRow` | IconCircle + title + subtitle + chevron, or a trailing toggle |
| `SectionHeader` | Overline label (`onSurfaceVariant`) above a grouped card |
| `InfoNote` | `surfaceContainerLow` panel, info icon, caption text (disclaimers) |
| `MetricRow` | Icon + label + right-aligned value + unit (History cards) |
| `RangeBar` | Track + highlighted reference window + value marker (Reports) |
| `TrendChart` | Line chart, reference band, left value axis (2-4 round ticks, always incl. the WHO reference), outlier color (Home) |
| `HospitalCard` | IconCircle (type icon), name, distance + category, Call (tonal) + Directions (filled) |
| `MapMarker` | User: `primary` dot. Facility: white rounded square with type icon; selected: `primary` fill, white icon |
| `HospitalDetailsSheet` | **Assumed** (no PNG): bottom sheet with name, category, address, distance, Call and Directions |
| `PhaseProgress` | 3 segments; done = `primary`, todo = `surfaceContainerHigh` |
| `CameraViewport` | Rounded 20, dark, flash toggle top-left, overlay guide |

## 4. Per-screen notes

**Find a Hospital** (the map feature):
- Search field: filters the loaded facilities by name (no city or zip geocoding; placeholder "Search facility name..."), with a locate-me button on the right. Without location, a "Search this area" button appears over the map (contract §4).
- Filter chips: All Nearby (default), Urology, General Hospital, Fertility (cut off in the PNG; est.).
- Map card: about 190 tall, radius 24, overlay chip "Location enabled • Near you" (no geocoder, contract §4), recenter button bottom-right.
- List header: "Verified Centers" + count chip ("3 found") + "Sort by distance" menu.
- Each `HospitalCard` shows distance and category. Call is hidden or disabled when the facility has no phone (assumed).
- Footer `InfoNote`: "Facility listings provided for convenient screening follow-up..."
- Data and behavior: `docs/contracts/hospitals.md`.

**Reports**: verdict card, then Biomarker Breakdown (pH, concentration, viscosity), the not-a-diagnosis disclaimer, and Recommended Actions with the nearest relevant facility from the same contract.

**History**: group entries by calendar day; "TODAY" chip on today's group. Each card needs pH, concentration and viscosity, which history entries do not store today (see §7).

**Home**: "Last Check N days ago" and the calendar strip come from history `createdAt`. Trend charts need per-entry metric values (§7).

## 5. States the PNGs don't show (all **assumed**)

| Screen | State | Default |
|---|---|---|
| Any data screen | Loading | Skeleton cards in the card shape, no spinner over the whole page. `Shimmer` + `Skeleton*` (`lib/core/widgets/skeleton.dart`): surface-token shapes sized like the loaded content, a light band sweeping left to right every 1.4 s, static under reduced motion, one semantics label (ELE-98) |
| History, Home | Empty | IconCircle + "No tests yet" + "Test Now" button |
| Find a Hospital | Location permission denied | Map card replaced by a panel: explanation + "Allow location" button + "Browse the map instead" (opens the map on Metro Manila for pan-and-search, contract §4) |
| Find a Hospital | Permanently denied | Same panel, button opens app settings |
| Find a Hospital | Location services off | Same panel, button opens location settings |
| Find a Hospital | No results | "No matching facilities within 15 km" + "Show all facility types" / "Expand to 30 km" |
| Find a Hospital | Network / Overpass error | No results yet: inline error card with Retry. Earlier results visible (Search this area, Expand, Retry): they stay and a notice with Retry replaces the card (ELE-107) |
| Home, History | History load error | No data yet: inline error card with Retry. Earlier data visible: it stays and a "Could not refresh your history." notice with Retry shows (ELE-107) |
| Help | Tutorial video not bundled | An info notice (`AppNoticeKind.info`), neutral fill and no error icon |
| Any screen | Request error (sign-in, save, test upload, dialer) | A compact floating notice (`showAppNotice`, `lib/core/widgets/app_notice.dart`, ELE-107): `errorContainer` fill, error icon, 14 sp text, swipe or close icon to dismiss, auto-hides after 5 s (8 s with an action such as Retry), announced as a live region. The same message is not shown twice and a new one replaces the old. Entered fields and earlier data stay. **Supersedes the inline red text / error note under a button.** Field validation stays under its field, and full-page empty and permission states stay in the page. Rule: no data to show means the in-page card; earlier data visible means a notice plus Retry and the data stays. Keep the copy under about 50 characters: at text scale 1.5 on 320 wide with the keyboard up the text column is about 120 dp, so longer copy wraps to many lines (checked in `app_notice_test.dart`). Dismissing is by swipe or the close icon; a dismissed error keeps its recovery in the page (Retry on the card, the Retry or Save button in the flow). With earlier data on screen after a failed refresh, Home and History keep a small centred "Couldn't refresh. Retry" line (`StaleDataLine`, `lib/core/widgets/stale_data_line.dart`) until the next good snapshot; its Retry shows a spinner ("Retry, loading") and ignores taps while the retry is in flight |
| Reports | Unknown verdict | `StatusPill` Unknown, copy "Result could not be classified" |
| Test phases | Camera denied | Viewport shows explanation + "Choose from gallery" |
| Buttons | Disabled / loading | §3 PrimaryButton |

## 6. Assets to add to `pubspec.yaml`

| Asset | Status |
|---|---|
| Plus Jakarta Sans, Inter (est.) | Bundle as font assets (no new package). Needs confirmation from Figma |
| Material Symbols outlined | The built-in `Icons.*_outlined` covers almost all of them; no package needed |
| `flutter_map`, `latlong2` | New dependencies, approved with the map-provider decision (2026-10-10) |
| Charts (Home) | Draw with `CustomPainter` to avoid a dependency, or ask to add one |
| Avatar / doctor / clinic photos | Not available; placeholders only |

## 7. Conflicts between the designs and the data (decided 2026-10-10)

Rule from the product owner: **follow `SCORING.md` and show only what is present in the data.** A design element with no data behind it is left out, not faked.

| # | Design shows | Decision |
|---|---|---|
| D1 | pH reference 7.2 - 8.0 | Follow `SCORING.md`: pH ≥ 7.2. Range bar has 7.2 as its only threshold |
| D2 | Concentration ≥ 15 M/mL | Follow `SCORING.md`: ≥ 16 M/mL (WHO 2021) |
| D3 | Viscosity as thread length in cm, Phase 3 as a camera capture | Show the stored value: the unitless 0-100 slider (or "Not recorded" when skipped). Phase 3 keeps the slider inside the new layout; no cm unit |
| D4 | Telehealth doctor, video visits, reviews and ratings, "Verified", "In-Network" | Replace the fake doctor with **real nearby doctors from OpenStreetMap** in the Philippines (`docs/contracts/hospitals.md` §8). Video visits, ratings, reviews, "Verified" and "In-Network" are left out (no data) |
| D5 | DOB, biological sex, insurance, Patient ID, Verified Patient, photo | Left out. Edit Profile shows the existing fields only (username, age, address) |
| D6 | Notifications and theme toggles | Left out |
| D7 | History cards and Home trends show metric values | **Update the schema:** new history entries also store `phLevel`, `spermConcentration`, `viscosity`. Older entries without them fall back to fetching their `pro_assessments` doc |
| D8 | "Protocol Integrity 100% / Triplicate Confirmed", "WHO 6th Edition", "Verified Benchmark Standard" | Left out (not measured) |
| D9 | Privacy copy claims AES-256, HIPAA, 60-second erasure, on-device processing | **Drop the claims.** Build the PNG layout, but remove every claim the app does not fulfil (AES-256, HIPAA, 60-second erasure, on-device processing, "never uploaded", audits, cartridges). Keep the true statements: scan photos are sent to the AI server for analysis and not stored; only derived numbers are saved; location is sent to OpenStreetMap to find facilities |
| D10 | Distances in miles | km (region: Philippines) |
| D11 | Home trend charts label points (dates under the first and middle point, values on the last and out-of-range points) | **Decision reversed 2026-10-26 (ELE-125), superseding ELE-113:** a label on every point again, and no left value axis. Each label is real text at the 393 x1.0 size (11 px, scaled with the system text size) placed above or below its point, whichever side is clear, then shifted sideways or lifted a few px if both are blocked. A label never touches the line, any marker, the WHO reference line or another label, and stays inside the chart box (room is reserved above and below the plot). If labels still collide, the least important are dropped: the last and first points are placed first, then out-of-range points, then the rest. A first, last or out-of-range label with no clear spot near its point is not dropped but takes the closest clear spot in its column (beside the point, or farther above or below, at worst in the room reserved above or below the plot), so the first and last labels are always shown (F-14). The first and middle points show their date when in range; the others show their value |
| D12 | Home "Sperm Concentration" trend card: title, value and status pill on one row, about 54 px between title and value | **User decision 2026-10-26 (ELE-123):** the design type is about 20% smaller than ours, so at full size the row cannot hold the gap. When the title fits on one line but would sit under 30 px from the value, the status pill drops below the value, right-aligned. The pH card keeps its one-row layout |
| D13 | Home Test Now / Buy Testing Kit tiles: about 52 px tall in Home.png, icon beside the title | **User decision 2026-10-26 (ELE-126):** compact like the design (48 px minimum tap target). **User decision 2026-10-26 (ELE-136):** 13 px padding above and below the text (8 px at the sides), so a tile is about 60 px tall at 393 x1.0 instead of about 50; only the padding changed. The icon stays beside the text on every phone and the two tiles do not grow to match each other. When the text does not fit, the subtitle is dropped first, then the title wraps between words. Text never shrinks and never breaks inside a word. If a title word is wider than the room beside the icon in a half-width tile (for example "Testing" at x2.0 on 320 and 360 px phones), the two tiles stack, each full width, icon still beside the text. This replaces the ELE-122 stacked icon and equal-height tiles |
| D14 | Account Settings: separate "Help & Guides" and "Testing Kit Instructions" rows; a Help page of video tutorials | **User decision 2026-10-26 (ELE-138):** one row, "Help & Testing Guide" ("How to test and read your results"), opens `HelpPage`, titled the same. No videos: seven text topics that expand in place with numbered steps (Before you begin, Testing pH, The semen sample photo, Viscosity, Reading your results, Tips for clear photos, Finding a hospital or doctor), then the not-a-diagnosis note. Every step repeats copy the app already shows (pre-test protocol, phase pages and guides, report, `SCORING.md`); no new medical advice. Steps wrap between words at any text size; when a topic title word would not fit beside the icon ("Viscosity" at 320 x2.0), all topic icons drop together. The Phase 2 and 3 Card Guides link to their topic (`HelpPage(initialTopic:)`) instead of "Watch the ... tutorial here" |
| D15 | Home trend cards always draw the chart, so a single result is one dot at the top of an empty WHO band | **User decision 2026-10-26 (ELE-140):** a trend card with exactly one result keeps its header (title, latest value, status pill, D12 layout) and the WHO reference legend, and replaces the chart with a short note: a small trend icon in the primary colour, "Your trend appears after your next test.", and "First result: Oct 1" in the chart's date format (left out when the result has no date). The card is shorter than the chart version. The note wraps between words at any text size and never shrinks. Two or more results keep the chart (D11). With no results for a metric, Home shows no card for it (unchanged) |

## 8. Estimated values

Accepted as-is on 2026-10-10 (ELE-6): §1.2 type scale, §1.3 spacing, radii and shadows, the Call a Doctor `tertiaryContainer`, and the font families (Plus Jakarta Sans for headings, Inter for body).
The fourth filter chip is **Fertility**.
Agents measure against the PNG at 393x852 when a value here looks wrong, and raise a `design` comment instead of guessing.
