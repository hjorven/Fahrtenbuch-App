# Installing the iPhone app with SideStore

There is no paid Apple developer account, so the app is not on the App Store or TestFlight. CI builds an IPA without an Apple signature, and [SideStore](https://sidestore.io) signs it on the iPhone with the user's own free Apple ID. A computer is needed once for the first setup. After that, the 7-day signature is renewed on the iPhone itself.

## One-time setup (per iPhone)

1. Set a passcode on the iPhone (required, otherwise the VPN profile cannot be installed).
2. Install LocalDevVPN from the App Store and connect it once.
3. Install iloader on a computer (there is a Linux AppImage; Windows works too).
4. Connect the iPhone over USB, unlock it, and trust the computer.
5. Use iloader to install SideStore and transfer the pairing file.
6. Sign in to SideStore with your own Apple ID.
7. Refresh once in the "My Apps" tab.

## Installing Fahrtenbuch

1. Download the IPA from the latest [`ios-*` release](https://github.com/hjorven/Fahrtenbuch-App/releases), or let SideStore fetch it by URL.
2. Connect LocalDevVPN.
3. Open SideStore, tap `+` and pick the IPA.

## Updates (one tap in SideStore)

New versions arrive without a cable or file picker:

1. Every iOS build puts the IPA on the `downloads` branch. The Pi fetches it every 10 minutes and builds the SideStore source `http://fahrtenbuch.local:8091/apps.json` from it.
2. The app shows a banner when a new version is available, with a button that opens SideStore.
3. In SideStore, tap Update next to Fahrtenbuch (LocalDevVPN must be on). All trips stay on the phone.

The source is added once per iPhone: SideStore > Sources > `+` > `http://fahrtenbuch.local:8091/apps.json`. Fahrtenbuch then appears in "My Apps" with an update button.

Each IPA carries its own build number (`1.0.N`), so SideStore can tell versions apart. If SideStore does not offer an update, pull down in "My Apps" to refresh, or install `http://fahrtenbuch.local:8091/fahrtenbuch.ipa` once through `+`. The data stays.

Android uses the same server: the app shows the same banner, one tap downloads and checks the APK, and Android asks once to confirm. On the very first update Android also asks for permission to install apps from unknown sources, and the app leads there.

## Renewing automatically

In the Shortcuts app:

1. Create a shortcut "Refresh apps" with the SideStore action "Refresh All Apps", and turn off "Show When Run".
2. Create an automation, e.g. daily at 3:00 or "when charger is connected", set to "Run Immediately".
3. Run the shortcut once by hand and allow all permissions.

LocalDevVPN has to be connected while it renews.

## Limits of a free Apple ID

- At most 3 active sideloaded apps (SideStore itself counts).
- At most 10 app IDs per 7 days. The app and its extension each need one, which is why widget, Control Center toggle and Live Activity share one extension.
- App Groups (shared storage between app and widget) work, but SideStore changes them when signing. The app derives the group name from its bundle ID at runtime instead of hard-coding it (`ios/Shared/AppGruppe.swift`).
- No push notifications, no iCloud.

## What works and what does not

- **No cable in daily use.** Renewing runs entirely on the iPhone, as long as LocalDevVPN is connected and the phone has internet (SideStore talks to Apple when signing).
- **SideStore expires after 7 days too.** "Refresh All Apps" renews SideStore as well. If both SideStore and the app have expired, a computer with iloader is needed again.
- **An expired app** no longer starts, but its data stays on the iPhone. A refresh in SideStore is enough to bring it back.
- **The pairing file can become invalid**, e.g. after "Reset Network Settings" or sometimes after an iOS update. Transfer it again over USB with iloader.
- **Apple ID password changed:** sign in to SideStore again.
- **No data loss:** everything that has been synced once is on the server. Even a fresh install gets all trips back.

## Alternative

The Apple Developer Program (99 € a year) would allow TestFlight or ad-hoc distribution, a signature valid for a year, and no app limits.
