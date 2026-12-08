#!/usr/bin/env python3
"""Writes the MIDI files of the Piano Collection (docs/PIANO.md §2): the tunes this project transcribed itself (scores/*.txt)
and the passages cut from public-domain Mutopia files (mutopia/*.mid, CUTS). Track 1 is the melody, track 2 the backing;
the tempo never changes and every note is on the grid. The run is deterministic.

    python game/art_source/piano_midi/make_collection.py            # rewrite every file
    python game/art_source/piano_midi/make_collection.py --check    # fail if a file on disk is stale

A score is text ("#" starts a comment):

    bpm 100            quarter notes a minute
    bar 3              quarter notes a bar; every bar must add up, a pickup is a bar that starts with rests
    lh waltz           the pattern that plays the chords: block, oompah, waltz, offbeat, alberti, arp, fifth or triplet
    transpose 5        semitones, optional
    play a a b^12      the sections in order, ^n moves one by semitones; without it every section once
    [a]
    melody: C5q D5e. E5s | F5h_q          pitches and lengths: w h q e s = 4 2 1 1/2 1/4 beats, "." half as much again,
                                          d t x = 2/3 1/3 1/6 (a triplet), "_" adds two lengths, "-" is a rest, "," a chord
    melody2: ...                          more notes of the right hand
    left: ... / left2: ... / left3: ...   notes of the left hand
    chords: F | C7:2 F:1 | - | %          a chord a bar, or chord:beats; C5 has no third, "-" is silence, "%" the bar before
"""
from __future__ import annotations

import argparse
import io
import re
import sys
from fractions import Fraction
from pathlib import Path

import mido

HERE = Path(__file__).resolve().parent
TICKS = 480
MELODY, INNER, LEFT, OFFBEAT = 88, 58, 54, 46  # velocities: the same balance in every song
SEMITONES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
BEATS = {"w": Fraction(4), "h": Fraction(2), "q": Fraction(1), "e": Fraction(1, 2), "s": Fraction(1, 4),
         "d": Fraction(2, 3), "t": Fraction(1, 3), "x": Fraction(1, 6)}
CHORDS = {"": (4, 7, 7), "m": (3, 7, 7), "7": (4, 7, 10), "m7": (3, 7, 10), "5": (7, 7, 12)}  # the notes over the root
LOWEST_ROOT = 41  # F2: roots are F2..E3
# Passages of Mutopia files: file, first and last beat, what beat the first one becomes, beats a minute, semitones.
CUTS = {
    "turkish_march": ("KV331_3_RondoAllaTurca.mid", 0, 64, 0, 112, 0),
    "silent_night": ("stille_nacht.mid", 0, 36, 0, 60, 0),
    "beethoven_fifth": ("beethoven_fifth_op67.mid", 0, 116, 0, 166, 0),
    "mountain_king": ("Dans_l_antre_du_roi_de_la_montagne.mid", 100, 196, 0, 138, 0),
    "the_entertainer": ("entertainer.mid", Fraction(15, 2), Fraction(79, 2), Fraction(1, 2), 62, 0),
}
GRACE = Fraction(3, 16)  # a shorter note of a Mutopia file is an ornament: left out
Note = tuple  # (beat, length, pitch, velocity)


def pitch(name: str) -> int:
    letter, accidental, octave = re.fullmatch(r"([A-G])([#b]?)(\d)", name).groups()
    return SEMITONES[letter] + {"#": 1, "b": -1, "": 0}[accidental] + 12 * (int(octave) + 1)


def length(text: str) -> Fraction:
    total = Fraction(0)
    for part in text.split("_"):
        total += BEATS[part[0]] * (Fraction(3, 2) if part.endswith(".") else 1)
    return total


def voice(text: str, bar: int, where: str) -> list[list[tuple[Fraction, Fraction, list[int]]]]:
    """The bars of a line: (beat in the bar, length, pitches) of each of its notes."""
    bars = []
    for number, part in enumerate(text.split("|"), 1):
        at, notes = Fraction(0), []
        for token in part.split():
            match = re.fullmatch(r"(-|[A-G][#b]?\d(?:,[A-G][#b]?\d)*)((?:[whqesdtx]\.?_?)+)", token)
            if match is None:
                raise ValueError(f"{where}, bar {number}: {token}")
            beats = length(match.group(2))
            if match.group(1) != "-":
                notes.append((at, beats, [pitch(name) for name in match.group(1).split(",")]))
            at += beats
        if at != bar:
            raise ValueError(f"{where}, bar {number}: {at} beats instead of {bar}")
        bars.append(notes)
    return bars


