# Tiến độ G7–G10

File này để một phiên làm việc mới tiếp tục được. Cập nhật cuối mỗi pha.
Plan tổng đã duyệt ở Cổng 1 (2026-11-17); các quyết định là PD-050…058 trong [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md).

## Trạng thái

| Pha | Nội dung | Nhánh | Trạng thái |
|---|---|---|---|
| 0 | Đọc tài liệu, plan tổng, Cổng 1 | – | Xong 2026-11-17 |
| 1 | Chuẩn bị: nhánh, mốc check, PD, file này | `feat/g7-piano` | Xong 2026-11-17 |
| 2 | Vẽ màn thiếu vào Figma: 97:118 chọn bài, 98:123 hiệu chỉnh, 99:127 tạm dừng piano, 100:140 Bạn bè, 101:150 Sổ tay | – | Xong 2026-11-17 (chỉ thêm frame mới) |
| 3 | G7 Piano | `feat/g7-piano` | Xong 2026-11-17, chưa merge, chưa có người chơi thử |
| 4 | G8 Đối kháng offline + art → Cổng 2 | `feat/g8-versus-offline` (từ `feat/g7-piano`) | Xong 2026-11-17, Cổng 2 đã duyệt |
| 5 | G9 Đối kháng online + Elo → Cổng 3 | `feat/g9-versus-online` (từ nhánh G8) | Xong 2026-11-17, Cổng 3 đã duyệt |
| 6 | G10 Menu 5 tab + bạn bè → Cổng 4 | `feat/g10-ui-friends` (từ nhánh G9) | Xong 2026-11-17, Cổng 4 đã duyệt |
| 7 | G8R Đối kháng nhìn ngang 1v1 (PD-059) → Cổng R2 | `feat/g8r-side-view` | Xong 2026-11-17, Cổng R1b (art v02) và Cổng R2 đã duyệt; chưa push, chưa merge |

G11 (deploy, APK) ngoài phạm vi.

## Đã chốt với chủ dự án

- Đàn piano đặt **trong nội thất tòa A** (`level_toa_a`), bên phải sảnh, sát vách gỗ giữa cửa A116 và A118
  (ảnh 360° "Phía trước phòng A116 - A118", cs.uitmap.site). Vì thế nội thất tòa A thành dùng chung trong phòng (PD-050).
- Trận có NPC lấp chỗ không tính Elo (PD-055).
- Tiếng piano tổng hợp bằng script numpy (PD-051).
- Màn chưa có trong Figma thì vẽ vào Figma trước (prompt F), chỉ thêm frame mới.
- Trận online 6 phút, hòa thì bàn thắng vàng (PD-052); camera trượt ngang (PD-053); chat trận = chat phòng (PD-054).

## Ghi chú môi trường

- Godot 4.7.2: `/Users/elnino/Downloads/Godot.app/Contents/MacOS/Godot` (không có trên PATH).
- Python: dùng `.venv/bin/python` của repo (3.12, có Pillow, numpy, jsonschema). `python3` hệ thống thiếu Pillow.
- Số PD trong prompt gốc (038…042) là số của bản handoff; trong repo đó là PD-044…048.
- `gameplay_root.gd` từng 171 dòng (vượt 150 từ trước G7). G7–G9 không thêm dòng nào; G10 đưa về đúng 150 (`LevelLinks`).
- Chưa nhánh nào được push hay merge. Bốn nhánh nối nhau: `feat/g7-piano` → `feat/g8-versus-offline` → `feat/g9-versus-online` → `feat/g10-ui-friends`.

## Check đã chạy

