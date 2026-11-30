# Kế hoạch giao diện cảm ứng (Web mobile trước, APK sau)

> Trạng thái: **Đã triển khai trên nhánh `feat/android-touch-ui` (2026-11-25)** — bao gồm Pha 1–4 (`TouchSettings`, `CampusTouchHud`, `VersusTouchHud`, `FootballTouchHud`, `PianoTouchHud`) và chuyển đổi toàn bộ màn Figma `A00–A42` (trừ `A01`/`A03` chưa có art mới theo rule `AGENTS.md` và `A41` Hiệp 3 đã bỏ). Chờ test tay trên điện thoại thật qua bản export Web.

## 1. Mục tiêu và hướng đã chốt

- **Đích đầu tiên là bản Web chạy trên trình duyệt điện thoại** (Chrome Android, Safari iPhone), chưa làm APK. Lý do
  (chủ dự án đồng ý ngày 2026-11-24):
  - Không phải cài: gửi link là chơi; mỗi lần deploy bản mới, người chơi tải lại trang là có bản mới.
  - Đăng nhập Google UIT đã chạy trên bản Web (`google_sign_in_web.gd`, `web/shell.html`). Bản APK hiện **không có
    đường đăng nhập** (`login_screen.gd` chỉ có Web và `--dev-login`).
  - APK phải cài lại mỗi lần cập nhật (hoặc qua Google Play / gói `.pck`), và cần thêm kiểm tra phiên bản
    client–server (G9 chưa có).
- Bộ nút cảm ứng làm cho Web mobile **dùng lại nguyên vẹn** cho APK sau này.
- Phạm vi: toàn bộ game. Gồm khám phá campus và HUD chung, Đối kháng bóng rổ, Head Football, Piano, kiểm tra Ném bóng.
- **Khi nào hiện nút:**
  - Điện thoại: tự hiện bộ nút hợp với màn đang mở.
  - PC: mặc định ẩn, chơi bằng bàn phím như cũ.
  - Test trên PC: Menu (Esc) → Cài đặt → **Điều khiển cảm ứng: Tự động / Bật / Tắt** (lưu ở `LocalSettings`).

## 2. Kiến trúc đề xuất (PD-068, chờ duyệt)

Theo `AGENTS.md`: không thêm autoload, không tra `/root`, không đổi lõi mô phỏng (`Player`, `MatchSim`,
`FootballMatch`, `PianoJudge`).

1. **Widget dùng chung** (`game/scripts/ui/touch/`):
   - `VirtualStick` và `TouchActionButton` là `Control` tự vẽ theo `docs/art/UI_STYLE.md`, vùng chạm ≥ 40×40 px (ở
     viewport 640×360).
   - **Mỗi widget tự đọc `InputEventScreenTouch` / `InputEventScreenDrag` theo `event.index`**. Lý do: Godot chỉ giả
     lập chuột từ ngón đầu tiên, nên `Button` thường không cho vừa giữ cần gạt vừa bấm nút. Thêm chuột để test trên PC.
   - Bơm vào `InputMap` bằng **`Input.parse_input_event(InputEventAction)`** cho cả nhấn và nhả. Một cách duy nhất này
     cập nhật `Input.is_action_pressed` (Player, `LocalInput`, `FootballVersusScreen._buttons`) và cũng tới được các
     `_input` / `_unhandled_input` (`InteractionDetector`, `GameMenu`, `PianoScreen`, `FootballVersusScreen._input`).
     Cần gạt dùng `strength` của action.
   - Ẩn widget, đổi mode hay rời cây thì **nhả mọi action đang giữ** (`release_all()`), tránh kẹt phím.
2. **`TouchSettings`** (hàm tĩnh, đọc `LocalSettings` mục `settings`, khóa `touch_mode`: `auto` / `on` / `off`, mặc
   định `auto`). `auto` bật khi:
   - `OS.has_feature("web_android")`, `OS.has_feature("web_ios")` hoặc `OS.has_feature("mobile")`; **hoặc**
   - game nhận được lần chạm màn hình đầu tiên trong phiên.
   Không dùng riêng `DisplayServer.is_touchscreen_available()` vì laptop Windows có màn cảm ứng cũng trả về `true`.
3. **Mỗi màn có HUD cảm ứng riêng**, tự ẩn/hiện theo `TouchSettings` và `ModeController.Mode` / trạng thái màn.

## 3. Lộ trình

### Pha 0: Thử nghiệm Web mobile (khoảng nửa ngày, làm trước mọi pha)

