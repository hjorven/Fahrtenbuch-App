# Server (PocketBase)

PocketBase in Docker on a Raspberry Pi 4B at home (it started on an old laptop). Database, REST API, logins and the admin UI for the iPhone and Android apps. Moving to the Pi and wiring the display are described in [docs/RASPBERRY-PI.md](https://github.com/hjorven/Fahrtenbuch-App/blob/main/docs/RASPBERRY-PI.md) on `main`.

## Set up

```bash
git clone -b server https://github.com/hjorven/Fahrtenbuch-App.git
cd Fahrtenbuch-App/server
docker compose up -d
docker compose logs -f
```

On first start PocketBase applies the migrations in `pb_migrations/`: the collections and the three cars.

Check that it runs:

```bash
curl http://localhost:8090/api/health
```

## Admin account

```bash
docker exec -it fahrtenbuch /usr/local/bin/pocketbase superuser upsert you@example.com <password> --dir=/pb_data
```

Then open `http://<server-ip>:8090/_/` in a browser.

## Users

Either create one user per person in the admin UI under Collections > users (email, password, name, and tick `passwort_aendern` so they set their own password on first login), or invite people from an app that is already logged in: Settings shows a QR code with an invite code that is valid for 24 hours and works once.

## Addresses for the apps

The apps find the server on their own:

- The Pi announces `_fahrtenbuch._tcp` over mDNS. Install the Avahi service once: `sudo cp avahi/fahrtenbuch.service /etc/avahi/services/`.
- After login the apps call `GET /api/fahrtenbuch/info` and save the addresses they are missing. The values come from `server/.env` on the Pi (not in the repo). Copy the template and fill it in:

```bash
cp .env.beispiel .env
nano .env
docker compose up -d
```

| Variable | Example |
|---|---|
| `FB_HEIMNETZ` | `http://fahrtenbuch.local:8090` |
| `FB_HEIMNETZ_IP` | `http://<pi-ip>:8090` |
| `FB_TAILSCALE` | `http://fahrtenbuch.<tailnet>.ts.net:8090` |
| `FB_TAILSCALE_IP` | `http://<tailscale-ip>:8090` |
| `FB_DOWNLOADS` | `http://fahrtenbuch.local:8091` |

## Backup

All data, including receipt photos, is in `server/pb_data/`. Turn on PocketBase's own backups in the admin UI (Settings > Backups) and copy them somewhere else every night, for example:

```bash
15 3 * * * rsync -a --delete ~/Fahrtenbuch-App/server/pb_data/backups/ /mnt/backup/fahrtenbuch/
```

`backup-probe/` checks once a month that the newest backup opens and compares its record counts with the live database; install it with `cd backup-probe && sudo ./install.sh`. The display warns when the newest backup is older than 2 days.

## PocketBase version

The version is pinned in `docker-compose.yml` (currently `0.40.6`), so `docker compose pull` cannot bring in a version with a changed data format. To update, back up first, change the number, then:

```bash
git pull && docker compose pull && docker compose up -d
```

## Updating the server

After a change on this branch, pull and restart so migrations and hooks are loaded, and check the log:

```bash
ssh admin@fahrtenbuch.local
cd ~/Fahrtenbuch-App && git pull
cd server && docker compose restart pocketbase
docker logs fahrtenbuch --tail 20
```

## Migrations

| File | What it adds |
|---|---|
| `1762030000_init_fahrtenbuch.js` | Collections `fahrzeug`, `fahrt`, `tankvorgang`, `kosten` and the three cars |
| `1762100000_users_lesbar.js` | Logged-in users can see each other's names (not their emails) |
| `1762200000_elektro_laden.js` | `tankvorgang.ladeort` (home or public charger); sets the fuel type of the three cars |
| `1762300000_ausgleich.js` | Collection `ausgleich` for settlement payments from the monthly cost split |
| `1762400000_test_modus.js` | `test` flags and a `diagnose` log for test trips |
| `1762500000_passwort_aendern.js` | `users.passwort_aendern`: the apps ask for a new password after the first login |
| `1762600000_beleg.js` | `tankvorgang.beleg`: receipt photo, protected, only served with a file token |
| `1762700000_einladung.js` | Collection `einladung` for invite and password reset codes |
| `1762800000_geraete_bericht.js` | App version, phone model and last sync per user; collection `bericht` for problem reports |
| `1762900000_termin.js` | Collection `termin` for due dates per car |
| `1763000000_reservierung.js` | Collection `reservierung` for reserving a car |
| `1763100000_mitfahrer.js` | `fahrt.mitfahrer` (passengers) and `fahrt.vorlaeufig` (provisional trip) |
| `1763200000_kosten_test.js` | `kosten.test` and `kosten.erfasst_von` |

All fields are explained in [docs/DATENMODELL.md](https://github.com/hjorven/Fahrtenbuch-App/blob/main/docs/DATENMODELL.md).

## Server rules (pb_hooks)

| File | What it does |
|---|---|
| `km_stand.pb.js` | A car's odometer can only go up through the API. A phone that was offline cannot overwrite a newer, higher reading with its older one. A reading that is too high is fixed in the admin UI, where it may go down. |
| `plausibel.pb.js`, `plausibel.js` | Rejects impossible input with 400: fill-ups of 0 or more than 200 litres or kWh, more than 5 € per unit, trips that end before they start or with a lower odometer at the end, odometer readings above 2 million km, dates more than an hour in the future, other costs of 0 or above 50,000 €, settlement payments of 0 or to yourself. Silently sets charging at home to 0 €, computes a missing total, rounds cost amounts to cents and sets GPS speeds above 250 km/h to 0. Superusers are exempt. |
| `passwort.pb.js` | Clears `passwort_aendern` once the user has changed their password, and refuses to clear it without one. |
| `einladung.pb.js`, `einladung.js` | Invite codes (24 h) and password reset codes (15 min, superuser only), 12 characters without look-alike characters, usable once. |
| `reservierung.pb.js`, `reservierung.js` | Reservations: end after start, at most 14 days, no overlap with another reservation of the same car. |
| `mitfahren.pb.js` | `POST /api/fahrtenbuch/mitfahren`: add or remove yourself as a passenger on someone else's trip. |
| `info.pb.js` | `GET /api/fahrtenbuch/info`: all server addresses for the apps. |

## Tests

```bash
./test_server.sh
```

It downloads the PocketBase version from `docker-compose.yml`, starts it with the migrations and hooks, and checks over the API: receipt upload only by the driver, file token for receipts, future dates rejected, invites usable once, resets only by a superuser, reservation overlaps, passengers, other costs. It runs in GitHub Actions on every change to the migrations, hooks or compose file. The Python services have their own `unittest` suites, also in CI.

## Other folders

- [`display-bridge/`](display-bridge/README.md): Python service for the ESP32 display on the Pi
- [`downloads/`](downloads/README.md): app updates served from the Pi
- `backup-probe/`: monthly backup check
- `avahi/`: mDNS service file
