# Piano – minigame nhịp điệu 4 phím (G7)

Quyết định: PD-050 (nội thất dùng chung), PD-051 (module piano), PD-056 (điểm theo bài) trong
[PATTERN_DECISIONS.md](PATTERN_DECISIONS.md). Thiết kế gốc: [GDD.md](GDD.md) mục 4.

## 1. Người chơi thấy gì

- Đàn nằm **ở tầng 1 tòa A, góc hộp gỗ phòng A116 và A118, cạnh sảnh chính**: đàn đen phủ khăn đỏ viền tua, có bình hoa và ghế đàn, dải đá granite trên sàn dẫn tới (theo video đi bộ của chủ dự án; xem [CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md), mục Tòa A floor 1).
- Đứng trước đàn bấm **E** → màn **Chọn bài**: bên trái là thư viện, bên phải là bài đang chọn (độ khó, Chơi, bảng xếp hạng). ↑ ↓ chọn bài (Home, End,
  PageUp, PageDown để nhảy xa), ← → chọn độ khó (mặc định **Dễ**), Enter chơi, Esc rời đàn. Chỉ có ba việc: **Chơi** (có điểm), **Đàn tự do** và **Chơi cùng bạn**.
  - **Tìm:** gõ chữ ở bất kỳ hàng nào là tìm theo tên bài và tác giả, không cần dấu ("trong com" ra "Trống cơm"). Esc lần đầu xóa chữ, lần sau rời đàn.
  - **Yêu thích:** nút tim ở bài đang chọn, nút **Yêu thích** chỉ hiện các bài đó; lưu trên máy (`LocalSettings`, khóa `piano/favourites`).
  - **Xếp:** Mặc định → Mới thêm → Tên A–Z. Trong phiên chơi, màn nhớ bài, độ khó và cách xếp vừa chọn.
  - **Nghe thử:** khoảng 10 giây từ đầu bài (hoặc từ `preview_ms` của bài: Canon vào thẳng đoạn nổi tiếng), chỉ người chọn nghe; bấm lại, đổi bài hoặc rời màn là dừng.
  - Mỗi hàng có thời lượng và hạng cao nhất của bạn ở độ khó đang chọn.
- **Đàn tự do** (nút ở màn Chọn bài): vòng đệm Đô – La thứ – Fa – Sol tự chạy (84 BPM), người chơi bấm 5 phím **S D F J K**
  (hoặc 5 ô chạm lớn, bấm nhiều ngón được) ra Đô Rê Mi Sol La, nên bấm gì cũng hợp tai. Không chấm, không điểm, không ĐRL,
  chỉ người ngồi đàn nghe. Esc hoặc "Về chọn bài" quay lại; thoát là hết tiếng. Dữ liệu vòng đệm:
  `data/minigames/piano/jam_loop.tres` (`PianoJamLoop`).
- Màn **chơi** (Figma 16:29, đã đổi sang 4 phím): nốt rơi xuống 4 làn, bấm **D F J K** khi nốt chạm vạch đỏ. Hai ngón tay trái giữ D F (nốt
  vàng), hai ngón tay phải giữ J K (nốt xanh), không phải dời tay; chữ phím ghi trên nốt và trên phím đàn ngay dưới vạch. Mọi độ khó cùng
  4 phím, chỉ khác số nốt. Trên màn cảm ứng thì chạm vào phím hoặc phần làn ngay trên phím (`PianoTouchHud`, PD-068; bấm được hợp âm nhiều ngón),
  nút Tạm dừng thay dòng gợi ý Esc.
  Perfect ±45 ms, Good ±100 ms; riêng **Dễ** Perfect ±70 ms, Good ±150 ms và nốt rơi chậm hơn (2 giây). Quá hạn là Miss. Trên làn hiện "HOÀN HẢO", "TỐT";
  bảng điểm ghi Hoàn hảo, Tốt, Trượt và "Chuỗi x5" (combo). Bấm vào làn không có nốt
  ("bấm trượt") thì mất combo, bị trừ 20 điểm và tính vào độ chính xác; giữ phím không tính là bấm lại.
- **Hụt thì báo cần sửa gì** (PX-03), chữ nhỏ màu nhạt: **"Sớm"** hoặc **"Muộn"** khi nốt gần nhất chưa trúng ở đúng phím đó, trong khoảng ba lần cửa
  sổ Good. Không rõ (nốt để trôi, bấm nhầm phím) thì chỉ ghi "Trượt". Nốt đã bấm sớm rồi trôi qua vẫn ghi "Sớm".