Mục đích: xác minh những điều plan đang giả định, trên điện thoại thật, trước khi làm nhiều màn.

- Tìm hoặc cài Godot 4.7.2 trên máy dev (máy Windows này chưa tìm thấy); cài export template Web 4.7.2.
- Xuất bản Web hiện có, chạy server dev và mở trên điện thoại cùng mạng Wi-Fi (`?server=ws://<ip-máy>:9080`), hoặc
  qua Cloudflare quick tunnel (`wss`) như G1 ([NETWORK_DEV.md](NETWORK_DEV.md)).
- Một cảnh thử: một cần gạt và hai nút. Kiểm tra:
  - đa chạm (giữ cần gạt và bấm nút cùng lúc) trên Chrome Android và Safari iPhone;
  - `OS.has_feature("web_android")` / `"web_ios"` trả về đúng;
  - đăng nhập Google (`ux_mode: popup`) trên trình duyệt điện thoại;
  - bàn phím ảo khi chạm vào ô chat / tên / mã phòng (`html/experimental_virtual_keyboard`, hiện là `false` trong
    `export_presets.cfg`);
  - xoay ngang, thanh địa chỉ trình duyệt, viền đen (stretch `integer` 640×360 trên màn 20:9), tai thỏ;
  - âm thanh bắt đầu sau lần chạm đầu.
- Kết quả ghi vào cuối file này; chỉnh lại các pha nếu có giả định sai.

### Pha 1: Nền tảng, Cài đặt và Khám phá campus

- **Tạo mới:**
  - `scripts/state/touch_settings.gd`; `scripts/ui/touch/virtual_stick.gd`, `touch_action_button.gd`;
  - `scripts/ui/touch/campus_touch_hud.gd`, `scenes/ui/touch/campus_touch_hud.tscn`;
  - `tests/touch_controls_test.gd` (`SceneTreeTest`), thêm vào `validate.yml`.
- **Sửa:**
  - `settings_page.gd`, `game_menu.tscn`: hàng **Điều khiển cảm ứng** trong tab Cài đặt.
  - `game_shell.gd`, `game.tscn`: gắn `CampusTouchHud` vào `HUD`; hiện khi `EXPLORE` và không gõ chat; ẩn `KeyHints`
    khi cảm ứng bật.
  - **Những chỗ phím ảo chưa tới được** (tìm ra khi rà code):
    - `sign_view.gd` và `campus_pixel_map.gd` chỉ nghe `_unhandled_key_input`, nên không nhận `InputEventAction`. Đổi
      sang `_unhandled_input` (giữ thứ tự xử lý hiện có) hoặc thêm nút **Đóng** chạm được.
    - `dialogue_box.gd`: chạm vào hộp thoại để qua câu (hiện chỉ nghe `interact` / `ui_accept`).
    - `chat_panel.gd`: nút **Chat** trên HUD để mở; nút **Đóng** để đóng (hiện cần T/Enter/Esc). Chạm vào ô đã mở được
      chat (`focus_entered`).
  - `export_presets.cfg` (preset Web): xem xét bật `html/experimental_virtual_keyboard` theo kết quả Pha 0.
  - `web/shell.html`: lớp phủ **"Xoay ngang điện thoại"** khi màn đứng; giữ `touch-action: none` có sẵn.
- **Bố cục `CampusTouchHud`:**
  - Trái dưới: `VirtualStick` (8 hướng, `move_*`), không đè `ChatPanel`.
  - Phải dưới: **E** (sáng khi có thứ để tương tác), **Bản đồ** (chỉ khi level có bản đồ), **Menu**, **Chat**.
  - Mọi nút nằm trong khung 640×360 (viền đen ngoài khung không chạm được).
- **Tiêu chí đạt:**
  - Cảm ứng `Bật` trên PC: kéo cần gạt bằng chuột thì nhân vật đi; E nói chuyện với NPC, qua cửa, đọc và đóng biển;
    chạm hộp thoại qua câu; mở và đóng bản đồ, menu, chat.
  - `Tắt`: không có nút nào, `KeyHints` hiện lại.
  - Vào `DIALOGUE` / `MENU` / `MAP` / `MINIGAME`: HUD ẩn và không còn phím nào bị giữ.
  - Trên điện thoại thật (Web): đi hết nhiệm vụ "Trở thành Uiter" chỉ bằng chạm.

### Pha 2: Đối kháng bóng rổ (Figma 112:294 / 63:201)

