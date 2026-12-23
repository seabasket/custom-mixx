#!/bin/bash
# Starts Mixxx on a Mac. The installer copies this next to the app.
#
# With a skin like ours, Mixxx quits when it cannot open its sound output
# instead of asking for another one, and would do so again on every start. So:
#   - Without a working choice, use the controller's own sound output. Mixxx
#     skips the entries for controllers that are not plugged in.
#   - If the output does not open, start again without sound, so that another
#     one can be chosen in Setup.
root="$(cd "$(dirname "$0")" && pwd)"
sound="$root/settings/soundconfig.xml"
log="$root/settings/mixxx.log"
# Exists while the controller's sound output is known not to open.
no_controller_sound="$root/settings/no-controller-sound"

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
run() {
    # --developer is what lets Mixxx load a skin written in QML.
    open -W "$root/app/Mixxx.app" --args --developer --settings-path "$root/settings"
}

if pgrep -f "$root/app/Mixxx.app/Contents/MacOS/" >/dev/null; then
    open "$root/app/Mixxx.app"
    exit
fi

controller_sound=0
if sound_failed || ! grep -q "<output" "$sound" 2>/dev/null; then
    if [ -e "$no_controller_sound" ]; then
        write_sound
    else
        write_sound DDJ-FLX4 DDJ-GRV6
        controller_sound=1
    fi
fi
run
if sound_failed; then
    [ "$controller_sound" = 1 ] && touch "$no_controller_sound"
    write_sound
    osascript -e 'display notification "Choose a sound output in Setup, then Sound and controller settings." with title "Mixxx started without sound"' >/dev/null 2>&1
    run
fi