- **Phản hồi khi trúng** (PX-41): Hoàn hảo thì phím lún thêm 1 px và 4 mảnh sáng màu của cột bật lên từ vạch, trong 0,32 giây. Chuỗi 10, 25, 50 thì
  viền khung làn sáng dần, không có chữ; mất chuỗi thì viền tắt. Mọi hiệu ứng và chữ chấm điểm nằm **dưới** nốt đang rơi.
- **Giai điệu không đứt:** tới giờ của một nốt mà chưa ai bấm thì đàn kêu nốt đó thật nhỏ (−16 dB); bấm trúng thì nốt vang to lên, không gõ lại.
  Bấm sớm thì tiếng chờ tới 40 ms trước nhịp mới kêu (phím, điểm và chữ HOÀN HẢO/TỐT vẫn hiện ngay). Bấm hụt vẫn nghe tiếng nhỏ nhưng vẫn là Miss.
  Chỉ người đàn nghe tiếng nhỏ; người đứng gần và bạn đàn cùng chỉ nghe nốt bấm trúng.
- Bấm **Chơi** thì đếm **3-2-1** trên làn trong 2 giây (ít nhất, kể cả khi độ trễ âm), đếm xong nốt đầu mới bắt đầu rơi. Bấm phím trong lúc đếm không
  bị trừ. Đếm lại sau khi tạm dừng, Tập câu và Song tấu thì nốt vẫn rơi trong lúc đếm.
- **Esc** mở tạm dừng riêng của đàn (Figma 99:127); Tiếp tục thì bài lùi lại một chút và đếm 3 nhịp. Chuyển tab, chuyển
  cửa sổ hoặc đưa ứng dụng xuống nền thì bài tự tạm dừng và nhả các phím đang giữ.
- **Hiệu chỉnh độ trễ** (Figma 98:123, mở từ Tạm dừng): gõ J theo 12 tiếng gõ nhịp; kết quả lưu trên máy (`LocalSettings`, khóa `piano/offset_ms`).
- **Kết bài** (PX-41), theo thứ tự: hợp âm cuối ngân 1,2 giây → nhân vật đứng dậy, quay lại và cúi chào (1,8 giây) → hạng, điểm và độ chính xác đếm lên
  trong 0,8 giây. Điểm được gửi ngay khi bắt đầu cúi chào, nên người đứng gần nhận lời mời vỗ tay lúc đó và từ đó đóng game cũng không mất
  điểm. Phím, bấm chuột hoặc chạm bất kỳ thì bỏ qua cả đoạn (trừ 0,3 giây đầu sau nốt cuối, vì tay còn đang đàn). Nhân vật chưa có dáng cúi: đang dùng dáng
  ngồi nhìn từ phía trước.
- **Giảm chuyển động** (Cài đặt): không lún phím, không mảnh sáng, không cúi chào, không đếm điểm. Hợp âm ngân và viền theo chuỗi vẫn còn vì không chuyển động.
- Hết bài → **Kết quả** (Figma 59:49): hạng chữ S/A/B/C/D, điểm, kỷ lục, BXH của đúng bài và độ khó đó.
  Lượt dưới **30 % độ chính xác** không tính: màn ghi "Thêm một lượt nữa nhé!" thay cho "Hoàn thành!", không "Kỷ lục mới!", không hạng
  ở màn Chọn bài, BXH báo "Không tính: dưới 30% chính xác"; server cũng từ chối (không lưu, không ĐRL, không thử thách ngày).
  Đạt hạng **A** trở lên khi online thì mở khóa **Tai nghe**.
- **Tập câu N** ở màn Kết quả (bài có câu nhạc, chỉ hiện khi có Miss): câu hụt nhiều nhất, hòa thì câu sớm hơn. Game đàn
  mẫu câu đó trước (Nghe mẫu), rồi tới lượt người chơi: cùng độ khó, tốc độ gốc, đếm vào 4 phách. Hết câu: "Trúng X/Y ·
  chính xác P%", Tập lại / Nghe mẫu / Chơi cả bài / Về chọn bài. Không điểm, không gửi server. Chưa có tốc độ chậm.
