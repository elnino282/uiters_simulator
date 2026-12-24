"""tools/piano_song.py: a song goes in the game and comes out again, and every song says where it is from."""
from __future__ import annotations

import importlib.util
import json
import random
import re
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import mido

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("piano_song", ROOT / "tools" / "piano_song.py")
tool = importlib.util.module_from_spec(spec)
sys.modules["piano_song"] = tool
spec.loader.exec_module(tool)

SONG = {"title": "Bài Thử Đầu Tiên", "composer": "Người Thử", "source": "Tự soạn cho test", "by": "Người Thử", "taken": "2026-12-07",
        "part": "Cả bài", "changes": "Không", "license": "Own work", "credit": "Tự soạn",
        "rights": {"status": "verified", "author": "Người Thử", "published": "2026", "basis": "Tự soạn cho test", "checked": "2026-12-08"}}
LOW_PITCH = 34
PITCHES = [LOW_PITCH, *range(60, 72, 2)]  # what write_midi plays


def write_midi(path: Path, beats: int = 64) -> None:
    midi = mido.MidiFile(type=1, ticks_per_beat=480)
    midi.tracks.append(mido.MidiTrack([mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(100), time=0)]))
    melody = mido.MidiTrack()
    for index in range(beats * 4):  # sixteenth notes: 150 ms apart
        melody.append(mido.Message("note_on", note=60 + index * 2 % 12, velocity=80, time=0))
        melody.append(mido.Message("note_off", note=60 + index * 2 % 12, velocity=0, time=120))
    backing = mido.MidiTrack()
    for _ in range(beats * 2):  # eighth notes: Khó plays the ones on the beat, the others stay the backing
        backing.append(mido.Message("note_on", note=LOW_PITCH, velocity=50, time=0))
        backing.append(mido.Message("note_off", note=LOW_PITCH, velocity=0, time=240))
    midi.tracks += [melody, backing]
    midi.save(str(path))


class RepositoryTest(unittest.TestCase):
    def test_every_song_says_where_it_is_from(self) -> None:
        self.assertEqual(tool.check(), [])

    def test_the_tests_name_no_song_that_can_be_removed(self) -> None:
        """Else removing that song (or adding another) would break them: use the song marked "keep" instead."""
        songs = [song["id"] for song in tool.load_songs() if not song.get("keep")]
        for path in (*sorted((ROOT / "game" / "tests").rglob("*.gd")), *sorted((ROOT / "tests").glob("*.py"))):
            text = path.read_text(encoding="utf-8")
            self.assertEqual([song for song in songs if re.search(rf"\b{song}\b", text)], [], path.name)

    def test_a_song_without_a_source_is_found(self) -> None:
        songs = [tool.load_songs()[0] | {"source": " "}]
        self.assertEqual(len(tool.origin_problems(songs[0])), 1)