- **Tạo mới:** `view/versus_touch_hud.gd`, `versus_touch_hud.tscn`, `tests/versus_touch_test.gd`.
- **Sửa:**
  - `versus.tscn`, `versus_screen.gd`: gắn HUD; ẩn khi tạm dừng.
  - `versus_how_to.gd` / `.tscn`: mở tab **Android** (hiện đang khóa "Sắp có"), vẽ sơ đồ nút.
  - `versus_tutorial.gd`: nút **Bỏ qua** cho phần xem mẫu (hiện chỉ Enter / `ui_accept`).
- **Bố cục:**
  - trái: ← → và nút xuống (`move_down`: giả ném / thế thủ);
  - phải: **Ném** (`bb_throw`, nút lớn), **Nhảy** (`bb_jump`), **Cướp** (`bb_steal`), **Lướt** (`bb_dash`),
    **Siêu ném** (`bb_super`, sáng khi đầy năng lượng);
  - góc trên: **Tạm dừng**.
- **Tiêu chí đạt:** làm được mọi động tác của `LocalInput` bằng chạm (giữ Ném để căn thanh lực, chạm đúp hướng để lướt);
  `versus_test`, `side_view_test`, `versus_netcode_test`, `tutorial_test` không đổi số kiểm.

### Pha 3: Head Football

- **Tạo mới:** `head_football/view/football_touch_hud.gd`, `.tscn`, `tests/football_touch_test.gd`.
- **Sửa:** `football_versus.tscn`, `football_versus_screen.gd`; tab Android trong `football_how_to.tscn`; nút Bỏ qua
  trong `football_tutorial`.
- **Bố cục:** trái ← → (`hf_p1_left/right`); phải **Sút**, **Nhảy**, **Siêu sút** (`hf_p1_kick/jump/super`);
  **Tạm dừng**.
- Lần nhấn ngắn giữa hai tick đi qua `_input` (`_pressed_between_ticks`), nên phải bơm bằng `parse_input_event`
  (đã theo mục 2).

### Pha 4: Piano và Ném bóng

- **Tạo mới:** `piano/view/piano_touch_hud.gd`, `.tscn`, `tests/piano_touch_test.gd`.
- **Sửa:**
  - `piano_screen.tscn` / `.gd`: 7 phím chạm `pn_lane_0…6` thẳng dưới 7 làn (khung làn rộng 280 px, mỗi làn khoảng
    40 px), giữ được và **đa chạm** cho hợp âm ở mức Khó; nút **Tạm dừng**.
  - `piano_calibration.gd`: vùng chạm để gõ nhịp (hiện chỉ nghe phím).
  - Ném bóng: vuốt đã chạy bằng chuột giả lập từ chạm. Chỉ kiểm tra cỡ nút tạm dừng trong `shootout_hud.tscn`.
- Độ trễ chạm trên điện thoại khác PC; màn Hiệu chỉnh có sẵn sẽ bù.

### Sau này: APK

- Hạ tầng APK cơ bản đã dựng (lát cắt 1–4 bên dưới, chưa bật Google Sign-In OAuth): preset `"Android"`,
  giữ màn hình sáng, khóa xoay ngang cảm biến, safe-area tai thỏ, nút Back → `pause` / `MobilePlatform`,
  và nút fallback `"Xem thử trường (không lưu)"` trên `LoginScreen`. Còn chờ plugin Google Sign-In và
  kiểm tra phiên bản client–server trước phát hành.

## 4. Rủi ro và kiểm tra

- **Rủi ro:**
  - Kẹt phím ảo: `release_all()` khi ẩn, khi đổi mode và trong `_exit_tree()`.
  - Nút che `ChatPanel` / `QuestHud` trên 640×360: chừa lề, ẩn HUD khi đang gõ chat.
  - Làm đổi thứ tự xử lý Esc / E khi sửa `sign_view.gd`, `campus_pixel_map.gd`: chạy `readable_sign_test`,
    `gameplay_loop_test`, `game_menu_test`.
  - Test UI cũ đếm số node hoặc kiểm tra `SettingsPage`, `VersusHowTo`: chạy lại cả bộ sau mỗi pha.
