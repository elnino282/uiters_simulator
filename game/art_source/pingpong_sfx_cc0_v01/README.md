# Table-tennis recordings (pingpong_sfx_cc0_v01)

Three recordings of a table-tennis ball, the sources of the hit sounds of the table-tennis minigame
(`docs/PINGPONG.md` §7). The owner approved both sources in chat on 2026-12-11.

| File | Work | Page | Licence |
|---|---|---|---|
| `freesound_269718_michorvath_preview_hq.mp3` | "Ping pong ball hit" by michorvath | https://freesound.org/people/michorvath/sounds/269718/ | CC0 1.0, as the page states (checked 2026-12-11) |
| `oga_aj_pingpongbat.ogg`, `oga_aj_pingpongboard.ogg` | "ping pong sounds" by Aj_ | https://opengameart.org/content/ping-pong-sounds | CC0, as the page states (checked 2026-12-11) |

- Downloaded 2026-12-11. SHA-256: `79adae4921a36fe28fff95af570d1f19569b35725eb91bdd0babe0087b8ae57d` (mp3),
  `8492705a1d9e92d8aa4b6422bfe2bfeb6545adde1955ef86bbcbdc200a9bf16e` (bat),
  `8358360cfc113515b365e0cf7693d0e6c98f0f119ecc67e869c615b0357c25a1` (board).
- The Freesound file is the page's public high-quality preview (MP3, 128 kbit/s): the original WAV needs a Freesound
  account. Replace it with the original if someone downloads it.
- The two OpenGameArt recordings are 8 kHz mono, as their author published them (the page says the quality is low).
- Each `.wav` beside its source is that file decoded to mono 16 bit at its own rate
  (`ffmpeg -i <source> -ac 1 -c:a pcm_s16le -bitexact <name>.wav`), so the tool needs no decoder.

`tools/audio/make_pp_sfx.py` turns the `.wav` files into the game's three sounds under `game/assets/audio/pingpong/`
(the paddle twice, the table once; the owner keeps the match's sound to these). Do
not edit the outputs by hand; change the tool and run it. Nobody has listened to the result yet: the cuts and levels
were chosen from measurements, not by ear.
