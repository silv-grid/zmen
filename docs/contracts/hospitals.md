# Contract: Nearby Facilities (Hospital Map)

Status: **approved** at the Planning Gate (ELE-5, 2026-10-10). Later changes are dated inline.
Owners: Backend implements the repository and relevance logic; Frontend consumes them; QA tests both.
Change rule: nobody changes this interface in code first. Propose the change in a Linear comment with the `contract` label; the Lead updates this file; then code follows.

## 1. Decisions

| ID | Decision | Date | Reason |
|---|---|---|---|
| P1-4 | Map: `flutter_map` + `latlong2`, OpenStreetMap raster tiles | 2026-10-10 | Free, no key, fits the zero-cost rule (`ARCHITECTURE.md` §3) |
| P1-5 | Data: live OpenStreetMap **Overpass** query, nothing stored | 2026-10-10 | Already implemented and documented; no seed region or maintenance |
| Platform | Android only | 2026-10-10 | Product owner |
| Region | Philippines (km, +63 phone numbers) | 2026-10-10 | Product owner |
| P1-6 | "Nearest": Overpass `around:` radius filter on the server, exact haversine distance and sort on the client | 2026-10-10 | One query returns at most ~100 elements, so client sorting is trivial; geohash indexing only matters for a stored dataset, which we no longer have |

Consequences for task.md: P3-1 (Firestore schema), P3-2 (seed script), P3-3 (rules) and P3-6 (indexes) are **dropped**. There is no `hospitals` collection, so there are no new rules.

## 2. Data shape

```dart
enum FacilityType { hospital, clinic, doctor }

/// Normalized specialties we care about. OSM values not in this list are dropped.
enum Specialty { urology, andrology, fertility, general }

class Facility {
  final String id;               // OSM id, e.g. "node/123" or "way/456". Stable across queries
  final String name;             // Never empty. Unnamed OSM elements are excluded, not shown as "Unnamed"
  final FacilityType type;
  final Set<Specialty> specialties;  // May be empty
  final double lat;
  final double lon;
  final double distanceKm;       // Haversine from the query center, >= 0
  final String? phone;           // Raw OSM phone / contact:phone. Null if absent
  final String? address;         // "street housenumber, city"; null if no parts
  final String? openingHours;    // Raw OSM opening_hours; null if absent
}
```

### OSM tag mapping

| Field | OSM source (first match wins) |
|---|---|
| `type` | `amenity=hospital` or `healthcare=hospital` → hospital; `amenity=clinic` or `healthcare=clinic` → clinic; `amenity=doctors` or `healthcare=doctor` → doctor. When an element has several, precedence is hospital, then clinic, then doctor (tested in ELE-16) |
| `specialties` | `healthcare:speciality` split on `;`: `urology` → urology, `andrology` → andrology, `fertility`, `reproductive_medicine` or `infertility` → fertility (taginfo 2026-10-10: `fertility` 517 uses worldwide, the other two under 10 each), `general` → general |
| `phone` | `phone`, then `contact:phone` |
| `address` | `addr:street` + `addr:housenumber`, `addr:city` |
| `lat` / `lon` | `lat`/`lon` for nodes, `center` for ways and relations (`out center`). A value of 0 is a valid coordinate and is kept; missing coordinates, non-numeric values, or values outside lat -90..90 / lon -180..180 drop the element (ELE-77) |

Elements without valid coordinates or without a `name` are dropped.

## 3. Repository interface

```dart
class FacilityQuery {
  final double lat;          // -90..90
  final double lon;          // -180..180
  final double radiusKm;     // default 15, max 50
}

abstract interface class FacilityRepository {
  /// All facility types within the radius, sorted by distanceKm ascending,
  /// ties broken by name, then id. At most 100 results.
  /// Throws FacilityException on failure. Returns [] when nothing is found.
  Future<List<Facility>> findNearby(FacilityQuery query);
}
```

