#!/usr/bin/env python3
"""Check the two hot-seat banks, their difficulty coverage and the demo."""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = ROOT / "game" / "data" / "minigames" / "classroom"
QUESTION_DIR = DATA_DIR / "questions"
SCHEDULE = DATA_DIR / "class_schedule.tres"
FORMAT = 2
CATEGORIES = ("tech", "student", "science", "viet", "world")
CHOICES = 4
MAX_TEXT = 140
MAX_CHOICE = 48
MAX_WHY = 80
DEMO = DATA_DIR / "demo_lesson.json"
DEMO_SIZE = 15
ROUND_SIZE = 5
KINDS = ("text", "clip")
CLIP_NUMBERS = range(5, 10)
CLIP_LOOKS = range(2, 4)
REVIEW_SUBJECT = "review"
UIT_SUBJECT = "uit"


def schedule_subjects(text: str) -> list[str]:
    """The subjects with a questions file: those of the weekly schedule except the review day, then UIT life."""
    match = re.search(r"^day_subjects = Array\[StringName\]\(\[(.*)\]\)$", text, re.M)
    if match is None:
        raise ValueError("class_schedule.tres has no day_subjects")
    days = re.findall(r'&"([a-z_]+)"', match.group(1))
    if len(days) != 7:
        raise ValueError("day_subjects must name 7 days")
    subjects: list[str] = []
    for day in days[1:] + days[:1]:  # Monday first, as ClassSchedule.taught_subjects
        if day != REVIEW_SUBJECT and day not in subjects:
            subjects.append(day)
    return subjects + [UIT_SUBJECT]


