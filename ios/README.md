English | [Deutsch](README.de.md)

# iOS app

SwiftUI for iOS 26 with Liquid Glass, SwiftData, MapKit, ActivityKit and WidgetKit. Same features as the Android app, same server.

## Features (version 1)

- Works right away without a server (local mode with the three cars). Connect a server later under Settings > "Connect to server"; existing trips are then assigned to the account and uploaded
- Choose a car, start and end a trip, GPS recording in the background (route, speed, duration, map)
- Automatic trip end after an adjustable standstill time (default 10 minutes), backdated
- Live Activity on the Lock Screen and in the Dynamic Island, with an "End" button
- Home Screen and Lock Screen widget, Control Center toggle (also for the Action button)
- Siri and Shortcuts: "Start trip" and "End trip", e.g. as an automation when connecting to the car's Bluetooth
- Trip list of all people with filters, detail view with map, purpose and note
- Refuelling, statistics and monthly settlement like on Android
- Languages: English and German, following the system language (String Catalogs in `Shared/Localizable.xcstrings`, `Fahrtenbuch/InfoPlist.xcstrings`, `Fahrtenbuch/AppShortcuts.xcstrings`)

## Structure

```
ios/
  project.yml               XcodeGen project definition
  Fahrtenbuch/
    Daten/                  SwiftData models, PocketBase client, sync, statistics
    Fahrt/                  Trip recording (CoreLocation, Live Activity)
    Ansichten/              SwiftUI views
  FahrtenbuchWidgets/       Widget + Control + Live Activity (one extension)
  Shared/                   AppIntents, Live Activity data, shared storage, string catalog
```

## Getting the IPA

Without a Mac: every push to the `ios` branch builds an unsigned IPA via GitHub Actions (macOS runner) and publishes it as release `ios-<number>`. SideStore signs it with your own Apple ID when installing. Guide (German): [docs/SIDESTORE.md](../docs/SIDESTORE.md) in the `main` branch.

Note: macOS minutes count ten times against the free GitHub quota in private repos (2000 minutes per month, i.e. about 200 macOS minutes). A build takes a few minutes.

## Building on a Mac

```bash
brew install xcodegen
cd ios
xcodegen generate
open Fahrtenbuch.xcodeproj
```

## After installing

- On first launch allow location and local network access (otherwise the app cannot reach the server)
- For widget, Control Center and Shortcuts without opening the app: Settings > Background > allow location "Always"
- Bluetooth automation: Shortcuts > Automation > Bluetooth > choose car > "Run Immediately" > action "Start trip"

## Technical notes

- The App Group is derived from the bundle ID at runtime (`Shared/AppGruppe.swift`), because SideStore appends the team ID when signing.
- The intents are `LiveActivityIntent`s and therefore always run in the app process, even when triggered from the widget.
- Number and currency formats always use German conventions (`F.de` in `Daten/Format.swift`: `de_DE` or `en_DE` depending on the app language). The CSV export keeps its German column headers and values.

## Receipt and odometer scan

In the fuel/charging form, "Photograph fuel receipt" (or "charging receipt") opens the iOS document scanner (finds the receipt, straightens it, captures automatically). Vision reads the text on the iPhone (no cloud), `Daten/ScanLeser.swift` detects amount (L/kWh), unit price, total, date and station. The photo is stored under Application Support/belege/<id>.jpg and uploaded to `tankvorgang.beleg` during sync (server migration `1762600000_beleg.js`); photos from other phones are loaded with a file token when opened.

"Photograph the odometer" is available in the fuel form, in a trip's odometer check and when adding a trip; the value is only applied after "Yes, correct". Same rules and test cases as Android (`LogikTests`).
