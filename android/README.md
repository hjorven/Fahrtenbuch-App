# Android app

Kotlin, Jetpack Compose, Material 3 with dynamic colour. Offline first with Room, synced with the PocketBase server at home. The app text is in German.

## Features

- Works straight away without a server (local mode with the three cars). Connect a server later under Settings; trips recorded so far are then assigned to the account and uploaded.
- Finds the server on the home network by itself (mDNS, `_fahrtenbuch._tcp`), or by scanning a QR code shown on another phone (it carries the server addresses and can carry an invite code for a new account). A connection test shows home network, Tailscale and update server as a traffic light.
- Pick a car, start and stop a trip, GPS recording in the background by a foreground service (distance, speed, duration, route). While a trip runs, it is uploaded every 2 minutes.
- Automatic trip end after an adjustable standstill time (default 10 minutes), set back to when the car stopped. Activity Recognition keeps the trip running in a traffic jam.
- Car Bluetooth: when the phone connects to a car's Bluetooth, a notification asks "Are you driving?", or offers "I'm coming along" if someone else already drives that car. Optional provisional trips and a "Forgot a trip?" reminder from motion detection.
- Start and destination as addresses (reverse geocoding).
- Trip list of all people with a filter per car, detail view with map (OpenStreetMap via osmdroid), purpose, note, passengers. Trips can be split, merged and handed to another driver.
- Fill-ups and charging sessions, other costs, due dates and reservations per car.
- Statistics per car and month: km, consumption, cost per km, cost split per person, CSV export. At the start of a month a notification shows who pays whom, with a **Paid** button.
- Home screen widget (Glance) and a Quick Settings tile to start and stop; ongoing notification with "End trip".
- In-app updates: the app checks the Pi for a newer APK and installs it after one tap.
- Help page, error messages that say what to do, and "Report a problem" with diagnostics.

## Structure

```
android/app/src/main/java/de/hjorven/fahrtenbuch/
  data/       Room database, PocketBase client, sync, statistics, scan parser
  location/   foreground service, stop detection, motion, Bluetooth, provisional trips
  ui/         Compose screens (Material 3)
  widget/     Glance widget, Quick Settings tile
```

German names are translated in the [glossary](https://github.com/hjorven/Fahrtenbuch-App/blob/main/docs/GLOSSARY.md).

## Getting the APK

Every push to the `android` branch builds a signed APK in GitHub Actions and publishes it as a release (`android-<number>`). For pull requests it is attached to the workflow run as an artifact. On the phone:

1. Open the [releases page](https://github.com/hjorven/Fahrtenbuch-App/releases) and download the newest `Fahrtenbuch-<number>.apk`.
2. Allow installing apps from this source once.
3. Install it. The server can be connected later in Settings.

After that, updates come from the Pi (see [server/downloads](https://github.com/hjorven/Fahrtenbuch-App/tree/server/server/downloads)).

### Signing key (one-time setup)

A new APK only installs over the old one if both are signed with the same key. The key does not go into the repo but into GitHub secrets. Once, on a PC:

```bash
keytool -genkeypair -keystore fahrtenbuch.jks -alias fahrtenbuch \
  -keyalg RSA -keysize 2048 -validity 20000 -dname "CN=Fahrtenbuch"
base64 -w0 fahrtenbuch.jks
```

Then add four secrets under Settings > Secrets and variables > Actions:

| Secret | Value |
|---|---|
| `FB_KEYSTORE_BASE64` | output of `base64 -w0 fahrtenbuch.jks` |
| `FB_KEYSTORE_PASSWORD` | password from `keytool` |
| `FB_KEY_ALIAS` | `fahrtenbuch` |
| `FB_KEY_PASSWORD` | key password from `keytool` (usually the same) |

Keep `fahrtenbuch.jks` somewhere safe, for example in a password manager. Without the secrets the workflow still builds, but signs with a changing debug key.

## Building it yourself

With JDK 17 and the Android SDK:

```bash
cd android
./gradlew testDebugUnitTest assembleRelease
adb install -r app/build/outputs/apk/release/app-release.apk
```

## Tests

- `app/src/test/.../LogikTest.kt`: 53 unit tests for stop detection, cost split, monthly settlement, receipt and odometer parsing.
- `app/src/androidTest/.../OberflaecheTest.kt`: one UI test that starts the app fresh, walks through the screens and saves screenshots. CI runs it on an emulator in a separate job that does not block the release.

## After installing

- Allow location and notifications on the first trip.
- In Settings, turn off battery optimisation, otherwise some manufacturers (Samsung, Xiaomi) stop the recording.
- For the widget and tile without opening the app: set location to "Allow all the time".

## Receipt and odometer scan

In the fill-up form, "photograph receipt" opens the camera app. ML Kit reads the receipt on the phone (the model ships with the app, no internet, no cloud) and fills in amount, price per litre or kWh, total, station and date. The photo is shrunk to about 2000 px, stored as `files/belege/<id>.jpg` and uploaded to `tankvorgang.beleg` on the next sync. Photos from other phones are loaded with a file token when the entry is opened. Screenshots from a charging app can be shared into the app too.

"Photograph odometer" is available in the fill-up form, in the odometer dialog of a trip and when adding a trip by hand. The app suggests the number it read ("Is that on the dashboard?") and only uses it after "Yes". Trip meter, clock, speed and temperature are filtered out, and the last known reading helps pick the right number. The parser is in `data/ScanLeser.kt` and covered by `LogikTest`.
