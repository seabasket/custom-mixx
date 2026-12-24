# Installs or updates Dual Screen Mixxx on Windows. Safe to run again at any time.
#   -From DIR   install from a copy of the repository
#   -Start      open the app when done
# Everything goes into one folder of its own, so a normal Mixxx is not touched.
# No administrator rights are needed. Works in the PowerShell that Windows includes.
param(
    [string]$From = "",
    [switch]$Start
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$repository = "seabasket/custom-mixx"
$root = Join-Path $env:LOCALAPPDATA "DualScreenMixxx"
$app = Join-Path $root "app"
$settings = Join-Path $root "settings"
$work = Join-Path ([IO.Path]::GetTempPath()) ("dualscreen-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force $work | Out-Null

function Get-RunningMixxx {
    Get-Process -Name mixxx -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($app) }
}

# Adds a setting unless it is already there, so choices made in Mixxx stay.
function Add-Setting([string]$Path, [string]$Section, [string]$Key, [string]$Value) {
    $lines = @()
    if (Test-Path $Path) { $lines = @(Get-Content -LiteralPath $Path -Encoding UTF8) }
    $header = "[$Section]"
    $at = [Array]::IndexOf($lines, $header)
    if ($at -lt 0) {
        $lines += @("", $header, "$Key $Value")
    } else {
        for ($i = $at + 1; $i -lt $lines.Count -and -not $lines[$i].StartsWith("["); $i++) {
            if ($lines[$i].StartsWith("$Key ")) { return }
        }
        $rest = @()
        if ($at + 1 -lt $lines.Count) { $rest = $lines[($at + 1)..($lines.Count - 1)] }
        $lines = @($lines[0..$at]) + "$Key $Value" + $rest
    }
    # Without a byte order mark, which Mixxx would read as part of the first line.
    [IO.File]::WriteAllLines($Path, [string[]]$lines, (New-Object Text.UTF8Encoding $false))
}

function New-Shortcut([string]$Path, [string]$Target, [string]$Arguments, [string]$Icon) {
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($Path)
    $shortcut.TargetPath = $Target
    $shortcut.Arguments = $Arguments
    $shortcut.WorkingDirectory = $root
    $shortcut.IconLocation = "$Icon,0"
    # Minimised, because PowerShell shows a window for a moment.
    $shortcut.WindowStyle = 7
    $shortcut.Save()
}

try {
    if (-not $From) {
        Write-Host "Downloading the newest version..."
        $zip = Join-Path $work "repository.zip"
        try {
            Invoke-WebRequest -UseBasicParsing "https://codeload.github.com/$repository/zip/refs/heads/main" -OutFile $zip
        } catch {
            # A private repository needs GitHub's own sign-in.
            if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
                throw "Could not download it. If the repository is private, install GitHub CLI and run: gh auth login"
            }
            # cmd writes the download as it is. PowerShell would change its bytes.
            cmd /c "gh api repos/$repository/zipball/main > `"$zip`""
            if ($LASTEXITCODE -ne 0) { throw "GitHub refused the download. Run: gh auth login" }
        }
        $unpacked = Join-Path $work "repository"
        Expand-Archive -LiteralPath $zip -DestinationPath $unpacked
        $copy = (Get-ChildItem $unpacked -Directory | Select-Object -First 1).FullName
        # The new version installs itself, so its steps can differ from ours.
        $options = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", (Join-Path $copy "install.ps1"), "-From", $copy)
        if ($Start) { $options += "-Start" }
        & powershell @options
        if ($LASTEXITCODE -ne 0) { throw "The new version could not be installed." }
        return
    }

    for ($i = 0; $i -lt 30 -and (Get-RunningMixxx); $i++) {
        Write-Host "Waiting for Mixxx to close..."
        Start-Sleep 2
    }
    if (Get-RunningMixxx) { throw "Mixxx is still open. Close it and try again." }

    New-Item -ItemType Directory -Force $app, "$settings\skins", "$settings\controllers" | Out-Null

    # Mixxx itself, only when this version asks for a different one.
    $wanted = (Get-Content -Raw (Join-Path $From "mixxx-version.txt")).Trim()
    $versionFile = Join-Path $app "version.txt"
    $installed = ""
    if (Test-Path $versionFile) { $installed = (Get-Content -Raw $versionFile).Trim() }
    if ($installed -ne $wanted) {
        Write-Host "Downloading Mixxx $wanted. This happens once and can take a few minutes..."
        $snapshots = "https://downloads.mixxx.org/snapshots/main"
        $url = "$snapshots/mixxx-$wanted-win64.msi"
        $msi = Join-Path $work "mixxx.msi"
        try {
            Invoke-WebRequest -UseBasicParsing $url -OutFile $msi
        } catch {
            # Mixxx removes old builds. Take its newest one instead.
            $url = (Invoke-RestMethod -UseBasicParsing "$snapshots/manifest.json")."windows-win64".file_url
            Invoke-WebRequest -UseBasicParsing $url -OutFile $msi
        }
        $sum = Join-Path $work "mixxx.sha256"
        Invoke-WebRequest -UseBasicParsing "$url.sha256sum" -OutFile $sum
        $expected = ((Get-Content -Raw $sum).Trim() -split "\s+")[0]
        if ((Get-FileHash $msi -Algorithm SHA256).Hash -ne $expected) { throw "The Mixxx download is damaged. Try again." }

        # Unpacks the installer into our folder instead of installing it.
        $unpackedMixxx = Join-Path $app "new"
        if (Test-Path $unpackedMixxx) { Remove-Item -Recurse -Force $unpackedMixxx }
        $process = Start-Process msiexec -Wait -PassThru -ArgumentList "/a `"$msi`" /qn TARGETDIR=`"$unpackedMixxx`""
        if ($process.ExitCode -ne 0) { throw "Could not unpack Mixxx (msiexec error $($process.ExitCode))." }
        $current = Join-Path $app "mixxx"
        if (Test-Path $current) { Remove-Item -Recurse -Force $current }
        Move-Item $unpackedMixxx $current
        Set-Content -Path $versionFile -Value $wanted
    }
    $exe = (Get-ChildItem (Join-Path $app "mixxx") -Recurse -Filter mixxx.exe | Select-Object -First 1).FullName
    if (-not $exe) { throw "The Mixxx download has no program in it." }

    Write-Host "Installing the screens and controller mappings..."
    $skin = "$settings\skins\DualScreen"
    if (Test-Path $skin) { Remove-Item -Recurse -Force $skin }
    Copy-Item -Recurse (Join-Path $From "skin\DualScreen") $skin
    Remove-Item "$settings\controllers\DualScreen-*"
    Copy-Item (Join-Path $From "controllers\*") "$settings\controllers"
    Copy-Item (Join-Path $From "install.ps1"), (Join-Path $From "start.ps1") $root

    $config = "$settings\mixxx.cfg"
    Add-Setting $config "Config" "ResizableSkin" "DualScreen"
    Add-Setting $config "Config" "StartInFullscreen" "0"
    foreach ($device in "DDJ-FLX4", "DDJ-GRV6") {
        Add-Setting $config "Controller" $device "1"
        Add-Setting $config "ControllerPreset" $device "DualScreen-$device.midi.xml"
    }

    # Started by the Update button in Mixxx.
    Set-Content -Encoding ASCII -Path (Join-Path $root "update.cmd") -Value @'
@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" -Start
if errorlevel 1 (
    echo.
    echo Your current version still works.
    pause
)
'@

    $shell = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$root\start.ps1`""
    New-Shortcut (Join-Path ([Environment]::GetFolderPath("Programs")) "Dual Screen Mixxx.lnk") $shell $arguments $exe
    New-Shortcut (Join-Path ([Environment]::GetFolderPath("Desktop")) "Dual Screen Mixxx.lnk") $shell $arguments $exe

    $version = [regex]::Match((Get-Content -Raw "$skin\Version.js"), 'const version = "(.*?)"').Groups[1].Value
    Write-Host ""
    Write-Host "Version $version is installed. Open `"Dual Screen Mixxx`" from the desktop or the Start menu."
    if ($Start) { Start-Process $shell $arguments -WindowStyle Hidden }
} catch {
    Write-Host ""
    Write-Host "Not installed: $($_.Exception.Message)" -ForegroundColor Red
    # "exit" would close the window of someone who pasted the install command.
    if ($PSCommandPath) { exit 1 }
} finally {
    Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
}
