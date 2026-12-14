# Data model

All data lives in PocketBase. The schema is defined as migrations in [`server/pb_migrations/`](https://github.com/hjorven/Fahrtenbuch-App/tree/server/server/pb_migrations) on the `server` branch (13 files, applied in order on startup). The apps keep cars, users, trips, fill-ups and settlement payments locally in SwiftData (iOS) and Room (Android). Other costs, due dates and reservations are read from the server directly.

Collection and field names are German. The tables below give the English meaning; the [glossary](GLOSSARY.md) lists all terms.

Every collection also has the PocketBase fields `id`, `created` and `updated`. The apps create the `id` themselves (15 characters, `a-z0-9`), so records made offline upload without clashes. `updated` is the sync cursor: each app asks only for records changed since the newest `updated` it has seen.

## users

PocketBase's built-in auth collection, one account per person.

| Field | Type | Meaning |
|---|---|---|
| `name` | text | Display name |
| `passwort_aendern` | bool | Must change the starting password on next login |
| `app_version` | text | App version last reported by the phone |
| `geraet` | text | Phone model |
| `letzter_sync` | date | Last successful sync |

## fahrzeug (car)

| Field | Type | Meaning |
|---|---|---|
| `name` | text, required | e.g. "Bus" (van) |
| `kennzeichen` | text | Licence plate |
| `kraftstoff` | select | Fuel: `benzin` (petrol), `diesel`, `elektro` (electric), `sonstiges` (other) |
| `km_stand` | number | Last known odometer reading. Can only go up through the API |
| `preis_pro_km` | number | Fixed price per km, overrides the computed cost |
| `farbe` | text | Colour used in the apps and on the display, e.g. `#2E7D32` |
| `aktiv` | bool | Hidden when false (car sold) |

The first migration creates three cars: E-Auto (electric car), Kombi (estate car) and Bus (van).

## fahrt (trip)

| Field | Type | Meaning |
|---|---|---|
| `fahrzeug` | relation → fahrzeug, required | Car |
| `fahrer` | relation → users, required | Driver |
| `mitfahrer` | relation → users (up to 10) | Passengers who share the cost |
| `start` | date, required | Start time |
| `ende` | date | End time, empty while the trip is running |
| `km_start`, `km_ende` | number | Odometer at start and end |
| `strecke_km` | number | Distance from GPS |
| `max_kmh`, `schnitt_kmh` | number | Top and average speed |
| `zweck` | select | Purpose: `privat` (private), `geschaeftlich` (business), `sonstiges` (other) |
| `start_ort`, `ziel_ort` | text | Start and destination, from reverse geocoding |
| `route` | text | Encoded polyline (Google format, precision 5) |
| `notiz` | text | Note |
| `vorlaeufig` | bool | Provisional: recorded automatically, not yet confirmed by the driver |
| `test` | bool | Test record, ignored in all statistics |
| `diagnose` | JSON (max. 200 KB) | GPS and motion log for test trips |
| `geloescht` | bool | Soft delete |

As an estimate, one hour of driving with a point every 5 seconds is about 720 points, which is only a few KB as a polyline.

## tankvorgang (fill-up or charging session)

| Field | Type | Meaning |
|---|---|---|
| `fahrzeug` | relation → fahrzeug, required | Car |
| `fahrer` | relation → users, required | Who paid |
| `datum` | date, required | Date |
| `km_stand` | number, required | Odometer reading |
| `liter` | number, required | Litres, or kWh for an electric car |
| `preis_pro_liter` | number | Price per litre or per kWh |
| `gesamtpreis` | number | Total price |
| `vollgetankt` | bool | Full tank. Only full tanks count for consumption |
| `ladeort` | select | Electric cars: `zuhause` (home, counts as 0 €) or `oeffentlich` (public charger) |
| `tankstelle` | text | Station |
| `beleg` | file (JPEG, PNG, HEIC, max. 10 MB) | Receipt photo. Protected: only served with a file token |
| `notiz` | text | Note |
| `test` | bool | Test record |
| `geloescht` | bool | Soft delete |

Consumption between two full tanks:

```
consumption_l_per_100km = litres_since_last_full_tank / (km_now - km_at_last_full_tank) * 100
```

## kosten (other costs)

| Field | Type | Meaning |
|---|---|---|
| `fahrzeug` | relation → fahrzeug, required | Car |
| `bezahlt_von` | relation → users | Who paid |
| `erfasst_von` | relation → users | Who entered it |
| `datum` | date, required | Date |
| `art` | select | Kind: `werkstatt` (garage), `versicherung` (insurance), `steuer` (tax), `waesche` (car wash), `parken` (parking), `sonstiges` (other) |
| `betrag` | number, required | Amount in euros |
| `notiz` | text | Note |
| `test` | bool | Test record |
| `geloescht` | bool | Soft delete |

## ausgleich (settlement payment)

Records that someone paid their share from the monthly cost split.

| Field | Type | Meaning |
|---|---|---|
| `von` | relation → users, required | From |
| `an` | relation → users, required | To |
| `betrag` | number, required | Amount |
| `zeitraum` | text, `YYYY-MM` | Month it settles |
| `datum` | date, required | Date of payment |
| `notiz` | text | Note |
| `geloescht` | bool | Soft delete |

## termin (due date)

| Field | Type | Meaning |
|---|---|---|
| `fahrzeug` | relation → fahrzeug, required | Car |
| `art` | select, required | `tuev` (roadworthiness test), `inspektion` (service), `reifen` (tyres), `versicherung` (insurance), `sonstiges` |
| `faellig` | date, required | Due date |
| `erledigt` | bool | Done |
| `notiz` | text | Note |
| `geloescht` | bool | Soft delete |

## reservierung (reservation)

| Field | Type | Meaning |
|---|---|---|
| `fahrzeug` | relation → fahrzeug, required | Car |
| `wer` | relation → users, required | Who reserved it |
| `von`, `bis` | date, required | From, until (at most 14 days, no overlap with another reservation of the same car) |
| `notiz` | text | Note |
| `geloescht` | bool | Soft delete |

## einladung (invite or reset code)

Not readable through the API. Used only by the server hooks.

| Field | Type | Meaning |
|---|---|---|
| `code` | text, 12 characters, unique | Code without look-alike characters (no 0/O, 1/I) |
| `typ` | select | `einladung` (invite, 24 h) or `reset` (password reset, 15 min) |
| `erstellt_von` | relation → users | Who created the invite |
| `fuer` | relation → users | Account to reset |
| `gueltig_bis` | date | Expiry |
| `benutzt` | bool | Already used |

## bericht (problem report)

Created by "Report a problem" in the apps. Only superusers (the admin UI) can read it.

| Field | Type | Meaning |
|---|---|---|
| `von` | relation → users, required | Reporter |
| `text` | text | Description |
| `diagnose` | JSON (max. 200 KB) | Diagnostics from the phone |
| `app_version`, `geraet` | text | App version and phone model |

## Access rules

All logged-in users can read everything except `einladung` and `bericht`. Each person can only change their own records:

| Collection | Create | Update |
|---|---|---|
| `fahrt`, `tankvorgang` | logged in and `fahrer` = self | `fahrer` = self |
| `kosten` | logged in and `erfasst_von` = self | any logged-in user |
| `ausgleich` | logged in and `von` or `an` = self | `von` or `an` = self |
| `reservierung` | logged in and `wer` = self | `wer` = self |
| `fahrzeug`, `termin` | any logged-in user | any logged-in user |
| `bericht` | logged in and `von` = self | nobody |

The delete rule is locked (`null`) everywhere, so only a superuser can hard-delete. The apps delete by setting `geloescht = true`. A phone that still has a hard-deleted record in its local database would upload it again on the next sync; with the flag, every phone applies the deletion.

## Custom endpoints

Defined in `server/pb_hooks/`:

| Endpoint | Who | What it does |
|---|---|---|
| `GET /api/fahrtenbuch/info` | logged in | Returns all server addresses (home, home IP, Tailscale, downloads) |
| `POST /api/fahrtenbuch/einladung` | logged in | Creates an invite code (24 h) |
| `POST /api/fahrtenbuch/beitreten` | anyone with a code | Creates an account from an invite code |
| `POST /api/fahrtenbuch/reset` | superuser | Creates a password reset code (15 min); used by the display bridge |
| `POST /api/fahrtenbuch/zuruecksetzen` | anyone with a code | Sets a new password from a reset code |
| `POST /api/fahrtenbuch/mitfahren` | logged in | Adds or removes yourself as a passenger on someone else's trip |
