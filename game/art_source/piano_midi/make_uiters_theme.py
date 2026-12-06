#!/usr/bin/env python3
"""Writes uiters_theme.mid: "Chào UITers", a short melody composed for this project (piano step 8).

Eight bars of 4/4 in C major at 90 BPM (21 s). It opens on three rising notes, one for each letter of U-I-T (Sol - Đô - Mi);
the second half answers with the same three. Track 1 is the melody, track 2 the left hand. The run is deterministic.

    python game/art_source/piano_midi/make_uiters_theme.py
"""
from __future__ import annotations

from pathlib import Path

import mido

OUT = Path(__file__).resolve().parent / "uiters_theme.mid"
BPM = 90
TICKS = 480
BEATS = 32
# (beat, length in beats, MIDI pitch)
MELODY = [
    (0, 0.5, 67), (0.5, 0.5, 72), (1, 2, 76), (3, 0.5, 74), (3.5, 0.5, 72),
    (4, 1.5, 74), (5.5, 0.5, 71), (6, 2, 67),
    (8, 0.5, 69), (8.5, 0.5, 72), (9, 2, 76), (11, 0.5, 74), (11.5, 0.5, 72),
    (12, 1, 69), (13, 1, 72), (14, 2, 74),
    (16, 0.5, 67), (16.5, 0.5, 72), (17, 1.5, 76), (18.5, 0.5, 77), (19, 0.5, 76), (19.5, 0.5, 74),
    (20, 1, 76), (21, 1, 71), (22, 1, 72), (23, 1, 69),
    (24, 1, 69), (25, 0.5, 72), (25.5, 0.5, 69), (26, 1, 67), (27, 0.5, 71), (27.5, 0.5, 74),
    (28, 4, 72),
]
# One left-hand note a beat: C, G/B, Am, F-G, C, Em-Am, F-G, C.
LEFT = [
    48, 55, 64, 55, 47, 55, 62, 55, 45, 52, 60, 52, 53, 57, 43, 50,
    48, 55, 60, 55, 52, 55, 45, 52, 53, 57, 43, 50, 48, 55, 64, 60,
]


def track(name: str, notes: list[tuple[float, float, int]], velocity: int) -> mido.MidiTrack:
    events = []
    for beat, length, pitch in notes:
        events.append((int(beat * TICKS), 1, pitch))
        events.append((int((beat + length) * TICKS), 0, pitch))
    out = mido.MidiTrack([mido.MetaMessage("track_name", name=name, time=0)])
    last = 0
    for tick, on, pitch in sorted(events):  # at one tick a note ends before the next begins
        out.append(mido.Message("note_on" if on else "note_off", note=pitch, velocity=velocity if on else 0, time=tick - last))
        last = tick
    out.append(mido.MetaMessage("end_of_track", time=BEATS * TICKS - last))
    return out


def main() -> None:
    midi = mido.MidiFile(type=1, ticks_per_beat=TICKS)
    head = mido.MidiTrack([
        mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(BPM), time=0),
        mido.MetaMessage("time_signature", numerator=4, denominator=4, time=0),
        mido.MetaMessage("key_signature", key="C", time=0),
        mido.MetaMessage("end_of_track", time=BEATS * TICKS),
    ])
    midi.tracks.append(head)
    midi.tracks.append(track("Melody", MELODY, 84))
    midi.tracks.append(track("Left hand", [(beat, 1, pitch) for beat, pitch in enumerate(LEFT)], 56))
    midi.save(str(OUT))
    print(f"{OUT.name}: {len(MELODY) + len(LEFT)} notes, {BEATS * 60 / BPM:.1f} s")


if __name__ == "__main__":
    main()
