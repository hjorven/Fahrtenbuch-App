<p align="center">
  <img src="https://github.com/hjorven/Fahrtenbuch-App/raw/main/docs/banner.svg" alt="Fahrtenbuch: A trip log for a family's cars, with iPhone and Android apps and a home server." width="100%">
</p>

<p align="center">
  <a href="https://github.com/hjorven/Fahrtenbuch-App">Overview on main</a> ·
  <a href="https://jorven.de">jorven.de</a>
</p>

# Fahrtenbuch: `display` branch

Firmware for the 2.8" ESP32 touch display (ESP32-2432S028R) that sits next to the Raspberry Pi.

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

- [`display/README.md`](display/README.md): pages, flashing, updates over the serial line, building it yourself
- `display/src/main.cpp`: the whole interface (LVGL)
- `display/tools/display_update.py`: firmware update from the Pi

## Run locally

```bash
git clone -b display https://github.com/hjorven/Fahrtenbuch-App.git
cd Fahrtenbuch-App/display
pip install platformio
pio run -e cyd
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
