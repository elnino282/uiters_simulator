# UIT Badminton (PD-074)

Minigame cầu lông 1 đấu 1 với máy, nhìn ngang: một nút đánh và một nút trượt cứu cầu. Trạng thái 2026-11-27: **đã
có trên campus** (hai bãi sân cầu lông, mục 7c), kết quả trận lưu lên server khi online; vẫn giữ scene chơi thử
riêng. Có thể lực, cú trượt bằng Shift và luật chống bấm loạn (mục 4b). Art (mục 7b) và tiếng cầu lông ở mức bản
nháp, chủ dự án chưa duyệt. Chưa có người chơi thử bằng tay các luật mới.

## 1. Chạy

- **Trên campus:** chạy game, tới biển **Sân cầu lông** ở đầu một trong hai bãi sân (phía tây campus, cạnh con đường
  chéo), bấm E ("Chơi cầu lông").

- Trong Godot: mở `game/scenes/minigames/badminton/prototype.tscn` rồi bấm F6.
- Dòng lệnh: `godot --path game res://scenes/minigames/badminton/prototype.tscn`.
- Khi export: feature tag `badminton_playtest` đổi scene chính sang scene này (chưa có preset export riêng).
  Art đọc hai bảng JSON bằng `FileAccess`, nên preset nào có cầu lông cũng cần `data/minigames/badminton/*.json`
  trong `include_filter` (như bóng rổ): các preset `Web`, `Web Hosted` và `Linux Server` đã có (2026-11-28, đã export
  thử `Web Hosted` và thấy hai file trong `index.pck`).

Thẻ mở đầu cho chọn **Tập đánh** (bên kia đứng yên, cầu tự giao sau 3 giây) hoặc **Đấu máy Dễ / Vừa / Khó**, và ba
công tắc: hiện điểm rơi của cầu, trợ lực cho chạm sớm, giảm chuyển động.

## 2. Điều khiển

| Việc | Phím (`InputMap`) |
|---|---|
| Chạy | A / D hoặc ← / → (`bd_left`, `bd_right`) |
| Nhảy | W, ↑ hoặc Space (`bd_jump`) |
| Đánh, giao cầu | J, S hoặc ↓ (`bd_swing`) |
| Trượt cứu cầu | Shift (`bd_dash`) |
| Tạm dừng | Esc (`pause`) |

Không thêm phím vật lý nào (PD-046): Shift đã là phím lướt của bóng rổ. Chưa có HUD cảm ứng: trên màn cảm ứng, trang
Cách chơi không hiện phím mà báo "Cầu lông cần bàn phím · Bản cảm ứng sắp có", và không có nút "Đã hiểu, vào trận":
người chơi chỉ quay lại được, không vào được trận không có nút để điều khiển.

## 3. Luật

- Rally-point: ai thắng điểm thì giao cầu. **Chạm 7, cách 2, trần 10.**
- Sân có biên: cầu rơi ngoài vạch cuối sân (x = 64 và x = 576) là mất điểm của người đánh cuối; cầu rơi trong nửa
  sân nào thì bên kia được điểm. Cầu mắc lưới rơi lại phía mình là mất điểm.
- Lưới cao 70 px (x = 320), ngang vai nhân vật như lưới thật 1,55 m. Mắt lưới chỉ treo 34 px dưới băng lưới, bên
  dưới để hở: cầu rúc vào mắt lưới thì bật lại, cầu **chui gầm lưới** thì bay tiếp nhưng là lỗi của người đánh.
  Cầu chạm đúng băng lưới thì chậm lại nhưng vẫn qua.
- Không ai được đánh hai lần liên tiếp. Không với vợt qua lưới.
- Giao cầu: người giao **đứng yên** trong ô giao cầu, bấm đánh là giao cao sâu; **giữ hướng về lưới** khi bấm là giao
  ngắn. Chờ quá 3 giây thì tự giao cao. Người nhận được dịch chuyển nhưng phải đứng sau vạch giao cầu ngắn (cách lưới
  76 px) cho tới khi cầu được giao.
