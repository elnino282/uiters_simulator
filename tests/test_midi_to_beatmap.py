"""tools/midi_to_beatmap.py: the piano charts of G7 (PD-051)."""
import json
import sys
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

    def test_three_songs_with_source_and_license(self) -> None:
        self.assertEqual(len(self.charts), 3)
        for song in self.config["songs"]:
            self.assertTrue((tool.SOURCE_DIR / song["midi"]).exists(), song["midi"])
            self.assertTrue(song["source"].startswith("Mutopia Project"), song["id"])
            self.assertIn(song["license"], ("Public Domain", "CC BY 3.0"))
        durations = sorted(chart["duration_ms"] for chart in self.charts.values())
        self.assertLess(durations[0], 60_000)
        self.assertGreater(durations[-1], 120_000)

    def test_charts_on_disk_are_fresh(self) -> None:
        self.assertEqual(tool.main(["--check"]), 0)

    def test_build_is_deterministic(self) -> None:
        for song in self.config["songs"]:
            self.assertEqual(tool.render(tool.build_chart(song)), tool.render(self.charts[song["id"]]))

    def test_notes_are_playable(self) -> None:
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
                self.assertLessEqual(widest, 2 if name == tool.DOUBLES_ON else 1, f"{song_id} {name} chords")
                self.assertTrue(all(len(set(lanes)) == len(lanes) for lanes in at_once.values()))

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

    def test_tempo_changes_use_integer_time(self) -> None:
        tempos = [(0, 500_000), (480, 250_000)]
        self.assertEqual(tool.tick_to_us(480, tempos, 480), 500_000)
        self.assertEqual(tool.tick_to_us(960, tempos, 480), 750_000)
        self.assertEqual(tool.tick_to_us(240, [], 480), 250_000)

    def test_lanes_follow_pitch(self) -> None:
        lanes = tool.lanes_for([60, 62, 64, 65, 67, 69, 71, 72])
        self.assertEqual(lanes, sorted(lanes))
        self.assertEqual((lanes[0], lanes[-1]), (0, tool.LANES - 1))
        self.assertEqual(len(set(tool.lanes_for([60, 60, 60]))), 1)
        pair = tool.lanes_for([60, 61] + [48, 72] * 10)
        self.assertNotEqual(pair[0], pair[1])


if __name__ == "__main__":
    unittest.main()
