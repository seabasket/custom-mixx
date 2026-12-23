# Starts Mixxx on Windows. The installer copies this next to the app.
#
# The DualScreen skin asks for a sound output when Mixxx has none. This script
# gets it that far:
#   - With a skin like ours, Mixxx quits when its sound output does not open,
#     and would do so again on every start. So start it again without one.
#   - Mixxx forgets an output that is not connected. So keep the last choice,
#     for when it is back.
$settings = Join-Path $PSScriptRoot "settings"
$sound = Join-Path $settings "soundconfig.xml"
$lastChoice = Join-Path $settings "soundconfig-last-choice.xml"
$log = Join-Path $settings "mixxx.log"
$exe = (Get-ChildItem (Join-Path $PSScriptRoot "app") -Recurse -Filter mixxx.exe | Select-Object -First 1).FullName

function Test-SoundFailed {
    (Test-Path $log) -and [bool](Select-String -LiteralPath $log -SimpleMatch "Error setting up sound devices" -Quiet)
}
function Reset-Sound {
    Remove-Item $lastChoice -ErrorAction SilentlyContinue
    $none = '<!DOCTYPE SoundManagerConfig><SoundManagerConfig api="Windows WASAPI" deck_count="4" force_network_clock="0" latency="5" samplerate="44100" sync_buffers="2"/>'
    [IO.File]::WriteAllText($sound, $none)
}
# Lets the skin read the beat numbers on a rekordbox stick.
$env:QML_XHR_ALLOW_FILE_READ = "1"

function Start-Mixxx {
    # --developer is what lets Mixxx load a skin written in QML.
    Start-Process -Wait $exe "--developer --settings-path `"$settings`""
}

# On the first start there is nothing to use yet, so Mixxx asks.
if ((Test-SoundFailed) -or -not (Test-Path $sound)) {
    Reset-Sound
} elseif (Select-String -LiteralPath $sound -SimpleMatch 'type="Master"' -Quiet) {
    Copy-Item $sound $lastChoice
} elseif (Test-Path $lastChoice) {
    Copy-Item $lastChoice $sound
}
Start-Mixxx
if (Test-SoundFailed) {
    Reset-Sound
    Start-Mixxx
}