- **Chơi cùng bạn** (Song tấu; nút ở màn Chọn bài, online, bài có câu nhạc; PD-095): một người mở và chờ, người khác trong tòa A được báo, tới
  đàn bấm E rồi **Vào chơi cùng**. Người mở đàn câu 1, 3; người vào đàn câu 2, 4. Dòng trên làn báo **Lượt của bạn** hay lượt của
  ai, đếm phách trước khi tới lượt; nốt của bạn đàn hiện mờ, tiếng của họ tới trễ 0,25 giây. Chỉ chấm câu của mình, không điểm,
  không BXH, không ĐRL. Bài không dừng (Esc vẫn chạy). Một người rời hay rớt mạng thì đàn tự đỡ các câu của họ tới hết bài.
- **Hộp thư giai điệu** (PD-096): trong Đàn tự do bấm **Ghi** (vòng đệm chạy lại từ đầu, tối đa 8 giây và 32 nốt) → **Nghe lại** →
  **Gửi cho…** một người bạn, kể cả khi họ không online. Người nhận được báo khi thư tới hoặc khi vào phòng; nút **Đàn tự do (N)** ở màn Chọn
  bài báo số thư mới, vào đó mở **Hộp thư (N)**, chọn thư để nghe rồi **Đáp**. Chỉ lưu phím và thời điểm (không chữ, không micro); chỉ gửi cho bạn bè, không gửi
  được khi có chặn; mỗi người tối đa 20 thư chưa nghe; thư tự xóa sau 14 ngày. Không có bảng công khai.
- Online, mỗi lượt lưu được +2 ĐRL, +1 khi đạt kỷ lục cá nhân, chung trần minigame 20 ĐRL/ngày
  ([PROGRESSION.md](PROGRESSION.md) §2.2). Piano có 2 thử thách ngày: đàn trọn một bài đạt từ 50% chính xác (`min_accuracy`), đạt 70% chính xác ở một bài.
- Người cùng phòng đang ở trong tòa A **nghe** tiếng đàn (nhỏ hơn) và **thấy** người đàn ngồi, có nốt nhạc và chữ **Đang đàn** trên đầu.
- **Vỗ tay** (PD-094): bài đàn xong và được lưu thì người đứng trong tòa A thấy thẻ "<tên> vừa đàn xong · Vỗ tay" 10 giây, bấm **V**
  hoặc nút; không mở màn piano nào, không phải xếp hàng. Mỗi người vỗ một lần mỗi bài, hiện icon vỗ tay và dáng giơ tay trên người họ (Cài đặt → Biểu cảm tắt được).
  Người đàn chỉ thấy tên người vỗ ở màn Kết quả; đàn lại thì thẻ tắt, nên không bị mất nhịp.

## 2. Các bài

Thư viện có 30 bài: nhạc kinh điển, dân ca và bài mừng lễ, cùng Khát Vọng 20 của UIT. Tác giả, xuất xứ, nguồn tải, giấy phép và căn cứ
quyền của **từng bài**, kèm danh sách **bài bị chặn**: [MUSIC_CREDITS.md](../game/art_source/piano_midi/MUSIC_CREDITS.md) (sinh từ
`songs.json`). Màn Chọn bài hiện dòng "Nguồn: …" của bài đang chọn.

**Bài chưa xác minh quyền thì không phát hành được** (§3, Cổng bản quyền).

**Ode an die Freude chỉnh tay** (`game/art_source/piano_midi/ode_hand.json`, mã bài `song_ode_to_joy_v2`). Bài chia **4 câu**,
mỗi câu 4 ô nhịp (A A' B A', 600 ms một phách). Ba mức cùng một giai điệu soprano nhưng đòi kỹ năng khác nhau:

| Mức | Người chơi đánh | Kỹ năng |
|---|---|---|
| Dễ (57 nốt) | Giai điệu một nốt mỗi phách, bỏ các nốt móc đơn | Bấm đúng nhịp, nhận ra bài |
| Thường (69) | Giai điệu đủ, kể cả móc đơn và nhịp chấm dôi; thêm **bè trầm** ở chỗ giai điệu ngân | Nhịp không đều |
| Khó (110) | Giai điệu như Thường, đầu mỗi ô nhịp là **hợp âm ba phím**, phách 3 là hai phím | Hợp âm |

