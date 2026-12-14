<p align="center">
  <img src="https://github.com/hjorven/Fahrtenbuch-App/raw/main/docs/banner.svg" alt="Fahrtenbuch: A trip log for a family's cars, with iPhone and Android apps and a home server." width="100%">
</p>

<p align="center">
  <a href="https://github.com/hjorven/Fahrtenbuch-App">Overview on main</a> ·
  <a href="https://jorven.de">jorven.de</a>
</p>

# Fahrtenbuch: `server` branch

PocketBase server and the services that run next to it on the Raspberry Pi.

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

- [`server/README.md`](server/README.md): setting up PocketBase, migrations, hooks, backups
- [`server/display-bridge/README.md`](server/display-bridge/README.md): the Python service that feeds the ESP32 display
- [`server/downloads/README.md`](server/downloads/README.md): app updates served from the Pi
- `server/backup-probe/`: monthly check that the newest backup opens, with record counts compared to the live database

## Run locally

Requirements: Docker; for the test script Linux x86_64 with curl, jq and unzip.

```bash
git clone -b server https://github.com/hjorven/Fahrtenbuch-App.git
cd Fahrtenbuch-App/server
./test_server.sh
docker compose up -d
```

`test_server.sh` downloads the PocketBase version pinned in `docker-compose.yml`, starts it with the migrations and hooks, and checks the access rules and hooks over the API.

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
