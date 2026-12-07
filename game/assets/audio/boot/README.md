# Boot splash audio

| File | What | Source | Rights |
|---|---|---|---|
| `voice_slogan.wav` | The slogan "Chọn UIT, chọn để dẫn đầu", 2.93 s, mono 44.1 kHz | The owner's file `chonuitchondedandau.mp3` (2026-11-25), converted to WAV with ffmpeg, not edited | The owner states they may use it (2026-11-25) |
| `music_khat_vong_20.ogg` | The whole of "Khát Vọng 20 - Bài hát kỷ niệm 20 năm UIT" (UIT Channel), 4:05 (the owner asked for all of it on 2026-12-07), 2.9 dB quieter than the MP3; starts again on the title when it ends | The owner's MP3 of the song (2026-12-07), encoded to Ogg Vorbis (`-q:a 2.5`) with ffmpeg | The song belongs to its authors and the University of Information Technology; the owner states they may use it (2026-11-25, 2026-12-06) |

To change the music, encode the new one to this file name; the splash's timings are in `game/data/boot/boot_splash.tres`.