Mọi nốt người chơi đánh là nốt của `ode.mid` (hoặc 5 nốt bè trầm thêm trong `added`, nghe ở mọi mức); nốt còn lại game tự phát nên
ba mức nghe như nhau. Mã bài mới nên **BXH mới**: điểm của chart Ode cũ (`song_ode_to_joy:*`) vẫn nằm trong database nhưng
không hiện và server không nhận lượt mới cho mã cũ; `NetProtocol.VERSION` lên 7 để bản Web cũ được báo tải lại.

**Khát Vọng 20** (`khat_vong_hand.json`, mã bài `song_khat_vong`): nhạc riêng của UIT ở Tòa A. Điệp khúc 64 phách (hai lần 32 phách gần
như giống nhau) cộng hợp âm kết, Rê trưởng, 135 BPM (444 ms một phách), 4 câu; câu 2, 3, 4 bắt đầu từ nốt lấy đà. Giai điệu và
hợp âm (Bm – G – D – A) do máy tách từ bản thu; bè tay trái và hợp âm kết tự soạn. Bản biến tấu Tòa B để sau.

| Mức | Người chơi đánh | Kỹ năng |
|---|---|---|
| Dễ (30 nốt) | Giai điệu hai phách một nốt | Bấm đúng nhịp, nhận ra bài |
| Thường (58) | Mỗi phách một nốt: giai điệu, bass xen vào giữa | Giữ nhịp đều |
| Khó (118) | Đủ giai điệu, kể cả móc đơn; hợp âm hai, ba phím ở chỗ đổi hợp âm | Chạy nhanh và hợp âm |

## 3. Pipeline (chạy lại ra đúng từng byte)

```
game/art_source/piano_midi/*.mid + songs.json
  → python tools/midi_to_beatmap.py            → game/data/minigames/piano/songs/<song_id>.json
  → python tools/audio/make_piano_samples.py   → game/assets/audio/piano/piano_<midi>.wav, tick.wav
                                                 (cao độ của mọi chart và của jam_loop.tres)
```

- **Beatmap** (format 1, thời gian là mili giây nguyên): `notes` = `[t_ms, làn 0..3, midi]` người chơi đánh; `backing` = `[t_ms, midi, velocity]` game tự phát.
- **Nốt tắt đúng lúc** (`"note_lengths": true` trong `songs.json`, bài thêm bằng `piano_song.py` luôn có): beatmap có thêm `lengths` =
  `[t_ms, midi, length_ms]` lấy từ MIDI; hết độ dài thì tiếng tắt trong 0,25 giây, kể cả nốt người chơi bấm. Bốn bài có sẵn không có khóa này nên
  vẫn ngân như cũ. Người đứng gần và tiếng bạn song tấu truyền qua mạng vẫn ngân.
- Bài sinh tự động (Canon, Für Elise): giai điệu là bè cao nhất. Độ khó giữ các nốt cách nhau tối thiểu 480 ms (Dễ), 240 ms
  (Thường), 110 ms (Khó), ưu tiên phách mạnh; nốt bị bỏ chuyển sang `backing` nên bài luôn nghe đủ. Khó thêm **hợp âm hai phím**
  ở đầu phách.
- Bài chỉnh tay (`hand_chart` trong `songs.json`): file JSON liệt kê câu và từng nốt `[phách, làn, midi]` mỗi mức (số làn trong file không còn dùng); công cụ từ chối
  nốt không có trong MIDI hay `added`. Beatmap có thêm `phrases` (`[[start_ms, end_ms], …]`) và `beat_ms`.
- **Câu nhạc của bài sinh tự động** (`phrase_beats` trong `songs.json`): cứ từng ấy phách là một câu, nên bài mới có Tập câu
  và Song tấu mà không cần chỉnh tay.
- **Làn đi theo giai điệu, mỗi lần một phím** (`assign_lanes`, cả bài chỉnh tay): nốt cao hơn nốt trước thì sang phải một phím, thấp hơn thì sang trái, lặp lại thì giữ
  nguyên, chạm mép thì quay vào. Nốt khác của hợp âm lấy phím gần nhất còn trống.
- **Tiếng đàn** là tổng hợp cộng (dây hơi lệch tông, tắt dần hai giai đoạn, tiếng búa ngắn), mỗi cao độ dùng trong bài một file WAV mono 22,05 kHz.
  Không có bản thu hay sample của bên thứ ba.
