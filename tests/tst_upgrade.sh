#!/bin/bash
# No checkout metadata: archive installs must detect source changes as well.
set -eu
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
export HOME=$root/home XDG_LIB_HOME=$root/home/.local/lib XDG_CACHE_HOME=$root/cache XDG_CONFIG_HOME=$root/config XDG_DATA_HOME=$root/data
mkdir "$root/archive"
cp -r daemon install.sh scripts wireplumber manifest.json plugin "$root/archive/"
cd "$root/archive"
rm -rf daemon/build
./install.sh
./install.sh --check
printf '\n' >> daemon/src/mic.hpp
status=0
./install.sh --check || status=$?
[[ $status == 3 ]] || { echo "Archive upgrade not detected: $status"; exit 1; }