def clip_answer(clip: object) -> str | None:
    """The right answer of a clip (ProjectorClip.answer), or None when the clip breaks a rule (ProjectorClip.is_valid)."""
    if not isinstance(clip, dict) or clip.get("kind") != "binary_search":
        return None
    numbers, target = clip.get("numbers"), clip.get("target")
    if not isinstance(numbers, list) or len(numbers) not in CLIP_NUMBERS \
            or any(isinstance(n, bool) or not isinstance(n, int) for n in [*numbers, target]) \
            or any(a >= b for a, b in zip(numbers, numbers[1:])) or target not in numbers:
        return None
    low, high, looks = 0, len(numbers) - 1, []
    while not looks or numbers[looks[-1]] != target:
        looks.append((low + high) // 2)
        if numbers[looks[-1]] < target:
            low = looks[-1] + 1
        else:
            high = looks[-1] - 1
    if len(looks) not in CLIP_LOOKS:
        return None
    return "Bên phải" if target > numbers[looks[0]] else "Bên trái"


def check_file(subject: str, text: str) -> list[str]:
    """Every rule `text`, the questions file of `subject`, breaks (empty when it is valid)."""
    try:
        data = json.loads(text)
    except json.JSONDecodeError as error:
        return [f"{subject}: not JSON ({error})"]
    if not isinstance(data, dict) or data.get("format") != FORMAT:
        return [f"{subject}: format must be {FORMAT}"]
    errors: list[str] = []
    if data.get("subject") != subject:
        errors.append(f"{subject}: subject is {data.get('subject')!r}, not the file's name")
    questions = data.get("questions")
    if not isinstance(questions, list) or not questions:
        return errors + [f"{subject}: no questions"]
    pattern = re.compile(rf"^q_{re.escape(subject)}_[0-9]{{3}}$")
    if subject == "practice":
        pattern = re.compile(r"^q_[a-z]+_[0-9]{3}$")
    seen: set[str] = set()
    for index, question in enumerate(questions):
        where = f"{subject}[{index}]"
        if not isinstance(question, dict):
            errors.append(f"{where}: not an object")
            continue
        if type(question.get("difficulty")) is not int or question["difficulty"] not in range(1, 16):
            errors.append(f"{where}: invalid difficulty")
        if question.get("category") not in CATEGORIES:
            errors.append(f"{where}: invalid category")
        qid = question.get("id")
        where = f"{subject}:{qid}"
        if not isinstance(qid, str) or not pattern.match(qid):
            errors.append(f"{where}: id must be q_{subject}_NNN")
        elif qid in seen:
            errors.append(f"{where}: id used twice")
        seen.add(str(qid))
        if question.get("kind") not in KINDS:
            errors.append(f"{where}: kind must be one of {KINDS}")
        text_ = question.get("text")
        if not isinstance(text_, str) or not text_.strip() or len(text_.strip()) > MAX_TEXT:
            errors.append(f"{where}: text must be 1..{MAX_TEXT} characters")
        choices = question.get("choices")
        if not isinstance(choices, list) or len(choices) != CHOICES:
            errors.append(f"{where}: needs {CHOICES} choices")
        else:
            lines = [c.strip() if isinstance(c, str) else "" for c in choices]
            if any(not line or len(line) > MAX_CHOICE for line in lines):
                errors.append(f"{where}: each choice must be 1..{MAX_CHOICE} characters")
            elif len(set(lines)) != CHOICES:
                errors.append(f"{where}: choices must differ")
        answer = question.get("answer")
        if isinstance(answer, bool) or not isinstance(answer, int) or not 0 <= answer < CHOICES:
            errors.append(f"{where}: answer must be an integer 0..{CHOICES - 1}")
        if question.get("kind") == "clip":
            side = clip_answer(question.get("clip"))
            if side is None:
                errors.append(f"{where}: clip must be a binary search that ends within {CLIP_LOOKS[-1]} looks")
            elif not (isinstance(choices, list) and isinstance(answer, int) and 0 <= answer < len(choices)
                      and choices[answer] == side):
                errors.append(f"{where}: the clip's answer is {side}")
        why = question.get("why", "")
        if not isinstance(why, str) or not why.strip() or len(why.strip()) > MAX_WHY or "\n" in why:
            errors.append(f"{where}: why must be one line of at most {MAX_WHY} characters")
        if "note" in question and not isinstance(question["note"], str):
            errors.append(f"{where}: note must be text")
    return errors


def check_demo(text: str, questions: dict[str, dict]) -> list[str]:
    """Every rule `text`, the demo lesson, breaks, given all `questions` by ID."""
    try:
        data = json.loads(text)
    except json.JSONDecodeError as error:
        return [f"demo_lesson: not JSON ({error})"]
    ids = data.get("questions") if isinstance(data, dict) and data.get("format") == FORMAT else None
    if not isinstance(ids, list) or len(ids) != DEMO_SIZE or len(set(map(str, ids))) != DEMO_SIZE:
        return [f"demo_lesson: needs format {FORMAT} and {DEMO_SIZE} different questions"]
    errors = [f"demo_lesson: no question {qid}" for qid in ids if qid not in questions]
    errors += [f"demo_lesson: {qid} needs a why" for qid in ids if qid in questions and not questions[qid].get("why", "").strip()]
    if not str(ids[0]).startswith(f"q_{UIT_SUBJECT}_"):
        errors.append("demo_lesson: the first question must be about UIT life")
    clips = [index for index, qid in enumerate(ids) if questions.get(qid, {}).get("kind") == "clip"]
    if len(clips) > 1 or any(index >= ROUND_SIZE for index in clips):
        errors.append(f"demo_lesson: at most one clip, among the first {ROUND_SIZE}")
    return errors


def check_all() -> tuple[list[str], int]:
    """Every error in the question files, and how many questions they hold."""
    expected = schedule_subjects(SCHEDULE.read_text(encoding="utf-8")) + list(CATEGORIES[1:])
    present = sorted(path.stem for path in QUESTION_DIR.glob("*.json"))
    errors = [f"missing questions file for {s}" for s in expected if s not in present]
    errors += [f"{s}.json is not a subject of the schedule" for s in present if s not in expected]
    count = 0
    by_id: dict[str, dict] = {}
    for subject in present:
        text = (QUESTION_DIR / f"{subject}.json").read_text(encoding="utf-8")
        file_errors = check_file(subject, text)
        errors += file_errors
        if not file_errors:
            questions = json.loads(text)["questions"]
            count += len(questions)
            by_id.update((question["id"], question) for question in questions)
    errors += check_demo(DEMO.read_text(encoding="utf-8"), by_id)
    practice = (DATA_DIR / "practice/practice.json").read_text(encoding="utf-8")
    errors += check_file("practice", practice)
    if not errors:
        from collections import Counter
        seen = set()
        for rows, copies in [(by_id.values(), 3), (json.loads(practice)["questions"], 1)]:
            slots = Counter((q["difficulty"], q["category"]) for q in rows)
            if len(slots) != 75 or set(slots.values()) != {copies}:
                errors.append("Incomplete difficulty/category grid")
            for q in rows:
                text = " ".join(q["text"].casefold().split())
                if text in seen:
                    errors.append(f"Repeated prompt {q['id']}")
                seen.add(text)
        for level, key in enumerate(json.loads(DEMO.read_text())["questions"], 1):
            if by_id[key]["difficulty"] != level:
                errors.append(f"Wrong demo difficulty: {key}")
    return errors, count


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="check only (the default; kept for CI)")
    parser.parse_args(argv)
    errors, count = check_all()
    for error in errors:
        print("error: " + error, file=sys.stderr)
    if errors:
        return 1
    print(f"Questions valid: {count} online, 75 practice")
    return 0


if __name__ == "__main__":
    sys.exit(main())
