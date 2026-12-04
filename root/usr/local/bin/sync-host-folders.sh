#!/usr/bin/env bash
# Runs at every container start (as root, before the desktop starts).
# - creates the navigation folders in /data (host folder)
# - adds shortcuts to /data, /host/* and /charts/* in every file dialog
# - sets default paths in OpenCPN (only when they are still empty)
# - makes the Openbox autostart use the OpenCPN launcher
set -uo pipefail

# Charts folder: /data/Charts. An existing Dutch-named /data/Kaarten (older versions)
# keeps working: it is then used instead, so existing settings stay valid.
CHARTS=Charts
[ -d /data/Kaarten ] && [ ! -d /data/Charts ] && CHARTS=Kaarten
DATA_DIRS="$CHARTS GRIB Routes Tracks VDR Import-Export"
for d in $DATA_DIRS; do mkdir -p "/data/$d"; done
chown abc:abc /data /data/* 2>/dev/null || true

mkdir -p /config/.config/gtk-3.0 /config/.config/openbox /config/Host /config/.opencpn

# Always take the Openbox autostart from the image (old versions started OpenCPN without restart)
cp /defaults/autostart /config/.config/openbox/autostart

BOOKMARKS_FILE="/config/.config/gtk-3.0/bookmarks"
: > "$BOOKMARKS_FILE"
add_bookmark() {
  local dir="$1" label="$2"
  [ -d "$dir" ] || return 0
  echo "file://${dir// /%20} ${label}" >> "$BOOKMARKS_FILE"
}
for d in $DATA_DIRS; do add_bookmark "/data/$d" "$d"; done

find /config/Host -maxdepth 1 -type l -delete 2>/dev/null || true
for d in /host/* /charts/*; do
  [ -d "$d" ] || continue
  name="$(basename "$d")"
  case "$d" in /charts/*) name="Charts-$name" ;; esac
  ln -sfn "$d" "/config/Host/${name}"
  add_bookmark "$d" "Host: ${name}"
done

# OpenCPN defaults: the first start gets a basic config, later starts only fill empty values
CONF_FILE="/config/.opencpn/opencpn.conf"
if [ ! -f "$CONF_FILE" ]; then
  cat > "$CONF_FILE" <<CONF
[Settings]
ShowMenuBar=1
[Directories]
InitChartDir=/data/$CHARTS
GPXIODir=/data/Routes
[ChartDirectories]
ChartDir1=/data/$CHARTS
CONF
else
  sed -i "s|^GPXIODir=\$|GPXIODir=/data/Routes|; s|^InitChartDir=\$|InitChartDir=/data/$CHARTS|" "$CONF_FILE"
  if grep -q '^\[ChartDirectories\]' "$CONF_FILE" && ! grep -q "^ChartDir[0-9]*=/data/$CHARTS" "$CONF_FILE"; then
    sed -i "/^\[ChartDirectories\]/a ChartDir99=/data/$CHARTS" "$CONF_FILE"
  fi
fi

# Fixed machine-id for o-charts (its system identity uses /etc/machine-id).
# The base image ships the same id for everyone, so every install gets its own id once,
# stored in /config/.machine-id and restored at every start.
# If /etc/machine-id is mounted read-only (Linux: the host's own id), it is left alone.
if [ -w /etc/machine-id ]; then
  if [ ! -s /config/.machine-id ]; then
    tr -d '-' < /proc/sys/kernel/random/uuid > /config/.machine-id
  fi
  cp /config/.machine-id /etc/machine-id
  [ -d /var/lib/dbus ] && cp /config/.machine-id /var/lib/dbus/machine-id
fi

chown -R abc:abc /config/Host /config/.config /config/.opencpn 2>/dev/null || true
exit 0
