# OpenCPN 5.14 in Docker, in your browser (macOS, Windows, Linux)

OpenCPN runs in a container (Ubuntu 24.04, official OpenCPN PPA) and is shown in the browser through KasmVNC.
The same image builds for `linux/amd64` and `linux/arm64` (Apple Silicon, Raspberry Pi 4/5, Intel/AMD).

What it adds on top of a plain OpenCPN container:
- host folders (charts, GPX, GRIB) visible in every OpenCPN file dialog;
- one compose file per platform, with the network settings NMEA 0183, NMEA 2000 and Signal K need;
- only OpenCPN in the browser: no remote-desktop toolbar or window decorations, scaled to the window;
- recovery: OpenCPN restarts after a crash, a stale instance lock is cleaned up, and an optional gdb mode writes a backtrace to `crashlog.txt`;
- o-charts on arm64, with a stable system identity across container rebuilds.

> **Status**
> - macOS (Apple Silicon, Docker Desktop): tested.
> - macOS (Apple Silicon, Podman 6.2.1, rootless): tested, see [Podman](#podman-macos). Linux with Podman: not tested yet.
> - Linux: tested in an Ubuntu 24.04 arm64 VM.
> - **Windows: not tested yet.** The files are prepared, feedback is welcome.
> - Not yet tested on board with real instruments.

## Download

Ready-to-run zips per platform are on the [Releases page](https://github.com/xanderburchartz/opencpn-docker/releases/latest): `opencpn-docker-mac.zip`, `opencpn-docker-linux.zip` and `opencpn-docker-windows.zip`. Unzip it: you get a folder `opencpn-docker`. Open a terminal in that folder and follow `START.txt`. Each zip is preset for its platform, so you do not need to set `COMPOSE_FILE`.

**Updating** from an earlier zip: unzip the new zip over the old folder (allow it to replace files), then run `docker compose up -d` in that folder. Your `.env`, `login.env` and the `data` folder are not in the zip, so your settings, charts and container name stay as they are.

## Quick start (from the repository)

```bash
cp .env.example .env        # pick your platform in COMPOSE_FILE (macOS is the default)
docker compose up -d
```

The first start downloads the ready-made image `ghcr.io/xanderburchartz/opencpn-docker:5.14.2` (amd64 or arm64, about 1 GB to download, about 3.5 GB on disk).

**Build it yourself** instead: set `OPENCPN_IMAGE=opencpn-docker:local` in `.env` and run `docker compose up -d --build` (about 10 to 20 minutes).

Open `http://localhost:3080` (from another device: `http://<host-ip>:3080`). On the first start, click **Agree**, then **OK** on the message that OpenCPN needs to update the chart database.

A container called `opencpn` already on this machine? Set `OPENCPN_CONTAINER_NAME` and `COMPOSE_PROJECT_NAME` in `.env` (see `.env.example`).

The web interface uses port `3080` (HTTPS `3081`) on every platform, so it does not clash with Signal K on `3000`. Change it with `OPENCPN_WEB_PORT` and `OPENCPN_WEB_PORT_HTTPS` in `.env`.

| Platform | `COMPOSE_FILE` in `.env` | Web port |
| :--- | :--- | :--- |
| macOS (Docker Desktop, OrbStack) | `docker-compose.yml:docker-compose.mac.yml` | 3080 |
| Linux / Raspberry Pi | `docker-compose.yml:docker-compose.linux.yml` | 3080 |
| Windows (Docker Desktop, WSL2) | `COMPOSE_PATH_SEPARATOR=;` and `docker-compose.yml;docker-compose.windows.yml` | 3080 |

On Windows you can also run `powershell -ExecutionPolicy Bypass -File tools\windows-start.ps1`. It writes `.env`, downloads the image, starts, lists COM ports and opens the browser.

Stop with `docker compose down`. If you close the OpenCPN window, it starts again.
Safe mode (no OpenGL, no plugins): set `OPENCPN_ARGS=-s` in `.env`.

**Password.** By default the web page has no password and anyone on the same network can use it. On a boat or shared network, copy `login.env.example` to `login.env` and set a password.

### Podman (macOS)

Tested on macOS 26 (Apple Silicon) with Podman 6.2.1 from Homebrew, rootless. The same compose files work unchanged:

```bash
brew install podman
podman machine init        # downloads the Podman VM (once)
podman machine start
podman compose up -d       # in the opencpn-docker folder, instead of docker compose up -d
```

Tested with this setup: the web interface, the host folders, NMEA 0183 over UDP from the Mac shown as own-ship position, and a Signal K connection to a server on the Mac (`host.docker.internal`). A plain `podman run` with the same ports and volumes works as well.

Linux with Podman is not tested yet.

- `podman compose` needs `docker-compose` installed: it passes the work on to it (in our test the `docker-compose` that came with Docker Desktop).
- If Docker Desktop is running at the same time with this container, it already holds ports `3080`, `3081` and `10110` to `10115`. Give the Podman container other ports: the web ports via `OPENCPN_WEB_PORT` and `OPENCPN_WEB_PORT_HTTPS` in `.env`, the NMEA ports `10110-10115` in `docker-compose.yml`. Our test used `3090` and `10120-10125` next to a running Docker Desktop.

## Files and host folders

| In the container | On the host (set in `.env`) | Purpose |
| :--- | :--- | :--- |
| `/config` | `OPENCPN_CONFIG_DIR` (default `./data/config`) | settings, plugins, routes/waypoints database, logs |
| `/data/Charts`, `/data/GRIB`, `/data/Routes`, `/data/Tracks`, `/data/VDR`, `/data/Import-Export` | `OPENCPN_DATA_DIR` (default `./data/navigation`) | charts, GRIB, GPX, tracks, VDR recordings |
| `/host/Desktop`, `/host/Documents`, `/host/Downloads` | your user folders (macOS, Windows) | |
| `/host/Home`, `/host/Media` | home folder and USB drives (Linux) | |

All of these appear as shortcuts in OpenCPN file dialogs. Add more folders under `volumes:` in `docker-compose.<platform>.yml`.

## Connections

In OpenCPN: **Options > Connections > Add connection**.

| Source | macOS / Windows (Docker Desktop) | Linux / Pi (host network) |
| :--- | :--- | :--- |
| NMEA 0183 over TCP (gateway, multiplexer) | device IP, or `host.docker.internal` | same, or `127.0.0.1` |
| NMEA 0183 over UDP in | ports `10110`-`10115`; the source sends to this computer's IP | any port, broadcast too |
| NMEA 0183 out (autopilot, tablet) | TCP client to the device, or OpenCPN as TCP server on `10110`-`10115` | any port |
| UDP out | unicast works, broadcast does not | works |
| Signal K | enter address and port manually | found via mDNS, or manually |
| NMEA 2000 via Yacht Devices gateway | protocol NMEA 2000, data format **YD RAW** | same |
| NMEA 2000 via SocketCAN (`can0`) | not possible | interface `can0` |
| USB / serial (GPS, AIS) | `tools/serial-to-tcp.py` on the host, or `usbipd` on Windows | `devices:` in `docker-compose.linux.yml` |

**USB on macOS and Windows.** Docker Desktop does not pass USB or COM ports through. Run the bridge on the host and connect OpenCPN to `host.docker.internal` port `10200` (TCP):

```bash
pip3 install pyserial
python3 tools/serial-to-tcp.py --list                 # list ports
python3 tools/serial-to-tcp.py /dev/cu.usbserial-1410 4800
```

On Windows: `py tools\serial-to-tcp.py COM3 4800`, or attach the device to WSL2 with usbipd-win and pass it under `devices:`.

**Linux.** `network_mode: host`, so mDNS, broadcast and SocketCAN work directly. Pass serial devices as `/dev/serial/by-id/...` and add the host's `dialout` group under `group_add`. Set `PUID`/`PGID` to your own user. The container uses X display `:21` (`OPENCPN_DISPLAY`) so it does not clash with a desktop on the host.

**One container per Linux host.** With `network_mode: host`, two containers of this image cannot run side by side: their web viewers use the same internal port, so the second one fails or shows the first one's screen. For a second instance on the same machine, use the bridge network from `docker-compose.yml` with another web port (for example `ports: ["3090:3000"]`) and another `container_name`.

**Test source.** `python3 tools/nmea-simulator.py --udp 127.0.0.1:10110` sends NMEA 0183 without extra packages.

## Browser view

`OPENCPN_WEB_UI` in `.env` controls the KasmVNC controls:

| Value | Result |
| :--- | :--- |
| `hide` (default) | only OpenCPN, full window, no title bar, the screen follows the browser size |
| `sidebar` | adds the KasmVNC side panel: on-screen keyboard for tablets, clipboard, full screen |
| `full` | the original KasmVNC interface |

Several browsers can connect at once. They share one session and one mouse pointer. A second browser with a different window size sees the screen scaled. (The KasmVNC web viewer is patched to request a full frame after every resize; without it a second browser could keep black areas.)

## Plugins and charts

- The plugin manager works as usual. Plugins go to `/config/.local` and survive a rebuild.
- arm64: the official catalog has only a few plugins for Ubuntu 24.04 arm64. On a Mac you can enable `platform: linux/amd64` in `docker-compose.mac.yml` (Rosetta, slower) to get the full amd64 catalog.
- New charts: Options > Charts > tick Scan Charts > OK.
- Large ENC cells (for example Dutch Inland ENC) are converted to OpenCPN's cache on first view. That can take tens of seconds per cell, and the screen does not respond meanwhile. Run Options > Charts > "Prepare all ENC Charts" once in advance. The cache lives in `/config` and survives a rebuild.

### o-charts

- amd64: install from the plugin manager.
- arm64: the catalog does not offer o-charts for Ubuntu 24.04. Run `bash tools/install-o-charts.sh`. It installs the official Debian 12 arm64 build into `/config/.local`.
- The o-charts system identity uses network interfaces, `/etc/machine-id`, hostname, `$USER`, CPU type and OS version. The compose files keep these fixed: a fixed `hostname` and `mac_address` on macOS/Windows (`OPENCPN_HOSTNAME`, `OPENCPN_MAC`), a per-install machine-id stored in `/config`, and the host's own identity on Linux.
- Tested: plugin, login and chart list (macOS); identity stable across rebuilds (Linux).
- Known risk: Docker Desktop may change the interface index (`eth0@ifNNN`) on every start. Whether an o-charts licence survives that is not tested.
- USB dongle: not possible on Docker Desktop. On Linux, pass `/dev/bus/usb` and add `device_cgroup_rules: ["c 189:* rmw"]` (not tested).

## Troubleshooting

- **OpenCPN crashed?** It restarts by itself. Time and last log lines go to `data/config/.opencpn/crashlog.txt`. Set `OPENCPN_DEBUG=1` in `.env` to run under gdb and get a backtrace there too.
- **"Existing instance ... too busy"** after a rebuild: the launcher removes the stale lock automatically.
- **"KasmVNC encountered an error ... reading 'lastActiveAt'"** after your computer changed network (for example Wi-Fi to VPN): reload the page.
- **Only chart outlines, no ENC content:** OpenCPN picked a chart of the other type (raster) as quilt reference. Click a chart of the type you want in the chart bar at the bottom; OpenCPN switches over.

## Known limitations

- Docker Desktop (macOS, Windows): no USB or serial passthrough, no mDNS/multicast, no UDP broadcast out, no SocketCAN.
- o-charts licence stability on Docker Desktop is untested (see above).
- One shared session for all browsers.
- Software OpenGL by default. On Linux you can pass `/dev/dri`.

## Upgrading from the Dutch-named version

Older setups keep working: `OPENCPN_WEBBALK=verbergen|zijbalk|tonen` is still read, and an existing `/data/Kaarten` folder is used as the charts folder when there is no `/data/Charts`. The default hostname on macOS/Windows is now `opencpn-boat`; set `OPENCPN_HOSTNAME` to your old value if you already activated o-charts.

## Build for several architectures

```bash
docker buildx build --platform linux/amd64,linux/arm64 -t opencpn-docker:local .
```

The published image is built by GitHub Actions (`.github/workflows/build.yml`) for both architectures. A daily check of the OpenCPN PPA builds a new image when a new OpenCPN version is released. Tags: `latest`, the OpenCPN version (for example `5.14.2`) and the commit. The compose file uses a fixed OpenCPN version; it moves to a newer one only with a new release of this project.

## Licence

The files in this repository are licensed under the GNU General Public License v2.0, see [LICENSE](LICENSE), matching OpenCPN.

The image is built on [linuxserver/baseimage-kasmvnc](https://github.com/linuxserver/docker-baseimage-kasmvnc) (GPL-3.0) and installs [OpenCPN](https://opencpn.org/) (GPL-2.0-or-later) from the official PPA. o-charts and other plugins have their own licences; o-charts charts need a licence from o-charts.org. This project is not affiliated with OpenCPN, linuxserver.io or o-charts.

Not for primary navigation. Always keep official charts and a backup at hand.
