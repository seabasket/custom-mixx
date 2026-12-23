# Dual Screen Mixxx

[Mixxx](https://mixxx.org) on two screens for the Pioneer DJ DDJ-FLX4 and DDJ-GRV6, on Mac and Windows.
The left screen shows the left deck and the right screen shows the right deck. On the GRV6 the screens
follow the deck select buttons, and a strip at the bottom shows the deck that is hidden.

## Install

You need a Mac with an Apple chip, or a 64-bit Windows computer. A normal Mixxx on the same computer
is not touched.

**Mac**: open Terminal, paste this and press Return.

    curl -fsSL https://raw.githubusercontent.com/seabasket/custom-mixx/main/install.sh -o /tmp/install.sh && bash /tmp/install.sh --start

**Windows**: open PowerShell, paste this and press Enter.

    irm https://raw.githubusercontent.com/seabasket/custom-mixx/main/install.ps1 -OutFile "$env:TEMP\install.ps1"; powershell -ExecutionPolicy Bypass -File "$env:TEMP\install.ps1" -Start

After that, open "Dual Screen Mixxx" from Spotlight or the Start menu.

## First start

1. Plug in the controller before you start Mixxx. It is recognised by itself.
2. Mixxx asks for your music folder. Any folder will do if you only play from USB sticks.
3. Mixxx asks for a sound output. Choose your controller: it gets the main sound and the headphones. On a Mac,
   a connected FLX4 or GRV6 is chosen for you.
4. Rekordbox sticks are under **Browse**, then **Rekordbox**.

Mixxx uses the same output next time, and asks again if it is not connected. To change it, press **Setup**,
then **Sound and controller settings**.

With two displays, **Setup**, then **Fill both screens** puts one side on each.

## Beat matching

- The first beat of every bar is red.
- An orange frame surrounds the number, artwork, title and time of the master deck.
- The strip above each waveform shows the beats of the master deck. The number at its left end is the master: the
  playing deck that leads sync, or else the deck that has been playing longest.
- The small waveform below shows the deck that plays on the other screen. If both of its decks play, it shows the
  master of the two. It moves on the same time scale as the main waveform.

For tracks on a rekordbox stick, the red beats are the ones from rekordbox. For other tracks Mixxx does not know where
a bar starts, so the first beat of the track counts as one. If that is wrong, click a beat of the master in the
strip to make it the first of its bar. This lasts until you close Mixxx.

**BEAT SYNC** keeps a deck in time with the master until you press it again. The master's sync light goes on too, because
Mixxx only holds decks together when both have sync on. To make another deck the master, hold BEAT SYNC on the FLX4, or
press SHIFT + BEAT SYNC on the GRV6. While decks are synced, moving the tempo slider of one changes them all.

Load tracks from **Rekordbox**, not from the stick's folders. A track loaded from a folder comes without rekordbox's
beats, so sync has to wait until Mixxx has worked them out, and those can be off. Sync also needs **Quantize** to be on
to line up the beats, and matches only the tempo without it.

## Not tried on a real controller yet

If the platter moves the track too far or too little on the GRV6, change `jogStepsPerTurn` in
`controllers/DualScreen-DDJ-GRV6.js`. The number there comes from other projects.

## Update

The **Setup** panel says when there is a newer version. Press its update button. Mixxx closes, updates and opens again. Your library and
settings stay. Running the install command again does the same.

## For developers

- `skin/DualScreen`: the screens, written in QML. `WaveformDisplay.qml` and `Hotcue.qml` are copied from Mixxx.
- `controllers`: the button mappings. The FLX4 one is Mixxx's own with some faults fixed. The GRV6 one follows
  AlphaTheta's MIDI list and learned from Jörg Beyer's [mapping](https://github.com/mixxxdj/mixxx/pull/15801).
  Its XML file is written by `tools/make_grv6_mapping.py`.
- `tests`: `node tests/grv6-mapping.test.js` checks the GRV6 mapping without a controller.
  `node tests/bars.test.mjs` checks how the first beat of each bar is found.
- `start.sh` and `start.ps1`: start Mixxx, remember the sound output, and start again without one if it does
  not open. `SoundPanel.qml` then asks for another.
- `mixxx-version.txt`: the Mixxx build that the installers fetch from mixxx.org. Mixxx itself is not changed,
  except that on a Mac the private copy is signed again without Apple's sandbox so it can read this app's folder.

To release a change, raise the version in `skin/DualScreen/Version.js` and push to `main`.

Mixxx is licensed under the GPL, version 2 or later, and so is this.
