# iOS app

SwiftUI for iOS 26 with Liquid Glass, SwiftData, MapKit, ActivityKit and WidgetKit. Same features as the Android app, same server. The app text is in German.

## Features

- Works straight away without a server (local mode with the three cars). Connect a server later under Settings; trips recorded so far are then assigned to the account and uploaded.
- Finds the server on the home network by itself (Bonjour, `_fahrtenbuch._tcp`), or by scanning a QR code shown on another phone, which can also carry an invite code for a new account. A connection test shows what works and what to do if it does not.
- Pick a car, start and stop a trip, GPS recording in the background (distance, speed, duration, route). While a trip runs, it is uploaded every 2 minutes.
- Automatic trip end after an adjustable standstill time (default 10 minutes), set back to when the car stopped. CoreMotion keeps the trip running in a traffic jam.
- Live Activity on the lock screen and in the Dynamic Island, with an "End" button.
- Home screen and lock screen widget, Control Center toggle (also for the Action button).
- Siri and Shortcuts: "start trip", "end trip" and "ask: are you driving?", for example as an automation when the phone connects to the car's Bluetooth. The ask action never starts a trip silently.
- Optional provisional trips and a "Forgot a trip?" hint from motion detection.
- Trip list of all people with a filter, detail view with map, purpose, note and passengers. Trips can be split, merged and handed to another driver.
- Fill-ups, charging, other costs, due dates, reservations, statistics and the monthly cost split, as on Android.
- Update banner when the Pi has a newer build, with a button that opens SideStore.
- Help section and "Report a problem" in Settings.

## Structure

```
ios/
  project.yml               XcodeGen project definition
  Fahrtenbuch/
    Daten/                  SwiftData models, PocketBase client, sync, statistics, scan parser
    Fahrt/                  trip recording (CoreLocation, CoreMotion, Live Activity)
    Ansichten/              SwiftUI views
  FahrtenbuchWidgets/       widget, Control Center toggle and Live Activity (one extension)
  Shared/                   App Intents, Live Activity data, shared storage
  FahrtenbuchTests/         unit tests
  FahrtenbuchUITests/       UI test with screenshots
```

German names are translated in the [glossary](https://github.com/hjorven/Fahrtenbuch-App/blob/main/docs/GLOSSARY.md).

## Getting the IPA

No Mac needed: every push to the `ios` branch builds the app in GitHub Actions on a macOS runner and publishes the IPA as a release `ios-<number>`. It has no Apple signature; SideStore signs it with your own Apple ID when installing. Guide: [docs/SIDESTORE.md](https://github.com/hjorven/Fahrtenbuch-App/blob/main/docs/SIDESTORE.md) on `main`. After that, updates come from the Pi through a SideStore source.

## Building with a Mac

```bash
brew install xcodegen
cd ios
xcodegen generate
open Fahrtenbuch.xcodeproj
```

## Tests

- `FahrtenbuchTests/LogikTests.swift`: 37 unit tests for stop detection, cost split, monthly settlement, receipt and odometer parsing. Same rules as on Android; most cases are mirrored.
- `FahrtenbuchUITests/OberflaecheTests.swift`: one UI test that walks through the screens in the simulator and saves screenshots.

Both run in GitHub Actions before the build.

## After installing

- On first start, allow location and local network access (otherwise the app cannot reach the server).
- For widget, Control Center and Shortcuts without opening the app, set location to "Always" in Settings.
- Bluetooth automation: Shortcuts > Automation > Bluetooth > choose the car > "Run Immediately" > action "Fragen: Fährst du?" (ask first) or "Fahrt starten" (start trip).

## Technical notes

- The App Group name is derived from the bundle ID at runtime (`Shared/AppGruppe.swift`), because SideStore appends its team ID to the bundle ID and App Group when it signs the app.
- The intents are `LiveActivityIntent`s, so they always run in the app process, even when they come from the widget.
- Widget, Control Center toggle and Live Activity share one extension, because a free Apple ID only allows 10 app IDs per week.

## Receipt and odometer scan

In the fill-up form, "photograph receipt" opens the iOS document scanner, which finds the receipt, straightens it and takes the picture itself. Vision reads the text on the iPhone (no cloud), and `Daten/ScanLeser.swift` picks out amount (litres or kWh), price per unit, total, date and station. The photo is stored under Application Support/belege/<id>.jpg and uploaded to `tankvorgang.beleg` on the next sync; photos from other phones are loaded with a file token when the entry is opened.

"Photograph odometer" is available in the fill-up form, in the odometer check of a trip and when adding a trip by hand; the number is only used after "Yes". Same rules as on Android, tested in `LogikTests`.
