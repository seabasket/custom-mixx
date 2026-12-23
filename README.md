# Dual Screen Mixxx

[Mixxx](https://mixxx.org) on two screens for the Pioneer DJ DDJ-FLX4 and DDJ-GRV6, on Mac and Windows.
The left screen shows the left deck and the right screen shows the right deck. On the GRV6 the screens
follow the deck select buttons, and a strip at the bottom shows the deck that is hidden.

## Install

You need a Mac with an Apple chip, or a 64-bit Windows computer. A normal Mixxx on the same computer
is not touched.

While this repository is private, you also need an account that can see it. Install
[GitHub CLI](https://cli.github.com), open Terminal or PowerShell and run `gh auth login` once.

**Mac**, in Terminal:

    gh api repos/seabasket/custom-mixx/contents/install.sh -H "Accept: application/vnd.github.raw" > /tmp/install.sh && bash /tmp/install.sh --start

**Windows**, in PowerShell:

    gh api repos/seabasket/custom-mixx/contents/install.ps1 -H "Accept: application/vnd.github.raw" > "$env:TEMP\install.ps1"; powershell -ExecutionPolicy Bypass -File "$env:TEMP\install.ps1" -Start

After that, open "Dual Screen Mixxx" from Spotlight or the Start menu.

## First start

1. Mixxx asks for your music folder. Any folder will do if you only play from USB sticks.
2. Press **Setup**, then **Sound and controller settings**, then **Sound Hardware**. Choose your controller
   for Main (channels 1-2) and Headphones (channels 3-4).
3. Plug in the controller before you start Mixxx. It is recognised by itself.
4. Rekordbox sticks are under **Browse**, then **Rekordbox**.

With two displays, **Setup**, then **Fill both screens** puts one side on each.

## Not tried on a real controller yet

If the platter moves the track too far or too little on the GRV6, change `jogStepsPerTurn` in
`controllers/DualScreen-DDJ-GRV6.js`. The number there comes from other projects.

## Update

Press **Setup**, then the update button. Mixxx closes, updates and opens again. Your library and
settings stay. Running the install command again does the same.

While the repository is private, Mixxx cannot see on its own whether there is a newer version. The
button then says "Try the update anyway".

## For developers

- `skin/DualScreen`: the screens, written in QML. `WaveformDisplay.qml` and `Hotcue.qml` are copied from Mixxx.
- `controllers`: the button mappings. The FLX4 one is Mixxx's own with some faults fixed. The GRV6 one follows
  AlphaTheta's MIDI list and learned from Jörg Beyer's [mapping](https://github.com/mixxxdj/mixxx/pull/15801).
  Its XML file is written by `tools/make_grv6_mapping.py`.
- `tests`: `node tests/grv6-mapping.test.js` checks the GRV6 mapping without a controller.
- `mixxx-version.txt`: the Mixxx build that the installers fetch from mixxx.org. Mixxx itself is not changed,
  except that on a Mac the private copy is signed again without Apple's sandbox so it can read this app's folder.

To release a change, raise the version in `skin/DualScreen/Version.js` and push to `main`.

Mixxx is licensed under the GPL, version 2 or later, and so is this.
