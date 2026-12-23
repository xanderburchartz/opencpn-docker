# syntax=docker/dockerfile:1
# OpenCPN 5.14 in the browser (KasmVNC), multi-arch: linux/amd64 and linux/arm64.
# Base: LinuxServer KasmVNC (Ubuntu 24.04 Noble, Openbox, nginx on ports 3000/3001).
FROM lscr.io/linuxserver/baseimage-kasmvnc:ubuntunoble

ARG OPENCPN_VERSION=""
LABEL org.opencontainers.image.title="OpenCPN Web (KasmVNC)" \
      org.opencontainers.image.description="OpenCPN 5.14 in the browser, with host folders and NMEA/Signal K/N2K connections" \
      org.opencontainers.image.licenses="GPL-2.0" \
      org.opencontainers.image.source="https://github.com/xanderburchartz/opencpn-docker"

ENV TITLE="OpenCPN" \
    DEBIAN_FRONTEND=noninteractive

# OpenCPN from the official PPA (stable 5.14 series) plus some tools:
# - mesa: software OpenGL (llvmpipe), or a GPU via /dev/dri on Linux
# - can-utils/iproute2: check SocketCAN interfaces on Linux
# - socat/netcat: test connections from the container terminal
# - gdb: optional crash backtraces (OPENCPN_DEBUG=1)
# - ffmpeg: screen recordings of the desktop (x11grab), for example as test evidence
# OPENCPN_VERSION (build argument) pins a PPA version, for example 1:5.14.2+dfsg-1~bpo24.04~ppa1
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      software-properties-common ca-certificates gnupg dbus-x11 \
      libgl1 libglu1-mesa mesa-utils xterm \
      can-utils iproute2 socat netcat-openbsd xdotool wmctrl x11-utils gdb ffmpeg && \
    add-apt-repository -y ppa:opencpn/opencpn && \
    apt-get update && \
    apt-get install -y --no-install-recommends "opencpn${OPENCPN_VERSION:+=$OPENCPN_VERSION}" && \
    apt-get autoremove -y && apt-get clean && \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

COPY root/ /

# - init scripts link host folders, set default paths and the web UI mode (every start)
# - 1600x900 + 'resize=scale' so large OpenCPN dialogs do not fall off the bottom
# - Openbox: one desktop, no minimise/shade/desktop switching. A modal OpenCPN dialog
#   that disappears that way would otherwise block the whole program.
# - Web viewer: request a full frame 500 ms after every screen size change. KasmVNC only
#   does this with several monitors; otherwise a second browser kept black areas when
#   another browser made the screen larger.
# - Strip Windows line endings (CRLF), in case the folder was copied via zip or USB stick
RUN sed -i 's/\r$//' /defaults/autostart /usr/local/bin/*.sh && \
    chmod +x /defaults/autostart /usr/local/bin/*.sh && \
    printf '\n/usr/local/bin/sync-host-folders.sh\n/usr/local/bin/web-ui.sh\n' >> /etc/s6-overlay/s6-rc.d/init-kasmvnc-config/run && \
    sed -i 's/-geometry 1024x768/-geometry 1600x900/' /etc/s6-overlay/s6-rc.d/svc-kasmvnc/run && \
    sed -i 's/if (this._display.screens.length > 1 \&\& this._forceFullFrameUpdateAfterResize) {/if (this._forceFullFrameUpdateAfterResize || true) {/' /usr/share/kasmvnc/www/dist/main.bundle.js && \
    sed -i 's/resize=remote/resize=scale/' /kclient/public/index.html && \
    sed -i -E \
      -e 's#<number>[0-9]+</number>#<number>1</number>#' \
      -e 's#<action name="(Iconify|Shade|Unshade|ToggleShade|ToggleShowDesktop|ToggleOmnipresent)"[^>]*/>##g' \
      -e 's#<action name="(GoToDesktop|SendToDesktop)">.*</action>##g' \
      /etc/xdg/openbox/rc.xml

# 3000 = HTTP, 3001 = HTTPS (web interface)
# 10110-10115 = NMEA 0183 / N2K over TCP (OpenCPN as server) and UDP (receive)
EXPOSE 3000 3001 10110-10115/tcp 10110-10115/udp

VOLUME ["/config", "/data"]