- `OverpassFacilityRepository` is a new, independent implementation; it does not wrap the old `OverpassClient` (decided 2026-10-10, ELE-27). The old client, `NearbyFacility` and their characterization test were removed in ELE-80 (2026-10-14), after the screen moved to the repository (ELE-54).
- Overpass returns `out center 500`; the client then sorts and caps at 100, so the server cap cannot drop the nearest results.
- Every request sends the app `User-Agent` (`health.zmen.zmen_mobile`); Overpass answers 406 to the default Dart UA (ELE-86).
- Other non-200 statuses (not 429 and not 5xx), and a 200 without an `elements` list, are `badResponse`.
- `FakeFacilityRepository` (P3-7) returns deterministic fixtures and can be told to return empty or throw each `FacilityException` kind.
- **Filtering is client-side.** The screen fetches once per location and radius; switching filter chips never triggers a new query. This also keeps us well under Overpass rate limits.
- **Shared, cached and retried (ELE-97).** The app has one repository instance. Identical queries (same radius and center rounded to 3 decimals) share one in-flight request, and successful results are kept in memory for 5 minutes. HTTP 429 and 504 are retried twice (after 2 s and 5 s; `Retry-After` honored up to 8 s), and no retry starts unless a full-length attempt can still end inside 90 s, so the worst case stays within 90 s. Errors are never cached. Nothing is persisted; a restart clears the cache. **Timeouts (ELE-102, 2026-10-25):** the public Overpass instance was measured answering after 28-42 s from Manila (even a trivial query took 28 s), so each attempt waits up to 55 s (query `[timeout:50]`). A client timeout is never retried: the user gets "Taking too long" + Retry at about 55 s.

### Errors

```dart
enum FacilityErrorKind { network, timeout, rateLimited, serverError, badResponse }
class FacilityException implements Exception { final FacilityErrorKind kind; final String message; }
```

| Kind | Trigger | UI (`DESIGN.md` §5) |
|---|---|---|
| `network` | No connectivity / socket error | "You're offline" + Retry |
| `timeout` | No response in 55 s | "Taking too long" + Retry |
| `rateLimited` | HTTP 429 or 504 after the retries | "Busy, try again in a minute" + Retry |
| `serverError` | Other 5xx | Generic error + Retry |
| `badResponse` | Non-JSON or unexpected shape | Generic error + Retry |

Empty result is **not** an error: it returns `[]` and the UI shows the no-results state.

## 4. Location

Location is a separate service, not part of the repository, so it can be faked in tests (P5-5).

```dart
enum LocationStatus { granted, denied, deniedForever, servicesOff }
abstract interface class LocationService {
  Future<LocationStatus> status();
  Future<LocationStatus> request();
  Future<({double lat, double lon})> current();   // Only call when granted
  Future<void> openAppSettings();
  Future<void> openLocationSettings();
}
```

Fallback when location is unavailable (decided 2026-10-10, ELE-7): **pan-and-search.** The map opens centered on Metro Manila; the user drags it and taps "Search this area", which runs `findNearby` at the map center. No geocoding service is added. The search field filters the loaded facilities by name on the client.

### Address lookup (ELE-103)

Decided 2026-10-25. Fills an empty profile address from the device location. It is separate from the facility search and from `LocationService`.

```dart
enum AddressFailure { noResult, offline, timeout, serviceError }
sealed class AddressLookupResult {}
final class AddressFound extends AddressLookupResult { final String address; }
final class AddressUnavailable extends AddressLookupResult { final AddressFailure reason; }

abstract interface class AddressLookup {
  /// Never throws for an expected failure.
  Future<AddressLookupResult> addressFor(({double lat, double lon}) position);
}
```

