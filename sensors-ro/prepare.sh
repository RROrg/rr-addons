#!/usr/bin/env bash
# Invoked by compile.sh from this add-on's directory.
set -euo pipefail

# Reuse the existing RR binaries without shipping the control or probing tools.
archive=../sensors/all/addons/sensors-7.1.tgz
dest=.build/addons/sensors-ro
mkdir -p "$dest"
tar -xOzf "$archive" ./bin/sensors >"$dest/sensors"
tar -xOzf "$archive" ./lib/libsensors.so.5.0.0 >"$dest/libsensors.so.5"
tar -xOzf "$archive" ./var/sensors3.conf |
  sed '/^[[:space:]]*set[[:space:]]/d' >"$dest/sensors3.conf"
cp monitor "$dest/monitor"
chmod 755 "$dest/monitor" "$dest/sensors"
chmod 644 "$dest/libsensors.so.5" "$dest/sensors3.conf"
