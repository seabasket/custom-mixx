#!/bin/bash
# Installs or updates Dual Screen Mixxx on a Mac. Safe to run again at any time.
#   install.sh               download the newest version and install it
#   install.sh --from DIR    install from a copy of the repository
#   --start                  open the app when done
# Everything goes into one folder of its own, so a normal Mixxx is not touched.
set -euo pipefail

repository="seabasket/custom-mixx"
root="$HOME/Library/Application Support/DualScreenMixxx"
launcher="$HOME/Applications/Dual Screen Mixxx.app"
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"

from=""
start=0
while [ $# -gt 0 ]; do
    case "$1" in
        --from) from="$2"; shift 2 ;;
        --start) start=1; shift ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

fail() {
    echo
    echo "Not installed: $1" >&2
    exit 1
}

[ "$(uname -s)" = "Darwin" ] || fail "this script is for Macs. On Windows, use install.ps1."
[ "$(uname -m)" = "arm64" ] || fail "this needs a Mac with an Apple chip (M1 or newer)."

work="$(mktemp -d)"
cleanup() {
    hdiutil detach "$work/dmg" -quiet 2>/dev/null || true
    rm -rf "$work"
}
trap cleanup EXIT

if [ -z "$from" ]; then
    echo "Downloading the newest version..."
    mkdir "$work/repository"
    if ! curl -fsSL "https://codeload.github.com/$repository/tar.gz/refs/heads/main" -o "$work/repository.tar.gz" 2>/dev/null; then
        # A private repository needs GitHub's own sign-in.
        command -v gh >/dev/null || fail "could not download it. If the repository is private, install GitHub CLI and run: gh auth login"
        gh api "repos/$repository/tarball/main" > "$work/repository.tar.gz" || fail "GitHub refused the download. Run: gh auth login"
    fi
    tar -xzf "$work/repository.tar.gz" -C "$work/repository" --strip-components 1
    options=(--from "$work/repository")
    [ "$start" = 1 ] && options+=(--start)
    # The new version installs itself, so its steps can differ from ours.
    bash "$work/repository/install.sh" "${options[@]}"
    exit
fi

for _ in $(seq 30); do
    pgrep -f "$root/app/Mixxx.app/Contents/MacOS/" >/dev/null || break
    echo "Waiting for Mixxx to close..."
    sleep 2
done
pgrep -f "$root/app/Mixxx.app/Contents/MacOS/" >/dev/null && fail "Mixxx is still open. Quit it and try again."

mkdir -p "$root/app" "$root/settings/skins" "$root/settings/controllers"

# Mixxx itself, only when this version asks for a different one.
wanted="$(tr -d '[:space:]' < "$from/mixxx-version.txt")"
if [ "$(cat "$root/app/version.txt" 2>/dev/null)" != "$wanted" ]; then
    echo "Downloading Mixxx $wanted. This happens once and can take a few minutes..."
    snapshots="https://downloads.mixxx.org/snapshots/main"
    url="$snapshots/mixxx-$wanted-macosarm.dmg"
    if ! curl -fL --progress-bar "$url" -o "$work/mixxx.dmg"; then
        # Mixxx removes old builds. Take its newest one instead.
        url="$(curl -fsSL "$snapshots/manifest.json" | plutil -extract macos-macosarm.file_url raw -o - -)" || fail "could not reach mixxx.org."
        curl -fL --progress-bar "$url" -o "$work/mixxx.dmg" || fail "could not download Mixxx."
    fi
    expected="$(curl -fsSL "$url.sha256sum" | cut -d ' ' -f 1)" || fail "could not download Mixxx's checksum."
    [ "$(shasum -a 256 "$work/mixxx.dmg" | cut -d ' ' -f 1)" = "$expected" ] || fail "the Mixxx download is damaged. Try again."

    mkdir "$work/dmg"
    # "Y" accepts the licence if the disk image shows one.
    printf 'Y\n' | PAGER=cat hdiutil attach "$work/mixxx.dmg" -nobrowse -readonly -mountpoint "$work/dmg" >/dev/null || fail "could not open the Mixxx download."
    source_app="$(find "$work/dmg" -maxdepth 1 -name '*.app' | head -n 1)"
    [ -n "$source_app" ] || fail "the Mixxx download has no app in it."
    ditto "$source_app" "$work/Mixxx.app"

    # Mixxx ships locked into a macOS sandbox, where it could not read our
    # settings folder. Give this private copy its own name and sign it locally
    # without the sandbox.
    plist="$work/Mixxx.app/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier io.github.seabasket.dualscreenmixxx" "$plist"
    codesign --force --deep --sign - "$work/Mixxx.app" 2>/dev/null || fail "could not sign the Mixxx copy."

    rm -rf "$root/app/Mixxx.app"
    mv "$work/Mixxx.app" "$root/app/Mixxx.app"
    echo "$wanted" > "$root/app/version.txt"