- `NominatimAddressLookup`: `GET https://nominatim.openstreetmap.org/reverse` (`jsonv2`, `zoom=18`, `addressdetails=1`, English), User-Agent `health.zmen.zmen_mobile`, 8 s timeout, no retries. The address is built from parts, each the first present key in its group: house number and road (`road`, `pedestrian`, `footway`), area (`suburb`, `neighbourhood`, `quarter`, `village`), city (`city`, `town`, `municipality`, `city_district`), province (`state`, `province`, `region`); `display_name` is not used.
- Failures: 200 with an `error` field or no usable parts is `noResult`; transport errors are `offline`; no answer in 8 s is `timeout`; 429, any other non-200 status, or an unparseable body is `serviceError`.
- Call-site rules (these keep us inside the OSM usage policy, so there is no throttle in the lookup): at most one call per app session (ELE-112: an FE session cache around `AppServices.addressLookup` reuses the first result on later Edit Profile opens, and a failed lookup is not retried in the same session), only when location is `granted` and the address field is empty. Discard the result if the field was edited or filled meanwhile. Never overwrite a saved or user-edited address. The result only pre-fills the field; saving stays an explicit action, and denied, `deniedForever`, services off, any `AddressUnavailable` or a failing `current()` leave manual editing and saving untouched.
- Privacy: the coordinates leave the phone only in this request, rounded to 4 decimals (about 11 m). They are never logged, stored, put in exception messages or analytics. Only the resulting address text is saved, and only on Save. The privacy page must say that location may be sent to OpenStreetMap's Nominatim service to fill the address.

## 5. Relevance (P1-3)

Relevance picks the **default filter chip** and never hides facilities: the user can always switch to All Nearby.

```dart
enum FacilityFilter { allNearby, urology, generalHospital, fertility }

class ScreeningContext {
  final RiskLevel risk;            // low | high | unknown (SCORING.md §3)
  final bool phAbnormal;           // WHO reference, SCORING.md §4
  final bool concentrationAbnormal;
}

/// Pure function, table-tested (P3-5).
FacilityFilter defaultFilterFor(ScreeningContext? context);

/// Pure function: does this facility match this chip?
bool matches(Facility f, FacilityFilter filter);
```

| Input | Default chip | Why |
|---|---|---|
| No context (opened from Care tab or Settings) | All Nearby | Nothing to tailor to |
| `risk == high` (BPH) | Urology | BPH is a urology referral |
| `risk == low`, `concentrationAbnormal` | Fertility | Low concentration is a fertility follow-up |
| `risk == low`, `phAbnormal` only | Urology | pH outside range suggests a urology check |
| `risk == low`, all normal | All Nearby | No specific referral |
| `risk == unknown` | All Nearby | Never imply a referral from an unclassified result |

| Chip | Matches |
|---|---|
| All Nearby | Every facility |
| Urology | `specialties` contains urology or andrology |
| General Hospital | `type == hospital` |
| Fertility | `specialties` contains fertility or andrology |

If the default chip has zero matches but All Nearby has results, the UI shows the no-results state for that chip with a "Show all nearby" action. It does **not** switch silently.
Confirmed 2026-10-10: relevance means related to the user's condition (picks the chip) and location (radius and distance sort).

## 6. Map

- Tiles: `https://tile.openstreetmap.org/{z}/{x}/{y}.png`, with a `userAgentPackageName` of `health.zmen.zmen_mobile` and visible "© OpenStreetMap contributors" attribution (OSM tile usage policy).
- The list and the markers come from the **same** filtered, sorted list, so they cannot disagree (P4-7).
- Tapping a marker selects the card and opens `HospitalDetailsSheet`; tapping a card centers the map on its marker.
- Directions: `geo:` URI (Android only; iOS is not shipped). Call: `tel:` (hidden when `phone == null`).

## 7. Privacy

- The device's coordinates leave the phone only in the Overpass request, rounded to 3 decimals (about 110 m).
- Coordinates and results are never written to Firestore, logs or analytics.
- The screening result is used on-device only, to pick the default chip. It is never sent to Overpass.
- The privacy copy must say that location is sent to OpenStreetMap's Overpass service to find facilities.

## 8. Doctors (D4)

Decided 2026-10-10: **region Philippines, source OpenStreetMap via Overpass** (option a). No named-doctor list is scraped or bundled.

- The separate Call a Doctor screen was retired on 2026-10-25 by user decision (ELE-109). The Care tab is Find a Hospital.
- `type == doctor` facilities (`amenity=doctors` / `healthcare=doctor`) come from the same `findNearby` result and appear in Find a Hospital like any other facility, labeled "Doctor", under the same relevance chips (§5). No second query.
- Each card shows only what OSM has: name, type, distance, phone. Never "on call", response times, photos or ratings.
- Overpass coverage in the Philippines is densest in Metro Manila and Cebu; QA checks a provincial location too (P5-8).
