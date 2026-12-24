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
4. Plug in your USB sticks. **Browse** opens the stick of that side's player. See below.

Mixxx uses the same output next time, and asks again if it is not connected. To change it, press **Setup**,
then **Sound and controller settings**.

With two displays, **Setup**, then **Fill both screens** puts one side on each.

## USB sticks, the knob and the 1 or 2 switch

Each screen has a column on its right with a **1 or 2** switch, a knob and **Back**. They stand in for the browse knob,
BACK and USB select of a CDJ until the unit has real ones.

- **Sticks**: the first stick found belongs to player 1 and the next to player 2. A computer cannot tell which USB port a
  stick is in, so with both plugged in at the start, they go in the order of their names. A stick keeps its player until
  it is taken out. rekordbox and Serato sticks are found. The name of the stick shows under the switch.
- **The switch** picks whose stick this screen browses. The left screen starts on 1 and the right one on 2. Flipping it
  opens that stick at once, so two DJs can play back to back from their own sticks, and either can load from the other's.
- **The knob**: drag around it to turn it, and click it to push it. Turning moves through the list, pushing opens a
  playlist or folder or loads the track into the deck on this screen. **Back** goes up. A mouse wheel turns it too, and
  touching a row works as well: the first touch picks it, the second opens or loads it.
- **Browse** opens this screen's stick. At its top are **All tracks** and the stick's playlists, read straight from the
  stick. Above that are both sticks and **Mixxx library**, Mixxx's own tracks, playlists, crates and its Rekordbox view.
- A deck that is playing does not load a track, so a slip on the knob cannot stop the music.

- **Order**: above the songs, touch Title, Artist, Genre, BPM, Key or Time to put them in that order. Touch it again to
  turn the order around, and once more to go back to the playlist's own order.
- **Serato crates** show like playlists. A crate with other crates in it lists those first, then its own songs.
- **Folders** at the top of a stick shows its folders and files, also music that rekordbox never analyzed.

## rekordbox's analysis

A track from a rekordbox stick plays with rekordbox's beat grid, tempo, key, hot cues and memory cues, however it was
loaded. Mixxx analyses every new track itself and a skin cannot set a grid, so the screens adjust Mixxx's grid with its
own controls until it matches rekordbox's, within 2.5 milliseconds. That takes a moment after loading, while Mixxx
finishes its analysis. MP3s are moved by the same few milliseconds as Mixxx's own rekordbox import moves them.

When a track has no rekordbox analysis, such as a file rekordbox never saw, it keeps Mixxx's analysis, and a small
orange warning under its title says **RB analysis not found, Mixxx analyzed**. rekordbox grids whose tempo changes
within the track cannot be copied that way, and say **RB grid changes tempo, Mixxx analyzed**. The waveforms are always
Mixxx's.

## Memory cues and loops

rekordbox's memory cues show as red triangles on the waveform and the whole-track view, and its memory loops as orange
bands. With the deck stopped, touch one in the whole-track view to call it, as CALL does on a CDJ: the track goes there
and it becomes the cue point, and a loop starts looping. Mixxx itself puts memory cues on free pads, so they are
taken off the pads again. The pads only have rekordbox's hot cues, as on a CDJ.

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

Sync needs **Quantize** to be on to line up the beats, and matches only the tempo without it.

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
  `node tests/bars.test.mjs` checks how the first beat of each bar is found. `node tests/stick.test.mjs` checks reading
  the tracks, playlists and cues of rekordbox and Serato sticks.
- `RekordboxGrid.mjs` and `SeratoLibrary.mjs` read the sticks, in `rekordboxWorker.mjs` so the screens do not wait.
  `Sticks.qml` finds them (with `CrateList.qml` for the Serato crates), `TrackOrder.mjs` puts songs in order, `PlayerBrowser.qml` and `BrowseColumn.qml` browse them, `RekordboxBeats.qml` (with
  `GridMatch.js` and `Mp3Delay.mjs`) gives tracks rekordbox's grid and key, and `RekordboxCues.qml` handles memory cues
  and the pads.
- `start.sh` and `start.ps1`: start Mixxx, remember the sound output, and start again without one if it does
  not open. `SoundPanel.qml` then asks for another.
- `mixxx-version.txt`: the Mixxx build that the installers fetch from mixxx.org. Mixxx itself is not changed,
  except that on a Mac the private copy is signed again without Apple's sandbox so it can read this app's folder.

To release a change, raise the version in `skin/DualScreen/Version.js` and push to `main`.

Mixxx is licensed under the GPL, version 2 or later, and so is this.