- Quả giao không ai đỡ mà rơi trước vạch giao cầu ngắn bên kia là **lỗi giao cầu** (thường do chạm băng lưới).
- Đấu máy mở bằng đếm ngược 3-2-1; ai giao trước do seed quyết định.

## 4. Một nút, nhiều cú đánh

Vợt chạm được cầu trong vành 18–70 px quanh ngực, trừ hình nêm 41° sau lưng. **Vị trí của cầu quanh ngực lúc chạm
quyết định cú đánh** (hướng cầu là tiếp tuyến của cung vợt cộng một độ lệch lên-trước, ý tưởng lấy từ bản tham khảo):

| Cầu ở đâu lúc chạm | Cú đánh |
|---|---|
| Trên và sau đầu | Clear cao sâu |
| Ngay trên đầu | Drive phẳng, nhanh |
| Phía trước, đang nhảy | Smash (càng xa phía trước, ngang ngực thì càng cắm) |
| Dưới ngực | Đỡ nâng cao sâu |
| Thấp, ngoài tầm vợt | Không đánh được bằng nút đánh: phải **trượt cứu cầu** bằng Shift (mục 4b) |
| **Giữ hướng về lưới**, chân chạm đất | Bỏ nhỏ: cầu rơi ngay sau lưới |

Vung có ba pha: lấy đà 2 tick, vợt chạm được cầu 6 tick, hồi 9 tick (vung hụt hồi thêm 12 tick). Giữ phím không vung
lại; bấm trong 6 tick cuối của một cú vung thì được nhớ.

### Timing (chất lượng chạm)

| Khoảng cách cầu–ngực lúc chạm | Xếp loại | Kết quả |
|---|---|---|
| 46–60 px | **Perfect** | Mạnh hơn 15%, bỏ nhỏ sát lưới nhất, đỡ được smash sâu như thường |
| 32–46 px | Tốt | Cú đánh chuẩn |
| trên 60 px (đầu vợt, do bấm sớm) | Sớm | Vẫn qua lưới nhưng **không được ghìm trong sân**: từ giữa sân dễ ra ngoài |
| dưới 32 px (sát người, do bấm muộn) | Muộn | Còn 70% lực, không trợ lực: dễ rúc lưới hoặc không qua lưới |

Trợ lực: mọi cú không Muộn được nâng cho qua băng lưới ít nhất 10 px; cú Tốt và Perfect được ghìm rơi trong vạch
cuối sân 16 px. Vì vậy biên sân là hệ quả của timing.

Đỡ smash: smash gặp dưới ngực mà không Perfect thì chỉ là cú chặn, cầu rơi ngắn 100 px sau lưới để đối thủ tấn công
tiếp.

## 4b. Thể lực, trượt cứu cầu và chống bấm loạn (27/11)

Mỗi người có 100 thể lực, hiện bằng thanh nhỏ dưới chân (xám khi không đủ để trượt, nháy đỏ khi hết hơi).

| Việc | Thể lực |
|---|---|
| Vung vợt | −6 (không đủ 6 thì không vung được) |
| Vung hụt | thêm −8, và hồi vợt thêm 12 tick |
| Smash trên không | thêm −14 |
| Trượt cứu cầu | −35 |
| Hồi | +18 mỗi giây, sau 24 tick không tiêu gì |

- **Hết hơi** (dưới 20): mọi cú đánh còn 75% lực, smash không được cộng lực nhảy, hồi vợt thêm 4 tick, không trượt
  được. Game hô "MỆT!" và nhắc "đừng bấm đánh liên tục".
