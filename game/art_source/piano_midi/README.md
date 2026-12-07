# Nguồn MIDI cho minigame piano (G7)

Nguồn, quyền và thay đổi của từng bài: [NGUON_BAI_HAT.md](NGUON_BAI_HAT.md), sinh từ `songs.json` (thêm hoặc gỡ bài:
`tools/piano_song.py`). `tools/midi_to_beatmap.py` đọc các file `.mid` theo `songs.json` và sinh beatmap vào
`game/data/minigames/piano/songs/`. Thư mục này nằm dưới `.gdignore`, không vào bản build.

Âm thanh trong game không lấy từ các file này: tiếng đàn là mẫu tổng hợp của `tools/audio/make_piano_samples.py`.

## Khát Vọng 20 (nhạc riêng của UIT)

`khat_vong.mid` do `make_khat_vong.py` sinh ra: điệp khúc bài "Khát Vọng 20", bài hát kỷ niệm 20 năm UIT (kênh UIT Channel).

- **Quyền:** chủ dự án xác nhận ngày 2026-12-06 là đã được phép dùng. File mp3 không nằm trong repo, game không dùng bản thu. Chưa
  rõ tên tác giả (file không ghi), nên trong game hiện "UIT".
- **Cách tách nốt:** tách giọng hát khỏi bản thu bằng demucs, lấy phần giữa hai kênh, dò cao độ và lúc bật âm trên ba lần điệp khúc rồi
  lấy trung bình; nhịp 135 BPM và hợp âm Bm – G – D – A lấy từ bè đệm. Đo lại 38 nốt của một lượt điệp khúc, trung bình
  sáu lần hát: 32 nốt trùng cao độ mạnh nhất của bản thu; các nốt lệch là chỗ ca sĩ luyến. Chủ dự án nghe so với bản gốc ngày 2026-12-07 và nhận ra bài.
- **Tự soạn:** bè tay trái, các nốt thấp của hợp âm, hợp âm kết. Phím người chơi đánh chỉnh tay trong `khat_vong_hand.json`.
