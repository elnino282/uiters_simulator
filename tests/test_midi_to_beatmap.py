"""tools/midi_to_beatmap.py: the piano charts of G7 (PD-051)."""
import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import midi_to_beatmap as tool  # noqa: E402


class MidiToBeatmapTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.config = json.loads((tool.SOURCE_DIR / "songs.json").read_text(encoding="utf-8"))
        cls.charts = {song["id"]: tool.build_chart(song) for song in cls.config["songs"]}

    def test_songs_have_their_midi(self) -> None:
        for song in self.config["songs"]:
            self.assertTrue((tool.SOURCE_DIR / song["midi"]).exists(), song["midi"])

    def test_charts_on_disk_are_fresh(self) -> None:
        self.assertEqual(tool.main(["--check"]), 0)

    def test_build_is_deterministic(self) -> None:
        for song in self.config["songs"]:
            self.assertEqual(tool.render(tool.build_chart(song)), tool.render(self.charts[song["id"]]))

    def test_notes_are_playable(self) -> None:
        hand_charts = {song["id"] for song in self.config["songs"] if "hand_chart" in song}
        for song_id, chart in self.charts.items():
            self.assertEqual(set(chart["difficulties"]), set(tool.DIFFICULTIES))
            for name, data in chart["difficulties"].items():
                notes = data["notes"]
                self.assertEqual(notes, sorted(notes), f"{song_id} {name} sorted")
                self.assertTrue(all(0 <= lane < tool.LANES for _, lane, _ in notes))
                self.assertTrue(all(0 <= t < chart["duration_ms"] for t, _, _ in notes))
                times = sorted({t for t, _, _ in notes})
                gaps = [b - a for a, b in zip(times, times[1:])]
                self.assertGreaterEqual(min(gaps), tool.DIFFICULTIES[name], f"{song_id} {name} gap")
                at_once: dict[int, list[int]] = {}
                for t, lane, _ in notes:
                    at_once.setdefault(t, []).append(lane)
                widest = max(len(lanes) for lanes in at_once.values())
                chord = 3 if song_id in hand_charts else 2  # a hand chart's Khó has chords of three
                self.assertLessEqual(widest, chord if name == tool.DOUBLES_ON else 1, f"{song_id} {name} chords")
                self.assertTrue(all(len(set(lanes)) == len(lanes) for lanes in at_once.values()))

    def test_hands_can_keep_up(self) -> None:
        """No lane again before a finger can, and never more keys in a second than a difficulty should ask for."""
        most = {"easy": 3, "normal": 5, "hard": 10}
        for song in self.config["songs"]:
            for name, data in self.charts[song["id"]]["difficulties"].items():
                times = [t for t, _, _ in data["notes"]]
                peak = max(sum(t <= other < t + 1000 for other in times) for t in times)
                self.assertLessEqual(peak, most[name], f"{song['id']} {name}: keys in one second")
                if song.get("note_lengths"):  # not the first four: their charts stay as they are (their leaderboards)
                    last: dict[int, int] = {}
                    for t, lane, _ in data["notes"]:
                        self.assertGreaterEqual(t - last.get(lane, -tool.SAME_LANE_MS), tool.SAME_LANE_MS, f"{song['id']} {name} lane {lane} at {t}")
                        last[lane] = t

    def test_no_more_notes_sound_at_once_than_the_piano_has_voices(self) -> None:
        for song in self.config["songs"]:
            chart = self.charts[song["id"]]
            if not song.get("note_lengths"):
                continue  # its notes ring out and the oldest give way
            spans = [(t, t + length + 250) for t, _, length in chart["lengths"]]  # 250 ms to die away
            self.assertLessEqual(max(sum(start <= t < end for start, end in spans) for t, _ in spans), 32, song["id"])

    def test_fills_give_the_player_backing_notes_while_the_tune_holds(self) -> None:
        rest = [(0, 48, 54), (500, 52, 54), (500, 55, 54), (700, 48, 54), (1000, 48, 54)]
        ranks = {0: 0, 500: 0, 700: 3, 1000: 0}
        self.assertEqual(tool.fill([0, 1000], rest, ranks, 0, 480), [(500, 55, 54)])
        self.assertEqual(tool.fill([0, 1000], rest, ranks, 0, 600), [])
        self.assertEqual(tool.fill([0, 1000], rest, ranks, 3, 200), [(500, 55, 54), (700, 48, 54)])

    def test_the_collection_is_fresh(self) -> None:
        spec = importlib.util.spec_from_file_location("make_collection", tool.SOURCE_DIR / "make_collection.py")
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        self.assertEqual(module.main(["--check"]), 0)

    def test_difficulties_differ_and_the_tune_stays_whole(self) -> None:
        for song_id, chart in self.charts.items():
            counts = {name: len(data["notes"]) for name, data in chart["difficulties"].items()}
            self.assertLess(counts["easy"], counts["normal"], song_id)
            self.assertLess(counts["normal"], counts["hard"], song_id)
            sounds = set()
            for data in chart["difficulties"].values():
                played = sorted([t, midi] for t, _, midi in data["notes"])
                auto = sorted([t, midi] for t, midi, _ in data["backing"])
                sounds.add(json.dumps(sorted(played + auto)))
            self.assertEqual(len(sounds), 1, f"{song_id}: every difficulty sounds the same notes")

    def test_hand_chart_has_phrases_and_only_source_notes(self) -> None:
        songs = {song["id"]: song for song in self.config["songs"] if "hand_chart" in song}
        self.assertIn("song_ode_to_joy_v2", songs)
        ode = self.charts["song_ode_to_joy_v2"]
        self.assertEqual(ode["beat_ms"], 600)
        self.assertEqual(ode["phrases"], [[0, 9600], [9600, 19200], [19200, 28800], [28800, 38400]])
        for song_id, song in songs.items():
            hand = json.loads((tool.SOURCE_DIR / song["hand_chart"]).read_text(encoding="utf-8"))
            for name, phrases in hand["difficulties"].items():
                self.assertEqual(len(phrases), len(hand["phrases"]), f"{song_id} {name}")
                for (start, end), notes in zip(hand["phrases"], phrases):
                    self.assertTrue(notes, f"{song_id} {name}: an empty phrase")
                    self.assertTrue(all(start <= beat < end for beat, _, _ in notes), f"{song_id} {name}: a note outside its phrase")
        with_phrases = {song["id"] for song in self.config["songs"] if "hand_chart" in song or "phrase_beats" in song}
        self.assertEqual({key for key, chart in self.charts.items() if "phrases" in chart}, with_phrases)

    def test_hand_chart_refuses_a_note_the_song_does_not_have(self) -> None:
        song = next(song for song in self.config["songs"] if "hand_chart" in song)
        hand = json.loads((tool.SOURCE_DIR / song["hand_chart"]).read_text(encoding="utf-8"))
        hand["difficulties"]["easy"][0][0] = [0, 3, 70]
        original = tool.SOURCE_DIR
        with tempfile.TemporaryDirectory() as folder:
            for path in original.iterdir():
                if path.is_file():
                    (Path(folder) / path.name).write_bytes(path.read_bytes())
            (Path(folder) / song["hand_chart"]).write_text(json.dumps(hand), encoding="utf-8")
            tool.SOURCE_DIR = Path(folder)
            try:
                with self.assertRaises(ValueError):
                    tool.build_chart(song)
            finally:
                tool.SOURCE_DIR = original

    def test_tempo_changes_use_integer_time(self) -> None:
        tempos = [(0, 500_000), (480, 250_000)]
        self.assertEqual(tool.tick_to_us(480, tempos, 480), 500_000)
        self.assertEqual(tool.tick_to_us(960, tempos, 480), 750_000)
        self.assertEqual(tool.tick_to_us(240, [], 480), 250_000)

    def test_lanes_follow_the_tune_one_step_at_a_time(self) -> None:
        def lanes(*pitches: int) -> list[int]:
            return [lane for _, lane, _ in tool.assign_lanes([(t, midi) for t, midi in enumerate(pitches)])]
        self.assertEqual(lanes(60, 60, 84, 84, 40), [1, 1, 2, 2, 1])
        self.assertEqual(lanes(60, 62, 64, 65, 67), [1, 2, 3, 2, 3])  # at the edge it turns back
        self.assertEqual(tool.assign_lanes([(0, 60), (0, 48), (0, 55)]), [[0, 0, 55], [0, 1, 60], [0, 2, 48]])
        with self.assertRaises(ValueError):
            tool.assign_lanes([(0, midi) for midi in range(60, 65)])
        for song_id, chart in self.charts.items():
            for name, data in chart["difficulties"].items():
                tune: dict[int, tuple[int, int]] = {}
                for t, lane, midi in data["notes"]:
                    tune[t] = max(tune.get(t, (0, 0)), (midi, lane))
                path = [tune[t][1] for t in sorted(tune)]
                self.assertTrue(all(abs(b - a) <= 1 for a, b in zip(path, path[1:])), f"{song_id} {name} jumps")


if __name__ == "__main__":
    unittest.main()