- **Trượt cứu cầu (Shift):** chỉ khi đứng trên sân, không đang vung, đủ 35 thể lực. Trượt theo hướng đang giữ (không
  giữ thì về phía lưới) 420 px/s trong 14 tick (≈ 98 px). Trong lúc trượt, cầu thấp hơn ngực và trong tầm 90 px phía
  trước được **tự cứu**: đỡ nâng cao 80% lực (cứu một quả smash thì chỉ chặn ngắn). Sau đó chống dậy 22 tick, chạy
  30% tốc độ. Trượt hụt vẫn mất thể lực và thời gian.
- **Không còn cứu cầu tự động** bằng nút đánh: cầu ngoài tầm vợt mà không trượt thì mất điểm.

**Vì sao hết spam.** Trước đây vung vợt không tốn gì và cầu rơi qua vùng với tới trong khoảng 20 tick, nên bấm liên
tục vẫn trúng. Giờ mỗi cú hụt tốn 14 thể lực và khóa vợt 29 tick; bấm loạn cạn sức trong vài giây rồi đánh yếu hoặc
không vung nổi. Số đo (`badminton_balance_test`, 12 trận trước máy Dễ): người bấm loạn ghi 50 điểm, thua 86, hết
hơi 132 lần, hụt 621 cú; người chỉ vung khi cầu vào tầm ghi 85, thua 28, không hết hơi lần nào, hụt 1 cú.

### Khắc chế

| Tình huống | Cú nên đánh | Bị khắc bởi |
|---|---|---|
| Đối thủ đứng sâu | Bỏ nhỏ (giữ về lưới) | Lên lưới kịp: bỏ nhỏ lại, hoặc nhảy chụp lưới |
| Đối thủ lên lưới | Clear hoặc đỡ nâng sâu ra sau lưng | Lùi kịp: smash nếu cầu hụt sâu |
| Cầu cao và ngắn | Smash | Đứng giữa sân, chạm Perfect để đỡ sâu (không Perfect chỉ chặn ngắn); hoặc trượt cứu |
| Đối thủ vừa trượt cứu cầu | Đánh sang khoảng trống trong 22 tick họ chống dậy | Chỉ trượt khi không chạy kịp |
| Đối thủ hết hơi | Kéo rally, ép chạy hai đầu sân | Giữ thể lực: bớt smash, không vung hụt |

**Hơn nhau ở bốn thứ:** nhịp chạm (Perfect mạnh hơn 15% và đỡ được smash), chọn cú theo vị trí đối thủ, giữ thể
lực, và đọc smash. Màn kết quả trên campus so hai bên theo đúng các thứ đó: Perfect trên số lần chạm, ăn điểm trực
tiếp, tự đánh hỏng, smash, cứu cầu, vung hụt.

### Đối chiếu với cầu lông chuẩn (rà soát 26/11)

| Luật thật (BWF) | Trong game | Xử lí |
|---|---|---|
| Lưới cao 1,55 m, sâu 0,76 m, hở bên dưới | Trước đây là một bức tường từ băng lưới xuống sàn | **Đã sửa:** mắt lưới 34 px, chui gầm là lỗi |
| Giao cầu đứng yên trong ô giao cầu | Trước đây người giao chạy được tới sát lưới rồi giao | **Đã sửa:** người giao đứng yên |
| Quả giao phải qua vạch giao cầu ngắn (1,98 m) | Trước đây không có luật này | **Đã sửa:** rơi trước vạch là lỗi |
| Người nhận đứng trong ô, không di chuyển trước khi giao | Được dịch chuyển sau vạch giao cầu ngắn | Nới có chủ ý: cho người chơi chọn vị trí |
| Sân đơn 13,40 m; vạch biên, vạch giao cầu | Sân 512 px, vạch vẽ đúng tỉ lệ dọc sân | **Đã sửa** phần hình (mục 7b) |
| Cầu chạm vạch là trong | Đúng (x = 64 và 576 là trong) | Giữ |
| Đánh hai lần, với vợt qua lưới là lỗi | Không thể xảy ra | Giữ |
| Ván 21 điểm, cách 2, trần 30, thắng 2/3 ván | Chạm 7, cách 2, trần 10, một ván | Giữ theo lựa chọn của chủ dự án (trận 2 phút) |
| Giao cầu chéo sân, đổi ô theo điểm chẵn lẻ | Không có (sân nhìn ngang, không có chiều sâu) | Bỏ |
| Cầu chạm người là lỗi | Cầu bay xuyên qua người | Chưa làm: kết quả gần như giống nhau |
| Lực cản không khí tỉ lệ bình phương tốc độ | Tỉ lệ bậc nhất (theo bản tham khảo) | Giữ: đổi sẽ phải cân bằng lại toàn bộ, chưa có số đo với người |