fi

echo "Installing the screens and controller mappings..."
rm -rf "$root/settings/skins/DualScreen"
cp -R "$from/skin/DualScreen" "$root/settings/skins/DualScreen"
rm -f "$root/settings/controllers/DualScreen-"*
cp "$from/controllers/"* "$root/settings/controllers/"
cp "$from/install.sh" "$from/start.sh" "$root/"
# Give the controller's sound output another try after an update.
rm -f "$root/settings/no-controller-sound"

# Adds a setting unless it is already there, so choices made in Mixxx stay.
config="$root/settings/mixxx.cfg"
touch "$config"
add_setting() {
    awk -v section="[$1]" -v key="$2" -v value="$3" '
        $0 == section { inside = 1; seen = 1; print; next }
        /^\[/ { if (inside && !found) { print key " " value; found = 1 } inside = 0 }
        inside && $1 == key { found = 1 }
        { print }
        END {
            if (!seen) print "\n" section
            if (!found) print key " " value
        }
    ' "$config" > "$config.new"
    mv "$config.new" "$config"
}
add_setting Config ResizableSkin DualScreen
add_setting Config StartInFullscreen 0
for device in DDJ-FLX4 DDJ-GRV6; do
    add_setting Controller "$device" 1
    add_setting ControllerPreset "$device" "DualScreen-$device.midi.xml"
done

cat > "$root/update.command" <<'UPDATE'
#!/bin/bash
# Started by the Update button in Mixxx.
bash "$(dirname "$0")/install.sh" --start || {
    echo
    echo "Your current version still works. Press Return to close this window."
    read -r
}
UPDATE
chmod +x "$root/update.command"

mkdir -p "$launcher/Contents/MacOS" "$launcher/Contents/Resources"
icon="$(find "$root/app/Mixxx.app/Contents/Resources" -maxdepth 1 -name '*.icns' | head -n 1)"
[ -n "$icon" ] && cp "$icon" "$launcher/Contents/Resources/icon.icns"
cat > "$launcher/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>start</string>
    <key>CFBundleIconFile</key><string>icon</string>
    <key>CFBundleIdentifier</key><string>io.github.seabasket.dualscreenmixxx.launcher</string>
    <key>CFBundleName</key><string>Dual Screen Mixxx</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
cat > "$launcher/Contents/MacOS/start" <<'START'
#!/bin/bash
# start.sh stays until Mixxx closes, so let it run on its own.
nohup bash "$HOME/Library/Application Support/DualScreenMixxx/start.sh" >/dev/null 2>&1 &
START
chmod +x "$launcher/Contents/MacOS/start"

version="$(sed -n 's/^const version = "\(.*\)";$/\1/p' "$from/skin/DualScreen/Version.js")"
echo
echo "Version $version is installed. Open \"Dual Screen Mixxx\" from Spotlight or ~/Applications."
if [ "$start" = 1 ]; then
    open "$launcher"
fi
