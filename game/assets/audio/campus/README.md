# Campus music and ambience

`CampusAudio` plays these by zone from `game/data/audio/campus_audio.tres`. No file is here yet: every entry of the
resource is empty, and an empty entry is silent. Only files the owner adds with a known licence go here (CC0, or CC BY
with its credit); a file is listed in the credits table below in the same pull request that adds it, and the
`campus_audio_test` suite fails for a file of the resource that the table does not name.

## Files needed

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
- Loudness target for the mix: about -18 LUFS integrated, true peak under -1 dBTP. Measure each file before adding it,
  for example `ffmpeg -i music_courtyard.ogg -af ebur128=peak=true -f null -` (the summary gives `I:` and
  `True peak:`). The ambience plays 6 dB under the music by itself (`ambience_offset_db`); leave its file at the same
  loudness.
- Then set the file on the zone in `campus_audio.tres` (in the inspector, or `music = ExtResource(...)`).

## Credits

Add each file here and to `game/web/credits.html` (section 03 Nhạc or 04 Âm thanh).

| File | Title | Author | Link | Licence |
|---|---|---|---|---|
