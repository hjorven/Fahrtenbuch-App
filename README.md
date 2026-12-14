<p align="center">
  <img src="https://github.com/hjorven/Fahrtenbuch-App/raw/main/docs/banner.svg" alt="Fahrtenbuch: A trip log for a family's cars, with iPhone and Android apps and a home server." width="100%">
</p>

<p align="center">
  <a href="https://github.com/hjorven/Fahrtenbuch-App">Overview on main</a> ·
  <a href="https://jorven.de">jorven.de</a>
</p>

# Fahrtenbuch: `android` branch

Android app: Kotlin, Jetpack Compose and Material 3, offline first with Room.

Fahrtenbuch is a trip log for a family's cars, with iPhone and Android apps and a home server. Each part lives on its own branch. The overview, architecture and data model are on [`main`](https://github.com/hjorven/Fahrtenbuch-App).

| Branch | What it is |
|---|---|
| [`main`](https://github.com/hjorven/Fahrtenbuch-App) | Documentation |
| [`ios`](https://github.com/hjorven/Fahrtenbuch-App/tree/ios) | iPhone app |
| [`android`](https://github.com/hjorven/Fahrtenbuch-App/tree/android) | Android app |
| [`server`](https://github.com/hjorven/Fahrtenbuch-App/tree/server) | PocketBase server and Raspberry Pi services |
| [`display`](https://github.com/hjorven/Fahrtenbuch-App/tree/display) | ESP32 display firmware |
| [`downloads`](https://github.com/hjorven/Fahrtenbuch-App/tree/downloads) | Newest APK and IPA, written by CI |

## On this branch

- [`android/README.md`](android/README.md): features, getting the APK, signing key, building it yourself
- `android/app/src/main/java/de/hjorven/fahrtenbuch/`: `data/`, `location/`, `ui/`, `widget/`
- `android/app/src/test/.../LogikTest.kt`: unit tests for stop detection, cost split and scanning

## Run locally

```bash
git clone -b android https://github.com/hjorven/Fahrtenbuch-App.git
cd Fahrtenbuch-App/android
./gradlew testDebugUnitTest assembleDebug
```

## Documentation

- [Architecture](https://github.com/hjorven/Fahrtenbuch-App/blob/main/docs/PLAN.md)
- [Data model](https://github.com/hjorven/Fahrtenbuch-App/blob/main/docs/DATENMODELL.md)
- [Raspberry Pi and display](https://github.com/hjorven/Fahrtenbuch-App/blob/main/docs/RASPBERRY-PI.md)
- [Installing the iPhone app with SideStore](https://github.com/hjorven/Fahrtenbuch-App/blob/main/docs/SIDESTORE.md)
- [Glossary of the German names in the code](https://github.com/hjorven/Fahrtenbuch-App/blob/main/docs/GLOSSARY.md)

## License

This repository has no license file yet, so all rights are reserved.

---

<p align="center"><sub>Made in Berlin by <a href="https://jorven.de">Jorven</a></sub></p>