## 5. Số liệu (px và giây; `game/scripts/minigames/badminton/core/badminton_params.gd`)

| Thông số | Giá trị |
|---|---|
| Trọng lực cầu / cản không khí / tốc độ rơi tới hạn | 986 px/s² · 3.0 /s · ≈329 px/s |
| Chạy / bật nhảy / trọng lực người | 220 px/s · 420 px/s · 1465 px/s² (đỉnh ≈ 60 px) |
| Tốc độ đánh / độ lệch / lực đỡ nâng | 960 · 480 · 1160 px/s |
| Perfect / Muộn / cứu cầu / smash trên không | ×1.15 · ×0.7 · ×0.8 · ×1.25 |
| Bỏ nhỏ rơi sau lưới (Perfect / Tốt / Sớm) | 45 · 75 · 130 px |

Các số khởi điểm quy đổi từ bản clone mã nguồn mở `b-z/StickFigureBadminton` (990×660, 15 ms một tick) với tỉ lệ
không gian 0.6. Repo đó **không có licence**, nên chỉ cơ chế được viết lại; không dùng code hay asset nào của nó.

## 6. Máy đấu

Máy bấm cùng bốn nút như người, cùng vật lí, không chạy nhanh hơn người. Sau một độ trễ phản xạ, nó đọc đường bay
bằng chính `BadmintonFlight`, chọn cú đánh theo vị trí muốn đón cầu, chạy tới và vung sao cho vợt tới đúng lúc. Ba
mức chỉ khác thông số (`game/data/minigames/badminton/ai_*.tres`):

| | Dễ (Minh) | Vừa (Lan) | Khó (Khoa) |
|---|---|---|---|
| Phản xạ (tick) | 20 | 14 | 10 |
| Tốc độ chạy | 0.82 | 0.92 | 1.0 |
| Sai số đọc điểm đón (px) | 20 | 11 | 5 |
| Lệch nhịp vung (tick) | ±3 | ±2 | ±2 |
| Đọc sai bất kì / thêm khi bị ép chạy | 14% / +50% | 8% / +40% | 7% / +60% |
| Đọc kịp smash | 35% | 60% | 70% |
| Thích smash / bỏ nhỏ | 10% / 8% | 35% / 20% | 65% / 28% |
| Bỏ cầu đọc là ra ngoài | không | quá 24 px | quá 12 px |
| Chịu trượt cứu cầu (`slide_rate`) | 30% | 60% | 85% |
| Thể lực giữ lại trước khi smash | 0 | 20 | 35 |

Máy sai nhiều hơn khi phải chạy xa so với thời gian có, và khi không đọc kịp smash: điều cầu và smash là cách người
chơi ghi điểm. Tên đối thủ là hư cấu.

Số đo máy đấu máy (`tests/badminton_balance_test.gd`, 12 trận mỗi cặp, seed cố định, 2026-11-25):

| Cặp | Chạm mỗi rally | Rally dài nhất | Trận trung bình |
|---|---|---|---|
| Dễ – Dễ | 5.0 | 19 | 80 giây |
| Vừa – Vừa | 10.6 | 44 | 145 giây |
| Khó – Khó | 22.1 | 115 | 255 giây |