- **Lệnh kiểm tra sau mỗi pha:**
  - Python trong `assets.yml`.
  - `godot --headless --path game --editor --quit` và `--quit-after 60`.
  - Suite mới, cùng `scene_load_test`, `ui_screens_test`, `game_menu_test`, `gameplay_loop_test`, `readable_sign_test`,
    `chat_panel_test`, `versus_menus_test`, `versus_test`, `tutorial_test`, `football_versus_test`,
    `football_menus_test`, `piano_test`.
  - Chạy tay trên điện thoại thật (Web) theo tiêu chí đạt của pha.
  - Cập nhật `PATTERN_DECISIONS.md` (PD-068), `ARCHITECTURE.md`, `PROJECT_STATUS.md`.

## 5. Kết quả Pha 0 & Chuyển đổi Figma A00–A42 (2026-11-25)

- **Đã làm trong code & tự kiểm (`touch_ui_conversion_test.gd`, `touch_controls_test.gd`, `versus_touch_test.gd`, `football_touch_test.gd`, `piano_touch_test.gd`, `tests/test_web_shell.py`):**
  - Web shell (`game/web/shell.html`, `export_presets.cfg`): lớp phủ `#uiters-rotate` `"Xoay ngang điện thoại"` ở màn đứng và `html/experimental_virtual_keyboard=true`.
  - Onboarding (`A03–A07`): nút chạm 44 px ở Title/Login/Connection; Tạo nhân vật & Chọn phòng thêm `TouchComposeBar` ghim trên cùng tránh bàn phím ảo và cập nhật live.
  - Campus & Menu (`A08–A17`, `A28`): `CampusTouchHud` 44×44 (`Bản đồ`), `Toast.MAP_UNLOCKED_TOUCH`/`PLAY_SPOTS_TOUCH`, `InteractionPrompt` ẩn `[E]`, `QuestHud` chạm chip/thẻ, `DialogueBox` lựa chọn 40 px, `SignView` chạm nền + nút `Đóng`, `ChatPanel` dời lên nửa trên khi mở + nút `Gửi`, `GameMenu`/`WardrobeScreen`/`FriendsPage`/`SettingsPage` thích ứng chạm.
  - Minigame & Lớp học (`A18–A27`, `A30–A42`): Shootout `PauseButton` 44×44 chạm lần 2 tiếp tục, `TouchUi.apply_back_panel` (`‹ Quay lại`), `VersusModeMenu` chạm thẻ chọn chế độ, `VersusHowTo` mặc định tab `Android` kèm sơ đồ nút mini, `PianoMenu` `Đóng` + chạm đúp phát, `PianoTouchHud` 7 phím `Đô..Si` & `II` 44×44, `PianoCalibration` nút `CHẠM`, `ClassroomScreen` nút `Rời lớp`, ô 290×42 ẩn số, `Giơ tay` 64×64, `Đúng`/`Sai` và `Có!` (không mở lại `A41` Hiệp 3 đã bỏ; giữ nguyên art Title vì thiếu `A01`/`A03` theo `AGENTS.md`).
- **Còn chờ kiểm tra tay trên điện thoại thật:** test Web export bằng trình duyệt Chrome Android / Safari iOS (bàn phím ảo thực tế, popup Google OAuth, tai thỏ, xoay ngang).

## 6. Thiết kế Figma (A00–A42, 2026-11-25)

File Figma `x5P1rmDvcDGn8Jp3A7Yxiz`, section **"Android – cảm ứng (A00–A42)"** (node `171:2740`, dưới các màn cũ),
flow prototype **"Android – cảm ứng"** bắt đầu ở A01.

- **Khung:** điện thoại 20:9 ngang 1600×720 (thang ×2: 1 px game = 2 px Figma). Vùng game 1280×720 ở giữa; viền đen
  160 px mỗi bên (stretch `integer` trên máy 2400×1080). Có lỗ camera và thanh cử chỉ hệ thống ở giữa đáy: không đặt nút
  ở đó.
- **Component** (trong A00): `Touch/Nút` (Cỡ 44 | 64 × Thường | Nhấn | Sáng | Khóa, thuộc tính chữ `Nhãn`) vẽ như
  `touch_action_button.gd`; `Touch/Cần gạt` (Nghỉ | Đang kéo) như `virtual_stick.gd`; `Android/Viền 20:9` (đặt trên
  cùng mỗi khung, có lớp "Vùng an toàn 16 px" ẩn). Biến màu mới trong "UI gỗ": `trạng thái/khóa`, `trạng thái/khóa viền`,
  `chữ/khóa`.
- **Nền mỗi màn** là bản nhân bản của màn PC tương ứng; chỉ thay gợi ý phím bằng nút chạm. Không vẽ art mới; logo UIT và
  key art Sân cờ lấy từ `game/assets/ui/`.

