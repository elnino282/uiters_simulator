# Pool table recordings (pool_sfx_papapley_v01)

Fifteen recordings of a pool table, the sources of the hit sounds of UIT 8-Ball Pool (`docs/POOL.md` §8).

| | |
|---|---|
| Work | "Pool And Billiards SFX Pack" by Suraj Kispotta (papapleygames) |
| Page | https://papapleygames.itch.io/pool-and-billiards |
| Licence | CC0 1.0, as stated on the page and in `LICENSE.txt` (the text of the pack's own `License.txt.txt`). Credit is asked for and not required; the author is credited in `docs/POOL.md`. |
| Downloaded | 2026-12-09, `Pool_And_Billiards _SFX.rar`, 136,132,157 bytes, SHA-256 `df677524e7db7a41d8cf1cf4b178273f21801d0c9cec1eb5b9095c12c81e1d1f` |
| Kept here | `ball_shoot_1..4`, `ball_collide_ball_1..6`, `ball_collide_wall_1..3`, `ball_dropped_in_hole`, `ball_roll_in_hole` (WAV, stereo, 24 bit, 44.1 kHz, unchanged) |
| Not taken | The pack's crowd, jazz music, coin and menu sounds: the game does not use them, and where the crowd and the music come from is not stated. |

`tools/audio/make_pl_sfx.py` turns these into the game's sounds under `game/assets/audio/pool/` (mono, 16 bit, trimmed,
levelled to equal loudness per kind of hit; the roll and the break are built from them). Do not edit the outputs by hand; change the tool and run it.
The owner approved the download in chat on 2026-12-09. Nobody has listened to the result yet: the choice of which
recording plays for which hit was made from measurements (length, level, brightness), not by ear.
