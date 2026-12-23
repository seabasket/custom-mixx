# Starts Mixxx on Windows. The installer copies this next to the app.
#
# With a skin like ours, Mixxx quits when it cannot open its sound output
# instead of asking for another one, and would do so again on every start. If
# that happens, start again without sound, so that another output can be chosen
# in Setup.
$settings = Join-Path $PSScriptRoot "settings"
$sound = Join-Path $settings "soundconfig.xml"
$log = Join-Path $settings "mixxx.log"
$exe = (Get-ChildItem (Join-Path $PSScriptRoot "app") -Recurse -Filter mixxx.exe | Select-Object -First 1).FullName

function Test-SoundFailed {
    (Test-Path $log) -and [bool](Select-String -LiteralPath $log -SimpleMatch "Error setting up sound devices" -Quiet)
}
function Set-NoSound {
    $silent = '<!DOCTYPE SoundManagerConfig><SoundManagerConfig api="Windows WASAPI" deck_count="4" force_network_clock="0" latency="5" samplerate="44100" sync_buffers="2"/>'
    [IO.File]::WriteAllText($sound, $silent)
}
function Start-Mixxx {
    # --developer is what lets Mixxx load a skin written in QML.
    Start-Process -Wait $exe "--developer --settings-path `"$settings`""
}

if (Test-SoundFailed) { Set-NoSound }
Start-Mixxx
if (Test-SoundFailed) {
    Set-NoSound
    Start-Mixxx
}