| Ngày | Nhánh | Kết quả |
|---|---|---|
| 2026-11-17 | `feat/g8r-side-view`, sau lượt chỉnh màn đấu | 78/78 bước Godot thoát 0, không có SCRIPT ERROR/FAIL (`side_view_test` 131, `versus_test` 50, `versus_menus_test` 1149, `versus_online_test` 76), không file `.import` nào đổi; Python: `validate_repo`, `build_uit_campus --check`, `build_asset_index --check` đạt, `unittest` 47 OK |
| 2026-11-17 | `feat/g10-ui-friends`, cuối G10 | 77/77 bước Godot thoát 0, không có SCRIPT ERROR/FAIL, không file `.import` nào đổi; Python: 5 lệnh check đạt, `unittest` 42 OK |
| 2026-11-17 | `feat/g9-versus-online`, cuối G9 | 75/75 bước Godot thoát 0, không có SCRIPT ERROR/FAIL; Python: 5 lệnh check đạt, `unittest` 42 OK |
| 2026-11-17 | `feat/g8-versus-offline`, cuối G8 | 72/72 bước Godot thoát 0, không có SCRIPT ERROR/FAIL; Python: 5 lệnh check đạt, `unittest` 42 OK |
| 2026-11-17 | `feat/g7-piano`, cuối G7 | 67/67 bước Godot thoát 0, không có SCRIPT ERROR/FAIL; Python: 5 lệnh `--check`/validate đạt, `unittest` 42 OK; bản Web xuất được và lên màn tiêu đề |
| 2026-11-17 | `main` (f9461fd), mốc trước khi sửa | 63/63 bước Godot của `validate.yml` thoát 0; Python: `validate_repo`, `build_uit_campus --check`, `build_asset_index --check` đạt, `unittest` 35 test OK |

## G7 – đã làm

Chi tiết: [PIANO.md](PIANO.md). Nội thất tòa A dùng chung (PD-050); công cụ `tools/midi_to_beatmap.py` và
`tools/audio/make_piano_samples.py`; 3 bài từ MIDI Mutopia; lõi, 5 màn, wiring; điểm và BXH theo bài; chuyển tiếp tiếng đàn;
art góc đàn và tai nghe bằng script (manifest trạng thái review).

Quyết định đưa ra trong lúc làm G7:
- Đồng hồ bài: đồng hồ đơn điệu được kéo về đồng hồ audio (spike Web cho thấy dùng được); ghi ở PD-051.
- Tên hiển thị "Fur Elise" vì font chưa có "ü".
- Độ khó Khó thêm hợp âm hai phím để khác Thường.
- Canon in D: phát nhanh 1,6 lần, thêm bè trầm tự mã hóa.
- BXH trong màn kết quả xếp theo điểm (Figma 59:49 vẽ theo % chính xác).
- Bảng BXH đặt trong thế giới cạnh đàn: dời sang G9 (G9 làm bảng trong thế giới cho mọi minigame).
- `ServerScores` trả thêm trường `game` và `variant`; `BasketballWiring` chỉ nhận câu trả lời của Ném bóng.

Cần chủ dự án làm hoặc quyết (không chặn G8):
1. Nghe thử tiếng đàn và chơi thử một bài (xem PIANO.md mục 6), kể cả trên bản Web.
2. Có thêm glyph "ü" vào font Uiters Pixel không (phải sinh lại asset font có sẵn).
3. Duyệt art góc đàn và tai nghe; danh sách chỗ nên sửa tay trong Pixelorama: khăn ren, mặt đen của thân đàn, vạch phím trắng,
   phản chiếu kính cửa, chữ "A" trên biển số, vân gỗ lặp, đệm ghế, tai nghe ở góc nhìn ngang và với tóc búi.
4. Lúc làm có một Godot editor đang mở sẵn trên project: nếu nó đang mở `toa_a_interior.tscn` thì tải lại từ đĩa, đừng lưu đè.

## G8 – đã làm

Chi tiết: [BASKETBALL.md](BASKETBALL.md) mục 4.7. Lõi `MatchSim` tất định, AI 3 mức, màn đấu, 5 màn menu, art Athlete và sân bằng script.