def accompany(text: str, bar: int, pattern: str, where: str) -> list[list[tuple[Fraction, Fraction, int, int]]]:
    """The bars of a chord line, played in `pattern`: (beat in the bar, length, pitch, velocity)."""
    half, bars, names = Fraction(1, 2), [], ["-"]
    for part in text.split("|"):
        names = names if part.split() == ["%"] else part.split()
        at, notes = Fraction(0), []
        for name in names:
            name, _, beats = name.partition(":")
            span = Fraction(beats) if beats else bar - at
            if name != "-":
                letter, kind = re.fullmatch(r"([A-G][#b]?)(.*)", name).groups()
                root = LOWEST_ROOT + (pitch(letter + "4") - LOWEST_ROOT) % 12
                low, mid, high = (root + step for step in CHORDS[kind])
                if pattern == "block":
                    notes += [(at, span, note, LEFT) for note in sorted({root, low, mid, high})]
                elif pattern in ("oompah", "waltz"):
                    for step in range(int(span)):
                        strong = (at + step) % (3 if pattern == "waltz" else 2) == 0 or step == 0
                        notes += [(at + step, Fraction(1), note, LEFT if strong else OFFBEAT)
                                  for note in ([root] if strong else sorted({low, high}))]
                elif pattern == "offbeat":
                    notes += [(at + step + half, half, note, OFFBEAT) for step in range(int(span)) for note in (root, high)]
                elif pattern == "triplet":  # a nocturne's left hand: the bass, then the chord twice
                    for step in range(int(span)):
                        for index, chord in enumerate(([root], [low, high], [low, high])):
                            lift = 12 if index else 0
                            notes += [(at + step + Fraction(index, 3), Fraction(1, 3), note + lift, OFFBEAT if index else LEFT) for note in sorted(set(chord))]
                else:
                    wide = (root, mid, low + 12, mid) if low + 12 <= 60 else (root, low, mid, low)
                    figure = {"alberti": (root, high, low, high), "arp": wide, "fifth": (root, mid, root + 12, mid)}[pattern]
                    for step in range(int(span * 2)):
                        notes.append((at + step * half, half, figure[step % len(figure)], LEFT if step % 2 == 0 else OFFBEAT))
            at += span
        if at != bar:
            raise ValueError(f"{where}: the chords of a bar last {at} beats instead of {bar}")
        bars.append(notes)
    return bars


def read_score(path: Path) -> tuple[dict[str, str], dict[str, dict[str, str]]]:
    head: dict[str, str] = {}
    sections: dict[str, dict[str, str]] = {}
    lines: dict[str, str] | None = None
    key = ""
    for raw in path.read_text(encoding="utf-8").splitlines():
        text = re.sub(r"(^|\s)# .*", "", raw).strip()
        if not text:
            continue
        section = re.fullmatch(r"\[(\w+)\]", text)
        named = re.match(r"(\w+):\s*(.*)", text)
        if section:
            lines = sections.setdefault(section.group(1), {})
        elif lines is None:
            name, _, value = text.partition(" ")
            head[name] = value.strip()
        elif named and not re.match(r"[A-G][#b]?(m|7|5|m7)?:", text):
            key = named.group(1)
            lines[key] = named.group(2)
        else:
            lines[key] += " " + text
    return head, sections


def score_notes(path: Path) -> tuple[list[Note], list[Note], Fraction, int, int]:
    """(melody, backing, beats, beats a minute, beats a bar) of a score."""
    head, sections = read_score(path)
    bar, start = int(head["bar"]), Fraction(0)
    right: list[Note] = []
    left: list[Note] = []
    for word in head["play"].split() if "play" in head else sections:
        name, _, lift = word.partition("^")
        shift = int(head.get("transpose", 0)) + int(lift or 0)
        lines = sections[name]
        count = len(lines["melody"].split("|"))
        for key, text in lines.items():
            where = f"{path.name} [{name}] {key}"
            if key == "chords":
                bars = accompany(text, bar, head["lh"], where)
                tail = int(head.get("transpose", 0))
                rows = [[(at, beats, note + tail, velocity) for at, beats, note, velocity in notes] for notes in bars]
            else:
                hand = MELODY if key == "melody" else INNER if key.startswith("melody") else LEFT
                move = shift if key.startswith("melody") else int(head.get("transpose", 0))
                rows = [[(at, beats, note + move, hand) for at, beats, chord in notes for note in chord] for notes in voice(text, bar, where)]
            if len(rows) != count:
                raise ValueError(f"{where}: {len(rows)} bars, the melody has {count}")
            target = right if key.startswith("melody") else left
            for index, notes in enumerate(rows):
                target += [(start + index * bar + at, *rest) for at, *rest in notes]
        start += count * bar
    return right, left, start, int(head["bpm"]), bar


