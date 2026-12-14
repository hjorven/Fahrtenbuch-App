<p align="center">
  <img src="docs/banner.svg" alt="Fahrtenbuch: A trip log for a family's cars, with iPhone and Android apps and a home server." width="100%">
</p>

<p align="center">
  <a href="https://jorven.de">jorven.de</a> ·
  <a href="#run-locally">Run locally</a>
</p>

A trip log for a family's cars, with iPhone and Android apps and a home server.

## Features

- Three people, three cars (an electric car, an estate car and a van), one phone each. The phones sync through PocketBase on a Raspberry Pi at home.
- GPS trip recording in the background: route, distance, duration, average and top speed. Start and stop from the app, a home screen widget, the Android Quick Settings tile, the iOS Control Center or a Siri Shortcut. On the iPhone a Live Activity shows the running trip on the lock screen.
- Trips end by themselves after 10 minutes at under 3 km/h within 100 m, and the end time is set back to when the car stopped. While motion detection still reports "in vehicle" (a traffic jam), the timer does not run.
- Fuel and charging receipts are read from a photo on the phone (Vision on iOS, ML Kit on Android, no cloud service). A photo of the dashboard fills in the odometer after you confirm the number.
- Cost per km for each car comes from the last 3 full tanks (last 5 charging sessions for the electric car). Each month the apps show who owes whom, and passengers on a trip share its cost.
- Trips, fill-ups and settlement payments work offline. They are saved on the phone first and uploaded when the server can be reached, at home or through Tailscale. Other costs, due dates and reservations need the server.
- A 2.8" ESP32 touch display next to the Pi shows kilometres per car, the last 20 trips, records and costs, and has a menu to restart PocketBase or shut down the Pi.
- Updates without an app store: CI builds every push, the Pi serves the newest APK and a SideStore source for the iPhones, and the apps offer the update with one tap.
- The app text is in German, and so are most names in the code. *Fahrtenbuch* means car logbook; the [glossary](docs/GLOSSARY.md) translates the rest.

## The hard part

Keeping three phones in sync when any of them can be offline for days. Every record gets its ID on the phone, so trips made offline upload later without clashes. Nothing is ever hard-deleted: a phone that still had the record would upload it again, so records are flagged with `geloescht` instead. A car's odometer can only go up through the API ([`server/pb_hooks/km_stand.pb.js`](https://github.com/hjorven/Fahrtenbuch-App/blob/server/server/pb_hooks/km_stand.pb.js)), because a phone that drove the car offline would otherwise overwrite a newer, higher reading with its older one. On the phones, each collection syncs from the newest `updated` timestamp it has seen, and a record still waiting for upload is never overwritten by the server copy (`SyncManager.kt` on Android, `Sync.swift` on iOS).

## Tech stack

- iOS: Swift, SwiftUI for iOS 26, SwiftData, MapKit, ActivityKit, WidgetKit, Vision. The Xcode project is generated with XcodeGen.
- Android: Kotlin, Jetpack Compose with Material 3, Room, WorkManager, Glance, osmdroid, ML Kit.
- Server: PocketBase 0.40.6 in Docker, 13 migrations with the access rules, and JavaScript hooks for sanity checks, invite codes and the odometer rule.
- Raspberry Pi services: Python 3 with systemd (display bridge, update fetcher, monthly backup check).
- Display: ESP32-2432S028R, C++ with PlatformIO, LVGL 9 and TFT_eSPI.
- CI: GitHub Actions builds the APK, an IPA without an Apple signature on a macOS runner and the display firmware, and publishes them as releases.

## Run locally

Each part lives on its own branch; `main` holds the documentation.

Requirements: Docker for the server, JDK 17 and the Android SDK for Android, a Mac with Xcode and XcodeGen for iOS.

Server:

```bash
git clone -b server https://github.com/hjorven/Fahrtenbuch-App.git
cd Fahrtenbuch-App/server
docker compose up -d
curl http://localhost:8090/api/health
docker exec -it fahrtenbuch /usr/local/bin/pocketbase superuser upsert admin@example.com <password> --dir=/pb_data
```

Then open the admin UI at http://localhost:8090/_/ and create one user per person.

Apps (both also run without a server, in local mode, and connect later from Settings):

```bash
git clone -b android https://github.com/hjorven/Fahrtenbuch-App.git fahrtenbuch-android
cd fahrtenbuch-android/android
./gradlew testDebugUnitTest assembleDebug
```

```bash
git clone -b ios https://github.com/hjorven/Fahrtenbuch-App.git fahrtenbuch-ios
cd fahrtenbuch-ios/ios
xcodegen generate
open Fahrtenbuch.xcodeproj
```

Ready-made builds are on the [releases page](https://github.com/hjorven/Fahrtenbuch-App/releases). Installing the IPA without a paid Apple account: [docs/SIDESTORE.md](docs/SIDESTORE.md). Setting up the Pi and flashing the display: [docs/RASPBERRY-PI.md](docs/RASPBERRY-PI.md).

## Tests

- Android: 53 unit tests in `LogikTest.kt` (stop detection, cost split, receipt and odometer parsing), plus one UI test that walks through the screens on an emulator and saves screenshots.
- iOS: 37 unit tests in `LogikTests.swift` for the same logic, plus one UI test that does the same in the simulator.
- Server: `server/test_server.sh` downloads the pinned PocketBase version, starts it with the migrations and hooks, and checks rules and hooks over the API.
- Pi services: Python `unittest` for the display bridge, map renderer, weather, update fetcher and backup check.

All of them run in GitHub Actions on the matching branch.

## Project structure

```text
Fahrtenbuch-App/
├── main      docs/                 documentation (this branch)
├── ios       ios/                  iPhone app, widget extension, shared App Intents
├── android   android/              Android app: data/, location/, ui/, widget/
├── server    server/
│             ├── pb_migrations/    database schema, 13 migrations
│             ├── pb_hooks/         sanity checks, invite codes, odometer rule
│             ├── display-bridge/   Python service that feeds the display
│             ├── downloads/        fetches app builds for the update server (port 8091)
│             ├── backup-probe/     monthly check of the latest backup
│             └── test_server.sh    API tests against a real PocketBase
├── display   display/              ESP32 firmware (PlatformIO, LVGL)
└── downloads                       newest APK and IPA, written by CI
```

Documentation on `main`:

```text
docs/
├── PLAN.md               architecture, sync and conflict rules, design decisions
├── DATENMODELL.md        data model: all collections and access rules
├── RASPBERRY-PI.md       server on the Pi, display wiring, serial protocol
├── SIDESTORE.md          installing the iPhone app with a free Apple ID
├── ROADMAP.md            plans after version 1 and their state
├── GLOSSARY.md           German names in the code and what they mean
├── ABSTIMMUNG.md         working notes on how the branches were split (German)
├── NACHTPLAN.md          plan for one long test and fix session (German)
├── PC-AUFGABEN.md        setup checklist for the PC at home (German)
└── ERSCHEINUNGSBILD.md   colour scheme proposal, not built (German)
```

## License

This repository has no license file yet, so all rights are reserved.

---

<p align="center"><sub>Made in Berlin by <a href="https://jorven.de">Jorven</a></sub></p>
