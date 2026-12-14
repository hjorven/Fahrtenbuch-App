# Project plan and architecture

How the apps, the server and the display work together, and the decisions behind them. German names from the code are explained in the [glossary](GLOSSARY.md).

## Goal

- Each driver picks a car, starts a trip (also from a widget) and the app records route, speed, duration and distance.
- Fuel, charging and other costs are logged per car.
- Every phone sees everyone's data.
- The data stays on a server at home, not in someone else's cloud.

## Parts

```
iPhone  (SwiftUI)  ─┐
iPhone  (SwiftUI)  ─┼──►  PocketBase on a Raspberry Pi 4B (Docker)
Android (Compose)  ─┘     REST API, realtime, logins, admin UI
                          │
                          ├─ display-bridge (Python, systemd) ──UART──► ESP32 touch display
                          ├─ downloads (Python, files served on 8091)  app updates, SideStore source
                          └─ backup-probe (Python, monthly)             opens the latest backup and checks it
```

The server first ran on an old HP ProBook laptop and moved to a Raspberry Pi 4B in November 2026. See [Raspberry Pi and display](RASPBERRY-PI.md).

| Part | Branch | Main technologies |
|---|---|---|
| iOS app | `ios` | SwiftUI for iOS 26, SwiftData, MapKit, CoreLocation, CoreMotion, ActivityKit, WidgetKit, App Intents, Vision, XcodeGen |
| Android app | `android` | Kotlin, Jetpack Compose, Material 3, Room, WorkManager, Glance, Fused Location Provider, Activity Recognition, osmdroid, ML Kit |
| Server | `server` | PocketBase 0.40.6 in Docker, JavaScript hooks, Avahi (mDNS) |
| Pi services | `server` | Python 3 (standard library plus pyserial and Pillow), systemd units and timers |
| Display | `display` | ESP32, PlatformIO, Arduino, LVGL 9.2, TFT_eSPI, ArduinoJson |

## Offline first

- Each app keeps cars, trips, fill-ups and settlement payments locally (iOS: SwiftData, Android: Room). Other costs, due dates and reservations are loaded from the server when needed and need a connection.
- New and changed records are marked as not yet uploaded (on Android a `dirty` flag on each row). The next sync uploads them.
- Sync runs when the server is reachable, at home or through Tailscale. It first uploads local changes, then fetches everything that changed on the server since the last sync. The app remembers the newest `updated` timestamp per collection and asks only for newer records.
- A record that is still waiting for upload is never overwritten by the server copy.
- Every record gets its ID on the phone (15 characters, `a-z0-9`, the PocketBase format). Trips created offline upload later without ID clashes.
- While a trip is running, the app uploads it every 2 minutes, so the other phones and the display see it on the way.

## Conflict rules

