#!/usr/bin/env sh
#
# Copyright (C) 2022 Ing <https://github.com/wjz304>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#
# The loader runs this script in its initramfs, with DSM mounted at /tmpRoot.
set -eu
case "${1:-}" in
  late|uninstall) ;;
  *) exit 0 ;;
esac

root=/tmpRoot
base="$root/usr/rr/sensors-ro"
src=/addons/sensors-ro
cmd="$root/usr/bin/sensors-ro"
alias_path="$root/usr/bin/sensors"
owner=rr-sensors-ro-v1
[ -d "$root/etc" ] && [ -d "$root/usr" ] || exit 1

# Only remember and restore our two UI flags. Never save whole DSM configs.
ui_flags() {
  for tree in etc etc.defaults; do
    file="$root/$tree/synoinfo.conf"
    [ -f "$file" ] || continue
    for key in support_fan support_fan_adjust_dual_mode; do
      saved="$base/$tree.$key"
      if grep -q "^${key}=" "$file"; then
        current=$(/bin/get_key_value "$file" "$key" 2>/dev/null || true)
        case "$current" in
          yes|no) ;;
          *)
            echo "sensors-ro: skipping unexpected value for $tree/$key" >&2
            continue
            ;;
        esac
      else
        current=absent
      fi
      if [ "$1" = late ]; then
        if [ ! -f "$saved" ]; then
          printf '%s\n' "$current" >"$saved.new"
          mv -f "$saved.new" "$saved"
        fi
        [ "$current" = yes ] || /bin/set_key_value "$file" "$key" yes
      elif [ "$current" = yes ] && [ -f "$saved" ]; then
        case "$(cat "$saved")" in
          no) /bin/set_key_value "$file" "$key" no ;;
          absent) sed -i "/^${key}=/d" "$file" ;;
        esac
      fi
    done
  done
}

owned() {
  [ ! -L "$base" ] && [ -f "$base/.owner" ] && [ "$(cat "$base/.owner")" = "$owner" ]
}

our_link() {
  [ -L "$1" ] && [ "$(readlink "$1")" = "$2" ]
}

if [ "$1" = uninstall ]; then
  owned || exit 0
  ui_flags uninstall
  if [ -f "$base/.alias" ] && our_link "$alias_path" sensors-ro; then rm -f "$alias_path"; fi
  if our_link "$cmd" ../rr/sensors-ro/monitor; then rm -f "$cmd"; fi
  for tree in etc etc.defaults; do
    rm -f "$base/$tree.support_fan" "$base/$tree.support_fan_adjust_dual_mode"
  done
  rm -f "$base/monitor" "$base/sensors" "$base/libsensors.so.5" "$base/sensors3.conf" "$base/.alias" "$base/.owner"
  rmdir "$base" 2>/dev/null || true
  # RR revert removes the hook that invoked this uninstall.
  exit 0
fi

# Leave the existing add-on in charge if both were selected.
if [ -f /addons/sensors.sh ]; then
  echo "sensors-ro: remove the original sensors add-on and rebuild RR first." >&2
  exit 0
fi
if [ "$(uname -m)" != x86_64 ]; then
  echo "sensors-ro: x86-64 is required." >&2
  exit 0
fi
if { [ -e "$base" ] || [ -L "$base" ]; } && ! owned; then
  echo "sensors-ro: refusing to replace $base." >&2
  exit 1
fi
if { [ -e "$cmd" ] || [ -L "$cmd" ]; } && ! our_link "$cmd" ../rr/sensors-ro/monitor; then
  echo "sensors-ro: refusing to replace $cmd." >&2
  exit 1
fi
for item in monitor sensors libsensors.so.5 sensors3.conf; do
  if [ ! -s "$src/$item" ]; then
    echo "sensors-ro: missing $item" >&2
    exit 1
  fi
done

umask 022
mkdir -p "$root/usr/rr/addons" "$root/usr/bin" "$base"
printf '%s\n' "$owner" >"$base/.owner"
cp -pf "$0" "$root/usr/rr/addons/sensors-ro.sh"
chmod 755 "$root/usr/rr/addons/sensors-ro.sh"
for item in monitor sensors libsensors.so.5 sensors3.conf; do
  cp -f "$src/$item" "$base/$item.new"
  mv -f "$base/$item.new" "$base/$item"
done
chmod 755 "$base/monitor" "$base/sensors"
chmod 644 "$base/libsensors.so.5" "$base/sensors3.conf"

# Keep an existing system sensors command and install a separate entry point.
if [ ! -L "$cmd" ]; then ln -s ../rr/sensors-ro/monitor "$cmd"; fi
if [ ! -e "$alias_path" ] && [ ! -L "$alias_path" ]; then
  ln -s sensors-ro "$alias_path"
  : >"$base/.alias"
fi
ui_flags late
echo "sensors-ro: read-only monitoring installed, DSM fan options enabled."
