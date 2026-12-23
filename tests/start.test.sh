#!/bin/bash
# Runs start.sh with a stand-in for Mixxx: tests/start.test.sh
set -euo pipefail

root="$(mktemp -d)"
mkdir "$root/bin" "$root/settings" "$root/app"
cp "$(dirname "$0")/../start.sh" "$root/"
sound="$root/settings/soundconfig.xml"

# Like Mixxx: drop outputs that are not connected, and fail on "Broken".
cat > "$root/bin/open" <<'MIXXX'
#!/bin/bash
[ "$1" = --help ] && exit
root="$(cd "$(dirname "$0")/.." && pwd)"
sound="$root/settings/soundconfig.xml"
used="$(grep -o 'name="[^"]*"' "$sound" | cut -d '"' -f 2 | grep -xF -f "$root/connected" | head -n 1)"
echo "${used:-none}" >> "$root/runs"
if [ "$used" = Broken ]; then
    echo "Error setting up sound devices: -1" > "$root/settings/mixxx.log"
    exit
fi
echo "fine" > "$root/settings/mixxx.log"
[ -n "$used" ] || echo "<SoundManagerConfig/>" > "$sound"
MIXXX
chmod +x "$root/bin/open"

expect() { # description, connected device, outputs used by each start of Mixxx
    echo "$2" > "$root/connected"
    : > "$root/runs"
    PATH="$root/bin:$PATH" bash "$root/start.sh"
    local runs
    runs="$(paste -sd ' ' "$root/runs")"
    [ "$runs" = "$3" ] || { echo "FAILED: $1: expected '$3', got '$runs'"; exit 1; }
    echo "ok: $1"
}
choose() {
    echo "<SoundDevice name=\"$1\"><output type=\"Master\"/></SoundDevice>" > "$sound"
}

expect "first start uses the controller" DDJ-FLX4 "DDJ-FLX4"
expect "asks when it is not connected" Speakers "none"
expect "keeps asking" Speakers "none"
expect "uses it again when it is back" DDJ-FLX4 "DDJ-FLX4"
expect "asks again, and this time" Speakers "none"
choose Speakers
expect "a new choice stays" Speakers "Speakers"
expect "the old controller does not take over" DDJ-FLX4 "none"
choose Broken
expect "starts again when the output does not open" Broken "Broken none"
expect "does not try the broken one again" Broken "none"