Quyết định đưa ra trong lúc làm G8:
- Cướp bóng lấy bóng luôn (không bật ra); bóng bị chặn thì bật ra và 10 tick đầu không ai nhặt được.
- Đường chuyền bay thấp để đối thủ đứng chắn cắt được.
- Vạch 3 điểm trên sân vẽ là cung tròn bán kính 150 (khớp cách tính điểm), không có đoạn thẳng ở góc.
- Chip ở thẻ Đối kháng của menu sân hiện "Elo: —" cho tới G9.
- Chữ nổi thêm ngoài Figma: "CƯỚP!", "ÚP RỔ!", "+2"/"+3" (Figma chỉ có "CHẶN!").
- Nút Cài đặt trong tạm dừng và tab Android ở trang cách chơi đang khóa ("Sắp có").
- Test cũ đổi có chủ đích: `shootout_test` kiểm "Đối kháng bị khóa tới G8" nay kiểm "đã mở".

Cổng 2 – cần chủ dự án:
1. Chơi thử: `godot --path game`, vào phòng, ra sân bóng rổ sau tòa C, E → Chơi Đối kháng → Đấu NPC 1v1 hoặc 2v2 → chọn độ khó.
   Phím: WASD chạy, giữ J rồi thả để ném (thả khi kim ở vùng xanh), chạm nhanh J giả ném, Shift lướt, Shift + J gần rổ úp rổ, K cướp, L/Space chặn, I chuyền.
2. Nhận xét cảm giác chơi và độ khó: mọi con số nằm ở `game/data/minigames/basketball/match.tres` và `ai_*.tres`.
3. Duyệt art: `game/art_source/char_athlete_v01/review/athlete_poses_4x.png`, `game/art_source/bb_versus_court_v01/review/court_scene_preview_2x.png`.
   Chỗ nên sửa tay trong Pixelorama: bàn tay (cánh tay kết thúc vuông), tư thế chặn và ăn mừng, chân lúc úp rổ, khuỷu tay khi chạy,
   da biến thể b lẫn với áo đỏ, gấu quần, bảng rổ và lưới, vệt bóng cây trên sân, tán lá hậu cảnh lặp 256 px, đường may bóng, bụi lướt.
4. Chưa dùng: `versus_dust_v01.png` (bụi lướt) và `versus_hoop_front_v01.png` (nửa trước vành) đã vẽ nhưng chưa gắn vào màn đấu.

## G9 – đã làm

Chi tiết: [BASKETBALL.md](BASKETBALL.md) mục 4.8; cách thử: [NETWORK_DEV.md](NETWORK_DEV.md) mục 5.

Quyết định đưa ra trong lúc làm G9:
- Mở phòng chờ phải đứng ở sân; mỗi sân mỗi phòng một trận; sân đang có trận thì người khác tự động vào xem.
- Lời mời chỉ là thông báo cho người được mời (họ tự đi tới sân); giới hạn 1 lời mời / 5 giây, dồn tối đa 2.
- Người rời trận (Rời trận hoặc rớt quá 30 giây) nhận điểm Elo của bên thua kể cả khi đội thắng.
- `friendships` đã có trong schema 4 (dùng ở G10).
- Tùy chọn chơi thử `--net-lag-ms` (bản phát hành bỏ qua).
- Test cũ đổi có chủ đích: `scores_test` so schema với hằng `SCHEMA_VERSION` thay cho số 3.

Chưa làm trong G9 (ghi cho G10/G11):
- Bảng BXH đặt trong thế giới cạnh sân và cạnh đàn (BXH hiện ở menu sân, màn chọn bài và màn kết quả).
- Số ping ở góc HUD (Figma ghi "Online · 62 ms").
- Phiên bản giao thức client/server (client cũ gặp server mới).
- Bụi lướt và nửa trước vành rổ chưa gắn vào màn đấu.

Cổng 3 – cần chủ dự án: làm theo NETWORK_DEV.md mục 5 (2 cửa sổ, `--net-lag-ms 100` đến `200`, Elo, rớt mạng rồi vào lại).

## G10 – đã làm

Chi tiết: [ARCHITECTURE.md](ARCHITECTURE.md) mục đầu; cách thử: [NETWORK_DEV.md](NETWORK_DEV.md) mục 6.

