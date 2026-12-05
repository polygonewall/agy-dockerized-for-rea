#!/usr/bin/env bash
set -euo pipefail

find /home/dev -name 'Singleton*' -delete 2>/dev/null || true

# seed Hopper's offline release verification cache into the bind-mounted /home/dev
if [ -d /opt/rea/hopper-cache/rea/hopper-releases ] && [ ! -d /home/dev/.cache/rea/hopper-releases ]; then
  mkdir -p /home/dev/.cache/rea/hopper-releases
  cp -a /opt/rea/hopper-cache/rea/hopper-releases/. /home/dev/.cache/rea/hopper-releases/
  chmod -R u=rwX,go= /home/dev/.cache/rea/hopper-releases
fi

exec dbus-run-session -- /opt/antigravity/antigravity-ide \
  --ozone-platform=wayland \
  --enable-features=WaylandWindowDecorations \
  --no-sandbox \
  --password-store=basic \
  "${@:-/workspace}"