- **Cổng bản quyền** (`tools/music_rights.py`): mỗi bài trong `songs.json` có khối `rights` (tác giả và năm mất, hoặc dân ca; năm công bố; căn cứ;
  link; ngày kiểm tra; `status: verified`). Chỉ nhận phạm vi công cộng, CC0, CC BY, tự ký âm, tự sáng tác hoặc được phép dùng; tác giả phải mất
  hơn 70 năm nếu dựa vào phạm vi công cộng. Bài thiếu căn cứ, beatmap không có trong `songs.json` hoặc mã nằm trong `blocked` đều bị từ chối ở
  ba nơi: `piano_song.py add`, job `python-tests` của CI (qua unittest) và `deploy/build.sh` trước khi export.
- **Bộ sưu tập** (`game/art_source/piano_midi/make_collection.py`): 21 bài tự ký âm dạng chữ trong `scores/`, 5 bài cắt từ MIDI phạm vi công cộng của
  Mutopia trong `mutopia/`. Lệnh này sinh các file `.mid`; `--check` báo file nào cũ.
- **Bè đệm lấp chỗ ngân** (`"fills": true` trong `songs.json`): ở chỗ giai điệu ngân dài, Thường và Khó cho người chơi đánh thêm nốt của bè đệm, để
  ba mức của bài chậm khác nhau. Khó của các bài này không bắt lặp một phím nhanh hơn 160 ms bằng hợp âm. Bài không có khóa này ra beatmap như cũ.
- **Thêm hoặc gỡ bài:** `tools/piano_song.py add` / `remove`. Một lệnh làm hết: chép MIDI (track 1 giai điệu, track 2 bè đệm), ghi
  `songs.json`, beatmap, mẫu âm còn thiếu, `PianoChart.SONG_IDS` và bảng nguồn; bài không chơi được, thiếu nguồn hoặc chưa rõ quyền (`--rights`) thì từ chối và không đổi
  gì. Mẫu âm mới cần mở Godot một lần (`--editor --quit`) để sinh `.import`. Công cụ trên máy chủ dự án (`tool_piano`) gọi lệnh này rồi mở PR, một PR nhiều bài.
- **Bài gốc** (`"keep": true` trong `songs.json`): Ode an die Freude, không gỡ được vì test của game chơi bài này; game cũng luôn cần ít nhất 2 bài. Mọi bài khác
  gỡ lúc nào cũng được, nên test không được gọi mã bài nào khác bài gốc (`tests/test_piano_song.py` canh việc này). Điểm của bài đã gỡ vẫn nằm trong
  database nhưng không hiện, và server không nhận lượt mới.
- `midi_to_beatmap.py` và `make_piano_samples.py` có `--check` (chạy trong job `python-tests` của CI, qua `tools/run_python_checks.sh`). `--check` của mẫu âm cho phép lệch 1 bậc mỗi mẫu vì `sin/exp` làm tròn khác nhau giữa các máy.

## 4. Code

| Phần | File |
|---|---|
| Lõi không node | `game/scripts/minigames/piano/core/`: `PianoChart`, `PianoJudge`, `PianoRules`, `PianoClock`, `PianoParams`, `PianoPlaces`, `PianoJamLoop`, `PianoRun`, `PianoDuet`, `PianoLetter`, `PianoLibrary` (tìm, lọc, xếp bài; nhớ lựa chọn) |
| Tham số | `game/data/minigames/piano/piano.tres` (cửa sổ chấm, điểm, combo, ngưỡng hạng, tốc độ rơi, hiệu chỉnh), `piano_easy.tres` (Dễ: chỉ khác cửa sổ chấm và tốc độ rơi), `piano_places.tres`, `jam_loop.tres` (`PianoJamLoop`, Đàn tự do) |
| Màn | `game/scripts/minigames/piano/view/` + `game/scenes/minigames/piano/`: `PianoMenu`, `PianoScreen`, `PianoLanes`, `PianoTouchHud`, `PianoPause`, `PianoCalibration`, `PianoResult`, `PianoBoard`, `PianoVoices`, `PianoPreview` (Nghe thử), `PianoJam`, `PianoPracticeEnd`, `PianoDuetLobby`, `PianoMailbox` |
| Nối | `piano_wiring.gd` (`PianoWiring`, do `GameShell` tạo, giữ mode MINIGAME từ lúc mở tới lúc rời đàn), `piano_listener.gd`, `piano_duet_wiring.gd` (`PianoDuetWiring`, Song tấu), `piano_mail_wiring.gd` (`PianoMailWiring`, Hộp thư), `piano_audience.gd` (`PianoAudience`, thẻ vỗ tay `ClapCard`) |
| Phím | action `piano_clap` (V, thẻ vỗ tay), `pn_lane_1…5` (S D F J K; chơi bài dùng `2…5`) trong `project.godot`; chỉ `PianoScreen`/`PianoCalibration`/`PianoJam` đọc, và chỉ khi đang mở |
| Âm thanh | `game/default_bus_layout.tres` (bus Music, SFX, Piano) |
| Server | `scripts/net/score_games/` (`ScoreGame`, `ShootoutScoreGame`, `PianoScoreGame`), `server_scores.gd`, `server_piano.gd`, `server_piano_duet.gd`, `server_piano_mail.gd` (bảng `piano_letters`), `rate_limit.gd` |

