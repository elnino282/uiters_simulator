# Trailer

How the promotional trailer is filmed and assembled, and how to make it again after the game changes. The trailer is a
marketing asset, not part of the game: nothing here is loaded by the client or the server.

Concept: "Một nơi rất quen thuộc. Một thế giới hoàn toàn mới." About 43 seconds, in 16:9 (1920x1080) and 9:16
(1080x1920), cut to the UIT song "Khát Vọng 20" (135 BPM).

Published 16:9 version: <https://www.youtube.com/watch?v=KQ3IUXkEhpw>. The 9:16 render still has the earlier end
card (41.6 s, "UITERS" alone, no thanks line); render it again with `--portrait` after bringing `portrait_endcard`
up to date.

## Files

| Path | What it is |
|---|---|
| `game/tests/tools/trailer/trailer_capture.gd` | Films one shot: opens a game screen, plays it with the game's own AI or scripted input, quits after N frames |
| `tools/trailer/capture.sh` | Runs that script under Godot's Movie Maker at 60 fps |
| `tools/trailer/beatmap.py` | Measures tempo, first beat and loudness per bar of the song |
| `tools/trailer/make_cine_sfx.py` | Synthesises the whoosh, riser and impact |
| `tools/trailer/edl.json` | The timeline: every cut, text line, music part and sound cue. The only place the edit lives |
| `tools/trailer/render_local.py` | Renders `edl.json` with Pillow and ffmpeg |
| `trailer_out/` | Captures, intermediate files and results. Ignored by git |

## Make it again

Needs Godot 4.7.2, ffmpeg, and the repo's Python environment (Pillow, numpy).

```sh
tools/trailer/capture.sh bb_versus 60        # one call per shot; see the list below
TRAILER_SIZE=1080x1920 TRAILER_NAME=sanco_v tools/trailer/capture.sh sanco 22
python tools/trailer/make_cine_sfx.py
python tools/trailer/render_local.py             # trailer_out/uiters_trailer_16x9.mp4 and trailer_out/stems/
python tools/trailer/render_local.py --portrait  # trailer_out/uiters_trailer_9x16.mp4
python tools/trailer/render_local.py --stills    # thumbnail and end card PNGs
```

Shots and the lengths the current edit was filmed with: `splash` 9, `gate` 8, `sanco` 22, `piano` 34, `shootout` 30,
`bb_versus` 60, `football` 60, `badminton` 45, `pool` 25, `classroom` 32, and in a portrait window `sanco_v` and `gate_v`.
`capture.sh` writes `trailer_out/raw/<name>.avi` and a `<name>.log` with `TRAILER EVENT <second> <what>` lines
(a goal, a smash, a perfect shot): use them to choose the `in` point of a segment in `edl.json`.

Keep a capture under about a minute. The classroom lesson is timed by the film's frames (the server clock is
replaced in the capture), but the countdown number on its screen follows the real clock and runs slow on film.

A match plays differently after a gameplay change even with the same `--seed`, so after filming again, read the event
log and a contact sheet and move the `in` points.

## Rules the pipeline keeps

- **Whole pixels.** The game is 640x360; captures are 1920x1080 (3x). Every scale uses nearest neighbour and a whole
  factor; camera zooms are 1, 2/3 and 1/3. The portrait version films the campus again in a 1080x1920 window and shows
  a 1080x1080 square of each landscape minigame over a blurred copy of the same picture.
- **Nothing that does not exist.** Every shot is the real game playing. Other "players" are bot clients on an
  in-process server (`tests/support/net_test_support.gd`), with invented names.
- **No gameplay code changes.** The capture script reaches into screens the way the test suites do. The window size
  and MJPEG quality come from a temporary `game/override.cfg` that `capture.sh` removes when it ends.
- **One colour space.** Captures are full-range BT.601 MJPEG; every segment is converted to and tagged as BT.709
  limited range, or white turns grey at the cuts.
- **Audio tracks stay apart.** `trailer_out/stems/` holds music, voice, gameplay SFX and cinematic SFX as separate
  files, so another editor can remix them. The mix targets -14 LUFS.

## Song and marks

The song master is read from outside the repository (`--song`); the fallback is the game's own
`game/assets/audio/boot/music_khat_vong_20.ogg`. Do not commit another copy of the song. The UIT logo, the slogan and
the song are used on the owner's confirmation of permission; the end card says the project is made by students and is
not an official UIT product. Keep that line in every version.

## Editing in CapCut

`trailer_out/capcut/` (made by hand from a render: the per-segment mp4 files, the four stems and `brief.md`) is the
package for the CapCut plugin of the Codex CLI. The upload asks for a person's approval, so run Codex interactively
in that folder. Compare the cloud render with the local one at 1:1 before using it: a render that softens the pixels
is not usable.