def cut_notes(name: str) -> tuple[list[Note], list[Note], Fraction, int, int]:
    file, first, last, to, bpm, shift = CUTS[name]
    midi = mido.MidiFile(str(HERE / "mutopia" / file))
    hands = []
    for track in midi.tracks[1:3]:
        notes, sounding, tick = [], {}, 0
        for message in track:
            tick += message.time
            if message.type not in ("note_on", "note_off"):
                continue
            if message.note in sounding:
                begin = sounding.pop(message.note)
                beats = Fraction(tick - begin, midi.ticks_per_beat)
                if beats >= GRACE and first <= Fraction(begin, midi.ticks_per_beat) < last:
                    at = Fraction(round(Fraction(begin, midi.ticks_per_beat) * 24), 24)
                    ends = min(at + Fraction(max(round(beats * 24), 3), 24), Fraction(last))
                    notes.append((at - first + to, ends - at, message.note + shift))
            if message.type == "note_on" and message.velocity > 0:
                sounding[message.note] = tick
        hands.append(notes)
    tops: dict[Fraction, int] = {}
    for at, _beats, note in hands[0]:
        tops[at] = max(tops.get(at, 0), note)
    right = [(at, beats, note, MELODY if note == tops[at] else OFFBEAT) for at, beats, note in hands[0]]
    return right, [(at, beats, note, OFFBEAT) for at, beats, note in hands[1]], Fraction(last) - first + to, bpm, 4


def one_note_a_key(right: list[Note], left: list[Note]) -> tuple[list[Note], list[Note]]:
    """No key twice at once: the melody's note stays, and a key that is struck again ends its note."""
    hands, taken = [], set()
    for notes in (right, left):
        kept = {}
        for at, beats, note, velocity in sorted(notes, key=lambda entry: (entry[0], -entry[3])):
            if (at, note) not in taken:
                taken.add((at, note))
                kept[(at, note)] = (beats, velocity)
        hand = []
        for (at, note), (beats, velocity) in kept.items():
            again = min((other for other, key in kept if key == note and other > at), default=at + beats)
            hand.append((at, min(beats, again - at), note, velocity))
        hands.append(sorted(hand))
    return hands[0], hands[1]


def track(name: str, notes: list[Note], beats: Fraction) -> mido.MidiTrack:
    events = []
    for at, length_beats, note, velocity in notes:
        events.append((int(at * TICKS), 1, note, velocity))
        events.append((int((at + length_beats) * TICKS), 0, note, 0))
    out = mido.MidiTrack([mido.MetaMessage("track_name", name=name, time=0)])
    last = 0
    for tick, on, note, velocity in sorted(events):  # at one tick a note ends before the next begins
        out.append(mido.Message("note_on" if on else "note_off", note=note, velocity=velocity, time=tick - last))
        last = tick
    out.append(mido.MetaMessage("end_of_track", time=max(int(beats * TICKS) - last, 0)))
    return out


def build(name: str) -> mido.MidiFile:
    right, left, beats, bpm, bar = cut_notes(name) if name in CUTS else score_notes(HERE / "scores" / f"{name}.txt")
    right, left = one_note_a_key(right, left)
    midi = mido.MidiFile(type=1, ticks_per_beat=TICKS)
    midi.tracks.append(mido.MidiTrack([
        mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(bpm), time=0),
        mido.MetaMessage("time_signature", numerator=bar, denominator=4, time=0),
        mido.MetaMessage("end_of_track", time=int(beats * TICKS)),
    ]))
    midi.tracks.append(track("Melody", right, beats))
    midi.tracks.append(track("Left hand", left, beats))
    return midi


def to_bytes(midi: mido.MidiFile) -> bytes:
    data = io.BytesIO()
    midi.save(file=data)
    return data.getvalue()


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail if a file on disk differs from a fresh build")
    args = parser.parse_args(argv)
    names = sorted([path.stem for path in (HERE / "scores").glob("*.txt")] + list(CUTS))
    stale = []
    for name in names:
        midi = build(name)
        path = HERE / f"{name}.mid"
        if args.check:
            if not path.exists() or path.read_bytes() != to_bytes(midi):
                stale.append(path.name)
        else:
            path.write_bytes(to_bytes(midi))
            print(f"{path.name}: {midi.length:.1f} s")
    if stale:
        print("Stale (run make_collection.py): " + ", ".join(stale), file=sys.stderr)
        return 1
    if args.check:
        print(f"Collection up to date: {len(names)} files")
    return 0


if __name__ == "__main__":
    sys.exit(main())