**Đồng hồ bài.** `PianoClock` không cộng dồn `delta`: nó là đồng hồ đơn điệu neo lúc bắt đầu, giống nhau trên Web và bản cài. Nó không
theo vị trí phát của âm thanh: mọi tiếng đàn đều do đồng hồ này gọi, không có bản thu sẵn nào phải khớp theo; còn trên Web, Godot 4.7.2 giữ vị trí phát
của một mẫu ở điểm đầu trong 1 giây sau `play()` rồi báo thiếu 1 giây đến hết mẫu, nên đồng hồ kéo theo nó làm bài giật lùi
1 giây. Nốt vẽ ở vị trí lẻ, không làm tròn về điểm ảnh gốc. Độ trễ hiệu chỉnh dịch cả việc chấm lẫn vị trí nốt rơi.

**Tiếng.** `PianoVoices` cho tối đa 32 nốt kêu cùng lúc; nốt thứ 33 làm nốt gần hết nhất tắt nhanh (40 ms). Mẫu âm nạp (trên Web đăng ký) một lần
mỗi phiên, dùng chung cho mọi `PianoVoices`; khi màn Chọn bài mở thì nạp dần phần còn lại, mỗi khung một mẫu. `PianoScreen` nạp mẫu nào
của bài còn thiếu trước khi đồng hồ chạy.

**Điểm.** Perfect 100, Good 50; cứ 10 combo cộng 10 % (tối đa +100 %). Mỗi lần bấm trượt trừ 20 điểm (không xuống dưới 0). Độ chính xác = (Perfect + Good/2) / (tổng nốt + 0,5 × số lần bấm trượt), nên bấm bừa cả bốn phím cho hạng D và gần 0 điểm. Hạng: S ≥ 95 %, A ≥ 85 %, B ≥ 70 %, C ≥ 50 %.

**Server.** Mở lượt chỉ khi người chơi đứng ở đàn trong `level_toa_a` và bài + độ khó tồn tại. Nhận kết quả chỉ khi lượt mở đủ lâu
(độ dài bài − 2 giây), các con số khớp nhau (`PianoRules.is_possible`: tổng nốt, combo, điểm trong khoảng cho phép), độ chính xác
tính lại từ các con số đó đạt `PianoParams.min_counted_accuracy` (30 %, `PianoRules.counts`; dưới đó trả `IMPOSSIBLE`) và mỗi nốt
trúng (Perfect hoặc Good) là một nốt client đã gửi trong lượt, đúng phím và gần thời điểm của nốt đó trong bài (cửa sổ Good cộng
độ trễ lớn nhất, `PianoRules.matched_notes`). Nốt chỉ được tính khi đi qua `ServerPiano` (đúng phòng, tối đa 16 nốt mỗi lô, giới
hạn tần suất; riêng phần ghi vào lượt nhận dồn tới 150 lô, `ROUND_BURST`, tức 15 giây mạng bị nghẽn, lâu hơn thì client tự nối lại) và thời điểm của nốt trong bài không đi trước thời gian từ lúc mở lượt theo đồng hồ server quá khoảng 2,5 giây
(`PianoScoreGame.notes_on_time`); lô cuối gửi sau khi bài kết thúc vẫn được tính. Rớt mạng giữa bài thì bài tạm dừng, client giữ
mọi nốt của lượt và gửi lại từ đầu khi đã vào lại phòng (nốt gửi hai lần chỉ tính một, người nghe không nghe lại). Lưu vào
`scores` với `song_id = "<bài>:<độ khó>"`, nên mỗi bài và độ khó có BXH riêng (tuần này / mọi lúc). Server chỉ kiểm tra được
con số hợp lý, không chứng minh được người chơi thật sự đàn. Câu trả lời BXH kèm `accuracies` (độ chính xác ở lượt điểm cao nhất của
mọi bài và độ khó) để màn Chọn bài hiện đủ hạng cùng lúc.

