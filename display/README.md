# Display firmware (ESP32-2432S028R)

Firmware for the 2.8" touch display next to the Raspberry Pi, a board known as the "Cheap Yellow Display". The display shows what the display bridge on the Pi sends (`server/display-bridge` on the [`server`](https://github.com/hjorven/Fahrtenbuch-App/tree/server/server/display-bridge) branch) and sends requests and server menu commands back. Wiring and protocol: [docs/RASPBERRY-PI.md](https://github.com/hjorven/Fahrtenbuch-App/blob/main/docs/RASPBERRY-PI.md), part 2, on `main`.

PlatformIO with the Arduino framework, LVGL 9.2 for the interface, TFT_eSPI for the screen, ArduinoJson for the messages. Everything is in `src/main.cpp`. The interface is in German.

## Pages

- **Overview** (Übersicht): kilometres per car this month and this year, odometer, running trips. Tapping a car opens its detail page with km per month as a bar chart, km per driver and costs.
- **Trips** (Fahrten): the last 20 trips; tap one for details.
- **Records** (Rekorde): longest trips for the month, year or all time, longest per car, fastest trip, most km.
- **More** (Mehr): costs per car (diesel in litres, the electric car in kWh), server info, the server address as a QR code (a plain URL; the apps' scanner does not read it yet), and the server menu.

Server menu: restart PocketBase, back up now, restart the Pi, shut down the Pi. Each of these has to be held for 3 seconds, and restart and shutdown ask once more. If a PIN is set on the Pi, type it into the PIN field at the top. Two buttons below only need a tap: reload, and rotate.

After 2 minutes without a touch it goes back to the overview. From 22:00 to 6:00 the screen is dimmed and lights up for 30 seconds when touched. If nothing arrives from the Pi for 90 seconds, the header says the server is unreachable.

## Rotating the screen

If the picture is upside down, tap Drehen (rotate) in the server menu. Picture and touch turn by 180°. The setting is stored on the display and applies straight after a restart, even without the Pi. The Pi can also set it:

```json
{"t":"einstellung","drehung":180}
```

`0` = landscape with the USB port on the right (default), `180` = upside down. The display reports its current rotation in `hallo` (`"drehung":0|180`).

## Which file?

GitHub Actions builds a release `display-N` on every push to this branch, with these files:

| File | Board |
|---|---|
| `fahrtenbuch-display-cyd.bin` | one USB port (Micro-USB). Try this one first. |
| `fahrtenbuch-display-cyd_invertiert.bin` | same, if the colours look inverted |
| `fahrtenbuch-display-cyd2usb.bin` | two USB ports (Micro-USB and USB-C), ST7789 screen |

Each also comes as `...-app.bin` for updates from the Pi, and the release includes `display_update.py`.

At startup the display shows three colour fields labelled red, green and blue (Rot, Grün, Blau) for 2.5 seconds. If colour and label do not match, flash the next file.

## Update from the Pi (normal way, no buttons, no USB)

The firmware accepts updates over the same serial line it uses to talk to the Pi (GPIO or USB). On the Pi:

```bash
# copy the app file from release display-N to the Pi (ending -app.bin!)
sudo python3 display_update.py fahrtenbuch-display-cyd-app.bin                      # GPIO, /dev/serial0
sudo python3 display_update.py fahrtenbuch-display-cyd-app.bin --port /dev/ttyUSB0  # USB
```

The tool is in the release and in `tools/`. It stops the display bridge, sends the firmware in 1 KB blocks (about 1 to 2 minutes) while the display shows the progress, and starts the bridge again. The new firmware goes into the second app slot and only becomes active after its MD5 checksum matches. If anything breaks off, the old firmware keeps running.

If bytes get lost on the wire, the display asks for that block again (`"status":"nochmal"`). If a whole run fails, the tool tries up to three times. With `--build N` it checks after the restart that `display-N` is really running. The build number is also shown on the display under More.

The partition table has two app slots for this (`min_spiffs.csv`). Older firmware without update support had only one, so it has to be flashed once with esptool (next section). After that, never again.

## Flashing with esptool (first install or emergency)

Unplug the 5V wire from the Pi and connect the display over USB.

```bash
pipx install esptool
esptool --chip esp32 --port /dev/ttyUSB0 write_flash 0x0 fahrtenbuch-display-cyd.bin
```

If it does not connect: hold `BOOT`, press `RST`, release `BOOT`, try again. On Linux your user needs to be in the `dialout` group.

**From the Pi over the pins, without USB:** the ESP32's bootloader is on `P1` (TX/RX), not on `CN1`. Connect the data wires to `P1`: Pi pin 8 (TX) to `P1` RX, Pi pin 10 (RX) to `P1` TX. The firmware also talks to the Pi over `P1`, so the wires can stay there. Then hold `BOOT`, tap `RST`, release `BOOT`, and on the Pi:

```bash
python3 -m venv ~/.venv-esptool && ~/.venv-esptool/bin/pip install esptool   # once; Debian's esptool lacks the stub files
sudo systemctl stop fahrtenbuch-display
~/.venv-esptool/bin/esptool --chip esp32 --port /dev/serial0 --before no_reset --after no_reset \
  write_flash 0x0 fahrtenbuch-display-cyd.bin
sudo systemctl start fahrtenbuch-display    # then press RST on the display
```

## Connection

- **USB cable to the Pi:** power and data, on the Pi `SERIAL_PORT=/dev/ttyUSB0`.
- **GPIO:** power and data over `P1` (in use), or power over `P1` and data over `CN1` (GPIO27 = RX, GPIO22 = TX). On the Pi `SERIAL_PORT=/dev/serial0`. Wiring tables in [docs/RASPBERRY-PI.md](https://github.com/hjorven/Fahrtenbuch-App/blob/main/docs/RASPBERRY-PI.md) 2.1.

The firmware listens on both UARTs at the same time, so one file works for every connection.

## Touch point is off

If the touch point is off, adjust `TOUCH_X_MIN/MAX` and `TOUCH_Y_MIN/MAX` at the top of `src/main.cpp`.

## Building it yourself

```bash
pip install platformio
cd display && pio run -e cyd
```

Other environments: `cyd_invertiert`, `cyd2usb`.

The fonts in `src/fonts` (Montserrat with German umlauts and the euro sign) were made with `lv_font_conv` 1.5.2 (`--bpp 4 --size 12/14/20 -r 0x20-0x7E,0xA0-0xFF,0x20AC,0x2013,0x2192`, plus the LVGL symbols from FontAwesome).