(Đo lại 27/11 sau khi thêm thể lực và cú trượt.) Mỗi trận, hai máy cộng lại: Dễ trượt 1,2 lần (cứu được 1,2), Vừa
1,9 (1,6), Khó 4,7 (3,0); vung hụt 6,2 / 4,7 / 4,6 lần; không máy nào hết hơi. Vừa – Vừa vẫn dùng đủ các cú (clear,
drive, đỡ nâng, bỏ nhỏ, smash đều trên 2%). Khó – Khó dài hơn trước (22,1 so với 18,6 chạm) vì máy Khó trượt cứu
nhiều; người chơi không gặp cặp này. Mức cao hơn thắng ít nhất 9/12 trận (`badminton_ai_test`).
Đây là số của máy, **chưa có số đo với người chơi**.

## 7. Phản hồi (game feel)

- Hit-stop 2 tick khi smash, 3 tick khi Perfect Smash; rung sân; tia lóe tại điểm chạm (vàng khi Perfect); lưới rung
  khi cầu chạm lưới.
- Lời hô: PERFECT!, SMASH!, PERFECT SMASH!, BỎ NHỎ!, CỨU CẦU!, CHẠM LƯỚI!, ĂN ĐIỂM!, RA NGOÀI!, MẮC LƯỚI!, CHUI GẦM
  LƯỚI!, GIAO CẦU NGẮN!; "Sớm" / "Muộn" cho người chơi.
- Vệt cầu khi bay nhanh, bóng cầu trên sàn, dấu điểm rơi, mũi tên khi cầu vượt mép trên màn hình.
- Khán giả to dần khi rally từ 8 chạm hoặc ở điểm quyết định; điểm kết thúc trận chiếu chậm một nửa.
- Tất cả chỉ ở phần hình: bật "Giảm chuyển động" cho cùng một trận đấu (`badminton_prototype_test` kiểm).
- Tiếng cầu lông riêng (27/11, `tools/audio/make_bd_sfx.py`, tổng hợp bằng script, không dùng mẫu ngoài): vợt chạm
  cầu, smash, cú mềm, vung, vung hụt, cầu rơi, chạm lưới, trượt, thở mệt. Khán giả, còi, nhạc vẫn của bóng rổ.

Kết quả trận: sao (thắng; thắng cách từ 3 điểm; thắng và có từ 3 Perfect Smash) và rally dài nhất, lưu trên máy
(`LocalSettings`, mục `badminton`).

## 7b. Art (bản nháp, 26/11)

Vẽ bằng script của dự án, không dùng mô hình sinh ảnh hay API trả phí; nguồn ở `game/art_source/bd_side_v01/`
(`README.md` ở đó ghi cách dựng lại), file chạy ở `game/assets/minigames/badminton/side_v01/`, bảng số liệu ở
`game/data/minigames/badminton/{side_court_v01,athlete_bd_frames}.json`, manifest `bd_side_v01_*` và
`char_athlete_bd_v01` (trạng thái `review`). `BadmintonArt` đọc các bảng này; view không còn vẽ tạm bằng code.

- **Sân:** thảm xanh trên sân bê tông, đủ vạch của sân cầu lông (biên dọc đôi và đơn, vạch cuối sân, vạch giao cầu
  dài của đánh đôi, vạch giao cầu ngắn, vạch giữa). Nền trời, tòa nhà, cây và vỉa hè dùng lại của sân bóng rổ. Đây là
  sân chung chung, **không phải** sân cầu lông UIT đã khảo sát.
- **Lưới:** hai cột, băng trắng, mắt lưới vuông, vẽ như nhìn từ ngang tầm băng lưới hơi lệch một bên nên băng lưới nằm
  ngang: hàng trên của băng (y = 246) đúng là độ cao cầu phải vượt. Nửa xa của lưới vẽ dưới nhân vật, nửa gần và cột
  gần vẽ đè lên nhân vật và quả cầu. Bốn khung: đứng yên và ba khung rung.
