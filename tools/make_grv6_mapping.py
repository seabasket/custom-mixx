#!/usr/bin/env python3
"""Writes controllers/DualScreen-DDJ-GRV6.midi.xml. Run it after changing a code here.

The codes come from AlphaTheta's "DDJ-GRV6 MIDI Message List E1", checked against
other GRV6 projects. Anything that needs logic is in DualScreen-DDJ-GRV6.js.
"""
from pathlib import Path

inputs = []
outputs = []


def control(description, group, key, status, number, *options):
    tags = "".join(f"<{option}/>" for option in options or ("normal",))
    inputs.append(f"""            <control>
                <description>{description}</description>
                <group>{group}</group>
                <key>{key}</key>
                <status>0x{status:02X}</status>
                <midino>0x{number:02X}</midino>
                <options>{tags}</options>
            </control>""")


def fine(description, group, key, status, number):
    """A knob or fader with a coarse byte and, 0x20 higher, a fine one."""
    control(description, group, key, status, number, "fourteen-bit-msb")
    control(f"{description}, fine", group, key, status, number + 0x20, "fourteen-bit-lsb")


def light(group, key, status, number):
    outputs.append(f"""            <output>
                <group>{group}</group>
                <key>{key}</key>
                <status>0x{status:02X}</status>
                <midino>0x{number:02X}</midino>
                <on>0x7F</on>
                <off>0x00</off>
                <minimum>0.5</minimum>
                <maximum>2</maximum>
            </output>""")


# Name, control, note, and the control that drives the light.
BUTTONS = [
    ("Play/pause", "play", 0x0B, "play_indicator"),
    ("Cue", "cue_default", 0x0C, "cue_indicator"),
    ("Shift + cue: to track start", "start_stop", 0x48, None),
    ("Shift + play: reverse while held", "reverseroll", 0x47, None),
    ("Headphone cue", "pfl", 0x54, "pfl"),
    ("Loop in", "loop_in", 0x10, "loop_enabled"),
    ("Loop in, held: 4 beat loop", "beatloop_4_activate", 0x14, None),
    ("Loop out", "loop_out", 0x11, "loop_enabled"),
    ("Reloop/exit", "reloop_toggle", 0x4D, None),
    ("Shift + reloop/exit", "reloop_andstop", 0x50, None),
    ("Loop call left: halve loop", "loop_halve", 0x51, None),
    ("Loop call right: double loop", "loop_double", 0x53, None),
    ("Slip", "slip_enabled", 0x40, "slip_enabled"),
    ("Quantize", "quantize", 0x35, "quantize"),
    ("Master tempo", "keylock", 0x1A, "keylock"),
    ("Shift + beat sync: sync leader", "sync_leader", 0x5C, "sync_leader"),
    ("Key sync", "sync_key", 0x65, None),
]
SHIFT_LOAD = [0x58, 0x59, 0x60, 0x61]

for deck in range(1, 5):
    channel = f"[Channel{deck}]"
    notes, knobs = 0x8F + deck, 0xAF + deck
    for name, key, note, lit_by in BUTTONS:
        control(f"Deck {deck}: {name}", channel, key, notes, note)
        if lit_by:
            light(channel, lit_by, notes, note)
    # The BEAT SYNC button itself is in the script.
    light(channel, "sync_enabled", notes, 0x58)
    equalizer = f"[EqualizerRack1_{channel}_Effect1]"
    fine(f"Deck {deck}: Trim", channel, "pregain", knobs, 0x04)
    fine(f"Deck {deck}: High", equalizer, "parameter3", knobs, 0x07)
    fine(f"Deck {deck}: Mid", equalizer, "parameter2", knobs, 0x0B)
    fine(f"Deck {deck}: Low", equalizer, "parameter1", knobs, 0x0F)
    fine(f"Deck {deck}: Fader", channel, "volume", knobs, 0x13)
    fine(f"Deck {deck}: Filter", f"[QuickEffectRack1_{channel}]", "super1", 0xB6, 0x16 + deck)
    control(f"Deck {deck}: Load", channel, "LoadSelectedTrack", 0x96, 0x45 + deck)
    light(channel, "track_loaded", 0x9F, deck - 1)

fine("Crossfader", "[Master]", "crossfader", 0xB6, 0x1F)
control("Browse turn", "[Library]", "MoveVertical", 0xB6, 0x40, "selectknob")
control("Shift + browse turn: by page", "[Library]", "ScrollVertical", 0xB6, 0x64, "selectknob")
control("Browse press", "[Library]", "GoToItem", 0x96, 0x41)
control("Back", "[Library]", "MoveFocusBackward", 0x96, 0x65)

document = f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Written by tools/make_grv6_mapping.py. Change that file, not this one. -->
<MixxxControllerPreset schemaVersion="1" mixxxVersion="2.6">
    <info>
        <name>DualScreen DDJ-GRV6</name>
        <author>Dual Screen Mixxx</author>
        <description>DDJ-GRV6 mapping for the DualScreen skin</description>
    </info>
    <controller id="DDJ-GRV6">
        <scriptfiles>
            <file filename="DualScreen-common.js"/>
            <file functionprefix="DualScreenGRV6" filename="DualScreen-DDJ-GRV6.js"/>
        </scriptfiles>
        <controls>
{chr(10).join(inputs)}
        </controls>
        <outputs>
{chr(10).join(outputs)}
        </outputs>
    </controller>
</MixxxControllerPreset>
"""
target = Path(__file__).parent.parent / "controllers" / "DualScreen-DDJ-GRV6.midi.xml"
target.write_text(document, encoding="utf-8")
print(f"{target.name}: {len(inputs)} controls, {len(outputs)} lights")
