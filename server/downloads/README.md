# App updates from the Pi

The phones get new app versions from the Raspberry Pi, without an app store and without a GitHub login:

1. Every push to `android` or `ios` commits the newest APK or IPA, plus `android.json` or `ios.json`, to the `downloads` branch. That branch always holds a single commit, no history.
2. On the Pi, `abholen.py` ("fetch") runs every 10 minutes from a systemd timer. It fetches the `downloads` branch and puts the files into `~/ipas`. A small nginx container on the Pi, `fahrtenbuch-ipas`, serves that folder on port 8091. The container is set up by hand and is not part of this repo.
3. `abholen.py` turns `ios.json` into a SideStore source, `apps.json`. Version, build number, size and entitlements come from the CI build, so source and file always match. The name and identifier of an existing `apps.json` are kept, so SideStore treats it as the same source.
4. It also writes a start page, `index.html`, with install links and, if `python3-qrcode` is installed, QR codes.
5. The Android app checks `http://<server>:8091/android.json` and updates itself after one tap. The iOS app checks `apps.json` and shows a button that opens SideStore.

## Set up (once)

```bash
ssh admin@fahrtenbuch.local
cd ~/Fahrtenbuch-App && git pull
cd server/downloads && sudo ./install.sh
```

Run it with `sudo` as a normal user, not as root. It can be run again at any time.

Check:

```bash
systemctl list-timers fahrtenbuch-downloads.timer --no-pager
curl -s http://localhost:8091/apps.json | python3 -m json.tool | head -40
curl -s http://localhost:8091/android.json
```

## When something goes wrong

```bash
journalctl -u fahrtenbuch-downloads -n 50 --no-pager
sudo -u admin python3 /opt/fahrtenbuch-downloads/abholen.py --trocken
```

`--trocken` (dry run) only shows what would be offered and changes nothing.

Settings are in `/etc/fahrtenbuch-downloads.env`:

| Variable | Meaning |
|---|---|
| `FB_ZIEL` | Folder that the web server on port 8091 serves |
| `FB_REPO` | Git checkout on the Pi, used to fetch the `downloads` branch. Its `origin` must be able to fetch (deploy key or HTTPS) |
| `FB_BASIS` | Address the phones use to reach the Pi (goes into `apps.json`) |

## Tests

```bash
python3 -m unittest -v test_abholen
```