**Kết bài.** `PianoScreen` giữ hợp âm cuối rồi phát `round_finished`; `PianoResult` diễn phần cúi chào và đếm điểm khi `summary["ending"]` là
`true` (`false` khi người chơi đã bỏ qua hoặc bật Giảm chuyển động). Khóa này đi kèm kết quả gửi lên server nhưng server không đọc.
`PianoJudge.stray_timing` và `was_early()` cho biết sớm hay muộn; không đổi cách chấm và điểm.

**Người nghe.** Client người đàn gửi phiên (bài, thời điểm, đang chơi hay dừng) và các nốt vừa đánh trúng, gộp 10 lô mỗi giây.
`ServerPiano` chỉ chuyển cho thành viên cùng phòng **cùng level**, chỉ khi người gửi có lượt đang mở và đứng ở đàn, tối đa 16 nốt mỗi lô,
có giới hạn tần suất (dồn tối đa 6 lô). Người vào sau nhận phiên đang chạy kèm thời điểm hiện tại. `PianoListener` phát chậm hơn người đàn 150 ms
để giữ nhịp dù lô tới không đều; nốt game tự phát lấy từ beatmap trên máy người nghe. Người nghe đi sang level khác thì
thôi nghe ngay (`NetClient.level_changed`); quay vào thì server gửi lại phiên đang chạy.

## 5. Test

- `piano_core_test`: mọi beatmap (đủ nguồn, quyền), máy đàn cả thư viện ở ba mức (toàn Perfect, server chấp nhận điểm), đoạn nghe thử, câu nhạc và hợp âm của Ode chỉnh tay, từ chối beatmap hỏng (cả câu chồng nhau), chấm Perfect/Good/Miss, combo, điểm, hạng, kiểm tra của server, đồng hồ, tìm không dấu, lọc và xếp bài.
- `piano_test`: luồng trong shell: E ở đàn, chọn bài (tìm, yêu thích, xếp, nghe thử, nhớ lựa chọn), chơi, đếm 3-2-1 rồi nốt đầu mới rơi, phản hồi khi trúng và khi hụt, kết bài (hợp âm ngân, cúi chào, đếm điểm, bỏ qua bằng phím, chuột, chạm), Giảm chuyển động, tạm dừng và đếm lại, tự dừng khi mất focus hay mất kết nối, hết bài, kết quả, lượt để bài tự chạy không tính,
  giai điệu không đứt (nốt kêu nhỏ, vang to, bấm sớm, bấm hụt), 32 nốt cùng lúc, hiệu chỉnh và lưu, Đàn tự do (5 phím, vòng đệm quay vòng, không chấm, ra vào lại không chồng tiếng), Tập câu (đúng câu hụt nhiều nhất,
  nghe mẫu rồi tự tập, không lưu điểm), bài và hiệu chỉnh chỉ theo đồng hồ của mình, mẫu âm nạp một lần mỗi phiên và màn Chọn bài chỉ dựng một lần.
- `piano_relay_test`: mở lượt, từ chối (cả lượt 0 nốt trúng và 29 %; 30 % thì lưu), lưu theo bài, tai nghe, BXH, chuyển tiếp cho đúng người, giới hạn, người vào sau,
  người nghe ra khỏi level, rời phòng, vỗ tay (chỉ sau khi xong bài, một lần, đúng level, hết hạn, đàn lại, chặn).
- `piano_duet_test`: Song tấu với ba client: mở, vào, từ chối, hủy, chia câu, báo lượt, nốt tới bạn đàn và người nghe, tạm dừng,
  rời giữa chừng và rớt mạng.
- `piano_mail_test`: luật giai điệu, lưu và hết hạn, nâng database schema 7, chỉ bạn bè, chặn, hộp đầy, gửi dồn; ghi → nghe lại →
  gửi lúc bạn offline → bạn vào được báo → nghe → đáp.
