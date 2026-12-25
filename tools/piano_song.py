#!/usr/bin/env python3
"""Adds a song to the piano minigame, or takes one out (docs/PIANO.md §3).

    python tools/piano_song.py add --midi FILE --title ... --composer ... --source ... --by ... --taken 2026-12-07 \\
                                   --part ... --changes ... --license ... --credit ... \\
                                   --rights '{"status": "verified", ...}'
    python tools/piano_song.py remove song_x
    python tools/piano_song.py sources          # rewrite MUSIC_CREDITS.md, where every song comes from
    python tools/piano_song.py check            # fail if that file is stale or a song may not be published

`add` copies the MIDI, writes the songs.json entry, the chart, the piano samples the game does not have yet and the id in
PianoChart.SONG_IDS; it changes nothing when the song would not be playable or
its rights are not verified (tools/music_rights.py). The MIDI holds the melody in track 1 and the
backing in track 2. New samples still need Godot's import (`--editor --quit`) for their .import files. `remove` undoes it; only
the song marked "keep" in songs.json, which the game's tests play, stays for good.
songs.json is edited as text, so the other songs keep their lines.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import sys
import unicodedata
from pathlib import Path

from mido.midifiles.meta import KeySignatureError

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "audio"))
import make_piano_samples as samples  # noqa: E402
import midi_to_beatmap as beatmap  # noqa: E402
import music_rights  # noqa: E402

SOURCE_DIR = beatmap.SOURCE_DIR
SONG_DIR = beatmap.OUT_DIR
SAMPLE_DIR = samples.OUT_DIR
CHART_GD = ROOT / "game" / "scripts" / "minigames" / "piano" / "core" / "piano_chart.gd"
TABLE_NAME = "MUSIC_CREDITS.md"

# What every song must say about itself, and its column in the table ("chưa rõ" when nobody knows).
ORIGIN = {
    "source": "Lấy từ đâu",
    "by": "Người trình bày, kênh đăng hoặc người chép",
    "taken": "Ngày lấy",
    "part": "Đoạn dùng trong game",
    "changes": "Đã sửa gì",
    "license": "Quyền dùng",
    "credit": "Dòng hiện cho người chơi",
}
LICENSE_NAMES = {
    music_rights.PUBLIC_DOMAIN: "Phạm vi công cộng",
    music_rights.OWN_TRANSCRIPTION: "Dự án tự ký âm từ nhạc thuộc phạm vi công cộng",
    music_rights.PERMISSION: "Được phép dùng",
    music_rights.OWN_WORK: "Tự sáng tác",
}
RIGHTS = {"author": "Tác giả gốc", "published": "Công bố", "basis": "Căn cứ bản quyền", "evidence": "Chứng cứ", "checked": "Ngày kiểm tra quyền"}
MIN_SONGS = 2  # the tests of the song list go from one song to the next
MAX_TITLE = 32
MAX_COMPOSER = 32
MAX_CREDIT = 60
MIN_MS = 10_000
MAX_MS = 240_000
PHRASE_BEATS = 16
NOT_IN_FONT = re.compile("[^ -~\u00a0-\u024f\u1ea0-\u1ef9\u2010-\u2026]")  # the UI font is Latin and Vietnamese
SONG_IDS_RE = re.compile(r'^(const SONG_IDS: Array\[StringName\] = \[)([^\]]*)(\])', re.M)


class SongError(Exception):
    """The song cannot be added or removed; the text says why (Vietnamese, the song tool shows it)."""


def song_id_for(title: str) -> str:
    plain = unicodedata.normalize("NFKD", title.replace("đ", "d").replace("Đ", "D")).encode("ascii", "ignore").decode()
    slug = re.sub(r"[^a-z0-9]+", "_", plain.lower()).strip("_")[:40].strip("_")
    return f"song_{slug}" if slug else ""


def load_songs() -> list[dict]:
    return json.loads((SOURCE_DIR / "songs.json").read_text(encoding="utf-8"))["songs"]


def chart_problems(chart: dict) -> list[str]:
    """Why a chart cannot go in the game; empty when it can."""
    found = []
    if not MIN_MS <= chart["duration_ms"] <= MAX_MS:
        found.append(f"Bài dài {chart['duration_ms'] / 1000:.0f} giây; cần từ {MIN_MS // 1000} đến {MAX_MS // 1000} giây.")
    counts = []
    for name in beatmap.DIFFICULTIES:
        notes, backing = chart["difficulties"][name]["notes"], chart["difficulties"][name]["backing"]
        counts.append(len(notes))
        if not notes:
            found.append(f"Mức {name} không có nốt nào.")
        if not backing:
            found.append(f"Mức {name} không có bè đệm.")
        pitches = [note[2] for note in notes] + [note[1] for note in backing]
        if any(not 21 <= pitch <= 108 for pitch in pitches):
            found.append(f"Mức {name} có nốt ngoài đàn piano.")
        if any(not 0 <= note[0] < chart["duration_ms"] for note in notes):
            found.append(f"Mức {name} có nốt nằm ngoài bài.")
    if not found and not counts[0] < counts[1] < counts[2]:
        found.append(f"Ba mức gần như giống nhau ({counts[0]}, {counts[1]}, {counts[2]} nốt): bài quá thưa hoặc quá ngắn.")
    return found


def origin_problems(song: dict) -> list[str]:
    return [f"{song.get('id', '?')}: thiếu \"{label}\"" for key, label in ORIGIN.items() if not str(song.get(key, "")).strip()]


def entry_text(song: dict) -> str:
    lines = [f"      {json.dumps(key)}: {json.dumps(value, ensure_ascii=False)}" for key, value in song.items()]
    return "    {\n" + ",\n".join(lines) + "\n    }"


def add_entry(text: str, song: dict) -> str:
    end = text.rindex("    }\n  ]")
    return text[:end] + "    },\n" + entry_text(song) + text[end + len("    }"):]


def remove_entry(text: str, song_id: str) -> str:
    """`text` (songs.json) without the entry of `song_id`; the other entries keep their lines."""
    head, body, tail = re.fullmatch(r'(.*?"songs": \[\n)(.*)(\n  \].*)', text, re.S).groups()
    entries = re.split(r",\n(?=    \{\n)", body)
    kept = [entry for entry in entries if f'"id": "{song_id}"' not in entry]
    return head + ",\n".join(kept) + tail


def set_registered(song_id: str, on: bool) -> None:
    text = CHART_GD.read_text(encoding="utf-8")
    match = SONG_IDS_RE.search(text)
    if match is None:
        raise SongError("Không tìm thấy SONG_IDS trong piano_chart.gd.")
    ids = [value for value in re.findall(r'&"([^"]+)"', match.group(2)) if value != song_id] + ([song_id] if on else [])
    line = match.group(1) + ", ".join(f'&"{value}"' for value in ids) + match.group(3)
    CHART_GD.write_text(text[: match.start()] + line + text[match.end():], encoding="utf-8")


def sync_samples() -> tuple[list[Path], list[Path]]:
    """Writes the samples the charts need and the game lacks, deletes the ones no chart needs; (written, deleted)."""
    wanted = {samples.sample_name(pitch): pitch for pitch in samples.used_pitches()}
    written, deleted = [], []
    for name, pitch in wanted.items():
        path = SAMPLE_DIR / name
        if not path.exists():
            samples.write_wav(path, samples.to_pcm(samples.piano_note(pitch)))
            written.append(path)
    for path in sorted(SAMPLE_DIR.glob("piano_*.wav")):
        if path.name not in wanted:
            for old in (path, path.with_name(path.name + ".import")):
                old.unlink(missing_ok=True)
            deleted.append(path)
    return written, deleted


def sources_table() -> str:
    config = music_rights.load(SOURCE_DIR / "songs.json")

    def row(label: str, value: str) -> str:
        return f"| {label} | {value} |".replace("\n", " ")

    def title(song: dict) -> str:
        return LICENSE_NAMES.get(song["license"], song["license"])

    lines = [
        "# Music credits: nguồn và bản quyền của từng bài piano",
        "",
        "File này do `python tools/piano_song.py sources` sinh ra từ `songs.json`; không sửa tay. Bài chưa xác minh được bản quyền",
        "không vào được game: `tools/music_rights.py` chặn lúc thêm bài, ở CI và lúc xuất bản phát hành.",
        "",
        "Game không dùng bản thu nào: tiếng đàn là mẫu tổng hợp của dự án (`tools/audio/make_piano_samples.py`).",
        "",
        f"## Danh sách ({len(config['songs'])} bài)",
        "",
        "| Bài | Tác giả | Quyền dùng |",
        "|---|---|---|",
    ]
    lines += [f"| {song['title']} | {song['composer']} | {title(song)} |" for song in config["songs"]]
    for song in config["songs"]:
        digest = hashlib.sha256((SOURCE_DIR / song["midi"]).read_bytes()).hexdigest()
        lines += ["", f"## {song['title']}", "", "| | |", "|---|---|", row("Mã bài", f"`{song['id']}`"), row("Sáng tác", song["composer"])]
        for key, label in ORIGIN.items():
            lines.append(row(label, title(song) if key == "license" else str(song.get(key, "")).strip() or "chưa rõ"))
        for key, label in RIGHTS.items():
            value = song.get("rights", {}).get(key, "")
            if value:
                lines.append(row(label, " <br> ".join(f"<{link}>" for link in value) if isinstance(value, list) else value))
        lines.append(row("File nốt", f"`{song['midi']}` (sha256 `{digest[:8]}…{digest[-8:]}`)"))
    blocked = config.get("blocked", [])
    if blocked:
        lines += ["", "## Bài bị chặn", "", "Các bài này không được vào game cho tới khi có bản quyền rõ ràng.", "", "| Bài | Lý do | Kiểm tra |", "|---|---|---|"]
        lines += [f"| {song['title']} | {' '.join([song['reason'], *(f'<{link}>' for link in song.get('evidence', []))])} | {song['checked']} |" for song in blocked]
    return "\n".join(lines) + "\n"


def write_sources() -> None:
    (SOURCE_DIR / TABLE_NAME).write_text(sources_table(), encoding="utf-8")


def add(midi: Path, song: dict) -> dict:
    """Puts `song` (title, composer and the ORIGIN keys; "id" if not from the title) in the game; its songs.json entry."""
    song_id = song.get("id") or song_id_for(song["title"])
    if not re.fullmatch(r"song_[a-z0-9_]+", song_id):
        raise SongError("Tên bài cần có ít nhất một chữ cái hoặc chữ số.")
    entry = {"id": song_id, "title": song["title"].strip(), "composer": song["composer"].strip(), "midi": f"{song_id[5:]}.mid",
             "melody_tracks": [1], "backing_tracks": [2], "phrase_beats": song.get("phrase_beats", PHRASE_BEATS), "note_lengths": True}
    if song.get("fills"):
        entry["fills"] = True
    entry |= {key: str(song.get(key, "")).strip() for key in ORIGIN}
    entry["rights"] = song.get("rights") or {}
    found = origin_problems(entry) + music_rights.problems(entry)
    for key, most, label in (("title", MAX_TITLE, "Tên bài"), ("composer", MAX_COMPOSER, "Tác giả"), ("credit", MAX_CREDIT, "Dòng nguồn")):
        if not 0 < len(entry[key]) <= most:
            found.append(f"{label} cần từ 1 đến {most} chữ (đang {len(entry[key])}).")
        strange = "".join(sorted(set(NOT_IN_FONT.findall(entry[key]))))
        if strange:
            found.append(f"{label} có chữ font của game không có: {strange}")
    config = music_rights.load(SOURCE_DIR / "songs.json")
    songs = config["songs"]
    for blocked in config.get("blocked", []):
        if song_id == blocked["id"] or entry["title"].casefold() == blocked["title"].casefold():
            found.append(f"Bài này đang bị chặn: {blocked['reason']}")
    if any(other["id"] == song_id for other in songs):
        found.append(f"Đã có bài mang mã {song_id}.")
    if any(other["title"].casefold() == entry["title"].casefold() for other in songs):
        found.append(f"Đã có bài tên \"{entry['title']}\".")
    target = SOURCE_DIR / entry["midi"]
    if target.exists():
        found.append(f"Đã có file {entry['midi']}.")
    if found:
        raise SongError("\n".join(found))
    try:
        chart = beatmap.build_chart(entry | {"midi": str(midi.resolve())})
    except (OSError, EOFError, IndexError, ValueError, KeySignatureError) as error:  # not a MIDI file, or one without the tune's tracks
        raise SongError(f"Không đọc được file MIDI ({type(error).__name__}: {error}).") from error
    found = chart_problems(chart)
    if found:
        raise SongError("\n".join(found))
    shutil.copyfile(midi, target)
    songs_json = SOURCE_DIR / "songs.json"
    songs_json.write_text(add_entry(songs_json.read_text(encoding="utf-8"), entry), encoding="utf-8")
    (SONG_DIR / f"{song_id}.json").write_text(beatmap.render(chart), encoding="utf-8")
    set_registered(song_id, True)
    sync_samples()
    write_sources()
    return entry


def remove(song_id: str) -> None:
    songs = load_songs()
    entry = next((song for song in songs if song["id"] == song_id), None)
    if entry is None:
        raise SongError(f"Không có bài {song_id}.")
    if entry.get("keep"):
        raise SongError(f"{entry['title']} là bài gốc của game, luôn giữ lại.")
    if len(songs) <= MIN_SONGS:
        raise SongError(f"Game cần ít nhất {MIN_SONGS} bài.")
    songs_json = SOURCE_DIR / "songs.json"
    songs_json.write_text(remove_entry(songs_json.read_text(encoding="utf-8"), song_id), encoding="utf-8")
    for key in ("midi", "hand_chart"):
        if key in entry and not any(song.get(key) == entry[key] for song in songs if song["id"] != song_id):
            (SOURCE_DIR / entry[key]).unlink(missing_ok=True)
    (SONG_DIR / f"{song_id}.json").unlink(missing_ok=True)
    set_registered(song_id, False)
    sync_samples()
    write_sources()


def check() -> list[str]:
    config = music_rights.load(SOURCE_DIR / "songs.json")
    found = [problem for song in config["songs"] for problem in origin_problems(song)] + music_rights.check(config, SONG_DIR)
    ids = [song["id"] for song in load_songs()]
    registered = re.findall(r'&"([^"]+)"', SONG_IDS_RE.search(CHART_GD.read_text(encoding="utf-8")).group(2))
    if sorted(ids) != sorted(registered):
        found.append(f"songs.json {ids} and PianoChart.SONG_IDS {registered} differ")
    table = SOURCE_DIR / TABLE_NAME
    if not table.exists() or table.read_text(encoding="utf-8") != sources_table():
        found.append(f"{TABLE_NAME} is stale (run tools/piano_song.py sources)")
    return found


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    commands = parser.add_subparsers(dest="command", required=True)
    adding = commands.add_parser("add")
    adding.add_argument("--midi", type=Path, required=True)
    adding.add_argument("--id", default="", help="default: from the title")
    adding.add_argument("--phrase-beats", type=int, default=PHRASE_BEATS)
    adding.add_argument("--fills", action="store_true", help="Thường and Khó also play backing notes where the tune holds")
    adding.add_argument("--rights", type=json.loads, default={}, help="JSON, see tools/music_rights.py; a song without it is refused")
    for key in ("title", "composer", *ORIGIN):
        adding.add_argument(f"--{key}", required=True)
    commands.add_parser("remove").add_argument("song_id")
    commands.add_parser("sources")
    commands.add_parser("check")
    args = parser.parse_args(argv)
    try:
        if args.command == "add":
            print(add(args.midi, vars(args))["id"])
        elif args.command == "remove":
            remove(args.song_id)
        elif args.command == "sources":
            write_sources()
        else:
            found = check()
            if found:
                raise SongError("\n".join(found))
            print(f"Piano songs: {len(load_songs())}, each with its source and verified rights")
    except SongError as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
