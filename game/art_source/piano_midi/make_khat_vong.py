#!/usr/bin/env python3
"""Writes khat_vong.mid: the chorus of "Khát Vọng 20" (UIT's 20th anniversary song) for the piano (docs/PIANO.md §2).

The melody and the chords were taken from the recording by machine (README.md says how); the left hand, the lower notes
of the chords and the closing D chord are an arrangement for this project. D major, 135 BPM, 69 beats (31 s). Beat 0 is the
first pickup of the chorus; a bar starts at beat 1. Track 1 is the melody, track 2 the left hand. The run is deterministic.

    python game/art_source/piano_midi/make_khat_vong.py
"""
from __future__ import annotations

from pathlib import Path

import mido

OUT = Path(__file__).resolve().parent / "khat_vong.mid"
BPM = 135
TICKS = 480
BEATS = 69
HALF = 32  # the chorus is the same 32 beats twice
A3, B3, CS4, D4, E4, FS4, G4, GS4, A4 = 57, 59, 61, 62, 64, 66, 67, 68, 69
# (beat, MIDI pitch); a note lasts until the next one.
MELODY = [
    (0, FS4), (1, FS4), (1.5, E4), (2, FS4), (3, FS4), (3.5, E4), (4, FS4), (5, FS4), (5.5, E4), (6, FS4), (6.5, E4),
    (7, FS4), (7.5, D4), (8, E4), (9, D4), (11, D4), (13, D4),
    (14.5, A3), (15, A3), (15.5, A3), (16, FS4), (17, FS4), (17.5, E4), (18, FS4), (19, FS4), (19.5, E4), (20, FS4),
    (21, FS4), (21.5, E4), (22, FS4), (22.5, E4), (23, FS4), (23.5, G4), (24, A4), (24.5, GS4), (25, A4),
    (27, A4),  # the singer holds it; a piano string dies away
]
LEAD_IN = (30.5, A4)  # into the second time
END = 65
# The choir's lower notes: (beat, MIDI pitch, length).
HARMONY = [(1, D4, 1), (5, D4, 1), (9, B3, 2), (17, D4, 1), (21, D4, 1), (25, CS4, 2), (25, E4, 2), (27, E4, 2)]
# One left-hand note a beat, four bars of two chords each: Bm, G, D, A (eight beats a chord, from beat 1).
LEFT = [47, 54, 59, 47] * 2 + [43, 50, 55, 47] * 2 + [50, 54, 57, 45] * 2 + [45, 52, 57, 45] * 2


def melody() -> list[tuple[float, float, int]]:
    line = MELODY + [LEAD_IN] + [(beat + HALF, pitch) for beat, pitch in MELODY] + [(END, FS4)]
    ends = [beat for beat, _pitch in line[1:]] + [BEATS]
    return [(beat, end - beat, pitch) for (beat, pitch), end in zip(line, ends)]


def harmony() -> list[tuple[float, float, int]]:
    notes = [(beat + shift, length, pitch) for shift in (0, HALF) for beat, pitch, length in HARMONY]
    return notes + [(END, BEATS - END, A3), (END, BEATS - END, D4)]


def left() -> list[tuple[float, float, int]]:
    notes = [(1 + shift + index, 1, pitch) for shift in (0, HALF) for index, pitch in enumerate(LEFT)]
    return notes + [(END, BEATS - END, 50)]


def track(name: str, *parts: tuple[int, list[tuple[float, float, int]]]) -> mido.MidiTrack:
    events = []
    for velocity, notes in parts:
        for beat, length, pitch in notes:
            events.append((int(beat * TICKS), 1, pitch, velocity))
            events.append((int((beat + length) * TICKS), 0, pitch, 0))
    out = mido.MidiTrack([mido.MetaMessage("track_name", name=name, time=0)])
    last = 0
    for tick, on, pitch, velocity in sorted(events):  # at one tick a note ends before the next begins
        out.append(mido.Message("note_on" if on else "note_off", note=pitch, velocity=velocity, time=tick - last))
        last = tick
    out.append(mido.MetaMessage("end_of_track", time=BEATS * TICKS - last))
    return out


def main() -> None:
    midi = mido.MidiFile(type=1, ticks_per_beat=TICKS)
    midi.tracks.append(mido.MidiTrack([
        mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(BPM), time=0),
        mido.MetaMessage("time_signature", numerator=4, denominator=4, time=0),
        mido.MetaMessage("key_signature", key="D", time=0),
        mido.MetaMessage("end_of_track", time=BEATS * TICKS),
    ]))
    midi.tracks.append(track("Melody", (88, melody()), (60, harmony())))
    midi.tracks.append(track("Left hand", (54, left())))
    midi.save(str(OUT))
    print(f"{OUT.name}: {len(melody()) + len(harmony()) + len(left())} notes, {BEATS * 60 / BPM:.1f} s")


if __name__ == "__main__":
    main()