- `piano_mailbox_test`: danh sách Hộp thư dưới bàn phím (ô đang chọn giữ nguyên người bạn hay lá thư khi danh sách đổi).
- `piano_touch_test`: điều khiển chạm của piano và Ném bóng.
- `interior_presence_test` (31): nội thất tòa A dùng chung.
- Python `tests/test_music_rights.py` (cổng bản quyền, kể cả `deploy/build.sh`), `tests/test_midi_to_beatmap.py` (beatmap, chart chỉnh tay, tay theo kịp, bộ sưu tập), `tests/test_piano_song.py` (thêm rồi gỡ bài trả lại y như cũ, đủ nguồn, test không gọi bài gỡ được).

## 6. Chơi thử bằng tay

1. Chạy server dev và hai cửa sổ game theo [NETWORK_DEV.md](NETWORK_DEV.md) mục 1–2; đăng nhập hai tên khác nhau, cùng
   vào phòng UIT.
2. Cả hai đi vào tòa A (cửa giữa mặt trước). Hai người phải **thấy nhau** trong sảnh.
3. Người 1 đứng sát trước hoặc bên cạnh cây đàn ở góc hộp gỗ A116/A118, bấm E, chọn "Ode an die Freude", Dễ, Enter. Lần đầu nên bấm Esc rồi "Hiệu chỉnh độ trễ".
4. Người 2 đứng trong sảnh: nghe tiếng đàn, thấy người 1 ngồi và có nốt nhạc trên đầu.
5. Hết bài: hợp âm cuối ngân, nhân vật cúi chào (người 2 thấy thẻ Vỗ tay ngay lúc này), rồi màn kết quả đếm hạng và điểm, có BXH; đạt A thì có thông báo nhận Tai nghe, vào Tủ đồ (I) đội thử.
6. Bản Web: xuất theo [NETWORK_DEV.md](NETWORK_DEV.md) mục 3, mở trang, bấm vào game trước (trình duyệt chặn âm thanh tới khi có thao tác).

## 7. Chưa làm / cần chủ dự án

- **Chơi thử 4 phím:** chưa ai chơi bằng tay bản D F J K; cần xem tay có thoải mái, mức Dễ có vừa sức và menu có dễ hiểu không.
- **Chơi thử phản hồi và kết bài (PX-41):** chưa ai chơi bằng tay; cần xem mảnh sáng và viền có vừa mắt không, và kết bài khoảng 4 giây có dài quá không.
- **Dáng cúi chào:** bộ nhân vật chưa có; đang mượn dáng ngồi nhìn từ phía trước (`PianoResult.BOW`).
- **Chơi thử độ mượt:** cần chủ dự án chơi một bài Dễ xem giai điệu còn vấp không và tiếng nhỏ (−16 dB) có vừa tai không.
- **Nghe thử:** tiếng đàn tổng hợp và độ khớp nhịp trên Web chưa có ai nghe bằng tai; test chỉ kiểm tra logic và phổ tần của mẫu.
  Danh sách kiểm tay: [PLAYTEST.md](PLAYTEST.md), mục "Kiểm tra trên điện thoại thật", dòng Piano.
- **Nghe ba mức Ode chỉnh tay:** cần chủ dự án nghe xem ba mức có còn nhận ra cùng một bài và đúng kỹ năng mong muốn không.
- **Khát Vọng 20:** chủ dự án nghe và nhận ra bài (2026-12-07). Nốt do máy tách nên còn có thể lệch ở chỗ ca sĩ luyến; sửa trong
  `make_khat_vong.py` và `khat_vong_hand.json` rồi chạy lại pipeline §3. Chưa rõ tên tác giả bài hát; ba mức chưa ai chơi thử.
- **Nghe 26 bài của bộ sưu tập:** chưa ai nghe bằng tai. Dễ sai giai điệu nhất là dân ca Việt, nhất là câu cuối của Qua cầu gió bay (nhịp đoán từ cảm âm);
  sau đó là đoạn nối của Swan Lake và đoạn cắt của Flight of the Bumblebee. Sửa trong `scores/<bài>.txt` rồi chạy lại pipeline §3.
- Glyph "ü" cho font.
- Bảng BXH đặt trong thế giới cạnh đàn (GDD) chưa có; BXH hiện ở màn chọn bài và màn kết quả.
- Bản cảm ứng (`PianoTouchHud`) chưa thử trên điện thoại thật: xem [PLAYTEST.md](PLAYTEST.md) mục "Kiểm tra trên điện thoại thật".
