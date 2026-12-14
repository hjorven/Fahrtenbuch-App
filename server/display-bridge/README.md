# display-bridge

A small Python service on the Raspberry Pi. Every 30 seconds it reads the logbook from PocketBase, works out kilometres, records and costs, and sends the results over a serial line (UART) to the ESP32 display (ESP32-2432S028R). It also runs the commands from the display's server menu. Wiring and the full protocol: [docs/RASPBERRY-PI.md](https://github.com/hjorven/Fahrtenbuch-App/blob/main/docs/RASPBERRY-PI.md), part 2, on `main`.

It never changes trips, fill-ups or cars. The only writes it can make are a backup ("Back up now") and, when a PIN is set, a password reset code.

## Set up on the Pi

1. Create a superuser only for the bridge (choose your own password):
   ```bash
   docker exec -it fahrtenbuch /usr/local/bin/pocketbase superuser upsert display@fahrtenbuch.local <password> --dir=/pb_data
   ```
2. Install:
   ```bash
   cd ~/Fahrtenbuch-App && git pull
   cd server/display-bridge && sudo ./install.sh
   ```
   This installs `python3-serial` and `python3-pil` with apt, copies the scripts to `/opt/fahrtenbuch-display`, creates the user `fbdisplay` (group `dialout`), a sudoers rule and the config file.
3. Enter the password and serial port (`SERIAL_PORT=/dev/ttyUSB0` for a USB cable, `/dev/serial0` for GPIO):
   ```bash
   sudo nano /etc/fahrtenbuch-display.env
   sudo systemctl restart fahrtenbuch-display
   ```
4. Check:
   ```bash
   systemctl status fahrtenbuch-display --no-pager
   journalctl -u fahrtenbuch-display -f
   ```

All settings are listed with comments in `display.env.beispiel` (German for "example").

## Testing without a display

```bash
sudo -u fbdisplay bash -c 'set -a; . /etc/fahrtenbuch-display.env; python3 /opt/fahrtenbuch-display/bridge.py --trocken --einmal'
```

`--trocken` (dry run) prints every message that would go to the display; `--einmal` (once) sends one round and exits.

Unit tests for the calculations, the map and the weather (also run in GitHub Actions; the map tests need Pillow, `python3-pil`):

```bash
python3 -m unittest -v test_bridge test_karte test_wetter
```

## What it calculates

- **Kilometres:** per trip `km_ende - km_start` when both are set, otherwise `strecke_km`, counted by start date. Deleted (`geloescht`), running and test trips (`test`) do not count; the same goes for test fill-ups.
- **Running trips:** trips without `ende` that started in the last 12 hours. Older open trips are stuck and do not show as "on the road".
- **Costs:** `gesamtpreis`, or `liter * preis_pro_liter`, from `tankvorgang`, and separately `betrag` from `kosten` (garage, insurance and so on). For the electric car (`kraftstoff = elektro`) `liter` means kWh, and the unit is sent along.
- **Charging at home is free:** sessions with `ladeort = zuhause` count as 0 €. For the electric car it also sends `kwh_zuhause_monat`, `kwh_oeffentlich_monat` and `anteil_zuhause` (share of kWh charged at home this year).
- **Consumption:** l/100 km between full tanks. For the electric car every charging session counts, because it is rarely charged to 100 % (same as the apps).
- **Cost per km:** all costs of the year divided by the kilometres of the year.

## Backup watch

The `server` message carries `backup_alter_h` (age of the newest backup in hours) and `backup_warnung` (empty, or a warning text). The warning is set when there is no PocketBase backup or the newest one is older than 2 days. With `BACKUP_KOPIE=/mnt/backup/fahrtenbuch` in `/etc/fahrtenbuch-display.env`, the bridge also checks that folder (a USB stick) and warns if it is missing or its newest file is older than 2 days. The display shows the warning in its header.

## Server menu

| Command | What runs |
|---|---|
| `pb_neustart` | `sudo docker restart fahrtenbuch` |
| `backup` | `POST /api/backups` |
| `reboot` | `sudo systemctl reboot` |
| `poweroff` | `sudo systemctl poweroff`, after sending `{"t":"aus"}` to the display |
| `neu_laden` | send all data again |
| `konten` | send the account list for the password reset screen (only with a PIN) |
| `reset_code` | create a password reset code for an account (only with a PIN) |

The sudoers rule in `/etc/sudoers.d/fahrtenbuch-display` allows exactly these commands plus `docker inspect` on the container. The user is deliberately not in the `docker` group, which would be equal to root. If `PIN` is set, the display has to send the PIN with each command.

## Settings sent to the display

`DREHUNG=0` or `DREHUNG=180` (rotation) in `/etc/fahrtenbuch-display.env`: after every `hallo` the bridge sends `{"t":"einstellung","drehung":...}` if the display reports something else. Leave it empty if only the "rotate" button in the server menu should decide.

## Optional extras

- **Map of the last trip** (`karte.py`): rendered with Pillow in 4 colours, roads from OpenStreetMap via Overpass, cached in `/var/cache/fahrtenbuch-display`.
- **Weather and ice warning** (`wetter.py`): only when `WETTER_ORT=lat,lon` is set, otherwise no location leaves the Pi. Source is Open-Meteo, asked at most every 30 minutes.

The bridge already sends both, and a `qr` message with a full connect code for the apps, but the published firmware on the `display` branch does not show them yet.

## When the display is unplugged

If the serial port is missing (display unplugged), the service keeps running, logs one warning and retries every 10 seconds. As soon as the port is back, it sends all data.

## Firmware update

The firmware is on the `display` branch. For an update over the serial line, `display/tools/display_update.py` stops this service itself and starts it again afterwards.
