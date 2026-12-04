#!/usr/bin/env bash
# Installs o-charts_pi in the container on arm64 (Apple Silicon, Raspberry Pi), where the
# plugin manager does not offer it. Uses the official Debian 12 build from the OpenCPN catalog
# (the Debian 13 build does not match the wxWidgets of Ubuntu 24.04). Everything goes into
# /config/.local and so survives a new container. Run on the host from the project folder:
#   bash tools/install-o-charts.sh
set -euo pipefail
URL=https://dl.cloudsmith.io/public/opencpn/o-charts-prod/raw/names/o-charts-v2.2.5-debian-arm64-A64-12-tarball/versions/v2.2.5/o-charts-v2.2.5_debian-arm64-12-arm64.tar.gz
docker exec -u abc opencpn bash -c "
  set -e; T=\$(mktemp -d); cd \$T
  curl -fsSL -o oc.tgz '$URL'; tar xzf oc.tgz; cd o-charts-*/
  mkdir -p /config/.local/lib/opencpn /config/.local/bin /config/.local/share/opencpn/plugins
  rm -rf /config/.local/share/opencpn/plugins/o-charts_pi
  # Remove first, then copy: a running OpenCPN keeps using the old version this way
  # (overwriting a loaded library makes OpenCPN crash)
  for f in lib/opencpn/* bin/*; do rm -f /config/.local/\$f; done
  cp -af lib/opencpn/. /config/.local/lib/opencpn/
  cp -af share/opencpn/plugins/o-charts_pi /config/.local/share/opencpn/plugins/
  cp -af bin/. /config/.local/bin/
  chmod -R u+w /config/.local/lib/opencpn /config/.local/bin 2>/dev/null || true
  rm -f /config/.opencpn/load_stamps/libo-charts_pi
  rm -rf \$T"
docker exec opencpn pkill -x opencpn || true
echo "Done. Enable o-charts in Options > Plugins; its tab then appears under Options > Charts."