- **G10a:** `GameMenu` 5 tab thay luồng `PauseMenu` (PD-057); tab Bản đồ là bản đồ của level vẽ dưới thanh tab; Sổ tay (Figma 101:150);
  Cài đặt (60:168); HUD giờ Việt Nam, buổi, % khám phá; nơi đã đến lưu ở server; `GameplayRoot` còn đúng 150 dòng.
- **G10b:** bạn bè (PD-058): `FriendRules`, các hàm bạn bè của `AccountStore`, `ServerFriends`, `NetFriends`, tab Bạn bè (Figma 100:140),
  `FriendsWiring`, bạn bè đứng đầu danh sách mời ở phòng chờ trận.

Quyết định đưa ra trong lúc làm G10:
- Esc không dừng cây (game online); `PauseMenu` còn trong scene nhưng không nghe phím. `pause_flow_test` bị thay bằng `game_menu_test`;
  `readable_sign_test` và `wardrobe_screen_test` đổi có chủ đích theo PD-057.
- Tab Bản đồ dùng chính `CampusPixelMap` của level (đặt lại khung vẽ) thay vì một bản thứ hai nhúng trong menu.
- Lời mời kết bạn gửi theo **tên hiển thị của người cùng phòng** (tên không duy nhất trên toàn server; chưa có mã người chơi).
- Chờ 10 phút sau khi bị từ chối chỉ áp cho người bị từ chối; người từ chối vẫn gửi lời mời ngược lại được ngay.
- Giới hạn 10 lời mời tính riêng hai chiều: 10 lời đã gửi đang chờ, và 10 lời đang chờ ở người nhận.
- Giới hạn tần suất chỉ trừ lượt của lời mời hợp lệ (1 lời / 3 giây, dồn 3); gửi rồi hủy liên tục bị chặn ở lần thứ tư.
- Phòng riêng hiện là "Phòng riêng", không bao giờ kèm mã, kể cả phòng "Công khai".
- "Mời vào trận" ở tab Bạn bè: menu chỉ mở được khi đang đi lại, lúc đó người chơi không ngồi trong phòng chờ. Vì vậy nút này gửi
  một thông báo rủ chơi cho bạn cùng phòng (1 lần / 5 giây, dồn 2). Mời có kèm sân và kiểu trận vẫn làm ở phòng chờ (Figma 62:58).
- Ô avatar trong hàng bạn bè hiện chữ cái đầu của tên; chưa vẽ chân dung paperdoll thu nhỏ.

Chưa làm trong G10:
- Chưa ai bấm thử menu và tab Bạn bè trong cửa sổ game; mới có test tự động và một ảnh chụp tab Bạn bè so với Figma.
- Tìm bạn theo tên khi không cùng phòng, chặn người chơi, xem hồ sơ bạn.
- Vào thẳng phòng của bạn từ danh sách.
- Hộp thoại nhận vật phẩm (ONLINE_PLAN mục F): vẫn dùng thông báo góc phải.

## G8R – đã làm

Nhánh `feat/g8r-side-view`. Luật, art và màn đấu: [BASKETBALL.md](BASKETBALL.md) mục R (màn đấu ở R.10).

- `63a3b5b`, `3aa145a`: phân tích, PD-059, art chibi v01 và Figma v2.
- `ef4f3c1`: lõi 1v1 nhìn ngang (đồng hồ 60 giây + hiệp phụ, nhảy, năng lượng, Siêu ném, AI một trục), online 1v1.
- `fc72ee6`: sân nhìn ngang v02 vẽ bằng script (vành cao 150 px, bóng 16 px, nền dịu hơn, hiệu ứng).
- `45fcf8c`: Athlete v02 64×96 (khung xương ghép từ bộ phận pixel vẽ tay, chỉnh trong Pixelorama).
- `21dcf5c`: màn đấu dùng art v02, HUD theo Figma 16 v2, cảm giác chỉ ở phần nhìn, chữ menu theo Figma v2. Thêm `side_view_test`.
- Lượt chỉnh sau `21dcf5c` (chưa commit):
  - chữ nổi, đếm ngược và banner vẽ bằng font pixel phóng nguyên lần, viền mực dày, có bóng; không đè lên nhau;
  - nền các menu đối kháng là sân v02 làm mờ (`SideCourt` standalone);
  - dải phím 24 px, phím `compact` 15 px, cách đều;
  - thanh lực nằm trên thẻ tên, hai thẻ tên gần nhau thì tách sang hai bên;
  - thêm `data/minigames/basketball/*.json` vào `include_filter` của bản Web.