| Màn | Node | Nội dung |
|---|---|---|
| A00 Thành phần cảm ứng | `171:2741` | Component nút, cần gạt, viền 20:9 |
| A01 Màn logo · Nhấn để bắt đầu | `172:2742` | Splash trắng, chạm bất kỳ đâu |
| A02 Xoay ngang điện thoại | `172:2756` | Lớp phủ khi máy dựng đứng (khung 720×1600) |
| A03 Màn tiêu đề | `172:2768` | Bắt đầu, Toàn màn hình (không có Thoát trên Web) |
| A04 Đăng nhập Google UIT | `172:2785` | Ẩn nút khách và Cài đặt; nút Google cao 44 px |
| A05 Lỗi kết nối | `172:2833` | Thử lại, Xem thử trường (không lưu) |
| A06 Tạo nhân vật | `172:2890` | Như màn 02; mũi tên ‹ › 32 px game, ô màu 24 px, vùng chạm mở rộng tới 44 px |
| A07 Chọn phòng · đang nhập mã | `172:3026` | Thanh soạn ở trên + bàn phím Android |
| A08 HUD khám phá campus | `175:2779` | Cần gạt; lưới Chat, Bản đồ, Menu, E |
| A09 HUD gần NPC/đồ vật | `175:2931` | Nút E trạng thái Sáng |
| A10 Hội thoại + lựa chọn | `175:3083` | Ẩn nút; lựa chọn cao 40 px game |
| A11 Biển hiệu cận cảnh | `175:3223` | Nút Đóng thay "[E] Đóng" |
| A12 Chat đang gõ + bàn phím | `175:3361` | Thanh soạn + nút Gửi |
| A13–A17 Menu 5 tab | `175:3563`, `175:3670`, `175:3794`, `175:3897`, `175:4078` | Nút Đóng 44 px; A17 có hàng "Cảm ứng: Tự động / Bật / Tắt" |
| A18 Bóng rổ · Ném bóng | `178:2902` | Nút II 44 px, gợi ý vuốt |
| A19 Bóng rổ đối kháng · HUD | `178:3156` | ← ↓ →; Ném (64), Nhảy, Cướp, Lướt, Siêu ném; II |
| A20 Bóng rổ · Cách chơi Android | `178:3292` | Sơ đồ nút + bảng ý nghĩa |
| A21 Head Football · HUD | `178:3450` | ← →; Sút (64), Nhảy, Siêu sút; II |
| A22 Head Football · Cách chơi Android | `178:3498` | Như A20 |
| A23 Piano · Chọn bài | `179:2975` | Bỏ dải phím Enter/Esc, nút Đóng |
| A24 Piano · HUD 7 phím chạm | `179:3108` | 7 phím 40×44 px game dưới 7 làn; II |
| A25 Piano · Hiệu chỉnh độ trễ | `179:3270` | Vùng chạm gõ nhịp |
| A26 Minigame · Tạm dừng | `179:3332` | Mẫu chung |
| A27 Lớp học · Hiệp 1 | `179:3529` | Chạm ô đáp án; nút Giơ tay (Hiệp 2–3) |

| A28 HUD có nhiệm vụ + thông báo | `186:3253` | Thẻ QuestHud; chip "Nhiệm vụ" chạm được (thay "[Tab] Nhiệm vụ"); toast "Đã có bản đồ: chạm nút Bản đồ" |
| A29 Piano · Kết quả | `186:3395` | Như màn 06 |
| A30 Bóng rổ · Ném bóng · Tạm dừng | `186:3497` | Bỏ "Esc Tiếp tục"; II trạng thái Nhấn |
| A31 Bóng rổ · Ném bóng · Kết quả | `186:3768` | Như màn 08 |
| A32 Đối kháng · Chọn kiểu đấu | `186:3870` | "‹ Quay lại" chạm được thay Esc |
| A33 Đối kháng · Đấu máy: độ khó | `186:3945` | Như trên |
| A34 Đối kháng · Phòng chờ trận | `190:3315` | Như trên |
| A35 Đối kháng · Kết quả + Elo | `190:3424` | Như màn 19 v2 |
| A36 Head Football · Chọn chế độ | `190:3524` | Đấu máy 1v1, Online (khóa), Học chơi |
| A37 Head Football · Đấu máy: độ khó | `190:3557` | 3 mức + luật; "Siêu sút (I)" thành "nút Siêu sút" |
| A38 Head Football · Kết quả | `190:3588` | Tỉ số + bảng thống kê của football_result (số minh họa) |
| A39 Lớp học · Sảnh chờ | `190:3631` | Cần gạt; E "Ngồi vào chỗ"; nút Rời lớp |
| A40 Lớp học · Hiệp 2 | `190:3935` | Ẩn phím 1–4; Đúng/Sai trong bảng Đoán |
| A41 Lớp học · Hiệp 3 | `190:4256` | Chạy tới thảm bằng cần gạt |
| A42 Lớp học · Bục + kết quả buổi | `190:4352` | Như màn 31 |

