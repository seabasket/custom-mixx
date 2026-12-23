#!/bin/bash
# Starts Mixxx on a Mac. The installer copies this next to the app.
#
# The DualScreen skin asks for a sound output when Mixxx has none. This script
# gets it that far:
#   - With a skin like ours, Mixxx quits when its sound output does not open,
#     and would do so again on every start. So start it again without one.
#   - Mixxx forgets an output that is not connected. So keep the last choice,
#     for when it is back.
root="$(cd "$(dirname "$0")" && pwd)"
sound="$root/settings/soundconfig.xml"
last_choice="$root/settings/soundconfig-last-choice.xml"
log="$root/settings/mixxx.log"

# Writes sound settings that use the main and headphone outputs of the given
# devices. Mixxx skips devices that are not connected.
write_sound() {
    {
        echo '<!DOCTYPE SoundManagerConfig>'
        echo '<SoundManagerConfig api="Core Audio" deck_count="4" force_network_clock="0" latency="5" samplerate="44100" sync_buffers="2">'
        for device in "$@"; do
            echo " <SoundDevice deviceIndex=\"0\" name=\"$device\">"
            echo '  <output channel="0" channel_count="2" index="0" type="Master"/>'
            echo '  <output channel="2" channel_count="2" index="0" type="Headphones"/>'
            echo ' </SoundDevice>'
        done
        echo '</SoundManagerConfig>'
    } > "$sound"
}
sound_failed() {
    grep -q "Error setting up sound devices" "$log" 2>/dev/null
}
forget_sound() {
    rm -f "$last_choice"
    write_sound
}
# Lets the skin read the beat numbers on a rekordbox stick. Old versions of
# macOS cannot pass this on, and the skin then counts the beats itself.
environment=()
if open --help 2>&1 | grep -q -e --env; then
    environment=(--env QML_XHR_ALLOW_FILE_READ=1)
fi
run() {
    # --developer is what lets Mixxx load a skin written in QML.
    open -W ${environment[@]+"${environment[@]}"} "$root/app/Mixxx.app" --args --developer --settings-path "$root/settings"
}

if pgrep -f "$root/app/Mixxx.app/Contents/MacOS/" >/dev/null; then
    open "$root/app/Mixxx.app"
    exit
fi

if sound_failed; then
    forget_sound
elif [ ! -e "$sound" ]; then
    # The first start: use the controller, if it is connected.
    write_sound DDJ-FLX4 DDJ-GRV6
    cp "$sound" "$last_choice"
elif grep -q 'type="Master"' "$sound"; then
    cp "$sound" "$last_choice"
elif [ -e "$last_choice" ]; then
    cp "$last_choice" "$sound"
fi
run
if sound_failed; then
    forget_sound
    run
fi
