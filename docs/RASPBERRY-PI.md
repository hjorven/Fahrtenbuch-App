# Raspberry Pi server and display

The server runs on a Raspberry Pi 4B at home, with a 2.8" ESP32 touch display attached. The display works like a small info panel: it shows trips and kilometres per car, and its server menu can restart PocketBase or shut down the Pi.

This page covers setting up the Pi, moving the data over, wiring the display, and the serial protocol between them. The service code is on the [`server`](https://github.com/hjorven/Fahrtenbuch-App/tree/server/server) branch, the firmware on [`display`](https://github.com/hjorven/Fahrtenbuch-App/tree/display/display).

## Overview

```
iPhone  ─┐
iPhone  ─┼──►  Raspberry Pi 4B
Android ─┘     ├─ pocketbase (Docker)   database, REST API, admin UI
               ├─ display-bridge        Python service on the Pi itself (systemd):
               │                        reads PocketBase, sends data to the display,
               │                        runs commands from the display's server menu
               ├─ downloads             fetches app builds for the update server on port 8091
               └─ backup-probe          monthly check that the latest backup opens
                        │
                        │ UART over GPIO (or a USB cable)
                        ▼
               ESP32-2432S028R, 2.8" touch display (320 × 240)
               overview, latest and longest trips, costs, server menu
```

Moving from the old laptop to the Pi changed nothing for the apps except the server address. Data model, migrations and API stayed the same. The display never changes trips, fill-ups or cars. The only writes it can trigger are a backup and a password reset code.

## The display: ESP32-2432S028R

The board is known as the "Cheap Yellow Display" (CYD):

- ESP32-WROOM with its own Wi-Fi and Bluetooth
- ILI9341 display (ST7789 on the variant with two USB ports), 320 × 240, resistive touch (XPT2046)
- RGB LED, light sensor, microSD slot, USB (Micro-USB or USB-C) with a CH340 serial converter
- Headers: `P1` (5V, TX, RX, GND) and `CN1` (GND, GPIO22, GPIO27, 3.3V)

It is a small computer of its own. The Pi does not drive the pixels; it sends data to the ESP32, and the firmware draws the interface. That is why there is both firmware for the ESP32 and a service on the Pi.

## Hardware

| Part | Recommendation | Why |
|---|---|---|
| Raspberry Pi 4B | 4 or 8 GB RAM | PocketBase needs less than 100 MB |
| Storage | SSD over USB 3, e.g. 128 GB in a USB case | SD cards wear out under constant database writes |
| Power supply | official 5V/3A USB-C | cheap supplies cause crashes and data loss |
| Network | Ethernet cable to the router | more stable than Wi-Fi, but Wi-Fi works too |
| Case | with fan or passive cooling | a Pi 4 throttles in summer otherwise |
| Display cable | 4 jumper wires (female to JST 1.25 mm, usually included with the CYD) | for the GPIO connection |

## Part 1: Server on the Pi

### 1.1 Set up the Pi

Raspberry Pi Imager is available as a Flatpak on Linux:

```bash
flatpak install -y flathub org.raspberrypi.rpi-imager
flatpak run org.raspberrypi.rpi-imager
```

In the Imager:

- Device: Raspberry Pi 4
- OS: Raspberry Pi OS Lite (64-bit) (no desktop)
- Target: the SSD, connected to the PC over USB. A Pi 4 boots from USB when no SD card is inserted (very old Pis need a bootloader update from SD first).
- Settings: hostname `fahrtenbuch`, user `admin`, SSH with a public key from your PC, your time zone, Wi-Fi only if there is no cable

Then connect the SSD to the Pi (blue USB 3 port), plug in Ethernet and power. After about a minute:

```bash
ssh admin@fahrtenbuch.local
sudo apt update && sudo apt full-upgrade -y
```

### 1.2 Install Docker

```bash
curl -fsSL https://get.docker.com | sh
sudo usermod -aG docker $USER
exit   # log in again so the group change applies
```

### 1.3 Get the code

The PocketBase image is pinned to a fixed version in `docker-compose.yml` (currently `0.40.6`). Do not switch it to `latest`: when moving data between machines, both must run the same PocketBase version.

```bash
git clone -b server https://github.com/hjorven/Fahrtenbuch-App.git
cd Fahrtenbuch-App/server
docker compose pull   # also checks that the image exists for arm64
```

### 1.4 Move the data

Do this on an evening when nobody is driving. The apps keep working offline and upload later, so nothing is lost.

```bash
# 1. on the old server: stop PocketBase and pack the data
cd ~/Fahrtenbuch-App/server
docker compose down
tar czf ~/pb_data-move.tar.gz pb_data

# 2. copy it to the Pi
scp ~/pb_data-move.tar.gz admin@fahrtenbuch.local:~/

# 3. on the Pi: unpack and start
cd ~/Fahrtenbuch-App/server
tar xzf ~/pb_data-move.tar.gz
docker compose up -d
docker compose logs --tail=50
curl -s http://localhost:8090/api/health
```

Then check in the admin UI at `http://fahrtenbuch.local:8090/_/` that users, cars and trips are there.

Do not start the old server again while any app might still point to it, or data ends up on two servers. Keep the archive on the old machine for a while.

### 1.5 Server address in the apps

The home router cannot be configured, so there is no fixed IP reservation. Options, in this order:

1. **`http://fahrtenbuch.local:8090`** (mDNS). Reliable on iPhones, works on most Android phones from Android 12.
2. **IP address** (`hostname -I` on the Pi). The router usually keeps giving the same one, but that is not guaranteed.
3. **Tailscale** (`http://fahrtenbuch.<tailnet>.ts.net:8090`). Fixed address that also works away from home. See 1.7.

The apps find the server on their own: the Pi announces itself over mDNS, and after login the apps fetch the other addresses from `GET /api/fahrtenbuch/info`. To set this up, copy the Avahi service file and fill in the addresses:

```bash
sudo cp ~/Fahrtenbuch-App/server/avahi/fahrtenbuch.service /etc/avahi/services/
cp ~/Fahrtenbuch-App/server/.env.beispiel ~/Fahrtenbuch-App/server/.env
nano ~/Fahrtenbuch-App/server/.env
```

The display shows the current address and a QR code for connecting a phone.

The update service (`server/downloads/`) is installed the same way: `cd ~/Fahrtenbuch-App/server/downloads && sudo ./install.sh`. It fetches the newest app builds every 10 minutes into a folder that a small web server on the Pi serves on port 8091; that web server is not part of this repo.

### 1.6 Backups

PocketBase has built-in backups: admin UI > Settings > Backups > enable auto backups, e.g. daily at 3:00, keep the last 7. These stay on the same Pi, so also copy them somewhere else, for example to a USB stick on the Pi every night:

```bash
crontab -e
```

```
15 3 * * * rsync -a --delete ~/Fahrtenbuch-App/server/pb_data/backups/ /mnt/backup/fahrtenbuch/
```

Or pull them from a PC whenever it is on:

```bash
rsync -a admin@fahrtenbuch.local:Fahrtenbuch-App/server/pb_data/backups/ ~/Backups/fahrtenbuch/
```

Two checks watch the backups:

- The display bridge warns in the display's header bar when the newest backup is older than 2 days, and also checks the USB copy if `BACKUP_KOPIE=/mnt/backup/fahrtenbuch` is set.
- `backup-probe` runs once a month (systemd timer). It opens the newest backup in a temporary folder, runs `PRAGMA integrity_check` on the database inside, and compares the number of cars, trips, fill-ups and users with the live database. It never restores or changes anything. Install it with `cd ~/Fahrtenbuch-App/server/backup-probe && sudo ./install.sh`.

### 1.7 Optional: Tailscale

```bash
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up
```

Then install Tailscale on the phones too. The `ts.net` address never changes and works away from home. Put it into `FB_TAILSCALE` in `server/.env` so the apps pick it up automatically.

### 1.8 Maintenance

```bash
# system updates (once a month)
sudo apt update && sudo apt full-upgrade -y

# update the server after changes on the server branch
cd ~/Fahrtenbuch-App/server && git pull && docker compose up -d

# temperature and power check ("throttled=0x0" means all good)
vcgencmd measure_temp && vcgencmd get_throttled
```

## Part 2: Display

### 2.1 Connection

The recommended connection is UART over the GPIO pins. The ESP32 gets power and data through it, needs no Wi-Fi password, and keeps working when the Wi-Fi does not.

#### Wiring A: GPIO to the "UART" header (in use)

All four wires go to the CYD header labelled "UART" (= `P1`: VIN, TX, RX, GND). Data then runs over the ESP32's UART0 (GPIO1/3). The ESP32 bootloader is on the same pins, so the Pi can also flash new firmware without USB.

| Pi pin | Pi function | Wire | CYD |
|---|---|---|---|
| 2 | 5V | red | `P1` VIN (5V) |
| 6 | GND | black | `P1` GND |
| 8 | GPIO14 (TXD) | yellow | `P1` RX |
| 10 | GPIO15 (RXD) | green | `P1` TX |

Alternative: power through `P1`, data through `CN1` (second UART). The firmware listens on both.

| Pi pin | Pi function | Wire | CYD |
|---|---|---|---|
| 2 | 5V | red | `P1` VIN (5V) |
| 6 | GND | black | `P1` GND |
| 8 | GPIO14 (TXD) | yellow | `CN1` GPIO27 (firmware RX) |
| 10 | GPIO15 (RXD) | green | `CN1` GPIO22 (firmware TX) |
| 14 | GND | black | `CN1` GND |

- Both sides use 3.3 V logic, no level shifter needed.
- Do not connect the 3.3V pin of `CN1`.
- The pin order of the headers differs between board revisions. Check the labels on the board before plugging in.
- Never connect USB and the Pi's 5V at the same time. Unplug the 5V wire before flashing over USB.
- The display draws about 100 to 250 mA, which the Pi handles easily with the official power supply.

Enable the UART on the Pi, without a login console on it:

```bash
sudo raspi-config nonint do_serial_hw 0     # hardware UART on
sudo raspi-config nonint do_serial_cons 1   # login console on UART off
echo "dtoverlay=disable-bt" | sudo tee -a /boot/firmware/config.txt   # stable PL011 UART instead of the mini UART
sudo reboot
```

The port is then `/dev/serial0`. This turns off Bluetooth on the Pi, which the server does not need.

#### Wiring B: USB cable

A USB cable from the Pi to the display carries power and data. The port is `/dev/ttyUSB0`. Good for testing and as a fallback. The software is the same for both, only the port name differs.

### 2.2 What the display shows

Tap the tabs at the bottom to switch pages, swipe in lists. After 2 minutes without a touch it goes back to the overview; from 22:00 to 6:00 it dims. If nothing arrives from the Pi for 90 seconds, the header says the server is unreachable.

**Overview** (home page)

```
┌──────────────────────────────────────┐
│ Fahrtenbuch               Mo 14:32   │
│                    Month      Year   │
│ ■ Bus           412 km    6,480 km   │
│   Odometer 182,340 km                │
│ ■ Kombi         655 km    9,120 km   │
│   Odometer 241,118 km                │
│ ■ E-Auto         38 km      610 km   │
│   Odometer 8,902 km                  │
│                                      │
│ On the road: Driver A, Bus, 13:50    │
│ [Overview][Trips][Records][More]     │
└──────────────────────────────────────┘
```

The figures are an example. The real interface is in German.

- Per car: colour from the app, km this month and this year, current odometer
- Running trips (no `ende` yet, started in the last 12 hours): who drives which car since when
- Tapping a car opens its detail page: km per month as a bar chart (last 12 months), km per driver, fuel cost and consumption

**Trips:** the last 20 trips from all phones, with date, driver, car, km, duration and start and destination. Tapping one shows times, average and top speed, purpose and note.

**Records:** longest trips (top 5) for this month, year or all time, longest trip per car, fastest trip, driver with the most km, and the number of trips and km, all for the selected period.

**More:** costs per car this month and year (litres for diesel, kWh for the electric car), consumption, cost per km; server info (PocketBase version, uptime, CPU temperature, free space, last backup); the address for the apps as text and QR code; the server menu.

Kilometres come from trips that started in the period (`km_ende - km_start`, or `strecke_km` if the odometer is missing). Deleted and test trips do not count.

### 2.3 Server menu

| Button | What happens | Command on the Pi |
|---|---|---|
| Restart PocketBase | only the server container, about 5 seconds | `docker restart fahrtenbuch` |
| Back up now | backup through the PocketBase API | `POST /api/backups` |
| Restart Pi | whole Pi, about 1 minute | `systemctl reboot` |
| Shut down Pi | clean shutdown | `systemctl poweroff` |
| Reload display | the bridge sends all data again | (internal) |

Against accidental taps, the four server buttons have to be held for 3 seconds, and restart and shutdown ask once more. Two harmless buttons below them only need a tap: reload, and rotate the screen by 180°. An optional 4-digit PIN for the menu is set in `/etc/fahrtenbuch-display.env`.

Shutting down is meant for power cuts, moving the Pi or getting at the SSD, not for every evening. After shutting down, no phone can sync. The Pi 4 has no power button: to turn it on again, unplug and replug it. The display shows when it is safe to unplug. Because the display hangs on the Pi's 5V pin, it goes dark once the plug is pulled.

#### Without the display

Everything also works over SSH (`ssh admin@fahrtenbuch.local`, or the IP or Tailscale address):

| Task | Command |
|---|---|
| Restart PocketBase (back up first) | `cd ~/Fahrtenbuch-App/server && docker compose restart pocketbase` |
| Back up now | admin UI `http://fahrtenbuch.local:8090/_/` > Settings > Backups > New backup |
| Restart Pi | `sudo systemctl reboot` |
| Shut down Pi | `sudo systemctl poweroff` |
| Restart the display bridge | `sudo systemctl restart fahrtenbuch-display` |
| See what the bridge is doing | `journalctl -u fahrtenbuch-display -n 50 --no-pager` |

**Forgot the PIN:** it is the `PIN=` line in `/etc/fahrtenbuch-display.env`. Edit it with `sudo nano /etc/fahrtenbuch-display.env` (empty = no PIN), then `sudo systemctl restart fahrtenbuch-display`. The file also holds the bridge's PocketBase login and is readable only by root and the bridge.

### 2.4 The display bridge

A Python service that runs directly on the Pi under systemd, not in Docker, because it has to be able to reboot and shut down the Pi. Installing it:

```bash
docker exec -it fahrtenbuch /usr/local/bin/pocketbase superuser upsert display@fahrtenbuch.local <password> --dir=/pb_data
cd ~/Fahrtenbuch-App/server/display-bridge
sudo ./install.sh
sudo nano /etc/fahrtenbuch-display.env    # password and serial port
sudo systemctl restart fahrtenbuch-display
```

What `install.sh` does:

- installs `python3-serial` and `python3-pil` with apt and copies the scripts to `/opt/fahrtenbuch-display`
- creates a user `fbdisplay` in the `dialout` group (serial port)
- adds a sudoers rule that allows this user exactly these commands without a password: `systemctl reboot`, `systemctl poweroff`, `docker restart fahrtenbuch` and `docker inspect` on that container. The user is deliberately not in the `docker` group, which would be equal to root
- creates the config file `/etc/fahrtenbuch-display.env` (not in the repo, mode `640`, group `fbdisplay`)

The bridge uses its own admin account in PocketBase, needed to create backups and to read all records regardless of the API rules. It is not a normal user, so no "display" driver shows up in the apps.

What it does:

- every 30 seconds reads cars, trips, fill-ups, costs, due dates, reservations and users from PocketBase and computes km per month and year, records, running trips, costs and consumption
- sends the results to the ESP32 as JSON lines
- collects server info (temperature via `vcgencmd`, free space, uptime, container status, age of the last backup)
- renders the last trip as a small map (see 2.5, not shown by the published firmware yet)
- optionally fetches the weather for one location from Open-Meteo and works out an ice warning (`WETTER_ORT=lat,lon`; no location is sent anywhere if it is not set). Not shown by the published firmware yet
- runs commands from the server menu

Testing without a display prints every message that would be sent:

```bash
sudo -u fbdisplay bash -c 'set -a; . /etc/fahrtenbuch-display.env; python3 /opt/fahrtenbuch-display/bridge.py --trocken --einmal'
```

If the serial port is missing (display unplugged), the service keeps running, logs one warning and retries every 10 seconds.

### 2.5 Serial protocol

JSON, one message per line, 115200 baud. The field `t` gives the message type. Field names are German (see the [glossary](GLOSSARY.md)).

Pi to ESP32 (examples):

```json
{"t":"autos","d":[{"id":"t5xxxxxxxxxxxxx","name":"Bus","farbe":"#EF6C00","km":182340,"km_monat":412,"km_jahr":6480}]}
{"t":"laeuft","d":[{"fahrer":"Driver A","auto":"Bus","seit":"13:50"}]}
{"t":"fahrten","d":[{"id":"...","datum":"02.11.","fahrer":"Driver B","auto":"Kombi","km":23.4,"min":31,"von":"...","nach":"..."}]}
{"t":"rekorde","zeitraum":"monat","d":[{"datum":"14.11.","fahrer":"Driver A","auto":"Bus","km":312.0}]}
{"t":"kosten","d":[{"auto":"Bus","euro_monat":86.40,"euro_jahr":1210.00,"l100":9.1,"euro_km":0.16}]}
{"t":"server","ok":true,"version":"0.40.6","url":"http://fahrtenbuch.local:8090","temp":48.2,"uptime_h":312,"backup":"02.11. 03:00","frei_gb":97,"backup_alter_h":5,"backup_warnung":""}
{"t":"zeit","iso":"2026-11-02T14:32:00+01:00"}
```

ESP32 to Pi:

```json
{"t":"hallo","fw":1,"variante":"cyd","build":102,"drehung":0}
{"t":"details","auto":"t5xxxxxxxxxxxxx"}
{"t":"rekorde","zeitraum":"jahr"}
{"t":"befehl","was":"pb_neustart","pin":""}
```

Other messages handled by the firmware:

| Direction | Message | Purpose |
|---|---|---|
| ESP32 → Pi | `{"t":"details","auto":"<id>"}` | Request the detail page of a car |
| Pi → ESP32 | `{"t":"einstellung","drehung":0\|180}` | Rotate the screen 180°, stored in the ESP32's flash |
| Pi → ESP32 | `{"t":"update","groesse":N,"md5":"..."}` | Start a firmware update; the ESP32 answers with `bereit`, `ack`, `ok` or `fehler` |

The bridge on the `server` branch already sends a few more messages for views that the firmware on the `display` branch does not show yet. Older firmware ignores unknown types, so they are safe to send:

| Direction | Message | Purpose |
|---|---|---|
| Pi → ESP32 | `{"t":"letzte", ...}` and `{"t":"karte", ...}` | Last finished trip and its map, see below |
| Pi → ESP32 | `{"t":"termine","d":[...]}` | Next 5 open due dates; `bald` = within 30 days or overdue |
| Pi → ESP32 | `{"t":"qr","text":"fahrtenbuch://verbinden?..."}` | QR code with all server addresses for connecting a phone |
| Pi → ESP32 | `{"t":"wetter", ...}` | Weather and ice warning |
| Pi → ESP32 | `{"t":"reservierungen", ...}` | Upcoming reservations |
| Pi → ESP32 | `{"t":"konten", ...}` | Account list for the password reset screen |
| Pi → ESP32 | `{"t":"reset_code","code":"...", ...}` | Reset code and QR for a forgotten password |

The bridge also understands two messages that a future firmware can send: `{"t":"befehl","was":"reset_code","email":"...","pin":"..."}` (create a reset code, 15 minutes, only when a PIN is set) and `{"t":"log","text":"..."}` (a firmware log line for the bridge's journal).

After every `hallo` (each ESP32 restart) the bridge sends all data at once. It answers each command with `{"t":"ok","was":"..."}` or `{"t":"fehler","text":"..."}`; before a shutdown it sends `{"t":"aus"}` so the display can say it is safe to unplug.

**The map.** The bridge renders the last trip with Pillow as a 320 × 200 image in 4 colours: background, minor roads, major roads, and the route in the car's colour. Roads come from OpenStreetMap through the Overpass API, once per trip, cached in `/var/cache/fahrtenbuch-display`. The image is packed at 2 bits per pixel (LVGL `I2` format, 80 bytes per row, 16,000 bytes in total) and sent in 16 chunks of 1,000 bytes with a short pause between them. A receiving firmware can ask for a broken chunk again with `{"t":"karte","status":"nochmal","teil":N}`; the bridge tries each map at most three times. The published firmware does not handle `karte` yet.

### 2.6 Firmware

PlatformIO with the Arduino framework, LVGL 9 for the interface (tabs, lists, bar charts, QR code), TFT_eSPI for the screen, ArduinoJson. The fonts are Montserrat with German umlauts and the euro sign, converted with `lv_font_conv`.

GitHub Actions builds the firmware on every push to `display` and publishes a release `display-N` with two files per board variant (one USB port, two USB ports, inverted colours): the full image for esptool and an `-app.bin` for updates from the Pi, plus `display_update.py`. At startup the display shows red, green and blue fields with their names for 2.5 seconds; if colour and label do not match, flash the next variant.

**Update from the Pi** (normal way, no buttons, no USB):

```bash
sudo python3 display_update.py fahrtenbuch-display-cyd-app.bin                      # GPIO, /dev/serial0
sudo python3 display_update.py fahrtenbuch-display-cyd-app.bin --port /dev/ttyUSB0  # USB
```

The tool stops the bridge, sends the firmware in 1 KB blocks (1 to 2 minutes) while the display shows the progress, and starts the bridge again. The new firmware goes into the second app slot and only becomes active after its MD5 checksum matches. If anything breaks off, the old firmware keeps running. Lost bytes on the wire are requested again block by block, and a failed run is retried up to three times. With `--build N` the tool checks after the restart that `display-N` is really running.

**First install or emergency, over USB:** unplug the 5V wire from the Pi, connect the display over USB.

```bash
pipx install esptool
esptool --chip esp32 --port /dev/ttyUSB0 write_flash 0x0 fahrtenbuch-display-cyd.bin
```

If it does not connect: hold `BOOT`, press `RST`, release `BOOT`, try again.

More details, including flashing from the Pi over the pins and calibrating the touch screen, are in [`display/README.md`](https://github.com/hjorven/Fahrtenbuch-App/blob/display/display/README.md).
