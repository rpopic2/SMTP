#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

app=build/Build/Products/Release-iphoneos/SMTP.app
log=build/xcodebuild.log

# Compiler errors and warnings with their code, each once.
diagnostics() {
    awk '
        /^ *[0-9]* *\|/ { if (show) print; next }
        /appintentsmetadataprocessor/ { show = 0; next }
        /(error|warning): / { show = !seen[$0]++; if (show) print; next }
        { show = 0 }
    '
}

green() { printf '\033[32m%s\033[0m\n' "$1"; }
red() { printf '\033[31m%s\033[0m\n' "$1"; }

install() {
    local id
    id=$(xcrun devicectl list devices | awk -v name="$1" '$0 ~ name { print $2; exit }')
    if [ -z "$id" ]; then red "$1: not found"; return 1; fi
    if xcrun devicectl device install app --timeout 180 --device "$id" "$app" >"build/install-$1.log" 2>&1; then
        green "installed $1"
    else
        red "$1: install failed"; tail -n 5 "build/install-$1.log"; return 1
    fi
}

# Devices to install on, one name per line. The file is not committed.
devices=()
if [ -f devices.local ]; then
    while IFS= read -r name || [ -n "$name" ]; do
        if [ -n "$name" ]; then devices+=("$name"); fi
    done <devices.local
fi
if [ ${#devices[@]} -eq 0 ]; then red "list your device names in devices.local, one per line"; exit 1; fi

git status --short --branch
git pull --ff-only

mkdir -p build
echo "building…"
if ! xcodebuild -project SMTP/SMTP.xcodeproj -scheme SMTP -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath build \
    -allowProvisioningUpdates build 2>&1 | tee "$log" | diagnostics
then
    red "BUILD FAILED, full log: $log"
    exit 1
fi
echo "build succeeded"

# All at once, so one that fails or hangs doesn't hold up the others.
trap 'kill 0' INT
pids=()
for each in "${devices[@]}"; do
    (install "$each" || exit 1) &
    pids+=($!)
done
failed=0
for pid in "${pids[@]}"; do wait "$pid" || failed=1; done
exit $failed
