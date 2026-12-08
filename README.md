English | [Deutsch](README.de.md)

# Fahrtenbuch

Family logbook for three cars and three drivers. Trips, refuelling and costs are recorded on iPhone and Android and synced through a self-hosted server on the home network.

| Vehicle | Note |
|---|---|
| Electric car | |
| Estate car | |
| Van | |

## Components

| Branch | Folder | Contents | Status |
|---|---|---|---|
| `main` | `docs/` | Plan, data model, SideStore guide | done |
| `server` | `server/` | PocketBase (Docker) with the database schema as a migration | tested |
| `ios` | `ios/` | iPhone app, SwiftUI (iOS 26), distributed via SideStore | version 1 |
| `android` | `android/` | Android app, Jetpack Compose + Material 3 | version 1 |

Each platform is developed in its own branch. Stable versions are merged into `main` via pull request, so `main` always contains a matching overall state.

## Documentation (German)

- [Project plan](docs/PLAN.md)
- [Data model](docs/DATENMODELL.md)
- [iPhone installation with SideStore](docs/SIDESTORE.md)
- [Tasks for the PC](docs/PC-AUFGABEN.md) (checklist for a coding agent in the terminal)
- Server setup: `server/README.md` in the `server` branch

## Server quick start

```bash
git clone -b server git@github.com:hjorven/Fahrtenbuch-App.git
cd Fahrtenbuch-App/server
docker compose up -d
```

Then open the admin UI at `http://<server-ip>:8090/_/`.
