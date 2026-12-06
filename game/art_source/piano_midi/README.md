# Nguồn MIDI cho minigame piano (G7)

Ba file `.mid` tải từ Mutopia Project (mutopiaproject.org) ngày 2026-11-17. `tools/midi_to_beatmap.py` đọc chúng theo
`songs.json` và sinh beatmap vào `game/data/minigames/piano/songs/`. Thư mục này nằm dưới `.gdignore`, không vào bản build.

| File | Bài | Mutopia | Giấy phép | sha256 |
|---|---|---|---|---|
| `ode.mid` | L. v. Beethoven, "Ode an die Freude" (bản hợp xướng SATB) | ID 528, `ftp/BeethovenLv/ode/ode.mid` | Public Domain | `fb1604c0…daaed14b` |
| `CanonInD.mid` | J. Pachelbel, "Canon in D" (bè violin) | ID 1700, `ftp/PachelbelJ/CanonInD/CanonInD.mid`; nguồn: Jim Paterson, www.mfiles.co.uk (được phép) | CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/) | `1358ba07…4ac66515` |
| `fur_Elise_WoO59.mid` | L. v. Beethoven, "Für Elise" WoO 59 (piano) | ID 931, `ftp/BeethovenLv/WoO59/fur_Elise_WoO59/fur_Elise_WoO59.mid` | Public Domain | `1c12c21c…be50215a` |

Thay đổi so với nguồn (ghi theo yêu cầu của CC BY):

- **Canon in D:** phát nhanh gấp 1,6 lần, cắt ở 104 giây; bè trầm lặp D–A–B–F♯–G–D–G–A không có trong file nguồn,
  do `tools/midi_to_beatmap.py` thêm vào (tự mã hóa cho dự án từ bản nhạc thuộc phạm vi công cộng).
- **Canon in D, Für Elise:** giai điệu người chơi đánh là bè cao nhất; các nốt còn lại do game tự phát.
- **Ode an die Freude:** phím người chơi đánh được chỉnh tay cho dự án trong `ode_hand.json` (4 câu, ba mức), thêm 5 nốt bè trầm
  ở chỗ giai điệu ngân (`added`); các nốt còn lại do game tự phát.
- Không sửa file `.mid`.

Âm thanh trong game không lấy từ các file này: tiếng đàn là mẫu tổng hợp của `tools/audio/make_piano_samples.py`.

## Nhạc riêng UITers (nháp, chờ chủ dự án duyệt)

`uiters_theme.mid` do `make_uiters_theme.py` sinh ra: giai điệu 8 ô nhịp, Đô trưởng, 90 BPM, 21 giây, soạn cho dự án này, không
lấy từ bài nào có sẵn. Mở đầu bằng ba nốt đi lên, mỗi nốt một chữ U – I – T. Chưa có trong `songs.json`, nên chưa vào game: khi giai
điệu được duyệt mới làm chart ba mức và thêm bài `song_uiters_theme`.
