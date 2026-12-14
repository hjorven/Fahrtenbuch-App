# Roadmap

After version 1 ran stable, the plan was to make the app feel like a finished product for the whole family. These are the items from that plan (November 2026), grouped by goal, with their state in the code on the `ios`, `android`, `server` and `display` branches as of December 2026. The numbers are the ones used in code comments ("Roadmap Nr. 7").

Effort: S = one evening, M = one or two evenings, L = several parts (app, server, display).

## Easy setup

Goal: a new phone is connected in under 2 minutes, without anyone typing an address or password.

| No. | Item | Where | Effort | State |
|---|---|---|---|---|
| 1 | Connect a phone with a QR code | apps, bridge, firmware | L | Built in the apps (QR from another phone). The display's QR code is a plain URL for now |
| 2 | Accounts by QR invite instead of a starting password | server, apps | L | Built |
| 3 | Server sends its Tailscale address, mDNS discovery at home | server, Pi, apps | M | Built |
| 4 | Start page on the Pi (port 8091) with install links and QR codes | server | S | Built |
| 5 | Connection test as a traffic light with "how to fix this" | apps | S | Built |

## Never forget a trip

Goal: every trip gets recorded even if nobody thinks of it, and every receipt takes 10 seconds.

| No. | Item | Where | Effort | State |
|---|---|---|---|---|
| 6 | Car Bluetooth detects the trip and asks who is driving | server, apps | L | Built |
| 7 | "Forgot a trip?" from motion detection | apps | M | Built |
| 9 | Fill-up in three steps, camera first | apps | S | Built |
| 12 | Check receipt scanning against real receipts | apps | M | Open, needs real receipt photos |

Item 6 as planned. The problem: a passenger who connects their phone to the car for music must not get the trip.

1. Never start silently. When the phone connects to a car's Bluetooth, a notification asks "Kombi connected. Are you driving?" with *I'm driving* and *No*.
2. If someone else already has a trip running in that car (the server knows, because running trips upload every 2 minutes), it asks "Are you coming along?" instead.
3. Provisional trips (opt-in, off by default): when motion detection reports "in vehicle" and no trip is running, the app records anyway and asks at the end "Was this your trip?". Trips under 3 minutes are thrown away, and provisional trips only count once confirmed.
4. Change driver: a finished trip can be handed to someone else. Changing the driver in the middle of a running trip was planned but is not built.
5. Share costs: "I'm coming along" adds passengers. The cost of the trip is split evenly between driver and passengers; the kilometres count only for the driver.
6. Two phones at once: whoever taps "I'm driving" first starts the trip. The other phone sees it on the next sync and only offers "I'm coming along".

## For the family

Goal: everyone in the family uses the app without asking for help.

| No. | Item | Where | Effort | State |
|---|---|---|---|---|
| 10 | Monthly settlement as a notification with "Paid" | apps | M | Built |
| 11 | Clear error messages with "What to do?", help page | apps | S | Built |
| 13 | View receipts (preview, full screen, also other people's) | apps | S | Built |

## Looking after it from a distance

Goal: the admin sees problems before anyone calls.

| No. | Item | Where | Effort | State |
|---|---|---|---|---|
| 15 | Device overview (app version, last sync per person), Pi status | server, apps, bridge | M | Partly: each phone reports app version, model and last sync to its account |
| 19 | Monthly backup check | server | S | Built |
| 20 | UI tests with screenshots in CI (iOS simulator, Android emulator) | CI | M | Built |
| 21 | "Report a problem" sends diagnostics to the server | server, apps | M | Built |

## Extras

| No. | Item | Where | Effort | State |
|---|---|---|---|---|
| 14 | Import screenshots from the charging app through "Share" | apps | M | Built on Android |
| 16 | Due dates per car (roadworthiness test, service, tyres, insurance) | server, apps, bridge | M | Built in server and apps; display view not published |
| 17 | Reserve a car | server, apps, bridge | L | Built in server and apps; display view not published |
| 18 | Display: clock, weather with ice warning, logo at startup | bridge, firmware | S | Clock built; weather is in the bridge, display view not published |
| 22 | Export as CSV and PDF | apps | M | CSV built, PDF open |
| 23 | One visual style for apps and display | apps, firmware | M | Open, proposal only |
| 24 | Better widgets (e.g. "November: 312 km, you get 12.30 €") | apps | S | Built |
| 25 | Other costs (garage, insurance, parking) | server, apps | M | Built |

Item 8 (a simplified view) was dropped.

## Still open

- Reading odometer and charging sessions from the electric car's (unofficial) API.
- Testing the receipt scanner with 5 to 10 real receipts (item 12).
