#!/usr/bin/env python3
"""The rights gate of the piano songs: no song ships unless its "rights" in songs.json prove that it may (docs/PIANO.md §3).

    python tools/music_rights.py        # fail, and say why, if a song may not be published

`piano_song.py add`, the CI (tests/test_music_rights.py) and deploy/build.sh all ask this file. It needs only the standard
library, so it runs on the machine that builds a release. A song says in songs.json

    "license": one of LICENSES, or "CC BY <version>"
    "rights": {
      "status": "verified",            anything else blocks the song
      "author": "...",                 who wrote the music, with the years, or whose folk song it is
      "died": 1827                     the year the last author died; or "traditional": true for a folk song
      "published": "1824",             when it first came out
      "basis": "...",                  why it is free, or who gave the permission and when
      "evidence": ["https://...", ...] where that was read (not needed with a permission or for the project's own music)
      "checked": "2026-12-08"
    }

and "blocked" in songs.json lists the songs that may not go in, with the reason.
"""
from __future__ import annotations

import json
import re
import sys
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SONGS_JSON = ROOT / "game" / "art_source" / "piano_midi" / "songs.json"
CHART_DIR = ROOT / "game" / "data" / "minigames" / "piano" / "songs"

PUBLIC_DOMAIN = "Public Domain"
OWN_TRANSCRIPTION = "Own transcription"  # this project's notes of public-domain music
PERMISSION = "Used with permission"
OWN_WORK = "Own work"
LICENSES = (PUBLIC_DOMAIN, "CC0 1.0", OWN_TRANSCRIPTION, PERMISSION, OWN_WORK)
CC_BY = re.compile(r"CC BY \d\.\d")  # not BY-SA, BY-NC or BY-ND
VERIFIED = "verified"
PROTECTED_YEARS = 70  # after the author's death: the longest common term (Việt Nam: 50)


def _text(value: object) -> str:
    return value.strip() if isinstance(value, str) else ""


def _day(value: object) -> date | None:
    try:
        return date.fromisoformat(_text(value))
    except ValueError:
        return None


def problems(song: dict) -> list[str]:
    """Why `song` (an entry of songs.json) may not be published; empty when it may. Vietnamese: the song tool shows it."""
    name = song.get("title") or song.get("id") or "?"
    found = []
    license_name = _text(song.get("license"))
    if license_name not in LICENSES and not CC_BY.fullmatch(license_name):
        found.append(f"quyền dùng \"{license_name}\" không được nhận (chỉ {', '.join(LICENSES)} hoặc CC BY)")
    if CC_BY.fullmatch(license_name) and license_name not in _text(song.get("credit")):
        found.append(f"dòng hiện cho người chơi phải ghi {license_name}")
    rights = song.get("rights")
    if not isinstance(rights, dict) or not rights:
        return [f"{name}: {problem}" for problem in found + ["chưa xác minh bản quyền (thiếu \"rights\")"]]
    if rights.get("status") != VERIFIED:
        found.append("bản quyền chưa xác minh xong (\"status\" chưa là \"verified\")")
    for key, label in (("author", "tác giả"), ("published", "năm công bố"), ("basis", "căn cứ")):
        if not _text(rights.get(key)):
            found.append(f"thiếu {label} (\"{key}\")")
    checked = _day(rights.get("checked"))
    if checked is None:
        found.append("thiếu ngày kiểm tra (\"checked\")")
    if license_name not in (PERMISSION, OWN_WORK):
        links = rights.get("evidence")
        if not isinstance(links, list) or not links or not all(re.match(r"https?://\S+$", _text(link)) for link in links):
            found.append("thiếu link chứng minh (\"evidence\")")
        died = rights.get("died")
        if rights.get("traditional") is not True:
            if not isinstance(died, int) or isinstance(died, bool):
                found.append("thiếu năm mất của tác giả (\"died\"), hoặc \"traditional\": true nếu là dân ca")
            elif checked is not None and checked.year - died <= PROTECTED_YEARS:
                found.append(f"tác giả mất năm {died}, chưa quá {PROTECTED_YEARS} năm")
    return [f"{name}: {problem}" for problem in found]


def load(path: Path = SONGS_JSON) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def check(config: dict, chart_dir: Path) -> list[str]:
    """Why the songs of `config` (songs.json) and the charts of `chart_dir`, the ones the game ships, may not be published."""
    found = [problem for song in config["songs"] for problem in problems(song)]
    blocked = {_text(entry.get("id")) for entry in config.get("blocked", [])}
    songs = {song["id"]: song for song in config["songs"]}
    found += [f"{song['title']}: bài này đang bị chặn (\"blocked\" trong songs.json)" for song in songs.values() if song["id"] in blocked]
    for path in sorted(chart_dir.glob("*.json")):
        song = songs.get(path.stem)
        if song is None:
            found.append(f"{path.name}: bài trong game nhưng không có trong songs.json nên không rõ bản quyền")
        elif json.loads(path.read_text(encoding="utf-8")).get("license") != song.get("license"):
            found.append(f"{path.name}: quyền dùng khác songs.json")
    return found


def main() -> int:
    config = load()
    found = check(config, CHART_DIR)
    if found:
        print("Blocked: piano songs without verified rights\n" + "\n".join(found), file=sys.stderr)
        return 1
    print(f"Piano rights: {len(config['songs'])} songs verified")
    return 0


if __name__ == "__main__":
    sys.exit(main())