class AddRemoveTest(unittest.TestCase):
    """On a copy of the few files the tool writes."""

    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        for name in ("SOURCE_DIR", "SONG_DIR", "SAMPLE_DIR"):
            shutil.copytree(getattr(tool, name), self.root / name)
        shutil.copyfile(tool.CHART_GD, self.root / "chart.gd")
        self.patch(tool, SOURCE_DIR=self.root / "SOURCE_DIR", SONG_DIR=self.root / "SONG_DIR", SAMPLE_DIR=self.root / "SAMPLE_DIR",
                   CHART_GD=self.root / "chart.gd")
        self.patch(tool.beatmap, SOURCE_DIR=self.root / "SOURCE_DIR")
        self.patch(tool.samples, SONG_DIR=self.root / "SONG_DIR")
        self.midi = self.root / "in.mid"
        write_midi(self.midi)

    def patch(self, target: object, **values: Path) -> None:
        patcher = mock.patch.multiple(target, **values)
        patcher.start()
        self.addCleanup(patcher.stop)

    def files(self) -> dict[str, bytes]:
        return {str(path.relative_to(self.root)): path.read_bytes() for path in sorted(self.root.rglob("*")) if path.is_file()}

    def test_add_then_remove_leaves_the_game_as_it_was(self) -> None:
        before = self.files()
        entry = tool.add(self.midi, SONG)
        self.assertEqual(entry["id"], "song_bai_thu_dau_tien")
        self.assertEqual(tool.check(), [])
        added = set(self.files()) - set(before)
        samples = {f"SAMPLE_DIR/piano_{pitch:03d}.wav" for pitch in PITCHES} - set(before)  # those no other song has
        self.assertEqual(added, {"SOURCE_DIR/bai_thu_dau_tien.mid", "SONG_DIR/song_bai_thu_dau_tien.json"} | samples)
        old = before["SOURCE_DIR/songs.json"].decode().splitlines()
        now = (self.root / "SOURCE_DIR" / "songs.json").read_text(encoding="utf-8").splitlines()
        self.assertEqual([line for line in old if line not in now], [], "the other songs keep their lines")
        self.assertIn("Tự soạn cho test", (self.root / "SOURCE_DIR" / tool.TABLE_NAME).read_text(encoding="utf-8"))
        tool.remove(entry["id"])
        self.assertEqual(self.files(), before)

    def test_removing_the_first_of_two_new_songs_keeps_the_second(self) -> None:
        first = tool.add(self.midi, SONG)["id"]
        second = tool.add(self.midi, SONG | {"title": "Bài Hai"})["id"]
        tool.remove(first)
        self.assertEqual(tool.load_songs()[-1]["id"], second)
        self.assertEqual(tool.check(), [])

    def test_the_chart_has_phrases_to_practise(self) -> None:
        song_id = tool.add(self.midi, SONG)["id"]
        chart = json.loads((self.root / "SONG_DIR" / f"{song_id}.json").read_text(encoding="utf-8"))
        self.assertEqual(chart["beat_ms"], 600)
        self.assertEqual(chart["phrases"], [[0, 9600], [9600, 19200], [19200, 28800], [28800, 38400]])
        self.assertEqual(chart["credit"], "Tự soạn")

    def test_the_chart_says_how_long_the_notes_sound(self) -> None:
        song_id = tool.add(self.midi, SONG)["id"]
        chart = json.loads((self.root / "SONG_DIR" / f"{song_id}.json").read_text(encoding="utf-8"))
        self.assertEqual(chart["lengths"][:3], [[0, LOW_PITCH, 300], [0, 60, 150], [150, 62, 150]])
        sounds = {(t, midi) for data in chart["difficulties"].values() for t, _, midi in data["notes"]}
        sounds |= {(t, midi) for data in chart["difficulties"].values() for t, midi, _ in data["backing"]}
        self.assertEqual(sounds, {(t, midi) for t, midi, _ in chart["lengths"]})

    def test_a_song_that_cannot_go_in_changes_nothing(self) -> None:
        before = self.files()
        short = self.root.parent / f"{self.root.name}_short.mid"
        self.addCleanup(short.unlink)
        write_midi(short, 4)
        for midi, song in ((self.midi, SONG | {"source": ""}), (self.midi, SONG | {"credit": ""}), (self.midi, SONG | {"license": ""}),
                           (self.midi, SONG | {"title": "x" * 80}), (self.midi, SONG | {"title": "!!!"}), (self.midi, SONG | {"credit": "YouTube, 王 🎵"}),
                           (self.midi, SONG | {"title": tool.load_songs()[0]["title"]}), (short, SONG),
                           (self.midi, SONG | {"rights": {}}), (self.midi, SONG | {"license": "No permission (non-commercial)"}),
                           (self.midi, SONG | {"rights": SONG["rights"] | {"status": "unverified"}})):
            with self.assertRaises(tool.SongError):
                tool.add(midi, song)
        self.assertEqual(self.files(), before)

    def test_a_damaged_midi_file_is_refused(self) -> None:
        """A SongError with one line to read, never another exception; seeded."""
        rng = random.Random(1)
        good = self.midi.read_bytes()
        before = self.files()
        for data in [b"", b"MThd", b"not a MIDI file", *(good[: rng.randrange(len(good) - 8)] for _ in range(20))]:
            self.midi.write_bytes(data)
            with self.assertRaises(tool.SongError):
                tool.add(self.midi, SONG)
        self.midi.write_bytes(good)
        self.assertEqual(self.files(), before)

    def test_a_blocked_song_cannot_go_in(self) -> None:
        blocked = json.loads((self.root / "SOURCE_DIR" / "songs.json").read_text(encoding="utf-8"))["blocked"]
        for song in ({"title": blocked[0]["title"]}, {"id": blocked[-1]["id"]}):
            with self.assertRaisesRegex(tool.SongError, "bị chặn"):
                tool.add(self.midi, SONG | song)

    def test_the_command_line_refuses_a_song_without_rights(self) -> None:
        """What the owner's song tool calls: it does not know --rights yet."""
        words = [word for key in ("title", "composer", *tool.ORIGIN) for word in (f"--{key}", SONG[key])]
        before = self.files()
        self.assertEqual(tool.main(["add", "--midi", str(self.midi), *words]), 1)
        self.assertEqual(self.files(), before)
        self.assertEqual(tool.main(["add", "--midi", str(self.midi), *words, "--rights", json.dumps(SONG["rights"])]), 0)

    def test_every_song_but_the_kept_one_can_be_removed(self) -> None:
        kept = [song["id"] for song in tool.load_songs() if song.get("keep")]
        self.assertEqual(len(kept), 1)
        tool.add(self.midi, SONG)
        tool.add(self.midi, SONG | {"title": "Bài Hai"})
        others = [song["id"] for song in tool.load_songs() if not song.get("keep")]
        for song_id in others[:-1]:
            tool.remove(song_id)
            self.assertEqual(tool.check(), [])
        for song_id in (kept[0], others[-1], "song_missing"):  # the last one would leave the game a single song
            with self.assertRaises(tool.SongError):
                tool.remove(song_id)
        self.assertEqual([song["id"] for song in tool.load_songs()], [kept[0], others[-1]])


class PhraseTest(unittest.TestCase):
    def test_even_phrases(self) -> None:
        phrases = tool.beatmap.even_phrases
        starts = [0, 1000, 2000, 3000]
        self.assertEqual(phrases(starts, 2000, [0, 1500]), [[0, 1000], [1000, 2000]])
        self.assertEqual(phrases(starts, 2400, [0, 1500]), [[0, 1000], [1000, 2400]], "a short end joins the phrase before")
        self.assertEqual(phrases(starts, 3000, [0, 2500]), [[0, 2000], [2000, 3000]], "a phrase without notes joins too")
        self.assertEqual(phrases(starts, 2000, [1500]), [[0, 2000]], "also at the start")


if __name__ == "__main__":
    unittest.main()