- Đã kiểm: số trên áo xanh là "3" (bị tay che một phần ở khung siêu ném), không phải glyph sai.
- Chưa làm: điều khiển cảm ứng (frame 17), mục "giảm chuyển động" trong Cài đặt, look thật của người chơi online khác (server chưa gửi look trong trận).

## Cổng 4 – đã duyệt 2026-11-17

Chủ dự án duyệt menu, bạn bè và báo cáo tổng. Các bước dưới đây vẫn là việc nên làm trước khi merge.


1. Làm theo [NETWORK_DEV.md](NETWORK_DEV.md) mục 6 với hai cửa sổ: menu 5 tab, phím M, đồng hồ, gửi / chấp nhận / từ chối / hủy / xóa bạn,
   trạng thái online và phòng, mời vào trận, danh sách mời ở phòng chờ.
2. Duyệt giao diện tab Bạn bè, Sổ tay, Cài đặt so với Figma 100:140, 101:150, 60:168.
3. Quyết các mục còn mở bên dưới.
4. Thứ tự merge đề nghị: mở PR lần lượt `feat/g7-piano` → `feat/g8-versus-offline` → `feat/g9-versus-online` → `feat/g10-ui-friends`
   (mỗi nhánh tạo từ nhánh trước). Chưa nhánh nào được push.

## Mục còn mở cho chủ dự án (gom từ G7–G10)

1. Nghe thử tiếng đàn tổng hợp và chơi thử một bài, kể cả trên bản Web.
2. Thêm glyph "ü" vào font Uiters Pixel (phải sinh lại asset font có sẵn) hay giữ "Fur Elise".
3. Duyệt art vẽ bằng script: góc đàn, tai nghe, Athlete, sân đối kháng (danh sách chỗ nên sửa tay ở mục G7 và G8 phía trên).
4. Cảm giác chơi và độ khó đối kháng: số nằm ở `match.tres` và `ai_*.tres`.
5. Nếu Godot editor đang mở project lúc các nhánh này được checkout: tải lại scene từ đĩa, đừng lưu đè.

## Việc còn lại cho G11 (ngoài phạm vi G7–G10)

- **Phát hành:** Dockerfile server headless, volume SQLite và sao lưu, TLS cho `wss`, export Web có Google Sign-In, APK Android.
  Bản phát hành không được bật `--dev-login`; Client Secret không nằm trong repo hay bản Web.
- **Cảm ứng:** HUD cảm ứng đối kháng (Figma 63:201), 7 làn chạm cho piano, tab Android ở trang cách chơi, nút Cài đặt trong tạm dừng trận.
- **Giao thức:** số phiên bản client/server để client cũ không nối vào server mới.
- **HUD:** số ping ("Online · 62 ms").
- **Trong thế giới:** bảng BXH cạnh sân và cạnh đàn (BXH hiện chỉ ở menu sân, màn chọn bài, màn kết quả).
- **Art chưa gắn:** `versus_dust_v01.png` (bụi lướt), `versus_hoop_front_v01.png` (nửa trước vành rổ).
- **Chưa test:** luồng vào lại trận ở mức shell; bản Web của trận online, của piano trong phòng, và của nhánh G10; mạng chậm thật;
  20 người cùng phòng (`docs/PLAYTEST_ONLINE.md` chưa có).
- **Bạn bè:** tìm bạn ngoài phòng, chặn, vào phòng của bạn, chân dung trong danh sách.
