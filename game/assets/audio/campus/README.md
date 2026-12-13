# Campus music and ambience

`CampusAudio` plays these by zone from `game/data/audio/campus_audio.tres`. The originals and CC0 source edits are in `game/art_source/campus_audio_v01`. Run `python make.py music amb` there with NumPy, SciPy and FFmpeg (libvorbis). Source files are offline. The recordings illustrate the game and were not made at UIT.

## Files

| Zone (`zone_id`) | Music (`music`) | Ambience (`ambience`) | Extra |
|---|---|---|---|
| Cổng A and the courtyard (`courtyard`) | `music_courtyard.ogg` | `amb_courtyard.ogg` (birds, distant traffic, people) | |
| Tòa A lobby with the piano (`toa_a`) | `music_toa_a.ogg` (falls silent while someone plays the piano) | `amb_lobby.ogg` (indoor room tone, steps) | |
| Tòa B–E (`buildings`) | `music_buildings.ogg` | `amb_corridor.ogg` | |
| Nhà ăn, Canteen, Café Voi (`canteen`) | `music_canteen.ogg` | `amb_canteen.ogg` (chatter, cutlery) | |
| Sân bóng rổ (`basketball`) | `music_court.ogg` | `amb_court.ogg` (ball bounces, shouts far off) | `layer`: `music_court_drums.ogg`, same length and tempo as `music_court.ogg` |
| Nhà xe (`parking`) | none, by design | `amb_parking.ogg` (engines, kickstands) | |
| Footsteps (`footsteps`) | | | `step_01.ogg`, `step_02.ogg`, `step_03.ogg`, each under 150 ms |

Each zone may also have an `enter_sound`, played when the player walks into it.

## Preparing a file

- Ogg Vorbis, 44.1 kHz. Music and ambience loop: tick **Loop** in the import dock. Set the music's **BPM** and **Beat
  Count** / **Bar Beats** there too: two clips with the same BPM change on the next bar, others at once.
- Loudness target for the mix: about -18 LUFS integrated, true peak at most -1.5 dBTP. Measure each file before adding it,
  for example `ffmpeg -i music_courtyard.ogg -af ebur128=peak=true -f null -` (the summary gives `I:` and
  `True peak:`). The ambience plays 6 dB below music outdoors (8 indoors and in the canteen). Master both at the same loudness.
- Then set the file on the zone in `campus_audio.tres` (in the inspector, or `music = ExtResource(...)`).

## Credits

Add each file here and to `game/web/credits.html` (section 03 Nhạc or 04 Âm thanh).

| File | Title | Author | Link | Licence |
|---|---|---|---|---|
| amb_canteen.ogg | Morning at UIT / amb canteen | UITers | [thadzo](https://freesound.org/people/thadzo/sounds/774539/) | Original project audio with CC0 samples |
| amb_corridor.ogg | Morning at UIT / amb corridor | UITers | [thadzo](https://freesound.org/people/thadzo/sounds/774539/), [GboxMikeFozzy](https://opengameart.org/content/footsteps-0) | Original project audio with CC0 samples |
| amb_court.ogg | Morning at UIT / amb court | UITers | [thadzo](https://freesound.org/people/thadzo/sounds/774539/), [Thimras](https://opengameart.org/content/park-ambiences), [qubodup](https://freesound.org/people/qubodup/sounds/182859/), [GboxMikeFozzy](https://opengameart.org/content/footsteps-0) | Original project audio with CC0 samples |
| amb_courtyard.ogg | Morning at UIT / amb courtyard | UITers | [thadzo](https://freesound.org/people/thadzo/sounds/774539/), [Thimras](https://opengameart.org/content/park-ambiences), [qubodup](https://freesound.org/people/qubodup/sounds/182859/) | Original project audio with CC0 samples |
| amb_lobby.ogg | Morning at UIT / amb lobby | UITers | [thadzo](https://freesound.org/people/thadzo/sounds/774539/), [GboxMikeFozzy](https://opengameart.org/content/footsteps-0) | Original project audio with CC0 samples |
| amb_parking.ogg | Morning at UIT / amb parking | UITers | [thadzo](https://freesound.org/people/thadzo/sounds/774539/), [Thimras](https://opengameart.org/content/park-ambiences), [qubodup](https://freesound.org/people/qubodup/sounds/182859/) | Original project audio with CC0 samples |
| music_buildings.ogg | Morning at UIT / music buildings | UITers | [FreePats](https://freepats.zenvoid.org/ElectricGuitar/clean-electric-guitar.html) | Original project audio with CC0 samples |
| music_canteen.ogg | Morning at UIT / music canteen | UITers | [FreePats](https://freepats.zenvoid.org/ElectricGuitar/clean-electric-guitar.html) | Original project audio with CC0 samples |
| music_court.ogg | Morning at UIT / music court | UITers | [FreePats](https://freepats.zenvoid.org/ElectricGuitar/clean-electric-guitar.html) | Original project audio with CC0 samples |
| music_court_drums.ogg | Morning at UIT / music court drums | UITers | Synthesized | Original project audio |
| music_courtyard.ogg | Morning at UIT / music courtyard | UITers | [FreePats](https://freepats.zenvoid.org/ElectricGuitar/clean-electric-guitar.html) | Original project audio with CC0 samples |
| music_toa_a.ogg | Morning at UIT / music toa a | UITers | Synthesized | Original project audio |
| step_01.ogg | Morning at UIT / step 01 | UITers | [GboxMikeFozzy](https://opengameart.org/content/footsteps-0) | Original project audio with CC0 samples |
| step_02.ogg | Morning at UIT / step 02 | UITers | [GboxMikeFozzy](https://opengameart.org/content/footsteps-0) | Original project audio with CC0 samples |
| step_03.ogg | Morning at UIT / step 03 | UITers | [GboxMikeFozzy](https://opengameart.org/content/footsteps-0) | Original project audio with CC0 samples |

FreePats FSBS Clean bridge small (2026-08-07), Thimras Park Ambiences (first 55 s of birds at 22.05 kHz), thadzo Coffee shop ambience, qubodup Motor Bike Courtyard, GboxMikeFozzy Footsteps 01–03. Court also uses the project dribble cue. Only sample sources are CC0.

Run `python review.py` in the same source folder to measure decoded loops and render equal-loudness MP3s
under `.tmp/listen/`. A requires the local untracked `campus_preview` folder. Keep a local `.gdignore`
in that folder to exclude the preview from all_resources exports. B and the 90-second illustration
work without it. The illustration is an offline mix, not a game recording.
