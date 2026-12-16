#!/bin/bash
# Build and install the unprivileged Microphone Effects runtime for this user.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
LIB=${XDG_LIB_HOME:-$HOME/.local/lib}/mic-effects
DATA=${XDG_DATA_HOME:-$HOME/.local/share}/mic-effects
BIN=$HOME/.local/bin
CACHE=${XDG_CACHE_HOME:-$HOME/.cache}/mic-effects
MODE=${1:-}

if [[ $MODE == --uninstall ]]; then
  if [[ -x $LIB/mic-effects-hide ]]; then
    "$LIB/mic-effects-hide" none >/dev/null 2>&1 || true
  fi
  for tool in mic-effects-server mic-effects mic-effects-midi mic-effects-lab mic-effects-key mic-effects-route; do
    if [[ $(readlink "$BIN/$tool" || :) == "$LIB/$tool" ]]; then rm -f "$BIN/$tool"; fi
  done
  rm -rf "$LIB" "$DATA" "$CACHE"
  echo "Removed the runtime. Plugin settings remain in ~/.config/mic-effects/."
  exit 0
fi

# Omarchy can install a source archive with no .git directory. Fingerprint
# build inputs, not mtimes: an archive may also predate cached object files.
fingerprint=$(cd "$HERE" && sha256sum daemon/src/* daemon/Makefile daemon/third_party/*.hpp \
    scripts/mic-effects* scripts/factory-presets.json install.sh manifest.json wireplumber/*.lua | sha256sum)
if [[ $MODE == --check ]]; then
  [[ -x $LIB/mic-effects-server ]] || exit 0 # initial setup is handled by probe
  [[ -f $LIB/build-id && $(cat "$LIB/build-id") == "$fingerprint" ]] || exit 3
  exit 0
fi
missing=()
for package in gcc make pkgconf pipewire rnnoise python python-numpy; do
  pacman -Q "$package" >/dev/null 2>&1 || missing+=("$package")
done
if ((${#missing[@]})); then
  echo "Missing build dependencies: ${missing[*]}" >&2
  echo "Install them with: omarchy pkg add ${missing[*]}" >&2
  exit 1
fi

BUILD=$CACHE/build
LOG=$CACHE/build.log
mkdir -p "$BUILD"
if ! make -B -C "$HERE/daemon" BUILD="$BUILD" -j"$(nproc)" >"$LOG" 2>&1; then
  tail -n 20 "$LOG" >&2
  echo "Build failed; full log: $LOG" >&2
  exit 1
fi

install -d "$LIB" "$DATA/wireplumber" "$BIN"
install -m 755 "$BUILD/mic-effects-server" "$LIB/mic-effects-server.new"
mv -f "$LIB/mic-effects-server.new" "$LIB/mic-effects-server"
install -m 755 "$HERE/scripts/mic-effects-hide" "$LIB/mic-effects-hide"
install -m 644 "$HERE/wireplumber/mic-effects-hide-mics.lua" "$DATA/wireplumber/mic-effects-hide-mics.lua"
ln -sfn "$LIB/mic-effects-server" "$BIN/mic-effects-server"
for tool in mic-effects mic-effects-midi mic-effects-lab mic-effects-key mic-effects-route; do
  install -m 755 "$HERE/scripts/$tool" "$LIB/$tool"
  ln -sfn "$LIB/$tool" "$BIN/$tool"
done
install -m 644 "$HERE/scripts/factory-presets.json" "$LIB/factory-presets.json"
printf '%s\n' "$fingerprint" > "$LIB/build-id"
git -C "$HERE" rev-parse HEAD >"$LIB/installed-commit" 2>/dev/null || date +%s >"$LIB/installed-commit"

# Adopt the microphone settings from Camera Effects once, when this plugin has
# no configuration of its own. The original file is left untouched.
NEW_CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}/mic-effects/config.json
OLD_CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}/camera-effects/config.json
if [[ ! -e $NEW_CONFIG && -f $OLD_CONFIG ]] && command -v jq >/dev/null; then
  mkdir -p "$(dirname "$NEW_CONFIG")"
  if jq -e '.mic | type == "object"' "$OLD_CONFIG" >/dev/null 2>&1; then
    jq '.mic' "$OLD_CONFIG" >"$NEW_CONFIG.tmp"
    chmod 600 "$NEW_CONFIG.tmp"
    mv "$NEW_CONFIG.tmp" "$NEW_CONFIG"
    echo "Imported existing microphone settings from Camera Effects."
  fi
fi

echo "Microphone Effects runtime installed."