Nền Head Football (A21, A22, A36–A38) ghép từ art có sẵn đúng như `football_pitch_view.gd` vẽ: các lớp
`bb_side_v02_bg_*`, khung thành `fb_goal_v01`, cầu thủ `athlete_fb_*` (khung kick_drive 0), phóng ×2 không làm mịn.
Không vẽ art mới.

Còn để sau: Head Football hướng dẫn từng bài (football_tutorial), lớp học các màn phụ (lật đáp án, câu hỏi vàng,
câu hỏi xem clip, đuổi hình bắt chữ, bảng xếp hạng): bố cục giống A27/A40, không có điều khiển mới.

## 7. Chuẩn bị App Android thuần — APK chưa Google OAuth (2026-11-27, đồng bộ `main` 2026-11-30)

- **Điều hướng Back & safe area (`scripts/ui/touch/mobile_platform.gd`, `scripts/boot/boot_splash.gd`, `scripts/ui/title_screen.gd`, `scripts/main/game_shell.gd`, `scripts/ui/touch/campus_touch_hud.gd`):**
  - Helper tĩnh `MobilePlatform` (không autoload, giữ nguyên `PD-009`) tắt auto-accept-quit trên Android và định tuyến `NOTIFICATION_WM_GO_BACK_REQUEST`: bỏ qua intro trên `BootSplash` → thoát trên `TitleScreen` → trên `GameShell` đóng `TouchComposeBar` đang mở trước → thoát màn onboarding (`ConnectionScreen`/`LoginScreen`/`CharacterScreen`/`RoomScreen`) về `TitleScreen` → giữ nguyên hội thoại NPC đang mở → phát action `&"pause"` cho tầng HUD/Menu/Map/Minigame/Classroom (`WardrobeScreen` / `GameMenu` mở khi đang tự do đi dạo).
  - `CampusTouchHud.apply_safe_area()` dịch lề theo `MobilePlatform.safe_area_insets()` khi thiết bị có cutout/tai thỏ, giữ nguyên `0` trên desktop và headless.
- **Thích ứng màn hình Android native (`settings_page.gd`, `login_screen.tscn`, `login_screen.gd`):**
  - Ẩn dòng `Toàn màn hình` trên `SettingsPage` khi `OS.has_feature("android")`; giữ nút `Thoát` trên `TitleScreen` (nút `Toàn màn hình` ở `TitleScreen` đã được bỏ trên `main`).
  - Khi chưa có Google Sign-In plugin và server tắt `--dev-login`, `LoginScreen` hiển thị `ANDROID_OAUTH_PENDING` (`"Đăng nhập Google trên app Android sắp có"`) kèm nút `%Offline` (`"Xem thử trường (không lưu)"`) trong `StudentCard` panel, nối vào `GameShell` để vào tham quan campus không bị kẹt.
- **Cấu hình & Export (`game/project.godot`, `game/export_presets.cfg`):**
  - Khóa `window/handheld/orientation=4` (sensor landscape), bật `keep_screen_on.mobile=true` và `import_etc2_astc=true`, dùng icon app UIT `app_icon_uit_v02.png` từ `main`.
  - Debug APK mặc định nối `ws://127.0.0.1:9080` qua `adb reverse tcp:9080 tcp:9080`; sẵn sàng override `uiters/network/server_url.android_hosted="wss://uiters.vinci-048.tech/ws"` cho export có custom feature `android_hosted`.
  - Preset `"Android"` (`[preset.4]`) dùng `arm64-v8a`, quyền `INTERNET`, exclude `tests/*,scenes/tests/*,addons/godot-sqlite/*`, include đủ `data/minigames/badminton/*.json` và `BE_VIETNAM_PRO_OFL.txt`, không lưu keystore/mật khẩu vào Git.
- **Kiểm thử tự động:** `game/tests/android_platform_test.gd` (trong `game/tests/suites.txt`) và `tests/test_android_export.py`.
