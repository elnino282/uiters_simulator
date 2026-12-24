"""tools/check_questions.py: the classroom question files of PD-067."""
import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import check_questions as tool  # noqa: E402


def good_file(subject: str = "net") -> dict:
    return {
        "format": 2,
        "subject": subject,
        "questions": [
            {"id": f"q_{subject}_001", "kind": "text", "text": "HTTPS mặc định dùng cổng nào?",
             "choices": ["21", "80", "443", "8080"], "answer": 2, "why": "HTTPS.", "difficulty": 3, "category": "tech"},
        ],
    }


def errors_of(data: dict, subject: str = "net") -> list[str]:
    return tool.check_file(subject, json.dumps(data, ensure_ascii=False))


class CheckQuestionsTest(unittest.TestCase):
    def test_bank_on_disk_is_valid(self) -> None:
        self.assertEqual(tool.main(["--check"]), 0)

    def test_one_file_per_taught_subject_and_uit(self) -> None:
        subjects = tool.bank_subjects(tool.BANK_SCRIPT.read_text(encoding="utf-8"))
        self.assertEqual(subjects[:7], ["prog", "dsa", "net", "db", "os", "ai", "uit"])
        self.assertEqual(subjects[7:], list(tool.CATEGORIES[1:]))
        self.assertEqual(sorted(p.stem for p in tool.QUESTION_DIR.glob("*.json")), sorted(subjects))

    def test_sample_bank_size(self) -> None:
        errors, count = tool.check_all()
        self.assertEqual(errors, [])
        self.assertEqual(count, 225)

    def test_good_file(self) -> None:
        self.assertEqual(errors_of(good_file()), [])

    def test_bad_files(self) -> None:
        cases = {
            "not JSON": None,
            "format": dict(good_file(), format=1),
            "subject": dict(good_file(), subject="db"),
            "no questions": dict(good_file(), questions=[]),
        }
        for name, data in cases.items():
            text = "{" if data is None else json.dumps(data)
            self.assertTrue(tool.check_file("net", text), name)

    def test_bad_questions(self) -> None:
        def broken(**change: object) -> dict:
            data = good_file()
            data["questions"][0].update(change)
            return data

        cases = {
            "id pattern": broken(id="q_db_001"),
            "kind": broken(kind="rebus"),
            "clip without its clip": broken(kind="clip"),
            "empty text": broken(text="  "),
            "long text": broken(text="x" * (tool.MAX_TEXT + 1)),
            "three choices": broken(choices=["a", "b", "c"]),
            "same choices": broken(choices=["a", "a", "b", "c"]),
            "long choice": broken(choices=["a", "b", "c", "x" * (tool.MAX_CHOICE + 1)]),
            "answer range": broken(answer=4),
            "answer type": broken(answer="2"),
            "answer bool": broken(answer=True),
            "note type": broken(note=3),
            "why type": broken(why=3),
            "long why": broken(why="x" * (tool.MAX_WHY + 1)),
            "two-line why": broken(why="a\nb"),
        }
        for name, data in cases.items():
            self.assertTrue(errors_of(data), name)
        twice = good_file()
        twice["questions"].append(dict(twice["questions"][0]))
        self.assertTrue(errors_of(twice), "id used twice")

    def test_demo_lesson(self) -> None:
        ids = [f"q_{'uit' if index == 0 else 'net'}_{index:03d}" for index in range(tool.DEMO_SIZE)]
        bank = {qid: {"id": qid, "why": "Vì thế."} for qid in ids}

        def errors(questions: list[str], known: dict[str, dict] = bank) -> list[str]:
            return tool.check_demo(json.dumps({"format": 2, "questions": questions}), known)

        self.assertEqual(errors(ids), [])
        self.assertTrue(tool.check_demo("{", bank), "not JSON")
        odd = [{"id": "q_uit_001"}, [], None, *range(tool.DEMO_SIZE - 3)]
        self.assertTrue(tool.check_demo(json.dumps({"format": 2, "questions": odd}), bank), "IDs that are no text")
        self.assertTrue(errors(ids[:-1]), "too few")
        self.assertTrue(errors(ids[:-1] + ids[:1]), "twice")
        self.assertTrue(errors(ids[:-1] + ["q_net_999"]), "unknown")
        self.assertTrue(errors(ids[::-1]), "does not open with UIT life")
        self.assertTrue(errors(ids, {**bank, ids[3]: {"id": ids[3]}}), "no why")

        def clip_at(*places: int) -> dict[str, dict]:
            return {**bank, **{ids[place]: dict(bank[ids[place]], kind="clip") for place in places}}

        self.assertEqual(errors(ids, clip_at(4)), [])
        self.assertTrue(errors(ids, clip_at(5)), "a clip in round 2")
        self.assertTrue(errors(ids, clip_at(1, 2)), "two clips")

    def test_clip(self) -> None:
        def clip(numbers: list[object], target: object) -> dict:
            return {"kind": "binary_search", "numbers": numbers, "target": target}

        row = [3, 8, 12, 19, 25, 31, 40]
        self.assertEqual(tool.clip_answer(clip(row, 31)), "Bên phải")
        self.assertEqual(tool.clip_answer(clip(row, 8)), "Bên trái")
        self.assertEqual(tool.clip_answer(clip(row, 3)), "Bên trái")
        for name, bad in {"found at once": clip(row, 19), "not in the row": clip(row, 20), "not rising": clip(row[::-1], 31),
                          "short": clip([1, 2, 3], 1), "text": clip([1, 2, 3, 4, "5"], 5), "none": None,
                          "too many looks": clip(list(range(1, 10)), 9), "kind": dict(clip(row, 31), kind="sort")}.items():
            self.assertIsNone(tool.clip_answer(bad), name)
        good = good_file()
        good["questions"][0].update(kind="clip", clip=clip(row, 31), choices=["Bên trái", "Bên phải", "a", "b"], answer=1)
        self.assertEqual(errors_of(good), [])
        good["questions"][0]["answer"] = 0
        self.assertTrue(errors_of(good), "not the clip's answer")


if __name__ == "__main__":
    unittest.main()