- Only the person who created a trip or fill-up can change it. PocketBase enforces this with its API rules (see [data model](DATENMODELL.md#access-rules)).
- For cars, the last change wins (`updated` timestamp), with one exception: the odometer (`km_stand`) can only go up. A server hook keeps the higher value if a phone that was offline uploads an older reading. Wrong readings that are too high are fixed by hand in the admin UI.
- Nothing is hard-deleted. Records are flagged with `geloescht = true`, so every phone learns about the deletion. A phone that still had a hard-deleted record would simply upload it again.

## Server-side checks

The apps validate input, but the server does not trust them. Hooks in `server/pb_hooks/` reject:

- fill-ups or charging sessions with 0 or more than 200 litres (or kWh), or more than 5 euros per unit,
- trips that end before they start, or with a lower odometer at the end than at the start,
- odometer readings above 2 million km,
- settlement payments of 0 or to yourself,
- other costs of 0 or more than 50,000 €,
- trips, fill-ups and costs dated more than one hour in the future,
- reservations longer than 14 days or overlapping another reservation of the same car.

Some values are corrected silently: charging at home costs 0 euros, a missing total is computed from amount × price, cost amounts are rounded to cents, and speeds above 250 km/h (GPS outliers) are set to 0. The sanity checks do not apply to PocketBase superusers (the admin UI); the reservation rules do.

## Finding the server

The home router cannot be configured, so there is no fixed IP and no port forwarding. The apps find the server on their own:

1. The Pi announces `_fahrtenbuch._tcp` over mDNS (Avahi). On first setup the apps search for it, so nobody has to type an address.
2. After login the apps call `GET /api/fahrtenbuch/info`, which returns all addresses of the server: `fahrtenbuch.local`, the home IP and, if set, the Tailscale address. The apps save the ones they are missing.
3. On each sync the app tries the saved addresses in turn and uses the first that answers. If a `.local` name works but its IP changed, the saved IP is updated.

A new phone can also be connected with a QR code. An app that is already logged in shows one under Settings with the server addresses and an invite code (valid for 24 hours, usable once), so the new phone can create its own account. The display shows the server address as a QR code too, but as a plain URL that the apps' scanner does not read; the bridge already sends a full connect code for a future firmware.

## Recording a trip

### Start

- Manually in the app, from a widget, the Android Quick Settings tile, the iOS Control Center toggle or the Action button.
- iOS: through the Shortcuts app, e.g. an automation "when connected to the car's Bluetooth, start trip". The intents are `LiveActivityIntent`s, so they always run inside the app process.
- Android: when the phone connects to a car's Bluetooth (pairing set in Settings), a notification asks "Kombi connected. Are you driving?" with *I'm driving* and *No*. If someone else already has a trip running in that car, it offers *I'm coming along* instead. It never starts a trip silently, because a passenger playing music over the car stereo must not be logged as the driver.
- Optional provisional trips (off by default): when the motion sensor reports "in vehicle" and no trip is running, the app records anyway and asks afterwards "Was this your trip?". Provisional trips do not count until confirmed.

### Automatic end

Code comments refer to this section by its old German heading, *Automatisches Fahrtende*, and to the traffic jam rule as *Stau*.

A trip ends by itself when the car stands still for 10 minutes (adjustable per person in Settings).

- Standing still means under 3 km/h and within 100 m of the same point.
- The end time is set back to the moment the car stopped, so the waiting time does not count.
- Driving on within the 10 minutes (post box, bakery, quick refuel) keeps it one trip. A longer stop (shopping) gives two trips, there and back.
- Traffic jams: as long as motion detection (CoreMotion on iOS, Activity Recognition on Android) reports "in vehicle", the 10-minute timer does not run. It starts once it reports "walking" or "still".
- If the guess is wrong, two trips can be merged in the trip list, and one trip can be split at any point.

### Storage

The route is stored as an encoded polyline (Google format, precision 5). As an estimate, one hour of driving with a point every 5 seconds is about 720 points and only a few KB.

## Cost split

There is no fixed consumption per trip. The apps compute costs from the fuel receipts:

1. **Cost per km per car** = fuel cost ÷ km driven between full tanks, averaged over the last 3 full tanks. Electric cars are rarely charged to 100 %, so there every charging session counts, averaged over the last 5.
2. **Each driver's share** = their own km × cost per km. If passengers were marked on a trip, the share of that trip is split evenly between driver and passengers. The kilometres still count only for the driver.
3. **Balance** = share minus fuel bills that person paid.

Example: van, one month, 9.0 l/100 km at 1.75 €/l gives 0.16 €/km.

| | km | Share | Paid at the pump | Balance |
|---|---|---|---|---|
| Driver A | 600 | 96 € | 140 € | gets 44 € back |
| Driver B | 300 | 48 € | 0 € | pays 48 € |
| Driver C | 100 | 16 € | 20 € | gets 4 € back |

Charging at home counts as 0 €. A car can also have a fixed price per km (`preis_pro_km`) that replaces the calculation, for example to include wear and insurance.

Each app shows the monthly balance per person. When someone pays their share, the payment is recorded in the `ausgleich` collection for that month.

## Receipts and odometer photos

- "Photograph receipt" opens the camera (iOS: the system document scanner, which finds and straightens the receipt). Text recognition runs on the phone: Vision on iOS, ML Kit on Android. The parser (`ScanLeser`) picks out amount (litres or kWh), price per unit, total, date and station. The same parsing rules and test cases exist on both platforms.
- The photo is shrunk to about 2000 px, stored on the phone and uploaded on the next sync to `tankvorgang.beleg`. That field is protected: files are only served to logged-in users with a short-lived file token.
- "Photograph odometer" suggests the number it read and only uses it after the user confirms. Trip meter, clock, speed and temperature are filtered out; the last known odometer reading helps pick the right number.

## Updates without an app store

1. Every push to `ios` or `android` builds the app in GitHub Actions and publishes a release (`ios-N`, `android-N`). The workflow also commits the newest IPA or APK with a small JSON file to the `downloads` branch. That branch always has a single commit, no history.
2. On the Pi, a systemd timer runs `abholen.py` every 10 minutes. It fetches the `downloads` branch into a folder that a small web server on the Pi serves on port 8091 (that web server is not part of this repo).
3. `abholen.py` writes a SideStore source (`apps.json`) from `ios.json`. The CI build reads version, build number, size and entitlements from the built app, so source and file always match.
4. The Android app checks `android.json` and installs the update after one tap. The iOS app checks `apps.json` and shows a button that opens SideStore. See [iPhone install](SIDESTORE.md).

## Design decisions

### Not a tax logbook

German tax rules require a logbook that cannot be changed afterwards. This one can, on purpose: the person who created a trip can edit it to add a forgotten trip or to split or merge trips that were detected wrong.

### Display behind a bridge

The ESP32 could query PocketBase itself over Wi-Fi, but then it would need login data and would have to do all the calculations in C++. Instead a Python service on the Pi does the maths and sends finished numbers over a serial line. The firmware only draws, and all logic is in one place that has unit tests.

### Bridge outside Docker

The display can restart and shut down the Pi. From inside a container that would need far-reaching rights. The bridge runs as its own user, and a sudoers rule allows exactly four commands: `systemctl reboot`, `systemctl poweroff`, `docker restart fahrtenbuch` and `docker inspect` on that container. The user is deliberately not in the `docker` group, which would be equal to root.

### One widget extension on iOS

A free Apple ID allows 10 app IDs per week and 3 sideloaded apps. Widget, Control Center toggle and Live Activity therefore live in a single extension. SideStore changes the App Group when it signs the app, so the app derives the group name from its bundle ID at runtime instead of hard-coding it.

### Android signing and battery

Android only installs a new APK over the old one if both are signed with the same key. The keystore is kept out of the repo and stored as GitHub secrets (`FB_KEYSTORE_BASE64` and three more); without them CI signs with a changing debug key. Some manufacturers (Samsung, Xiaomi) stop GPS recording in the background unless battery optimisation is turned off for the app, so the app asks for that during setup.

### Test mode

Trips and fill-ups can be marked as test records (`test = true`) and carry a diagnostics log. They do not count in statistics, cost split or on the display, and they do not move the car's odometer, so recording can be tested on real drives without touching the real data.