- **Vợt và quả cầu:** mỗi thứ 16 khung theo 16 hướng (không xoay sprite lúc chạy). Vợt đặt vào điểm bàn tay của từng
  khung nhân vật; trong 4 tick sau khi chạm, vợt chĩa đúng vào quả cầu.
- **Nhân vật:** bộ tư thế cầu lông dựng trên rig vận động viên v02 (38 khung, 11 động tác): đứng thủ, chạy, nhảy,
  giao cầu, vung cao, smash trên không, đỡ thấp, bỏ nhỏ sát lưới, vươn người cứu cầu, choáng, ăn mừng. Vẫn đổi màu da,
  tóc và áo như các game đối kháng khác.
- Động tác `slide` (lao người, trượt thấp, chống dậy) thay cho `lunge` từ 27/11.
- Chưa có: bước chỉnh tay trong Pixelorama (bóng rổ có, bóng đá và cầu lông chưa).

## 7c. Trên campus (27/11, PD-074 phần b)

- **Vị trí:** hai bãi sân `court_or_plaza_4a61f474` (tâm (-2081, -1992)) và `court_or_plaza_1355dcb5` (tâm
  (-1996, -1859)) do chủ dự án chỉ trên ảnh chụp bản đồ ngày 27/11. Mỗi bãi vẽ 3 sân cầu lông song song
  (`scenes/world/badminton_court_markings.tscn`, chỉ để nhìn). **Vị trí và số sân chưa khảo sát thực địa.**
- **Vào chơi:** bấm E ở biển đầu bãi (`World/BadmintonCourts/Court1`, `Court2`, cạnh `Sign1`, `Sign2`) → Kiểu đấu → độ khó → Cách chơi → trận →
  kết quả (Đấu lại / Rời sân). Lần đầu được hỏi có xem Cách chơi không. Esc trong trận mở màn tạm dừng dùng chung.
  Các màn kế thừa khung đối kháng (`versus_*`), nền là sân cầu lông.
- **Mã:** `BadmintonWiring` (điều phối, như `FootballWiring`), `BadmintonVersusScreen` (màn trận, kế thừa màn chơi
  thử), nhánh `&"badminton"` trong `GameShell`.
- **Lưu kết quả:** khi online, mỗi trận gửi lên server là `badminton_npc` (`BadmintonScoreGame`): người chơi phải
  đứng trong bãi sân, trận dài ít nhất 15 giây và tỉ số phải là tỉ số kết thúc hợp lệ (chạm 7 cách 2, hoặc chạm 10).
  Không có bảng xếp hạng và không tính Elo. Sao và rally dài nhất vẫn lưu trên máy.
- **Thanh điểm trên bản export (28/11/2026):** bản Web hiện nút Tạm dừng ở góc trái và mất thanh điểm. Bản export
  đóng gói lại scene từ các node; node `Control` viết tay thiếu `layout_mode` bị ghi `layout_mode = 0` thành phần ghi
  đè của scene kế thừa (`badminton_versus.tscn`), áp sau anchor và offset nên bị đẩy về góc trái trên. Các node HUD
  của `prototype.tscn` nay ghi rõ `layout_mode` và `anchors_preset`; `badminton_campus_test` đóng gói lại scene để kiểm.
  `head_football/prototype.tscn` viết cùng kiểu và chưa sửa (chỉ dùng trong bản chơi thử riêng).
  Lưu ý khi export: Godot giữ bản đã chuyển đổi của từng scene trong `game/.godot/exported/` và không làm lại
  `badminton_versus.tscn` khi chỉ scene gốc của nó đổi. Sau lần sửa này phải xoá mục `*-badminton_versus.scn` ở đó
  (hoặc cả thư mục) trước khi export, nếu không bản build vẫn mang scene cũ.
- Chưa có: bạn bè 1v1 online, thử thách ngày, mở khóa đối thủ theo sao, địa điểm "đã ghé" trên bản đồ khám phá.

## 8. Phiếu chơi thử

