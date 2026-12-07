#!/usr/bin/env python3
"""MIDI -> piano beatmaps (G7, PD-051).

Reads game/art_source/piano_midi/songs.json and writes one JSON chart per song to
game/data/minigames/piano/songs/<song_id>.json: 7 lanes, three difficulties. The run is
deterministic: the same MIDI and config always give the same bytes.

    python tools/midi_to_beatmap.py            # rebuild every chart
    python tools/midi_to_beatmap.py --check    # fail if a chart on disk is stale

How a chart is made
  * The melody is the top voice of the song's melody tracks: at each onset the highest note.
    Every other note (lower chord tones, the other tracks, an optional ostinato) is backing.
  * A difficulty keeps the melody onsets that are at least `min_gap_ms` apart, strong beats
    first; the melody notes it drops move to the backing, so the tune always sounds whole.
  * A lane follows the pitch: low notes left, high notes right, and two different pitches in
    a row never share a lane when the neighbour lane is free.
  * "hard" adds chords: on a beat where the backing has a lower note at the same instant, that
    note becomes a second key three lanes away (and leaves the backing).

A song with a "hand_chart" (a JSON file next to the MIDI) is arranged by hand instead: the file lists the
phrases and, per difficulty, every note the player hits as [beat, lane, midi] (beats count quarter notes from the
start of the MIDI, so 13.5 is an eighth note). Each such note must be a note of the MIDI or of the file's "added"
notes (heard at every difficulty); the backing is every other note, so all difficulties sound the same. Such a chart
also carries "beat_ms" and "phrases". So does a generated chart whose song has "phrase_beats": a phrase every so many
beats from the start (a last one shorter than half, or one "easy" has no note in, joins its neighbour).

Chart format 1 (times are integer milliseconds from the start of the music):
  notes   [t_ms, lane 0..6, midi]   what the player hits
  backing [t_ms, midi, velocity]    what the game plays by itself
  credit                            where the song is from, one short line for the player
  lengths [t_ms, midi, length_ms]   how long each note sounds (only with "note_lengths"; otherwise it rings out)
  phrases [[start_ms, end_ms], ...] the song's phrases, in order (only with "hand_chart" or "phrase_beats")
  beat_ms                           the length of a beat at the start (only with phrases)
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import mido

ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIR = ROOT / "game" / "art_source" / "piano_midi"
OUT_DIR = ROOT / "game" / "data" / "minigames" / "piano" / "songs"
LANES = 7
FORMAT = 1
# Difficulty id -> the shortest time between two notes the player must hit.
DIFFICULTIES = {"easy": 480, "normal": 240, "hard": 110}
DEFAULT_TEMPO = 500000  # microseconds per beat, the MIDI default
# "hard" also plays a second key on the beat where the backing has a lower note at the same instant.
DOUBLES_ON = "hard"
DOUBLE_GAP_MS = 400
DOUBLE_LANE_STEP = 3
SHORTEST_MS = 100  # a note sounds at least this long


def tempo_map(midi: mido.MidiFile) -> list[tuple[int, int]]:
    """(tick, tempo) changes of the whole file, in tick order."""
    changes: dict[int, int] = {}
    for track in midi.tracks:
        tick = 0
        for message in track:
            tick += message.time
            if message.type == "set_tempo":
                changes[tick] = message.tempo
    return sorted(changes.items())


def tick_to_us(tick: int, tempos: list[tuple[int, int]], ticks_per_beat: int) -> int:
    """Microseconds at `tick`, by integer arithmetic over the tempo changes."""
    total = 0
    last_tick = 0
    tempo = DEFAULT_TEMPO
    for change_tick, change_tempo in tempos:
        if change_tick >= tick:
            break
        total += (change_tick - last_tick) * tempo
        last_tick = change_tick
        tempo = change_tempo
    total += (tick - last_tick) * tempo
    return total // ticks_per_beat


def track_notes(track: mido.MidiTrack) -> list[tuple[int, int, int]]:
    """(tick, midi, velocity) of every note-on of a track."""
    notes = []
    tick = 0
    for message in track:
        tick += message.time
        if message.type == "note_on" and message.velocity > 0:
            notes.append((tick, message.note, message.velocity))
    return notes


def note_lengths(tracks: list[mido.MidiTrack], to_ms) -> list[list[int]]:
    """[t_ms, midi, length_ms] of every note of `tracks`; the longest of the ones that start together on one key."""
    longest: dict[tuple[int, int], int] = {}
    for track in tracks:
        tick = 0
        sounding: dict[tuple[int, int], int] = {}
        for message in track:
            tick += message.time
            if message.type not in ("note_on", "note_off"):
                continue
            key = (message.channel, message.note)
            if key in sounding:
                start = to_ms(sounding.pop(key))
                at = (start, message.note)
                longest[at] = max(longest.get(at, SHORTEST_MS), to_ms(tick) - start)
            if message.type == "note_on" and message.velocity > 0:
                sounding[key] = tick
    return [[t, note, length] for (t, note), length in sorted(longest.items())]


def beat_rank(tick: int, ticks_per_beat: int) -> int:
    """0 on a beat, 1 on a half beat, 2 on a quarter beat, 3 anywhere else."""
    for rank, step in enumerate((ticks_per_beat, ticks_per_beat // 2, ticks_per_beat // 4)):
        if step > 0 and tick % step == 0:
            return rank
    return 3


def thin(melody: list[dict], min_gap_ms: int) -> set[int]:
    """Indices of the melody notes a difficulty keeps: strong beats first, never closer than the gap."""
    kept: list[int] = []
    order = sorted(range(len(melody)), key=lambda i: (melody[i]["rank"], melody[i]["t"], i))
    for index in order:
        t = melody[index]["t"]
        if all(abs(t - melody[other]["t"]) >= min_gap_ms for other in kept):
            kept.append(index)
    return set(kept)


def lanes_for(pitches: list[int]) -> list[int]:
    """One lane per note: pitch spread over the lanes, neighbours pushed apart."""
    if not pitches:
        return []
    ordered = sorted(pitches)
    low = ordered[len(ordered) * 5 // 100]
    high = ordered[min(len(ordered) - 1, len(ordered) * 95 // 100)]
    span = max(high - low, 1)
    lanes: list[int] = []
    for index, pitch in enumerate(pitches):
        lane = min(LANES - 1, max(0, ((pitch - low) * (LANES - 1) * 2 + span) // (span * 2)))
        if index > 0 and pitch != pitches[index - 1] and lane == lanes[-1]:
            step = 1 if pitch > pitches[index - 1] else -1
            if 0 <= lane + step < LANES:  # at the edge the lane repeats: a rising pitch never moves left
                lane += step
        if index > 0 and pitch == pitches[index - 1]:
            lane = lanes[-1]
        lanes.append(lane)
    return lanes


def beat_tick(beat: float, ticks_per_beat: int) -> int:
    """The tick of `beat` (quarter notes; halves and quarters of a beat are exact)."""
    tick = beat * ticks_per_beat
    if tick != int(tick):
        raise ValueError(f"beat {beat} does not fall on a tick")
    return int(tick)


def build_hand_chart(song: dict, midi: mido.MidiFile, to_ms) -> dict:
    """The difficulties, phrases and beat length of a song arranged by hand (see the module doc)."""
    hand = json.loads((SOURCE_DIR / song["hand_chart"]).read_text(encoding="utf-8"))
    tpb = midi.ticks_per_beat
    sound: list[tuple[int, int, int]] = []
    for index in song["melody_tracks"] + song.get("backing_tracks", []):
        sound.extend((to_ms(tick), note, velocity) for tick, note, velocity in track_notes(midi.tracks[index]))
    sound.extend((to_ms(beat_tick(beat, tpb)), note, velocity) for beat, note, velocity in hand.get("added", []))
    sound.sort()
    difficulties = {}
    for name in DIFFICULTIES:
        notes = []
        rest = list(sound)
        for phrase in hand["difficulties"][name]:
            for beat, lane, note in phrase:
                t = to_ms(beat_tick(beat, tpb))
                match = next((entry for entry in rest if entry[0] == t and entry[1] == note), None)
                if match is None:
                    raise ValueError(f"{song['id']} {name}: beat {beat} midi {note} is not in the MIDI or 'added'")
                if not 0 <= lane < LANES or any(other[0] == t and other[1] == lane for other in notes):
                    raise ValueError(f"{song['id']} {name}: beat {beat} lane {lane} is out of range or taken")
                rest.remove(match)
                notes.append([t, lane, note])
        notes.sort()
        difficulties[name] = {"notes": notes, "backing": [list(entry) for entry in rest]}
    phrases = [[to_ms(beat_tick(start, tpb)), to_ms(beat_tick(end, tpb))] for start, end in hand["phrases"]]
    return {"beat_ms": to_ms(tpb), "phrases": phrases, "difficulties": difficulties}


def even_phrases(starts_ms: list[int], duration_ms: int, easy_ms: list[int]) -> list[list[int]]:
    """Phrases from the possible starts: the last is not shorter than half, each holds at least one time of `easy_ms`."""
    half = starts_ms[1] / 2
    bounds = [start for start in starts_ms if start == 0 or start <= duration_ms - half] + [duration_ms]
    phrases: list[list[int]] = []
    for end in bounds[1:]:
        start = phrases[-1][1] if phrases else 0
        if any(start <= t < end for t in easy_ms):
            phrases.append([start, end])
        elif phrases:
            phrases[-1][1] = end
    return phrases


def build_chart(song: dict) -> dict:
    midi = mido.MidiFile(str(SOURCE_DIR / song["midi"]))
    tempos = tempo_map(midi)
    tpb = midi.ticks_per_beat
    scale_num, scale_den = song.get("tempo_scale", [1, 1])  # played time = time * num / den
    end_ms = song.get("end_ms")

    def to_ms(tick: int) -> int:
        return tick_to_us(tick, tempos, tpb) * scale_num // (scale_den * 1000)

    # Melody: the top note of each onset of the melody tracks. The rest is backing.
    onsets: dict[int, list[tuple[int, int]]] = {}
    for index in song["melody_tracks"]:
        for tick, note, velocity in track_notes(midi.tracks[index]):
            onsets.setdefault(tick, []).append((note, velocity))
    melody: list[dict] = []
    backing: list[tuple[int, int, int]] = []
    for tick in sorted(onsets):
        chord = sorted(onsets[tick], reverse=True)
        melody.append({"t": to_ms(tick), "midi": chord[0][0], "velocity": chord[0][1], "rank": beat_rank(tick, tpb)})
        backing.extend((to_ms(tick), note, velocity) for note, velocity in chord[1:])
    for index in song.get("backing_tracks", []):
        backing.extend((to_ms(tick), note, velocity) for tick, note, velocity in track_notes(midi.tracks[index]))

    last_tick = max(sum(message.time for message in track) for track in midi.tracks)
    duration_ms = to_ms(last_tick)
    ostinato = song.get("ostinato")
    if ostinato:  # a repeated bass figure the source file does not carry
        tick = int(ostinato.get("start_beat", 0) * tpb)
        step = 0
        while tick < last_tick:
            note, beats = ostinato["notes"][step % len(ostinato["notes"])]
            backing.append((to_ms(tick), note, ostinato.get("velocity", 64)))
            tick += int(beats * tpb)
            step += 1
    if end_ms is not None:
        melody = [note for note in melody if note["t"] < end_ms]
        backing = [note for note in backing if note[0] < end_ms]
        duration_ms = min(duration_ms, end_ms)

    head = {
        "format": FORMAT,
        "song_id": song["id"],
        "title": song["title"],
        "composer": song["composer"],
        "source": song["source"],
        "license": song["license"],
        "credit": song["credit"],
        "lead_in_ms": song.get("lead_in_ms", 2000),
        "duration_ms": duration_ms,
    }
    if song.get("note_lengths"):
        tracks = [midi.tracks[index] for index in song["melody_tracks"] + song.get("backing_tracks", [])]
        head["lengths"] = [row for row in note_lengths(tracks, to_ms) if row[0] < duration_ms]
    if "hand_chart" in song:
        hand = build_hand_chart(song, midi, to_ms)
        return head | {"beat_ms": hand["beat_ms"], "phrases": hand["phrases"], "difficulties": hand["difficulties"]}

    difficulties = {}
    for name, min_gap in DIFFICULTIES.items():
        kept = thin(melody, min_gap)
        played = [melody[i] for i in sorted(kept)]
        lanes = lanes_for([note["midi"] for note in played])
        dropped = [(note["t"], note["midi"], note["velocity"]) for i, note in enumerate(melody) if i not in kept]
        notes = [[note["t"], lane, note["midi"]] for note, lane in zip(played, lanes)]
        rest = sorted(set(backing + dropped))
        if name == DOUBLES_ON:
            last_double = -DOUBLE_GAP_MS
            for note, lane in zip(played, lanes):
                if note["rank"] != 0 or note["t"] - last_double < DOUBLE_GAP_MS:
                    continue
                lower = [other for other in rest if other[0] == note["t"] and other[1] < note["midi"]]
                if not lower:
                    continue
                second = max(lower, key=lambda other: other[1])
                rest.remove(second)
                second_lane = lane - DOUBLE_LANE_STEP if lane >= DOUBLE_LANE_STEP else lane + DOUBLE_LANE_STEP
                notes.append([note["t"], second_lane, second[1]])
                last_double = note["t"]
            notes.sort()
        difficulties[name] = {"notes": notes, "backing": [list(note) for note in rest]}
    if "phrase_beats" in song:
        easy_ms = [note[0] for note in difficulties["easy"]["notes"]]
        step = tpb * song["phrase_beats"]
        starts_ms = [to_ms(index * step) for index in range(last_tick // step + 2)]
        head |= {"beat_ms": to_ms(tpb), "phrases": even_phrases(starts_ms, duration_ms, easy_ms)}
    return head | {"difficulties": difficulties}


def render(chart: dict) -> str:
    """Stable text: one line per difficulty list keeps diffs and file size small."""
    head = {key: value for key, value in chart.items() if key not in ("difficulties", "phrases", "lengths")}
    lines = [json.dumps(head, ensure_ascii=False, indent=1)[:-2] + ","]
    for key in ("phrases", "lengths"):
        if key in chart:
            lines.append(f' "{key}": ' + json.dumps(chart[key], separators=(",", ":")) + ",")
    lines.append(' "difficulties": {')
    names = list(chart["difficulties"])
    for name in names:
        data = chart["difficulties"][name]
        comma = "," if name != names[-1] else ""
        lines.append(f'  "{name}": {{')
        lines.append('   "notes": ' + json.dumps(data["notes"], separators=(",", ":")) + ",")
        lines.append('   "backing": ' + json.dumps(data["backing"], separators=(",", ":")))
        lines.append("  }" + comma)
    lines.append(" }")
    lines.append("}")
    return "\n".join(lines) + "\n"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail if a chart on disk differs from a fresh build")
    args = parser.parse_args(argv)
    config = json.loads((SOURCE_DIR / "songs.json").read_text(encoding="utf-8"))
    stale = []
    for song in config["songs"]:
        text = render(build_chart(song))
        path = OUT_DIR / f"{song['id']}.json"
        if args.check:
            if not path.exists() or path.read_text(encoding="utf-8") != text:
                stale.append(path.name)
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8")
            chart = json.loads(text)
            counts = ", ".join(f"{name} {len(data['notes'])}" for name, data in chart["difficulties"].items())
            print(f"{path.name}: {chart['duration_ms'] / 1000:.1f} s; notes: {counts}")
    if stale:
        print("Stale beatmaps (run tools/midi_to_beatmap.py): " + ", ".join(stale), file=sys.stderr)
        return 1
    if args.check:
        print(f"Beatmaps up to date: {len(config['songs'])} songs")
    return 0


if __name__ == "__main__":
    sys.exit(main())