Chơi mỗi mức 3 trận, rồi ghi:

1. Thắng / thua từng mức. Mức nào quá dễ, quá khó?
2. Một trận dài bao lâu? Có muốn chơi tiếp ngay không?
3. Đánh có "đã tay" không? Perfect có dễ nhận ra và đáng công không?
4. "Sớm thì ra ngoài, Muộn thì rúc lưới" có hợp lí không, hay nên bật trợ lực chạm sớm làm mặc định?
5. Giữ hướng về lưới để bỏ nhỏ: có bị bỏ nhỏ ngoài ý muốn khi đang chạy lên không?
6. Smash có ghi được điểm không? Đỡ smash của máy có quá khó không?
7. Có đọc được cầu khi nó bay cao khỏi màn hình không? Dấu điểm rơi nên bật mặc định không?
8. Lưới 70 px, sân dài 512 px, tốc độ chạy: có chỗ nào thấy sai?
9. Lưới nhìn có ra lưới cầu lông không? Có đoán được cầu qua hay mắc lưới không?
10. Tư thế nhân vật, vợt và quả cầu: khung nào trông sai hoặc xấu?
11. Người giao đứng yên, người nhận đứng sau vạch: có gây khó chịu không?
12. Thể lực: có hiểu vì sao hết hơi không? Mức phạt vung hụt có nặng quá hay nhẹ quá?
13. Trượt bằng Shift: có cứu được cầu không, 35 thể lực và 22 tick chống dậy có hợp lí?
14. Thiếu cú cứu tự động có làm game khó quá không?
15. Lỗi gặp phải (mô tả và cách tái hiện).

## 9. Chưa có và việc tiếp theo

- Chưa mở khóa đối thủ theo sao: cả ba mức mở sẵn.
- Chưa có: thử thách ngày, HUD cảm ứng, Học chơi từng bài (hiện chỉ có trang Cách chơi), online, khảo sát vị trí sân.
- Art mới ở mức bản nháp (mục 7b): chờ chủ dự án xem, rồi mới chỉnh tay và đổi manifest sang `approved`. Tiếng cầu
  lông riêng chưa có.
- Online về sau: lõi tất định theo tick, mỗi ghế một mặt nạ nút, state là field thường (`copy_state_from`); chưa có
  mã mạng nào.

## 10. Kiểm chứng

| Suite | Kiểm gì |
|---|---|
| `badminton_core_test` | Đường bay, mắt lưới, băng lưới và gầm lưới, biên sân, pha vung, xếp loại, các cú đánh, bỏ nhỏ, chặn smash, trợ lực, thể lực (chi phí, hồi, hết hơi, bấm loạn), trượt cứu cầu, giao cầu (đứng yên, vạch giao cầu, lỗi giao cầu), tính điểm, đối xứng gương, lặp lại được |
| `badminton_ai_test` | Ba mức, cùng seed cùng trận, trả giao cầu ở cả hai ghế, chọn cú đánh, bỏ cầu ra ngoài, mức cao hơn thắng |
| `badminton_balance_test` | Độ dài rally, tỉ lệ cú đánh, cách kết thúc điểm, mọi trận đều kết thúc, máy có trượt cứu cầu, bấm loạn thua đánh đúng nhịp |
| `badminton_prototype_test` | Phím (năm action), bảng art khớp với số liệu trận, tư thế và vợt theo từng cú đánh, cú trượt, thanh thể lực, tiếng hụt và mệt, lưới rung, luồng chọn → trận → tạm dừng → kết quả → đấu lại, lưu sao, phần hình không đổi trận đấu |
| `badminton_campus_test` | Hai điểm vào trên campus, luồng menu dùng chung, trận, tạm dừng, kết quả, báo cáo trận, luật lưu điểm của server |
| `tests/test_side_view_art.py` (Python) | Sprite trên đĩa đúng với script vẽ, bảng sân và bảng khung nhân vật đúng bố cục |
