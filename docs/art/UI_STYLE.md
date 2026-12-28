# Phong cách UI: "Sổ tay gỗ" (UI-1)

> **Font:** chữ thân, chữ UI và mọi tiêu đề dùng **Be Vietnam Pro** (PD-072, mục 5); chỉ logo
> (`OnlineLogo`) và vài chữ pixel vẽ bằng code còn dùng **Uiters Pixel** (manifest `ui_font_uiters_pixel`).

Trạng thái: **đã chốt hướng** (UI-1, 06/11/2026). Đây là spec cho các slice UI (HUD quest, hộp thoại,
prompt [E], Sổ tay, menu tạm dừng). Đã triển khai: font
Uiters Pixel, `game/assets/ui/ui_theme.tres` (GUI custom theme của project), hộp thoại,
prompt [E], HUD quest (UI-4, UI-5), màn hình tiêu đề, menu tạm dừng và khung Sổ tay (UI-6). Trang xem thử mọi mẫu: `game/scenes/tests/ui_gallery.tscn` (ảnh trong
`docs/art/ui_font_test/`: `ui_gallery_{1x,2x}.png`, `title_screen_{1x,2x}.png`). Quy tắc pixel chung vẫn theo
[STYLE_GUIDE.md](STYLE_GUIDE.md).

> **Ngoại lệ màu trắng (chủ dự án, 25/11/2026):** màn tải Web, màn logo (boot splash) và icon game dùng nền trắng
> `#ffffff`, ngoài palette `upl_core_v1`; không áp dụng cho các màn khác.
> **Ngoại lệ logo thương hiệu (chủ dự án, 11/12/2026):** trang Cài đặt › Liên kết dùng logo chính thức có màu của
> Google (`ui_brand_google_v01`) và Discord (`ui_brand_discord_v01`, nền Blurple `#5865F2`), ô 20×20, lọc nearest, giữ
> nguyên hình và màu. Mỗi dịch vụ một thẻ `UiCard`: logo, tên đậm và trạng thái `OnlineMeta`, nút bên phải; nút
> Kết nối / Thử lại là `OnlinePrimary`. Trang kết quả liên kết trong trình duyệt dùng biểu tượng Discord trắng trên
> Blurple. Không dùng màu thương hiệu ở chỗ khác.

> **28/11/2026 (chủ dự án, bản production):**
> - **Màn logo:** khẩu hiệu viết hoa "CHỌN UIT, CHỌN ĐỂ DẪN ĐẦU" và dòng "NHẤN ĐỂ BẮT ĐẦU" dùng Uiters Pixel Bold
>   16 px (chữ khối như chữ "UIT" trong logo), vẫn màu xanh logo `#0954d3`. Màn tải Web không còn dòng "Dự án của
>   sinh viên UIT…"; tiêu đề tab là "UITERS SIMULATOR". Dưới thanh tải: dòng "Đang tải… 42% · 6,2 trên 14,8 MB" (đúng số MB trình
>   duyệt phải tải) và một câu về trường đã có nguồn trong `docs/CAMPUS_REFERENCE.md`: "Bạn có biết? Vào trường, sinh
>   viên UIT phải đeo thẻ sinh viên." Khi tải lỗi, câu này ẩn đi.
> - **Màn tiêu đề:** không còn nút "Toàn màn hình" (vẫn có trong Esc → Cài đặt). Khung nút rộng vừa các nút đang hiện.
> - **Đăng nhập = thẻ sinh viên UIT.** Nền là ảnh Sân cờ của màn tiêu đề (`ui_title_flag_yard_v01`) dưới lớp phủ
>   `#222034` alpha 0.50. Khung rộng 480, viền mực 2 px, nền giấy: thẻ sinh viên bên trái, phần giới thiệu bên
>   phải. Trên thẻ, dải đầu **xanh UIT `#0954d3`** (viền dưới `#0f2c96`) với chữ "UITERS" Uiters Pixel Bold 32 màu
>   trắng và "THẺ SINH VIÊN"; ô ảnh thẻ là chân dung linh vật **Đậu Đậu** 88×88 đúng từng pixel
>   (`ui_portrait_dau_dau_v01`, đang chờ duyệt), dòng tên là "ĐẬU ĐẬU"; Khoá, ngành và MSSV để trống. Dưới thẻ: nút
>   "Đăng nhập bằng Google" (ô 296×30, căn giữa; trên Web nút của Google có khung riêng nên ô không vẽ khung, trừ lúc đang chờ đăng nhập) và liên
>   kết "Quyền riêng tư" căn giữa. Nút "Quay lại" ở góc dưới trái đối xứng với "Cài đặt" ở góc dưới phải.
>   Phần giới thiệu để người lạ biết ngay đây là gì, căn trái (`UiVStackLoose`): tên "UITERS SIMULATOR"
>   (`OnlineHeading`, 20 px) và câu "Đi học ở UIT, phiên bản pixel"; dưới là ba ô ảnh 64×48 bằng nhau, cách 4 px, viền
>   mực 1 px (`UiOutline`), nhãn `OnlineTitle` căn giữa: "Chơi bóng", "Đánh đàn", "Gặp bạn". Ảnh cắt từ cảnh thật trong
>   game, đúng từng pixel, đứng yên: rổ và bóng ở sân ngang (`bb_side_v02_*`, đúng vị trí trong layout), cây đàn ở sảnh
>   Tòa A (`toa_a_f1_ground_v01`, `prop_toa_a_piano_v01`), hai người (`paperdoll.tscn`, mặc như An và Huy) trước cổng A
>   (`ui_album_places_v01`).
>   Không còn "v0.1" và "Chỉ nhận email @gm.uit.edu.vn". **Đây là ngoại lệ của mục 1** (không dùng xanh dương): xanh
>   UIT chỉ dùng trên tấm thẻ này, đúng quy tắc "dải màu thương hiệu chỉ cho vật mang thương hiệu UIT" của STYLE_GUIDE.
>   Thay cho khung Figma 56:42.
> - **HUD trong phòng gọn lại** để nhường màn hình cho campus (thay số đo ở mục "HUD trong phòng"). Biến thể theme mới
>   `HudChip`: nền giấy, viền gỗ 1 px, lề trong 6/2. Các thẻ cách mép 8 px.
>   - Phòng: một dòng "Phòng UIT chung · 8/20" (phòng riêng thêm nút "Chép link", bản không có trang Web thì "Sao chép mã").
>   - Đồng hồ: một dòng "T7 28/11 · 01:26"; dòng "Đêm · Khám phá 44%" chỉ hiện 4 giây khi buổi hoặc phần trăm đổi,
>     hoặc khi rê chuột vào hay bấm vào đồng hồ (02/12).
>   - Trong nhà, dưới dòng giờ luôn có dòng tên tòa và tầng "Tòa C tầng 2" (kiểu `OnlineMeta`, căn phải, là
>     `display_name` của level); ngoài campus không có dòng này (06/12).
>   - Chat: khi đóng (có bàn phím) chỉ còn thẻ phím "Enter Chat"; có tin mới thì hiện 2 dòng cuối trong 8 giây rồi ẩn.
>     Mở ra là khung gỗ rộng 264 px (mục "HUD trong phòng"). (01/12: trên màn cảm ứng khung cũng thu gọn; nút Chat mở khung.)
>   - Phím nhanh: thẻ mỏng; chữ "Bản đồ", "Menu" luôn hiện (07/12).
>   - Thẻ nhiệm vụ và thanh emote cùng kiểu: giấy, viền gỗ 1 px (07/12).
>   - Không có hiệu ứng mờ dần: thẻ hiện hoặc ẩn hẳn (mục 1).

## 1. Quyết định UI-1 (06/11/2026)

- Hướng: **A · Sổ tay gỗ thuần**, **không dùng xanh dương** (đã bỏ dải xanh UIT ngày 06/11/2026). Bản sắc
  UIT thể hiện qua nội dung và địa danh, không qua màu UI.
- Mọi màu UI lấy từ `upl_core_v1`, không thêm màu mới. Alpha chỉ dùng cho lớp phủ menu tạm dừng.
- HUD quest: góc trên trái. Phím [E]: đỏ cam. Từ 07/12/2026, trên HUD và trong menu đỏ cam chỉ dành cho phím làm được ngay (prompt
  [E], thẻ Vỗ tay); phím chỉ để nhắc (Tab, Enter, M, Esc, bảng phím trong Cài đặt) dùng màu giấy (`KeyCap.quiet`).

## 2. Bảng màu UI

| Vai trò | Màu | Chỉ dùng trên |
|---|---|---|
| Nền panel | `#eee5cf` | – |
| Nền phụ / tab chưa chọn / nút thường | `#dfbf8a` | – |
| Viền trong (gỗ), 3 px | `#674c3b` | – |
| Viền ngoài / mực, 1 px | `#222034` | – |
| Chữ chính, tiêu đề quest | `#3f3f55` | `#eee5cf`, `#dfbf8a` |
| Chữ phụ ở mọi màn (chú thích, nhãn, "???") | `#674c3b` (`UiNote`, `OnlineMeta`, `UiMetaLabel`) | **chỉ** `#eee5cf`; trên `#dfbf8a` dùng chữ thân |
| Chữ tốt / chữ mất, trượt | `#365b3d` (`OnlineGood`) / `#914b4b` (`OnlineAccent`) | **chỉ** `#eee5cf` |
| Viền mảnh của thẻ, ô | `#c49a6c`, 1 px | `#eee5cf`, `#dfbf8a` |
| Ô tên người nói, focus nút, highlight | `#e5ac69` | chữ trên nó `#222034` |
| Phím [E], ▼ | `#c46c56`, bóng `#914b4b` | ký tự trên phím `#222034` |
| Phím nhắc (`KeyCap.quiet`) | `#dfbf8a`, bóng `#987051`, viền `#674c3b` | ký tự trên phím `#222034` |
| Nút nhấn | `#c49a6c` | chữ trên nó `#222034` |
| Nút khóa | nền `#c7c7b3`, chữ `#696a6a`, viền `#9b9c91` | – |
| Hoàn thành / thanh tiến độ | `#527a49`, `#a4bb72` | `#eee5cf`, `#dfbf8a` |
| Nền menu tạm dừng | lớp phủ `#222034`, alpha 0.70 (179/255) | trên màn chơi |

Không dùng trong UI: nhóm cool accents (`#35566b`, `#558999`, `#8bbbc1`; riêng `#35566b` là ô tên đội Trắng), nhóm skin
ramp, `#71936b`. Chúng vẫn dùng bình thường cho art trong thế giới.

## 3. Khung panel

```
#222034 1 px ─┐
#674c3b 3 px ─┤  khung 4 px
#eee5cf nền ──┘  + padding 4 px → chữ bắt đầu cách mép ngoài 8 px
```

- Góc vuông. Được phép khuyết 1 px ở 4 góc ngoài (bỏ pixel góc `#222034`) cho cảm giác gỗ; không bo tròn mượt.
- Không gradient, không bóng mờ, không khử răng cưa. Vân gỗ (nếu có) là cụm 1–3 px `#987051` trong viền
  trong, tối đa 2 cụm mỗi cạnh 16 px.
- Ghi chú Godot: `StyleBoxFlat` chỉ có một màu viền, nên khung hai màu cần hai panel lồng nhau hoặc một
  `NinePatchRect` 12×12 (margin 4) khi có texture UI. Filter Nearest, vị trí và kích thước nguyên pixel,
  không scale lẻ.
- Theme hiện tại: `PanelContainer` (viền `#222034`) bọc `UiFrame` (viền gỗ) trong hộp thoại, menu tạm dừng và
  Sổ tay cũ. Trong trang của menu, khối nội dung là `UiCard` (giấy, viền `#c49a6c` 1 px, lề 8/6), ô số liệu là `UiTile`
  (nền `#dfbf8a`, không viền), tiêu đề khối là `UiSection` (Bold 13). `QuestHud` dùng `HudCard` (giấy, viền gỗ 1 px). Khoảng cách trong container dùng biến thể theme: `UiVStackTight`/`UiHStackTight` (4 px),
  `UiVStackLoose`/`UiHStackLoose` (8 px), `UiGridTight` (4 px), `UiHudRows` (2 px, giữ bước dòng 18 px).
- Các màn online dùng khung gỗ `ui_kit_wood_v1` (`NinePatchRect` và `StyleBoxTexture`). Biến thể của chúng
  (`OnlineButton`, `OnlinePrimary`, `OnlineToggle`, `OnlineBar`, `OnlineCodeBox`, `OnlineHeading`, `OnlineMeta`,
  `OnlineOnDark`, `OnlineTitle`) nằm trong `ui_theme.tres` từ G2f; theme riêng `ui_theme_online.tres` đã bỏ, cả game
  dùng một theme và một font.
- Tooltip (`TooltipPanel`) dùng cùng khung với bong bóng chat: nền `#eee5cf`, viền 1 px `#222034`, lề 6/3; chữ là
  màu `Label` `#3f3f55` (8.15:1). Không để khung tối mặc định của Godot: chữ mực của theme trên nền tối gần như không đọc được.

## 4. Lưới và padding (viewport 640×360)

- Đơn vị **4 px** (ước của ô 16 px). Token khoảng cách: `2, 4, 8, 12, 16`. Kích thước panel là bội 4.
- Lề an toàn màn hình: **8 px** mọi phía.
- Padding trong khung: 4 px (chữ cách mép ngoài 8 px). Khoảng giữa hai khối nội dung: 4 px; giữa hai nhóm: 8 px.
- Khoảng giữa các nút trong danh sách: 4 px. Nút `Button` cao tối thiểu 23 px: dòng chữ 16 px cộng lề trên 3, dưới 4
  của stylebox (`OnlineButton`: lề 4/6). Màn cần nút cao hơn thì đặt `custom_minimum_size`; nút trên màn cảm ứng cao ít
  nhất 44 px (mục 12). Khung tiêu đề `OnlineTitlePanel` cao 46 px (dòng chữ 32 px, lề 7/7).

## 5. Thang cỡ chữ

Font: **Be Vietnam Pro** (Medium cho chữ thân, Bold cho nút và tiêu đề; TTF, OFL, PD-072) trong `ui_theme.tres`. Chữ vẽ
nét ở độ phân giải cửa sổ nhờ chế độ co giãn `canvas_items`, nên cỡ chữ là px logic của màn 640×360, không cần là bội
của ô pixel. Font không bật system fallback; font dự phòng duy nhất là emoji `twemoji_upl.ttf` (mục Chat). Biến thể
`font_body` / `font_bold` đệm trên 2 px, dưới 1 px; `font_heading` đệm 2/2 để dòng cao chẵn. Không đặt font hay cỡ chữ
riêng trong scene: chọn biến thể theme ở bảng dưới (`ui_theme_test` kiểm cỡ và font). Tiêu đề không dùng font pixel vì
dấu tiếng Việt của nó khó đọc (chủ dự án). Chữ nổi trên sân minigame (`OutlineLabel`) có viền mực 2 px mỗi phía; điểm và
đồng hồ Ném bóng nằm trên tấm `HudPlate` (nền `#222034`, viền 1 px `#674c3b`).

| Bậc | Font, cỡ | Cao dòng | Dùng cho | Theme |
|---|---|---|---|---|
| Nhãn | Medium 10 | 18 px | buổi, nhãn, phím, "???", chú thích | `UiMetaLabel`, `OnlineMeta` (`#674c3b`) |
| Thân | Medium 10 | 18 px | dòng thoại, bước quest, tên quest trên HUD | `Label` (mặc định) |
| Nút, tab, chữ đậm | Bold 10 | 16 px | nút, tab, tên trên thẻ | `Button`, `TabBar`, `OnlineTitle`, `UiInkLabel` |
| Tiêu đề khối | Bold 13 | – | tiêu đề khối trong trang menu | `UiSection` |
| Tiêu đề phụ | Bold 16 | 21 px | dòng phụ dưới tiêu đề lớn | `OnlineSubheading` |
| Tiêu đề | Bold 22 | 32 px | tiêu đề màn, menu tạm dừng, Sổ tay, "Chọn phòng" | `UiTitleLabel`, `OnlineHeading` |
| Chữ trên sân minigame | Bold 14 / 12; Bold 22; Bold 24 | – | lời hô; lời hô lớn; điểm lớn | `MinigamePopup` / `MinigameHudCaption`; `MinigamePopupBig`; `MinigameHudBig` |
| Logo | Uiters Pixel Bold 48 | – | logo UITERS | `OnlineLogo` |

- Cao dòng 18 px của chữ thân = dòng font 16 px (đã gồm đệm) + `line_spacing` 2. `UiHudRows` cách 2 px để giữ bước
  18 px trên HUD. `Label` không cắt chữ.
- Be Vietnam Pro là font **tỉ lệ**: câu tiếng Việt cỡ 10 trung bình khoảng 5 px một ký tự, Bold rộng hơn Medium một
  chút. Giới hạn độ dài chữ vì vậy là **bề rộng đo được**, không phải số ký tự: test dùng `SceneTreeTest.text_width()`
  (bước quest ≤ 304 px, toast ≤ 280 px, lựa chọn thoại ≤ 268 px Bold) hoặc đặt chữ thật vào scene rồi kiểm khung không
  bị đẩy rộng (album).
- **Cỡ chữ Lớn** (Cài đặt › Cỡ chữ, `UiTextSize`, `ui_theme_large.tres`): chữ thân 12 px ở thẻ nhiệm vụ (rộng 384 thay vì
  320), hộp thoại (nút chọn rộng 344 thay vì 288) và thẻ kết quả. Thẻ kết quả cao quá màn hình thì bảng thống kê về cỡ
  thường trước, vẫn quá thì cả thẻ.
- Bề rộng chữ có thể lẻ, làm phần tử căn giữa rơi vào nửa pixel. Prompt [E] và khung gợi ý chụp ảnh làm tròn bề rộng
  lên số chẵn; các khung khác căn theo mép.
- Không chữ nào nhỏ hơn 9 px, trừ thẻ sinh viên in. Chữ là node `Label`, không nướng vào texture.
- Chữ nhỏ dùng biến thể theme, không đặt cỡ trong script: `UiSmall` 9 px, cỡ nhỏ nhất (biến thể của `Control`, nên
  dùng được cho cả `Label` và `Button` mà nút vẫn giữ kiểu của mình); ô emoji của chat lấy 16 px từ `EmoteSlot`.
  `add_theme_font_size_override` trong `scripts/ui` chỉ còn ở chỗ có ghi chú lý do: cỡ của thẻ sinh viên in, cỡ chữ chat
  người chơi chọn, và các tiêu đề 11–20 px ngoài thang (Thẻ SV, Tủ đồ, thẻ người chơi). `wardrobe_screen_test` kiểm.
- Be Vietnam Pro và Uiters Pixel **không có** ▸ ▼ ✓, nên chúng được vẽ, không dùng ký tự và không bật system
  fallback: ▼ là các `ColorRect` trong `dialogue_box.tscn`; ▸ (4×7 px) và ✓ (12×10 px) vẽ qua `scripts/ui/ui_marks.gd`.
- Be Vietnam Pro (chữ thân, chữ UI, tooltip) **không có** mũi tên ← → ↑ ↓; trên Web chúng hiện thành ô vuông. Trong
  chữ thì viết bằng lời ("Trái / Phải", "phím trái", "Tới Lan:", "Xem N tin mới"); phím mũi tên trên màn hướng dẫn và
  nút cảm ứng được vẽ bằng pixel (`KeyCap`, `TouchActionButton`). `scene_load_test` kiểm mọi chữ và tooltip đặt trong
  scene có đủ glyph trong font vẽ nó; chữ do script đặt thì test của màn đó kiểm (ví dụ `chat_panel_test`).
- Uiters Pixel (manifest `ui_font_uiters_pixel`, BMFont `uiters_pixel_{regular,bold}.fnt`, filter Nearest) chỉ còn
  cho logo và vài chữ pixel vẽ bằng code (màn logo, thẻ sinh viên). VT323 (manifest `ui_font_vt323`, OFL 1.1) còn trong
  repo cùng giấy phép nhưng không scene hay theme nào dùng.

## 6. Bố cục

```
0,0 ───────────────────────────────────────────────────────── 640
│ ┌ HUD quest (8,8) 320×50 ┐  thu gọn: <bước> · Tab           │
│ │ Sáng · Nhiệm vụ: …     │                                   │
│ │ Trình giấy báo ở cổng A│            ┌─┐                    │
│ └────────────────────────┘            │E│  ← prompt          │
│                                       └─┘                    │
│                                       [NPC]                  │
│   ┌ Tên ┐                                                    │
│ ┌─┴─────┴──────────────────────────────────────────────────┐ │
│ │ Hộp thoại (8,302) 624×50                                 │ │
│ │                                                       ▼  │ │
│ └──────────────────────────────────────────────────────────┘ │
360 ───────────────────────────────────────────────────────────
```

### HUD quest (góc trên trái)

- Vị trí (8, 8), rộng 320 (20 ô), cao 50 cho 2 dòng; mỗi dòng thêm 18 px. Lề trong: 8 px mọi phía (đã gồm
  khung).
- Đã triển khai (gọn lại 11/11/2026 sau audit UX): **thẻ** 2 dòng, dòng 1 "<Buổi> · <tên quest>"
  `UiNote`, dòng 2 bước hiện tại; cao 50 px. "Buổi" là buổi của đồng hồ giờ thật: `ClockPanel.period_changed` → `QuestHud.set_period` (24/11/2026); đứng riêng thì `QuestHud.period` mặc định "Sáng".
- Mô tả bước rộng tối đa 304 px (một dòng, đo bằng font); `quest_tracker_test` kiểm tra. Chữ dài hơn vẫn xuống dòng
  (panel cao thêm 18 px) nhưng không được viết như vậy.
- **Hiện/ẩn:** thẻ tự mở khi quest bắt đầu, đổi bước hoặc hoàn thành, sau `peek_seconds` (4 s) thu về **chip**
  ghi bước đang làm, "Trình giấy báo ở cổng A · Tab", mỏng như thẻ phòng (lề trong 6/2); bước dài hơn 190 px cắt bằng "…"; trên
  màn cảm ứng là "… · chạm để mở" (HUD-01). Người mới: thẻ mở tới khi đi được vài bước rồi mới thu, và thẻ phòng ẩn trong lúc đó. Phím **Tab** (`toggle_quest`) mở thẻ (giữ mở) hoặc thu về chip.
  Bấm chuột vào thẻ hoặc chip làm giống Tab (con trỏ bàn tay, tooltip "Bấm hoặc nhấn Tab để mở/gấp").
  Không còn quest đang làm thì ẩn hẳn. Ẩn toàn bộ khi hộp thoại, biển đọc hoặc bản đồ đang mở (PD-033).
- Hoàn thành quest: thẻ một dòng "Hoàn thành: <tên quest>", cao 32 px, rồi ẩn sau `peek_seconds`.
- Đổi bước: dòng bước nháy nền `#e5ac69`, chữ `#222034` trong 0,25 s (đổi màu, không dùng alpha); không nháy
  khi quest vừa bắt đầu. Dấu ✓ trước dòng 3 và thanh tiến độ cao 4 px chưa làm.

### Mũi tên dẫn đường (PD-037; sửa 12/11/2026)

- Mũi tên mép màn không bao giờ nằm dưới một thẻ HUD (nhiệm vụ, toast, phòng, đồng hồ, chat, emote, phím nhanh). Nếu điểm lý tưởng rơi vào đó, mũi tên
  trượt dọc theo cạnh màn hình ra ngoài panel, cách mép panel 4 px. Hướng vẫn giữ nguyên.

### Góc trên trái: một khung lớn mỗi lúc (24/11/2026)

- Khi thẻ nhiệm vụ đang mở, nó nằm ở (8, 8) và bảng phòng ẩn. Khi thẻ thu về chip, bảng phòng hiện ở (10, 10) và chip
  nằm dưới nó 4 px. Bảng phòng ẩn dưới mọi lớp phủ (menu, bản đồ, minigame, hộp thoại).
- Không có server mà người chơi chọn xem thử: bảng phòng ghi "Ngoại tuyến" và "Không lưu tiến độ".
- Trên cảm ứng, nút Menu nằm cạnh đồng hồ ở góc trên phải. Dưới màn hình là cần gạt tròn bên trái và nút Tương tác
  hình bàn tay bên phải, với Chat nằm liền bên trái nút Tương tác khi vào phòng. Mở Bản đồ từ Menu.
- Khi đến gần cửa cạnh thang B ở tầng 1 Tòa C, cụm Tương tác, Nhảy và Chat vẫn ở góc dưới phải.
  Nút Tương tác đổi nhãn thành "Lên" ở cầu thang và "Ra" ở cửa. Nhãn "Ra ngoài" nằm bên trái cửa.
  Nếu dùng bàn phím, thanh phím tắt dịch sang trái khi đến gần cửa và trở về chỗ cũ khi đi xa hoặc chuyển cảnh.

### Mất kết nối (24/11/2026, không có frame Figma)

- Lớp phủ như màn tạm dừng 07b; thẻ `OnlinePanel` 300×168 ở giữa: tiêu đề (`OnlineTitle`) "Không kết nối được máy chủ"
  hoặc "Mất kết nối máy chủ", một đoạn giải thích tối đa 3 dòng (chữ thân `#3f3f55`), "Thử lại" (`OnlinePrimary`), "Xem thử
  trường (không lưu)" (`OnlineButton`), dòng trạng thái "Đang kết nối…".

### Tài khoản bị khóa (`LockedScreen`, không có frame Figma)

- Cùng nền với màn đăng nhập (tranh Sân cờ, lớp phủ `#222034` 50%) để đọc như một cánh cửa; một thẻ `OnlinePanel` rộng 340 ở
  giữa, nằm trên mọi màn khác, kể cả minigame. Không dùng đỏ, mascot, biểu tượng cảnh báo hay câu đùa.
- Từ trên xuống: tiêu đề (`OnlineHeading`) "Tài khoản đang tạm khóa"; ô `UiTile` với "Mở lại lúc 21:30 ngày 28/12/2026"
  (`OnlineSubheading`, luôn có năm, giờ Việt Nam) và "Còn 2 ngày 3 giờ" (chữ thân, hai đơn vị lớn nhất, không đếm giây);
  "Lý do: …" (`OnlineTitle`); "Tiến độ và vật phẩm của bạn vẫn được giữ nguyên."; địa chỉ email hỗ trợ và mã tài khoản;
  "Gửi email hỗ trợ" và "Chép thông tin" (`OnlineButton`); "Về màn hình chính" (`OnlinePrimary`, giữ tiêu điểm bàn phím).
- Điều chưa biết thì nói là chưa biết ("Chưa rõ thời điểm mở lại", "Lý do: chưa được ghi rõ"), không để trống. Không hứa rút ngắn
  thời hạn. Hết hạn khi màn đang mở: tiêu đề "Đã hết thời gian khóa", bỏ phần hỗ trợ, nút chính thành "Đăng nhập lại".

### Bản đồ: điểm chơi (24/11/2026)

- Mỗi điểm chơi là một ô vuông 8×8 `#a4bb72` viền mực 1 px; chú giải thêm "Điểm chơi" sau "Nhiệm vụ".
- Rê chuột (hoặc chạm) vào điểm chơi thì tên của nó hiện ngay dưới ô: nền `#222034`, viền 1 px `#a4bb72`, chữ
  `#eee5cf` (02/12/2026).

### Bản đồ: nhãn tên (02/12/2026)

- Tên tòa là thẻ: nền `#eee5cf`, viền 1 px `#222034`, chữ `#222034`, đệm 4 px ngang và 1 px dọc, đặt giữa tòa.
- Tên cổng gọn thành "Cổng A", "Cổng B", là thẻ nền `#172b32`, viền và chữ `#e5ac69`, nằm bên phải chấm cổng.
- Mọi thẻ nằm trong vùng trong của panel, không đè ô "Bạn", điểm chơi hay thẻ khác (`CampusPixelMap.label_rects()`).
- Rê chuột vào một nơi ở cột bên phải thì thẻ tòa trùng tên có viền `#e5ac69`; thẻ cổng trùng tên đổi sang nền
  `#e5ac69`, chữ `#222034`; nơi không có thẻ (Sân bóng rổ, Nhà xe) hiện khung vuông 14 px `#e5ac69` tại điểm khám phá
  và thẻ tên phía trên. Bàn phím làm cùng việc: Tab hoặc ↓ vào dòng đầu, ↑/↓ đi dọc danh sách, dòng đang focus có nền
  `#e5ac69`. Panel hẹp hơn 460 px thì ẩn chữ gợi ý đóng. Không dùng alpha.

### Toast (góc trên phải, từ 11/11/2026)

- Một dòng chữ thân (Medium 10, dòng 16 px) trong khung chuẩn (cao 32 px), mép phải cách màn hình 8 px, mép trên cách 8 px. Khi bảng đồng hồ góc trên phải đang hiện (lúc đi lại), toast nằm ngay dưới nó, cách 4 px (`Toast.below`, y = 62; 24/11/2026), không nằm sau nó. Rộng theo nội
  dung, chữ rộng tối đa 280 px (`Toast.MAX_TEXT_WIDTH`); tin dài hơn xuống dòng trong bề rộng đó. Không đè thẻ nhiệm vụ ở góc trái.
- Các tin xếp hàng, mỗi tin hiện 2,5 s. Tin trùng với tin đang hiện chỉ làm nó hiện lâu thêm; trùng với tin cuối hàng
  đợi thì bỏ qua. Không dùng alpha: tin hiện ra rồi mất. Đứng yên khi game tạm dừng.

### Tên trường khi cổng A mở (lần đầu qua cổng)

- Khung chuẩn (`OnlinePanel`) ôm một dòng `OnlineHeading` "Trường Đại học Công nghệ Thông tin", giữa màn theo chiều ngang,
  mép dưới cách đáy 40 px, để cột cờ và chữ UIT ở Sân cờ nằm trọn phía trên. HUD khác ẩn trong lúc cảnh chạy.
- Không dùng alpha: khung hiện ra rồi mất. **Giảm chuyển động**: máy quay đứng yên, khung hiện 3 giây rồi tắt.

### Hộp thoại (đáy màn)

- Vị trí (8, 302), rộng 624, cao 50; đáy cách mép 8 px. Vùng chữ rộng 608 px, 2 dòng bậc Thân (khoảng 110 ký tự
  tiếng Việt). Câu 3 dòng làm hộp cao thêm lên trên (68 px). Tối đa 3 dòng một trang; câu dài hơn tự chia trang, nên hộp có
  thể đổi cao khi sang trang cuối ngắn. `ui_theme_test.gd` kiểm mọi câu thoại hiện có vừa 2 dòng.
- Chữ hiện dần (`chars_per_second`, mặc định 40). E lần 1 hiện hết trang, E lần 2 sang trang hoặc sang dòng.
  Bấm trong 0,15 s (`input_lock_seconds`) sau khi trang bắt đầu hoặc hiện hết bị bỏ qua, để spam E không mất dòng.
- Chân dung (`set_portrait`): 48×48, cách chữ 4 px, căn trên, vùng chữ còn 556 px; ẩn khi chưa có texture. Có chân
  dung thì hộp cao ít nhất 64 px.
- **Ô tên người nói** nhô lên trên khung: cao 19, lệch trái 16 px so với mép hộp, đỉnh ô cao hơn cạnh trên
  của hộp 15 px (đè 4 px vào khung). Nền `#e5ac69`, viền 1 px `#222034`, chữ bậc Nhãn `#222034`, padding
  ngang 4 px.
- **▼** (5×3 px) ở góc dưới phải trong vùng chữ, `#c46c56` với bóng 1 px `#914b4b` lệch xuống; nhấp nháy bằng
  bật/tắt khi chờ người chơi bấm tiếp, ở cả cuối mỗi trang. Ẩn khi chữ còn đang chạy.

- **Menu lựa chọn** (từ 11/11/2026): khung chuẩn nằm phía trên, bên phải hộp thoại, cách 6 px. Mỗi lựa chọn là một
  `UiMenuButton` 288×24, xếp dọc cách nhau 4 px, nhãn rộng tối đa 268 px (Bold, chừa chỗ con trỏ ▸ hai bên). Menu chỉ hiện khi đã đọc xong trang cuối, thay
  cho ▼. Các nút chỉ nhận chọn (và con trỏ ▸ mới hiện) sau 0,4 s không có lần bấm nào (`CHOICE_QUIET_SECONDS`; mỗi lần
  bấm E, click hay chạm trong lúc đó tính lại từ đầu), nên bấm dồn không chọn nhầm. Bấm ↑/↓ thì menu nhận ngay. ↑/↓ để
  chọn, E hoặc Enter để xác nhận, rê chuột để focus, click để chọn.

### Prompt [E] (trên đầu đối tượng)

- Phím 14×19 (vừa chữ "E" Bold 10; thiết kế 11×11 ban đầu không chứa được chữ): viền 1 px `#222034`, mặt
  `#c46c56`, bóng 1 px ở đáy `#914b4b`, ký tự "E" `#222034` (`UiInkLabel`).
- Cả cụm căn giữa theo trục ngang của đối tượng, đáy cách đỉnh sprite 4 px (`target_height`, mặc định 16 px cho
  sprite 16×24). Kẹp trong lề an toàn 8 px. Nhún 1 px theo nhịp chậm; vị trí luôn nguyên pixel.
- Hiện/ẩn: trượt 4 px trong 0,08 s, không dùng alpha.
- Nhãn hành động nằm bên phải phím, cách 2 px, trong ô `#eee5cf` viền 1 px `#222034`, chữ `#3f3f55`.
- Không đè lên khung HUD (24/11/2026): nếu vị trí trên chạm bảng phòng, thẻ nhiệm vụ, đồng hồ, khung chat hay phím
  nhanh đang hiện (`InteractionPrompt.avoid`), prompt dời ra ngay ngoài khung đó, cách 4 px (xuống dưới với khung ở nửa
  trên màn, lên trên với khung ở nửa dưới).
- Chỉ hiện cho mục tiêu đang được `InteractionDetector` chọn; ẩn khi hộp thoại mở (detector phát
  `focus_changed(null)`). Ẩn khi menu mở chưa cần xử lý riêng: lớp phủ menu nằm trên.

### Bảng tin (trên sân trường)

- `NewsView`: nền mờ như màn xem biển, một `OnlinePanel` rộng 360 ở giữa, đầu đề "Bảng tin" (`OnlineHeading`); mỗi tin là một
  dòng tên (`UiSection`) và một dòng nội dung (`UiMetaLabel`, tự xuống dòng). Đóng bằng E, Esc, bấm ra ngoài hoặc nút Đóng khi chơi cảm ứng.

### Biển minigame (trên sân trường)

- Mỗi sân minigame (3 sân bóng rổ, sân bóng đá, 2 bãi cầu lông) có một biển ở mép sân phía lối đi, để thấy từ xa:
  bảng tin của trường (`uit_notice_board_v01`, không vẽ thêm art) và tên sân trên thẻ giấy `UiTagLabel` nổi trên bảng
  (nền `#eee5cf`, viền mực 1 px, chữ font game). Chữ là chữ của game, không nướng vào ảnh.
- Chân thẻ cao 58 px trên chân biển: người chơi đứng sát biển, kể cả tên và danh hiệu (cao 63 px trên chân), không che
  chữ trên thẻ.
- Từ xa chỉ hiện bảng tên sân. Khi tới gần chân biển, hiện lời nhắc "Chơi bóng rổ", "Chơi bóng đá" hoặc "Chơi cầu lông".
  Lời nhắc [E] nằm trên thẻ tên (`marker_height` 78). Trên điện thoại, chạm nút tương tác để vào chơi.

### Tạo nhân vật (G4, Figma 56:85)

Số đo là một nửa frame Figma. Lớp phủ `#222034` alpha 0.70 như màn Chọn phòng. Tiêu đề "Tạo nhân vật" (`OnlineHeading`, Bold 22)
trong khung gỗ `OnlineTitlePanel` ở trên giữa (y 8). Ba bảng `OnlinePanel` từ y 56 tới 352:

- **Xem trước** (x 20, rộng 150): paperdoll phóng ×4 trong ô 106×160 (`AvatarSlot`: nền `#dfbf8a`, viền 1 px
  `#987051`); nút `<` `>` 32×22 xoay nhân vật (`>` quay sang phải trước); "Ngẫu nhiên" ở đáy.
- **Tùy biến** (x 180, rộng 260): mỗi hàng là nhãn 60 px (Bold) rồi `<` ô 98×22 `>`; "Màu tóc" 6 ô màu và
  "Màu da" 3 ô màu 18×18 (`AvatarSwatch`: viền 1 px `#987051`, ô đang chọn viền 2 px `#222034`). "Phụ kiện mở
  khóa" là 3 dòng khóa (tên chữ chính, gợi ý mở khóa chữ phụ). Áo polo UIT không có trong lựa chọn.
- **Thẻ sinh viên** (x 450, rộng 170): đầu thẻ "THẺ SINH VIÊN UIT" chữ sáng trên nền gỗ `#674c3b` (`CardHeader`),
  chân dung 48×48 (đầu paperdoll phóng ×3, đứng yên), tên, ngành đầy đủ, "Khóa 2026"; ô "Tên hiển thị"; "Ngành"
  `<` tên rút gọn `>`; "Tiếp tục" (nút chính) ở đáy, dòng báo lỗi ngay trên.

### Bóng rổ: chọn trò, Ném bóng, tạm dừng, kết quả (G6a, Figma 61:49, 17:38, 07b, 59:146)

Số đo là một nửa frame Figma; sân, rổ và bóng vẽ bằng code (greybox, màu `upl_core_v1`). Khung tiêu đề ở y 8 (lề an toàn).
Ném bóng theo kiểu *Minimal Arcade*: không có bảng nào che sân khi đang chơi.
- **Chọn trò** (61:49): sân xanh `#365b3d` với vạch cả sân `#eee5cf`; "Esc Quay lại" (trên trái), "Sân bóng rổ" (`OnlineHeading`);
  hai thẻ `OnlinePanel` (77, 78)–(311, 320) và (328, 78)–(562, 320): tên trò (`OnlineHeading`), 2–3 dòng chữ phụ, chip
  `ScoreChip` ("Kỷ lục: 41 điểm", "Sắp có"), nút ở đáy. Thẻ Ném bóng có thêm "Top tuần: tên · N điểm" và "Đang xem: N
  người" (`OnlineMeta`, G6b; offline "Ngoại tuyến · điểm không lưu"), "Arcade · 60 giây" (`OnlinePrimary`) và "Luyện tập"
  (`OnlineButton`). Đối kháng khóa đến G8.
  Hai thẻ luôn cao bằng nhau: khi nút cảm ứng 44 px cần thêm chỗ, cả hai cùng giãn lên trên, đáy giữ ở y 320.
- **Ném bóng** (17:38): góc nhìn ném kiểu Basketball FRVR, theo ảnh sân bóng rổ sau Tòa C (chủ dự án gửi 16/11).
  - **Khung hình:** đường chân trời y 120; bóng to (bán kính khoảng 25 px) ở giữa đáy, y khoảng 290; rổ ở khoảng
    y 125, lệch sang bên theo vị trí ném (camera chỉ trượt, không xoay, nên biên cuối sân, lối đi, bảng rổ và chân tòa
    nhà luôn nằm ngang). Không thấy nhân vật.
  - **Các lớp:** nền vẽ bằng code (tầng trên trắng `#eee5cf`/`#c7c7b3` với cửa sổ `#696a6a`/`#3f3f55` và máy lạnh, tầng
    trệt xanh `#558999`/`#35566b`/`#8bbbc1` với kính `#222034`, cây thân `#674c3b` tán `#365b3d`/`#527a49`/`#71936b`,
    hàng rào và bụi cây, bó vỉa bê tông `#c7c7b3` viền `#696a6a`; không vẽ rổ di động); lối đi bê tông đổ tấm (nền
    `#c7c7b3`, loang và bóng lá `#9b9c91`, khe nối và vết nứt 1 px `#696a6a`, lá khô `#ad7560`/`#d7a17d`, không có gạch);
    mặt sân `#365b3d` có mảng nắng `#527a49`; vạch `#eee5cf` 2 px
    (biên cuối sân, vùng cấm có gạch, nửa vòng ném phạt, cung dưới rổ, vạch 3 điểm); trụ thang trắng trên đế khung;
    bảng trắng viền `#3f3f55`, ô ngắm `#222034`, vành `#c46c56`, lưới trắng.
  - **HUD tối giản**, chữ sáng `#eee5cf` viền mực 2 px (`OutlineLabel`, `MinigameHudBig` Bold 24, `MinigameHudLabel` Medium 10):
    điểm và "Kỷ lục N điểm" ở (12, 6); chip `ScoreChip` "xN" khi có chuỗi; đồng hồ ở giữa trên (y 6, chỉ Arcade,
    `#e5ac69` nhấp nháy 10 giây cuối); nút tạm dừng II 44×44 ở (584, 8). Luyện tập: "7/12" và "Luyện tập ·
    vào rổ", không có đồng hồ, hai nút mũi tên 28×28 ở hai góc dưới; từ quả vào đầu tiên, nút "Thử Arcade 60 giây"
    (`OnlineButton`, cao 28, cảm ứng 44) canh phải ngay dưới nút tạm dừng.
  - **Ngắm:** vuốt về phía rổ; đường vuốt nét đứt từ bóng, vòng lực quanh bóng (`#dfbf8a` / `#674c3b`, đủ lực thì
    `#a4bb72`, chỉ ở 3 cú khởi động và Luyện tập), chấm quỹ đạo nhỏ dần (Arcade 25 % đường bay, Luyện tập cả đường). Quả đầu: bàn tay bên phải bóng vuốt lên và
    "Vuốt về phía rổ" bên trái bóng.
  - **Phản hồi** dưới vành, chữ Bold viền mực 2 px: "Hoàn hảo!" (32, `#e5ac69`, kèm hạt pixel và rung 2 px),
    "Bóng sạch!" (`#a4bb72`), "Đập bảng!" (`#eee5cf`), "Chạm vành" (`#dfbf8a`), "+N" (`#a4bb72`), "xN" (`#e5ac69`);
    bay lên 16 px trong 0,8 s, chỉ dịch theo pixel nguyên. Lưới rung sau mỗi quả vào; vành rung 1 px khi bị chạm.
- **Tạm dừng** (07b): lớp phủ `#222034` alpha 0.70; thẻ `OnlinePanel` 180×168 ở giữa: "Tạm dừng" (`OnlineHeading`),
  "Tiếp tục" (`OnlinePrimary`), "Chơi lại" hoặc "Chơi Arcade", "Rời sân", dòng "Esc Tiếp tục".
- **Kết quả** (59:146): sân xanh phủ `#222034` alpha 0.70; "Hết giờ!"; thẻ lượt chơi (26, 64)–(326, 300): bóng, "Ném bóng
  rổ · 60 giây", điểm (`OnlineHeading`), chip "Kỷ lục mới!", 6 dòng (Vào rổ, Tỉ lệ vào rổ, Chuỗi dài nhất, Thưởng liên
  tiếp, Bóng sạch, Hoàn hảo), "Mở khóa Băng đô · n/20 quả" (hoặc "Đã mở khóa Băng đô!") và thanh `OnlineBar`, "Chơi lại"
  (chính) / "Rời sân". Bảng xếp hạng (342, 64)–(614, 300) (G6b): "Bảng xếp hạng · Ném bóng" (`OnlineTitle`), tab
  "Tuần này" / "Mọi lúc" (`OnlineToggle`), 5 dòng (hạng, tên, điểm), dòng của mình đậm trên `ScoreChip` (và một dòng
  riêng khi ngoài top 5), dòng trạng thái của bảng ("Đang tải…"). Việc lưu và phần nhận được nằm ở dải chung bên dưới.
- **Dải nhận được** (`RewardStrip`, PX-21): chân mọi màn kết quả minigame, tối đa 3 dòng cao 16 px: kỷ lục hoặc sao mới, thử thách,
  "+N ĐRL · còn M nữa: …". Lưu được thì không nói gì về việc lưu; chưa được thì nói lý do kèm nút "Thử lại". Online, chỗ cho ba
  dòng được chừa từ đầu để nút bên dưới không nhảy.

### Đoạn kết trận (chung cho bảy màn: đối kháng bóng rổ, Ném bóng, bóng đá, cầu lông, bida, bóng bàn, Ghế nóng)
- `GameFeel.finish()` vẽ dưới HUD, dài 1,4 giây, rồi thẻ kết quả trượt từ đáy lên trong 0,3 giây (tối đa 1,8 giây cả hai).
- **Thắng:** hình đứng 6 khung, chữ `MinigamePopup` "THẮNG" `#e5ac69` viền mực rơi từ cỡ ×7 xuống ×4 (số nguyên), chạm
  xuống thì rung màn, pháo giấy và nhạc ngắn 1,1 giây.
- **Thua:** không có chữ to, chỉ tiếng nhẹ và một câu động viên. **Hòa, hết giờ, xem người khác chơi:** chữ `#eee5cf` ("HÒA",
  "HẾT GIỜ!", "HẾT TRẬN", số điểm), tiếng nhẹ, không pháo giấy.
- **Sát nút!** (×2, `#eee5cf`) ngay dưới chữ, khi hơn đúng 1 điểm hoặc phải qua hiệp phụ, deuce.
- Chữ ở 40 % chiều cao màn; cầu lông 28 % (trên lời hô của điểm cuối), Ném bóng 56 % (dưới đồng hồ).
- Chơi cảm ứng thì điện thoại rung 30 ms một lần khi chữ hoặc câu động viên hiện, ở mọi kết quả (Cài đặt → Minigame →
  "Rung điện thoại").
- Phím, chuột hoặc chạm bất kỳ bỏ qua ngay; 0,2 giây sau đó không nhận bấm để khỏi trúng nút của thẻ kết quả.
- Giảm chuyển động: chữ đứng yên ngay, không khựng, không rung màn hay điện thoại, thẻ kết quả không trượt.

### Thẻ SV và Tủ đồ (bố cục 07/12/2026)

Hai tab đầu của menu (GDD #14), là hai trang của cùng một màn (`WardrobeScreen`) nên đổi qua lại không lưu trang phục hai
lần. Esc mở Thẻ SV, I mở thẳng Tủ đồ; I hoặc Esc đóng màn.
- **Thanh tab** (x 31, đứng trên mép trên của bảng ở y 52, rộng tới x 420): `MenuTabBar`, 6 tab "Thẻ SV · Tủ đồ · Bản đồ ·
  Bạn bè · Sổ tay · Cài đặt" (tab chọn `#eee5cf`, tab thường `#dfbf8a`). Trên máy tính mỗi tab có phím của nó phía trước
  ("1 Thẻ SV" … "6 Cài đặt"; phím 1–6 đổi tab khi menu mở, trừ khi đang gõ trong một ô chữ; vì vậy tab Bạn bè
  mở ra với tiêu điểm ở người bạn đầu tiên hoặc "Nhập mã trận", không ở ô "Thêm bạn"), trên cảm ứng chỉ có tên. Góc phải: phím "Esc" và chữ "Đóng".
- **Bảng** `OnlinePanel` từ (25, 52) tới (615, 352); nội dung 560×270.

#### Trang Thẻ SV

- **Trái (240):** thẻ sinh viên 240×152, dưới là thẻ Hồ sơ (`UiCard`): trên cùng là **dải Năm học** nền nhấn `#e5ac69`
  viền mực 1 px, gồm huy hiệu năm ở 2× (18×18), chữ "Năm N" Bold 13 và nhãn "Năm học" bên phải; rồi Danh hiệu kèm nút "Đổi"
  (mở Tủ đồ ở mục Danh hiệu); rồi **Huy hiệu** là dãy năm ô 18×18: năm đã đạt hiện huy hiệu, năm hiện tại có khung mực,
  năm chưa tới hiện ổ khóa (không dùng alpha); cuối cùng là **Discord** (PD-105, chỉ hiện khi online và máy chủ bật liên
  kết): đã liên kết thì dấu Discord 16 px, "@tên" Bold 10 và dưới nó "Bạn bè thấy", bên phải là cặp `OnlineToggle`
  "Bật / Tắt" như trong Cài đặt; chưa liên kết thì "Chưa liên kết" và nút "Liên kết" (mở Cài đặt › Liên kết). Nhãn các
  hàng cùng một cột 56 px, nút hành động bên phải cùng bề rộng 60 px (Đổi, Liên kết, cặp Bật/Tắt); các hàng cách 4 px.
  Thẻ sinh viên không có MSSV thì để trống dòng MSSV (không còn dấu "—").
- **Phải (304):** tổng ĐRL (Bold 20) và "Còn N ĐRL lên Năm X", thanh năm cao 8; thẻ **Hôm nay** (`UiCard`): "xem cách
  nhận ›" và "32 / 40 ĐRL", thanh cao 6, năm ô dấu điểm danh 17×13 (có dấu: nền `#a4bb72`, viền mực, ✓) và "4/5 dấu · +15 ĐRL". Cả
  thẻ là một nút, rê chuột hoặc chọn bằng phím thì hiện viền mực; bấm thì mở bảng ĐRL (dưới đây). Rồi **Quà theo
  mốc ĐRL**: 9 hàng cao 17, không kẻ sọc. Chỉ mốc kế tiếp có nền `#e5ac69` và chữ "Tiếp theo"; mốc đã qua có ✓, mốc
  chưa tới có ổ khóa và chữ `#674c3b`.
- **Bảng ĐRL** (`DrlTable`, thay chỗ cả trang): tiêu đề `UiSection` "Cách nhận điểm rèn luyện (ĐRL)" và nút "Quay lại"; một `UiCard`
  ba cột "Việc · Điểm · Còn hôm nay", 9 hàng, điểm in đậm, hết phần thì "Xong" (`UiNote`); dưới cùng hai dòng ghi chú.

#### Trang Tủ đồ

Bên trái là sân khấu, bên phải là kho đồ, hai cột cách nhau 12 px. Trên trang không có chữ nhỏ hơn 9 px
(`wardrobe_screen_test` có kiểm tra điều này).

- **Sân khấu** (`WardrobeStage`, 176×270, viền gỗ 1 px):
  - Vẽ theo pixel nguyên và không dùng alpha. Tường `#dfbf8a` có vân ván `#c49a6c` cách nhau 16 px. Vầng sáng sau
    nhân vật là hình tròn bậc thang `#eee5cf`. Sàn `#987051` từ y 196, chân tường và khe ván `#674c3b`.
  - Bệ gỗ là elip 104×20: mặt `#c49a6c`, cạnh và bóng `#674c3b`.
  - Paperdoll phóng ×5, đứng giữa bệ, có bảng tên như ngoài thế giới. Nhân vật nhìn thẳng ra trước; nút `<` `>` 28×24 ở
    hai góc dưới xoay từng phần tư vòng. Mỗi lần mở màn, nhân vật lại nhìn thẳng.
  - Trên cùng, căn giữa sân khấu (y 4, không đè bảng tên): Đi học / Thể thao. Thể thao hiện vận động viên phóng ×2 và
    ẩn nút xoay. Vận động viên mặc đúng áo và quần đang thử (`char_athlete_outfit_v01`: 11 áo, 2 quần; lễ phục cử nhân
    che quần); vào trận vẫn mặc áo đội. Balo, đồ cầm tay và thẻ không hiện ở Thể thao.
  - Khi mặc một món: nhân vật quay ra trước, nhảy 4 px trong 0,24 s, và 8 đốm chữ thập (`#fbfcff` / `#e5ac69`) bung
    từ bán kính 28 đến 64 px trong 0,4 s. Biểu tượng của danh mục đó nảy lên 2 px rồi trở về chỗ cũ.
- **Tab danh mục:** 10 nút 72×28 xếp 5 cột × 2 hàng, mỗi nút có icon 24 px của món đang mặc và tên danh mục (9). Tooltip ghi
  "Danh mục: món". Tab thường nền `#eee5cf`, viền `#c49a6c`; tab đang chọn nền `#e5ac69`, viền mực. Danh mục trống hiện
  icon của danh mục, nhuộm tối; Màu tóc hiện ô màu.
- **Dòng đếm:** "Áo · đã có x/y" (Bold 10) và "Nhấn để mặc · tự lưu khi đóng · Q / E đổi mục" (9; trên cảm ứng không có phần
  Q / E).
- **Lưới:** 6 cột, ô 50×50 cách nhau 4 px, nằm trong `ScrollContainer`. Icon phóng ×2 thành 48 px.
  - Đồ đã có: nền `#dfbf8a`, viền `#c49a6c`. Rê chuột thì nền đổi `#eee5cf`.
  - Đồ khóa: nền `#c7c7b3`, viền `#9b9c91`, icon tối, ổ khóa ở góc trên phải. Điều kiện mở khóa nằm ở tooltip và thẻ
    chi tiết, không viết trong ô.
  - Đang mặc: viền mực 2 px và dấu tick ở góc trên phải. Đồ mới: chấm đỏ ở góc trên trái.
  - Đồ sự kiện: ruy băng "Giới hạn" (Bold 9, chữ `#eee5cf` trên `#c46c56`) ở đáy ô.
  - Màu tóc: ô màu 30×30 viền mực.
- **Thẻ chi tiết** (giấy, viền `#c49a6c`):
  - Icon ×2 trên ô 50×50 nền `#dfbf8a`.
  - Tên (Bold 12). Chip nguồn (9): `received_at` của món; "Có sẵn" cho đồ cơ bản; "Mở khóa: …" cho đồ khóa.
  - Mô tả (9, tối đa 2 dòng). Đồ cơ bản ghi "Lựa chọn … có sẵn từ khi tạo nhân vật."
  - Nút "Mặc" / "Cởi" 52×24, chữ Bold, nền `#e5ac69`. Đồ khóa không có nút.
  - Món đang mặc không cởi được thì nút được thay bằng chip "Đang mặc" kèm tick, không để nút xám.
  - Danh mục đang để trống: icon danh mục nhuộm tối và dòng "Đang để trống · chọn một món ở trên để mặc."
- **Icon áo v03** (`ui_wardrobe_icons_v03`): áo thun, sơ mi, hoodie, áo mưa và áo cử nhân có dáng riêng. Ở v02 cả
  năm chiếc đều vẽ dáng polo.

### HUD trong phòng (G2c, Figma 57:76)

Số đo là một nửa frame Figma. Khung gỗ là biến thể theme `OnlinePanel` (`StyleBoxTexture`, vùng panel 48×48 của
`ui_kit_wood_v1`, margin 8, lề trong 11). Ba khung dưới màn cách đáy 8 px; khung chat và phím nhanh cách mép trái/phải
10 px như Figma. Cả ba ẩn khi hộp thoại, bản đồ, biển đọc hay màn Chọn phòng giữ điều khiển.

- **Khung chat** (dưới trái, x 8, rộng 264): 6 dòng tin (`RichTextLabel` biến thể `ChatLog`, cao 88, bước dòng 18,
  xuống dòng khi dài), tên người gửi màu `#674c3b`, nội dung `#3f3f55`, dòng "Hệ thống: …" màu `#365b3d`. Dưới là ô
  nhập (`LineEdit`, khung `kit_slot`), tối đa 120 ký tự. Giữ 80 tin gần nhất;
  khi mở, con lăn cuộn log, thanh cuộn là vạch `#987051` rộng 2 px. Đang cuộn lên mà có tin mới thì nút "Xem N tin mới"
  (`OnlineButton`) hiện dưới log; bấm vào thì về tin cuối. Người nói ở nơi khác người chơi (tòa khác, lớp học)
  thì sau tên có nơi đó: "Lan · Tòa A: …" (tên nơi lấy từ `LevelDefinition.display_name`). Chỉ hiện khi đã vào phòng.
  Tin là chữ thường, không phải BBCode. Kết nối lại vào đúng phòng cũ thì giữ nguyên các tin; vào phòng khác thì log
  trống. Bấm tên người nói thì mở thẻ của người đó.
- **Nơi gửi** (PD-097; chủ dự án, 08/12: không có hàng nút): đầu dòng nhập là **tiền tố** nêu nơi gửi, "Phòng UIT:"
  (`#674c3b`) hoặc "Tới Lan:" (`#914b4b`), tối đa 80 px, tên dài cắt bằng "…". Tab, hoặc bấm/chạm vào tiền tố, đổi nơi
  gửi; bản nháp ở lại với nơi vừa rời. Tiền tố là chữ phẳng trên máy tính và là nút `OnlineToggle` cao 33 trên cảm ứng
  (ở đó không có phím Tab). Chữ gợi ý trong ô nhập nói Tab làm gì: "Tab: nhắn riêng" ở phòng, "Tab: về phòng" ở cuộc
  riêng; trên cảm ứng chỉ là "Nhắn…". Enter luôn mở khung ở phòng.
- **Một log chung**: khung mở hiện tin phòng và tin riêng theo thứ tự đến. Tin riêng màu `#914b4b`
  (`ChatLog/whisper_color`, bóng của màu nhấn) và luôn có chữ: "(Riêng) Tới Lan: …" cho tin mình gửi, "(Riêng) Lan: …"
  cho tin nhận (không truyền thông tin chỉ bằng màu). Bấm tên trong dòng riêng thì ô nhập chuyển sang bạn đó. Tin đang
  gửi hoặc chưa gửi nằm cuối log, tin riêng ghi kèm "(Riêng) Tới <tên>". Khung thu gọn chỉ hiện tin phòng. Bạn ngoại
  tuyến thì dòng `OnlineMeta` trên ô nhập ghi "Lan đang ngoại tuyến, chưa gửi được". Không dùng xanh dương (mục 1; xanh UIT chỉ cho thẻ sinh viên) và không dùng `#c46c56` cho chữ
  (2.98:1, mục 8).
- **Dòng ping và FPS** (Esc → Cài đặt › Hiển thị, mặc định tắt; `net_stats.tscn`): `HudChip` giữa mép dưới, cách mép
  8 px, "Ping 45 ms · 60 FPS" (ngoại tuyến chỉ có FPS), không nhận chạm, ẩn khi mở menu, hội thoại hoặc minigame.
- **Cài đặt chat** (Esc → Cài đặt, mục Hiển thị): "Cỡ chữ" Thường/Lớn (log cỡ 10 hoặc 13; 2 dòng xem trước cao
  theo), hàng "Hiện trong chat" với hai nút bật/tắt "Bong bóng" (bong bóng trên đầu) và "Vào/rời phòng" (các dòng "X đã vào
  phòng"); mặc định Thường, cả hai bật. Hàng "Biểu cảm", tách khỏi bong bóng: "Giảm" (không hiện vỗ tay và thẻ mời vỗ tay) và
  "Chỉ từ bạn bè"; mặc định cả hai tắt. Đổi là lưu và áp dụng ngay.
- **Trạng thái gửi** (PD-097): tin chưa được máy chủ xác nhận nằm cuối log: "Đang gửi: …" (`#674c3b`) hoặc "Chưa gửi: …"
  (`#914b4b`). Có tin chưa gửi thì trên ô nhập là hàng "Chưa gửi · <lý do>" với "Gửi lại" (`OnlinePrimary`) và "Bỏ".
- **Bàn phím**: khi khung mở, phím mũi tên và Shift+Tab đi vòng qua ô nhập và các nút của khung; khi đóng, không nút nào
  nhận focus, để Enter và Space giữ việc của chúng ngoài thế giới.
- **Tìm bạn để nhắn riêng** (chủ dự án, 08/12, theo kiểu nhắn riêng của game bắn súng đồng đội): bấm **Tab** trong ô
  nhập của phòng, hoặc bấm/chạm vào tiền tố, thì tiền tố thành "Tới", ô
  nhập thành ô gõ tên ("Tên bạn") và danh sách bạn thay chỗ log dưới dòng "Gõ tên bạn · Tab để chọn": tối đa 5 dòng
  `OnlineToggle`, lọc theo tên không phân biệt hoa thường và dấu, bạn trực tuyến xếp trước, bạn ngoại tuyến mờ 60% kèm
  "· ngoại tuyến". Dòng đang chọn có "> " ở đầu và nền nút đang bật; ↑/↓ đổi dòng. **Tab lần nữa** (hoặc Enter, hoặc
  chạm) chốt tên: tiền tố thành "Tới <tên>:" và ô nhập viết cho bạn đó. Tab trong ô nhập của một cuộc riêng trở về phòng; lần tìm sau
  điền sẵn tên bạn vừa nhắn, đã bôi chọn, nên Tab hai lần là quay lại bạn đó, còn gõ là thay tên khác (trên cảm ứng
  không điền sẵn, để danh sách đủ cho ngón tay). Tab khi không tên nào khớp, hoặc Esc, trở về tin đang soạn (Esc lần hai
  mới đóng khung). Trên cảm ứng dòng cao 33.
- **Bộ đếm ký tự**: từ 90 ký tự, bên phải ô nhập hiện "N/120" (`OnlineMeta`); từ 110 chữ đổi sang `#914b4b`.
- **Khung chat thu gọn** (`HudChip`): phím Enter + "Chat"; tin của người khác đến khi khung không mở được đếm thành
  "Chat · N" (không đếm dòng hệ thống và tin của chính mình), mở khung thì về 0. Bấm vào thẻ cũng mở khung. Log thu
  gọn không nhận chuột và chỉ có tin phòng; có tin riêng thì thêm nút "N tin riêng" (`OnlinePrimary`), không hiện nội
  dung, bấm vào thì mở đúng cuộc đó.
- **Ba hành động** (07/12): **Emoji** chèn vào tin đang soạn, **Nói nhanh** gửi một câu ngay, **Biểu cảm** là nhân vật làm
  trong thế giới (hiện chỉ có vỗ tay). Mỗi thứ có nút và chữ riêng, không dùng chung một mặt cười.
- **Emoji trong khung chat**: nút 😀 cạnh ô nhập (tooltip "Chèn emoji vào tin đang soạn") mở ngăn 8 cột × 3 hàng ô 28×22 (biến
  thể `EmoteSlot`) trên ô nhập; bấm một ô thì emoji vào chỗ con trỏ, không gửi. Font `twemoji_upl.ttf` (Twemoji có màu,
  cắt gọn) là font dự phòng của Be Vietnam Pro trong `ui_theme.tres`, nên ô nhập, log và bong bóng đều vẽ được emoji mà
  không đổi chiều cao dòng; emoji ngoài bộ hiện thành ô vuông trơn. Gõ hay dán quá 120 ký tự thì phần thừa bị cắt ở ranh
  giới một emoji trọn vẹn.
- **Nói nhanh trong khung chat**: nút 👋 (`OnlineToggle`) sau nút emoji trên dòng nhập mở ngăn "Gửi ngay cho phòng UIT" (hoặc "… riêng Lan") với bốn
  câu; bấm là gửi ngay tới nơi đó, bản nháp giữ nguyên. Bạn ngoại tuyến thì bốn nút khóa.
- **Không có thanh Nói nhanh trên HUD** (chủ dự án, 08/12): bốn câu "Chào!", "Tới ngay", "Chờ chút", "Hay quá!"
  (`ChatPanel.QUICK_LINES`) chỉ gửi từ ngăn Nói nhanh của khung chat, trên máy tính lẫn cảm ứng. Đáy màn chỉ còn khung
  chat (trái) và gợi ý phím (phải). Dải icon `ui_emote_icons_v01` hiện không dùng ở đâu.
- **Vỗ tay** (`ui_clap_v01`, hai khung 16×16 vẽ bằng code, đổi mỗi 0,16 s, 2 giây): hiện giữa tên và bong bóng của người vỗ, cùng
  dáng giơ tay khi người đó đứng yên. Không âm thanh, không điểm.
- **Phím nhanh** (dưới phải): phím M "Bản đồ", phím Esc "Menu", chữ Bold 10 (`OnlineTitle`), cách nhau 6 px. Hiện cả khi offline,
  chữ luôn hiện; trong nhà không có "M Bản đồ". Bấm vào phím hoặc chữ làm như nhấn phím (con trỏ bàn tay, tooltip "Bản
  đồ (M)", "Menu (Esc)").
- **Phím** (`KeyCap`): kiểu phím [E] của prompt (viền mực, mặt `#c46c56`, bóng 1 px `#914b4b`, chữ mực), cao 19,
  rộng theo chữ, bề rộng chẵn. `quiet`: phím nhắc màu giấy (mục 2). Figma vẽ chữ sáng trên phím; game giữ chữ mực như phím [E] để thống nhất và đủ tương
  phản (mục 8).
- **Tên trên đầu** (`OverheadLabels`, biến thể `NameTag`): nền `#222034`, chữ `#eee5cf`, lề 4/1, cao 18, căn giữa,
  đáy cách đỉnh sprite 2 px. Figma để nền mờ 85%; game để nền đặc vì alpha chỉ dành cho lớp phủ menu tạm dừng (mục 1).
  Người chơi của mình hiện "Bạn" khi đã vào phòng.
- **Bong bóng chat** (`ChatBubble`): nền `#eee5cf`, viền 1 px `#222034`, lề 6/3, chữ `#3f3f55`; rộng theo chữ, tối
  đa 160 px rồi xuống dòng, tối đa 2 dòng; đáy cách nhãn tên 2 px. Một đuôi 3×2 px cùng màu lấp khe 2 px đó, chỉ xuống
  người nói. Thời gian hiện 2,5 s + 0,06 s mỗi ký tự, trong khoảng 3–8 s, rồi tắt hẳn (không mờ dần, mục 1). Tin mới
  đẩy tin trước lên trên (cách 2 px, chữ đổi sang màu phụ `#674c3b`, không dùng alpha); tối đa hai bong bóng mỗi người,
  tin mới hết giờ thì cả hai tắt.
- **Bong bóng trong đám đông** (`BubbleArranger`, `BubbleLayout`): người đứng trong 112 px quanh người chơi được
  giữ chỗ trước, rồi tới người vừa nói sau cùng; không bong bóng nào đè nút [E] hay dấu chỉ đường. Bong bóng nào đè lên bong bóng đã đặt thì được nâng lên trên nó, cách 2 px, và đuôi kéo thành vạch 1 px xuống
  đầu người nói. Nâng quá 64 px thì thu thành một bong bóng nhỏ "…" ở chỗ cũ. Tên và bong bóng vẽ trên thế giới
  (`z_index` 100), cỡ chữ mặc định của theme (10) vì camera zoom 1.
- **Tên trong đám đông** (`BubbleArranger`): hai bảng tên đè lên nhau thì tên của người gần người chơi hơn giữ chỗ, tên của
  người ở xa hơn lên một dòng, cách 2 px; 6 người đứng sát nhau vẫn đọc đủ 6 tên và không tên nào đè tên nào. Tên lên cao
  nhất 128 px. Hai người đi sát nhau không đổi dòng qua lại ở từng bước (`NAME_STAY`, `NAME_CLEAR`). Đông hơn thì chỉ giữ
  tên của mình, của bạn bè, của người đang nói và 6 người gần nhất; tên khác ẩn hẳn (không dùng alpha, mục 1), và một tên
  đã lên dòng cũng ẩn trong lúc bong bóng của người khác nằm đúng chỗ đó. Bong bóng đi theo bảng tên. Trỏ chuột hoặc chạm
  lên một nhân vật thì tên người đó hiện lại.
- **Vào phòng**: mọi người bắt đầu ở cùng điểm xuất hiện; người thứ n bước sang ô n quanh đó (`SpawnSpread`: tại chỗ,
  ±36 ngang, hàng dưới cách 24, rồi ±72), bỏ qua ô bị tường chặn và ô đang có người đứng (đợi 0,5 s sau khi vào
  để biết chỗ của người đã ở đó), để tên và bong bóng không chồng lên nhau.
- **Hàng nút chính trên thẻ người chơi** (`MiniCard`): các nút `OnlinePrimary` bằng nhau, theo thứ tự "Chào", "Rủ chơi",
  "Kết bạn"; thẻ của một người bạn có "Nhắn riêng" (PD-097) thay "Kết bạn". Cuối hàng là nút nhỏ "···" (`OnlineButton`; ba
  dấu chấm giữa, vì font không có "⋯"). "Chào" thành "Chào lại" khi người kia đã chào trước, "Đã chào" (mờ) khi mình đã
  chào hôm nay; nút ẩn khi đang ẩn tin người đó hoặc có chặn. Dòng cuối là "Esc hoặc nhấn ra ngoài để đóng" (chạm: "Nhấn
  ra ngoài để đóng"); nó nhường chỗ khi mở hàng an toàn, ba lý do hoặc chỗ hẹn. Esc chỉ đóng thẻ, không mở Menu. Thẻ nằm trên
  dòng phím, lời nhắc [E] và đồng hồ.
- **Gửi lời mời kết bạn** (thẻ người chơi và ô "Thêm bạn"): toast "Đã gửi lời mời…" chỉ hiện khi máy chủ đã lưu lời mời. Bị từ
  chối thì chỉ hiện lý do; ô "Thêm bạn" giữ nguyên tên để sửa, thẻ hiện lại nút "Kết bạn".
- **Điểm chung trên thẻ người chơi** (PD-085): ngay dưới hình thẻ sinh viên, trên dòng năm học (`OnlineTitle`, căn giữa:
  "Cùng ngành · Cùng khóa 2024"), thêm "Đã gặp hôm nay" khi hai bên đã chào nhau; ẩn khi không có gì chung.
- **An toàn trên thẻ người chơi** (`MiniCard`, PD-084): "···" mở dưới hàng nút chính một hàng nút `OnlineButton` cách nhau
  4 px: "Ẩn tin" (thành "Hiện tin" khi đã ẩn), "Chặn" (bấm lần đầu đổi thành "Bấm lần nữa để chặn") và "Báo cáo" (thay
  hàng bằng ba lý do "Quấy rối", "Thô tục", "Spam" và "Hủy"). Dưới hàng nút là hai dòng `OnlineMeta` ghi phạm vi của Ẩn tin
  và của Chặn; chúng chỉ hiện cùng hàng nút này. Chặn hoặc chọn lý do thì thẻ đóng; thông báo xác nhận là
  toast. Hàng nút của một bạn trong tab Bạn bè, việc hữu ích đứng đầu (`OnlinePrimary`, PD-098): cùng phòng là "Rủ chơi" rồi
  "Nhắn riêng", khác phòng là "Nhắn riêng", ngoại tuyến thì không có nút mà có dòng "Đang ngoại tuyến, chưa gửi được"; cuối hàng là "Xóa bạn" (bấm
  lần đầu đổi thành "Bấm lần nữa để xóa"). Tab "Bạn bè" có chấm như tab Tủ đồ khi có lời mời chờ trả lời. Tab Bạn bè có mục "Đã chặn" (tiêu đề `OnlineTitle`, mỗi dòng tên + "Bỏ chặn") dưới "Đã gửi", ẩn khi trống.
- **Ghế đá** (PD-087): mỗi ghế có 2 chỗ ngồi (cách tâm ghế ±6 px), lời nhắc [E] "Ngồi", không có icon gợi ý. Ngồi thì
  nhân vật dùng khung `sit` quay mặt xuống, nâng 4 px lên mặt ghế; đứng dậy ra trước ghế 10 px. Hai người ngồi trong
  vòng 40 px thì bong bóng chat hiện gấp đôi thời gian.
- **Rủ gặp trên thẻ người chơi** (PD-085): nút "Rủ chơi" (`OnlinePrimary`) mở một hàng nút
  `OnlineButton` (lưới 3 cột) các chỗ hẹn của màn ("Chỗ mình", "Bóng rổ", "Bóng đá", "Cầu lông", "Piano", "Lớp học") và "Hủy"; chọn
  chỗ thì thẻ đóng.
- **Chào một lần bấm** (`GreetWiring`, `GreetOffer`): gợi ý [E] "Chào <tên>" (hoặc "Chào lại") đứng trên bảng tên của người
  kia, chỉ khi trong tầm không có gì khác để bấm E. Bong bóng ghi "Chào!", khung chat ghi "Chào <tên>!". Người được chào
  đọc toast "<tên> chào bạn", theo cài đặt Biểu cảm (tắt hoặc chỉ bạn bè).
- **Thẻ mời** (`InviteCard`, PD-083/085): dưới hai nút là thanh đếm ngược cao 2 px màu `#c46c56`, ngắn dần theo 15 giây
  còn lại; hết giờ thì thẻ thu vào danh sách. Lời rủ gặp có hai dòng: "Lan rủ bạn" và chỗ hẹn ("Piano · Sảnh Tòa A", "Gặp Lan ·
  Tòa C tầng 2"). Khi đang được dẫn đường (PD-098), thẻ ghi chỗ hẹn, "Đi theo mũi tên" hoặc "Đang cập nhật đường…" và một nút
  "Hủy chỉ đường", không có thanh đếm. Tới đàn hoặc sân bóng rổ, thẻ ghi việc cùng làm ("Đã tới · Nghe Lan đàn nhé"; "Đã tới
  sân bóng rổ" với "Vào trận") và "Đóng". Chỉ bóng rổ nhắc tới đấu với bạn; bóng đá và cầu lông ghi "Gặp ở sân…".
- **Lời mời đang chờ** (PD-098): mục đầu cột phải tab Bạn bè, ẩn khi trống; mỗi lời hai dòng chữ, "Đồng ý" và "Bỏ qua"; lời
  mình gửi có dòng trạng thái ("Đang gửi…", "Đã gửi · chờ trả lời", "Đang tới"). Có lời chờ trả lời thì tab Bạn bè (cả ở màn Tủ
  đồ) và phím [Esc] trên HUD có chấm đỏ, nút Menu cảm ứng có số; đang chơi hay đang nói chuyện thì góc phải dưới, trên dòng
  phím 26 px, có `HudChip` "2 lời mời" không bấm được.
- **Phòng chờ 1v1** (`MatchLobby`, PD-115; chưa có frame Figma): khung `OnlinePanel` rộng 560, hai cột `UiCard` bằng nhau.
  Trang đầu: Tạo phòng và nhập mã. Chủ phòng đang đợi: trái là mã (`OnlineHeading`), link, các nút chép; phải là bạn online,
  mỗi dòng một nút (cao 28 px, cảm ứng 44 px). Đủ người: hai ghế. Hàng cuối luôn là nút rời bên trái, bước kế tiếp
  (`OnlinePrimary`) bên phải; dòng ngay trên nó nói đang chờ gì. Người kia vắng: ghế ghi "Đang vắng", nút chính là "Chơi với máy
  trong lúc chờ".
- **Chơi với người ở bóng bàn** dùng hai nút như bida. **Đấu tại chỗ** mở khung `VersusLobby` với hai ghế bên trái,
  lời rủ bạn cùng phòng bên phải và hai nút Sẵn sàng, Bắt đầu ở dưới. **Mã, link, xếp hạng** mở `MatchLobby` với
  hai ô tạo và nhập mã, và hàng dưới gồm Quay lại, Xếp hạng, BXH Elo.
- **Đấu tại chỗ ở bóng đá** cũng dùng khung hai ghế `VersusLobby`, với nền sân bóng đá và luật của môn này.
  Cột phải hiện thời gian chờ và nút chơi với máy khi còn ghế trống.
- **Thẻ quay lại** (`ReturnCard`, PX-46): cùng khung và chỗ với thẻ rủ gặp, tối đa 3 dòng, "Chơi tiếp" (chính) / "Đóng", tự ẩn sau 6
  giây hoặc khi bấm phím; không chặn đi lại.
- Mở chat: **T** hoặc **Enter** (action `chat_open`) khi đang đi lại; gõ chữ giữ mode MENU nên người chơi đứng yên.
  Enter gửi và giữ ô mở; Enter khi ô trống hoặc Esc đóng ô (Esc không mở menu tạm dừng).

### Cài đặt

- Khung gỗ 590×300 chia đôi bằng đường kẻ 1 px. Bên trái là Âm thanh và Hiển thị, bên phải là Điều khiển và
  Minigame. Mỗi tiêu đề nhóm dùng `UiSection` trên nền giấy sẫm. Các cặp Bật/Tắt thẳng cột. Ánh sáng theo giờ thật
  chỉ hiện nhãn Sắp có.
- Mức âm lượng hiện bằng thanh xanh và phần trăm. Phần trăm có nền vàng khi thanh đang được chọn. Sau khi lưu,
  chữ **Đã lưu** nằm giữa các tab và nút Đóng để vẫn đọc được khi cuộn.
- Tên người chơi nằm riêng phía trên Đổi phòng và Đăng xuất. Bấm Đăng xuất lần đầu thì nút đổi thành câu xác nhận
  ngay tại chỗ. Mở Cài đặt từ màn đăng nhập, chọn phòng hoặc tạm dừng trận thì ẩn nhóm tài khoản.

### Sổ tay (tab của menu, G10; bố cục 07/12/2026)

`NotebookPage`, trang 560×270. Bên trái là việc cần làm và thành tích, bên phải là Khám phá (rộng 196).
- **Việc cần làm** (`UiCard`, chiếm hết chỗ trống): tên nhiệm vụ, hoặc "Thử thách hôm nay · 1/3" (`UiSection`). Mỗi bước
  một hàng: dấu ✓ hoặc ô trống 10×10 (`UiCheckMark.boxed`), nội dung, rồi "Xong", "Đang làm" (Bold) hoặc "0/1". Thử thách chưa xong có nút **Tới đó** ở cuối hàng (cảm ứng cao 44,
  khi đó cột trái cuộn được).
- **Thành tích:** lưới ô `UiTile` cao 40 trở lên, cách nhau 8, số ở trên (`UiSection`), nhãn ở dưới (chữ mực;
  `UiNote` trên ô không đủ tương phản 4,5:1). Trong phòng có 6 ô, 3 cột: "Năm 2 / 250 ĐRL", "+32/40 / ĐRL hôm nay", "Kỷ lục ném bóng", "Piano",
  "Điểm xếp hạng (Elo)", "Phụ kiện đã mở". Ngoài phòng không có hai ô đầu, lưới 2 cột. Chưa có kết quả thì số là "—".
- **Khám phá** (`UiCard`): "20%" (viết liền như cột Bản đồ), thanh tiến độ, mỗi địa điểm một hàng có ✓ hoặc ô trống.

### Sổ tay cũ (phím J, không còn trong luồng chơi)

- Panel chuẩn (mục 3). Tab đang chọn: nền `#eee5cf`, nối liền panel (không có viền dưới). Tab chưa chọn:
  nền `#dfbf8a`, chữ `#3f3f55`.
- Theme hiện tại: `TabBar` đặt ngay trên panel chuẩn và đứng sau panel trong cây node. Tab không có viền dưới
  (đứng trên đường `#222034` của panel); tab đang chọn có `expand_margin_bottom` 4 px để phủ khung và nối liền
  panel. Viền tab là 1 px `#222034`, chưa có viền gỗ.
- Mục chưa khám phá hiện "???" bằng `#674c3b`, chỉ trên nền `#eee5cf`.
- Mục đã xong: ✓ `#527a49`.
- Đã triển khai khung `scenes/ui/journal_screen.tscn`: 2 tab, ô mục (`journal_slot.tscn`), thanh % theo mục 8, nút
  Đóng. Phím mở: J (`toggle_journal`); Esc hoặc J đóng.
- **Album (trang "Địa điểm", PR 1.4, 11/11/2026):** nút Đóng nằm cùng hàng với tiêu đề "Sổ tay" để nhường chỗ.
  - 6 ô theo lưới 3 cột × 2 hàng. Ô nhận focus (phím mũi tên, rê chuột, click); ô đang focus có nền `#e5ac69`, chữ
    `#222034`.
  - **Thẻ album** dưới lưới cho ô đang focus: ảnh 160×96 trên nền `#dfbf8a`, rồi 3 dòng: tên, một dòng ngoại hình, một dòng
    "(Hư cấu) …". Hai dòng sau dùng chữ phụ `#674c3b`. `album_test` đặt chữ thật vào Sổ tay và kiểm mỗi dòng nằm trong
    khung mà không đẩy khung rộng ra.
  - Ô chưa chụp: tên "???", thẻ không có ảnh và ghi "Chưa chụp".

### Túi đồ (không còn trong luồng chơi; I mở Tủ đồ)

- Panel chuẩn phủ màn trong lề an toàn 8 px. Tiêu đề "Túi đồ" (bậc Tiêu đề) và nút Đóng cùng một hàng.
- Bên trái: mỗi món là một `UiMenuButton` 240×24, chữ căn giữa (con trỏ ▸ nằm bên trái chữ).
- Bên phải:
  - tên món (chữ thân);
  - mô tả (chữ phụ `#674c3b`, tối đa 3 dòng);
  - nút "Mặc" 160×24 cho món mặc được, hoặc nút khoá "Đang mặc" khi đã mặc.
- Chưa có icon món đồ.

### Chế độ chụp ảnh (không còn trong luồng chơi)

- Bốn góc khung ngắm quanh tâm màn hình (người chơi), khung (176, 92, 288, 176). Mỗi góc là chữ L dài 16 px, nét
  2 px `#eee5cf` có viền 1 px `#222034`.
- Khung chuẩn ở đáy giữa màn, cách đáy 8 px: dòng gợi ý "E: chụp · C / Esc: thoát" (chữ phụ) và dòng kết quả phía
  trên khi chụp hỏng.
- Chụp được: chớp trắng `#eee5cf` phủ màn 0,1 s rồi đóng. Không dùng alpha.

### Màn hình tiêu đề

- **Từ 25/11/2026 (Opening Experience):** nền là tranh Sân cờ `assets/ui/title/ui_title_flag_yard_v01.png` (640×360,
  đứng yên, vì ảnh thật ở màn tải Web chuyển thành đúng tranh này). Các nút xếp một hàng ngang (mỗi nút 144×24, cách 4)
  trong panel ở đáy màn; panel không được che ba lá cờ, ba chữ U I T, dòng chữ vàng và hàng chậu cây (`ui_screens_test`
  kiểm tra). Bảng tên UITERS của audit Sprint 3 (bảng gỗ, sáu chữ, phụ đề tự gõ, vệt sáng) đã bỏ khỏi màn này theo yêu
  cầu chủ dự án (25/11/2026); tên game hiện ở màn tải Web và màn đăng nhập. Ảnh cổng A cũ (`title_gate_a_v01.png`) còn
  giữ nhưng không dùng.
- Chuyển động chỉ dùng dịch chuyển nguyên pixel, không dùng alpha: panel nút trồi lên trong 0,45 s (nảy nhẹ), bấm
  Bắt đầu thì hai dải `#222034` đóng lại theo bước 20 px trong 0,3 s rồi mới vào game.
  `animate = false` cho màn đứng yên (test, bản xem trước).
- **Discord (PD-105, 11/12/2026):** nút thứ ba của hàng, cùng cỡ 144×24 và kiểu nút phụ như Thoát, chữ "Discord" với dấu
  Discord 16 px bên trái (`UiMenuButton.mark`; con trỏ ▸ nằm bên trái dấu). Trên Web hàng là Bắt đầu · Discord.
- `scenes/ui/title_screen.tscn`: các nút Bắt đầu / Thoát / Discord; Thoát ẩn trên Web. Toàn màn hình bật ở trang Cài đặt.
  Dòng lý do khóa dưới các nút chỉ hiện khi có nội dung (25/11/2026), nên panel không còn dải giấy trống.
- Phóng hình (PD-069) theo bội số nguyên lớn nhất của 640×360 vừa màn hình, tối thiểu 1×.
  Khi đi ngoài khuôn viên, camera hiện thêm cảnh đến sát mép theo kích thước chẵn và các nút bám theo mép mới.
  Ví dụ ở 1366×768, khuôn viên hiện 682×384 ở 2×. Khi vào nhà, mở menu hoặc chơi minigame, khung trở về
  640×360 ở 2×, căn giữa và chừa viền đen. Mọi người chơi đối kháng thấy cùng một sân.
  Cần ít nhất 640×360 pixel thiết bị. Nếu thiếu, bản Web nhắc mở rộng cửa sổ hoặc bật toàn màn hình.
- Từ màn đăng nhập, bấm Quay lại, Esc hoặc Back để về màn này. Đăng xuất khi xem thử trường cũng về thẳng
  màn này. Đăng xuất tài khoản đưa người chơi đến màn đăng nhập.

### Menu tạm dừng (không còn trong luồng chơi; Esc mở menu sáu tab)

- Lớp phủ `#222034` alpha 0.70 phủ toàn màn chơi (HUD quest cũng bị phủ).
- Panel chuẩn ở giữa màn, tiêu đề bậc Tiêu đề `#3f3f55`, các nút theo mục 7 xếp dọc cách nhau 4 px.
- `scenes/ui/pause_menu.tscn`, action `pause` (Esc), `get_tree().paused`. Là con của `HUD` trong shell `game.tscn`.
- Hai nút: Tiếp tục / Về màn hình chính.
- Dưới các nút là bảng phím bậc Nhãn, 3 dòng: "E tương tác · M bản đồ" / "Tab nhiệm vụ · Esc đóng" /
  "C chụp · J sổ tay · I túi". Panel 272×308.
- "Về màn hình chính" về màn tiêu đề ngay, không hỏi lại.

## 7. Bốn trạng thái nút

| Trạng thái | Nền | Chữ | Viền | Khác |
|---|---|---|---|---|
| Thường | `#dfbf8a` | `#3f3f55` | ngoài `#222034` 1 px + trong `#674c3b` | – |
| Hover | `#e5ac69` | `#222034` | như thường | – |
| Focus (bàn phím) | như trạng thái đang có | `#222034` | thêm viền trong 1 px `#222034`, cách mép 2 px | nút menu: con trỏ ▸ `#222034` bên trái nhãn |
| Nhấn | `#c49a6c` | `#222034` | như thường | nhãn dịch xuống 1 px khi giữ |
| Khóa | `#c7c7b3` | `#696a6a` | `#9b9c91` (không có viền `#222034`) | không nhận bấm |

- Focus không chỉ dựa vào màu và tách khỏi hover: một viền mực 1 px vẽ chồng lên trạng thái đang có (thường, hover,
  nhấn, khóa), nên nút đang focus và nút dưới chuột nhìn khác nhau.
- Nút khóa có thể nhận focus để đọc lý do khóa; khi đó vẫn giữ màu khóa và chỉ thêm ▸.
- Theme hiện tại: mỗi trạng thái là một `StyleBoxFlat`, nên `Button` thường chỉ có viền 1 px `#222034`. Style `focus`
  của theme là `focus_ring` (không nền, viền 1 px `#222034`, `expand_margin` −2) cho `Button`, `OnlineButton`,
  `OnlinePrimary`, `LineEdit`, `AvatarSlotButton`, `EmoteSlot`; ô màu `AvatarSwatch` tô kín bên trong nên viền của nó
  nằm ngoài, cách 1 px (`focus_ring_swatch`). Nút menu dùng `UiMenuButton` (`scripts/ui/ui_menu_button.gd`): bỏ style
  `focus`, tự tô nền focus, vẽ thêm viền trong 1 px `#674c3b` và con trỏ ▸, và giữ màu khóa khi có focus.

## 8. Độ tương phản tối thiểu

Tính theo công thức relative luminance của WCAG 2.x.

- Mọi chữ, cả nhãn phụ: **≥ 4.5:1**.
- Biểu tượng (✓, ▼, ký tự phím): **≥ 3:1**.
- Nút khóa được miễn theo WCAG nhưng dự án vẫn yêu cầu ≥ 3:1.
- Lỗi chưa sửa: chữ gợi ý (placeholder) của `LineEdit` trong `ui_theme.tres` đang dùng `#987051` trên giấy (3.51:1), màu
  bị cấm cho chữ ở bảng dưới; chưa test nào đo màu này.

| Chữ / biểu tượng | Nền | Tỉ lệ | Kết luận |
|---|---|---|---|
| `#222034` | `#eee5cf` | 12.64 | ✓ mọi cỡ |
| `#222034` | `#dfbf8a` | 9.03 | ✓ mọi cỡ |
| `#3f3f55` | `#eee5cf` | 8.15 | ✓ mọi cỡ |
| `#222034` | `#e5ac69` | 7.88 | ✓ mọi cỡ (ô tên, focus) |
| `#222034` | `#a4bb72` | 7.50 | ✓ |
| `#222034` | `#c49a6c` | 6.18 | ✓ (nút nhấn) |
| `#3f3f55` | `#dfbf8a` | 5.82 | ✓ mọi cỡ (nút thường, tab) |
| `#674c3b` | `#eee5cf` | 6.26 | ✓ chữ phụ (`UiNote`) |
| `#674c3b` | `#dfbf8a` | 4.47 | chỉ viền/hoa văn, không dùng cho chữ thân |
| `#365b3d` | `#eee5cf` | 6.15 | ✓ chữ tốt, dòng Hệ thống; ngược lại là ô tên đội |
| `#914b4b` | `#eee5cf` | 5.06 | ✓ chữ tin nhắn riêng, chữ mất/trượt; ngược lại là ô tên đội |
| `#222034` | `#c46c56` | 4.25 | ✓ ký tự trên phím [E] |
| `#3f3f55` | `#c49a6c` | 3.99 | không dùng: chữ trên nút nhấn là `#222034` |
| `#527a49` | `#eee5cf` | 3.95 | ✓ biểu tượng ✓; không dùng cho chữ thân |
| `#987051` | `#eee5cf` | 3.51 | **cấm** cho chữ; chỉ viền, hoa văn |
| `#696a6a` | `#c7c7b3` | 3.16 | ✓ nút khóa |
| `#eee5cf` | `#c46c56` | 2.98 | **cấm**: không dùng chữ sáng trên phím [E]; `#c46c56` trên giấy cũng 2.98, không dùng cho chữ |
| `#987051` | `#dfbf8a` | 2.51 | **cấm**: chữ phụ không đặt trên nền phụ / tab chưa chọn |

`ui_theme_test` đo chữ của mọi scene trong `scenes/ui` và `scenes/minigames`; `wardrobe_screen_test` và `game_menu_test` đo mọi chữ của Thẻ SV, Tủ đồ và Sổ tay (≥ 4.5:1, `ContrastSupport`).

**Thanh tiến độ:** viền 1 px `#674c3b`, rãnh `#dfbf8a`, phần đầy `#a4bb72`, hàng pixel dưới của phần đầy
`#527a49`. Ô/bước đã hoàn thành tô `#527a49`.

### Dấu thương hiệu (Google, Discord; PD-105)

- Chỉ dùng dấu chính thức, không vẽ lại, không đổi màu (`game/art_source/brand_logos_v01/make_brand_tiles.py`). Đây là chỗ
  duy nhất UI có xanh (Blurple `#5865F2`) và màu Google, theo lựa chọn của chủ dự án.
- Dấu luôn đi kèm chữ ("Discord", "Google", "UITERS Community"): trang thương hiệu của Discord chỉ cho dùng biểu tượng
  một mình khi người xem đã nhận ra thương hiệu. Không đặt dấu trơn không chữ trên đầu menu hay ở góc màn hình.
- Cỡ: ô 20 px trong thẻ Cài đặt › Liên kết (`ui_brand_*_v01`, 80×80); 16 px trên nút và dòng
  (`ui_brand_discord_small_v01`, 48×48, lọc nearest). Không lồng dấu trong một khung nút riêng.

## 9. Không làm

- Không xanh dương hay màu lạnh trong UI; không màu ngoài `upl_core_v1`.
- Không gradient, khử răng cưa, bo góc mượt, bóng mờ, chữ nướng vào texture hay scale lẻ.
- Không đặt UI gameplay vào scene campus sinh tự động: HUD thuộc shell `scenes/main/game.tscn` (PD-018;
  level `scenes/main/main.tscn` chỉ chứa node riêng của campus).

## 10. Thử thách ngày, danh hiệu, câu hướng dẫn

- **Thẻ thử thách ngày** (PD-070): dùng chính thẻ nhiệm vụ (UI-4), cùng vị trí và bề rộng 320. Hàng 1 (bậc Phụ):
  "<buổi> · Thử thách hôm nay"; hàng 2: "Đã xong x/3"; ba hàng tiếp là ba thử thách, "… (2/5)" khi chưa xong và
  "… · Xong" khi xong. Mỗi dòng phải vừa một hàng (`daily_test` kiểm bề rộng). Chip khi gập: "Hôm nay 1/3 · Tab" (cảm ứng: "Hôm nay 1/3 · chạm để mở"). Thẻ tự
  mở 4 giây khi danh sách tới và khi có thêm một thử thách xong; khi đó các hàng nháy nền `#e5ac69` 0,25 s như lúc đổi
  bước nhiệm vụ.
- **Bảng tên chỉ có huy hiệu năm và tên.** Danh hiệu không hiện trên đầu nhân vật trong thế giới game; nó hiện ở Thẻ SV,
  thẻ thu nhỏ và hình xem trước của Tủ đồ. Nhãn giấy (`UiTagLabel`) sát trên nhãn tên chỉ còn dùng cho trạng thái
  "Đang đàn" và cho hình xem trước Tủ đồ. Huy hiệu năm 9×9 nằm trước tên, cách 2 px.
- **Câu hướng dẫn ném:** menu sân ghi "Kéo lên phía rổ · thả để ném"; trong lượt ghi "Vuốt về phía rổ" (`AimHint`).

## 11. Lớp học

UITERS BILLIONAIRE giữ khung game 640×360, hiển thị gấp đôi ở 1280×720. Màn phủ kín nền sân khấu `#222034`, dựng trong
`classroom_screen.gd` từ các biến thể theme (`OnlinePanel`, `OnlineButton`, `OnlinePrimary`, `OnlineToggle` và các bậc
chữ ở mục 5). Mọi nút cao ít nhất 44 px.

- **Thanh trên** (y 0–46): tên màn, "Tên • Câu 07 / 15", đồng hồ (đỏ gạch `#c46c56` trong 3 giây cuối), nút Rời lớp.
- **Thầy Đông** (trái, từ y 48): hình bán thân 96×96 trên bảng tên nền `#e5ac69`. Biểu cảm theo pha: đang hỏi là bình
  thường, đã chốt là suy nghĩ, đúng là vui, sai hoặc hết giờ là tiếc; đổi biểu cảm thì hình nảy 3 px theo từng pixel (tắt khi giảm
  chuyển động). Lời thầy nằm trong bong bóng giấy cao 36 px ngay dưới, có đuôi chỉ lên thầy.
- **Bảng chiếu** (`OnlinePanel`, bên phải thầy): câu hỏi Bold 16, câu dài hơn 60 ký tự dùng Bold 13; thanh giờ 3 px ở
  đáy bảng.
- **Bốn ô A–D** hai hàng, mỗi ô cao 46. Ô đã chọn nền `#e5ac69`, đáp án đúng `#365b3d`, chọn sai `#914b4b`; đây là chỗ
  duy nhất nút rời bốn trạng thái của theme. Ô bị 50:50 loại hiện "—" ở trạng thái khóa. Hỏi lớp hiện phần trăm bằng
  số ở góc phải ô và một vạch 3 px.
- **Hàng dưới** (cao 46): Dừng (trái, rộng 84), dòng thông tin ở giữa ("Câu này X · Sai về Y · Dừng giữ Z", gợi ý
  của bạn, lời giải thích, "Đồng hồ câu hỏi tạm dừng" khi chờ trợ giúp),
  bên phải là thứ duy nhất cần bấm: Chốt (`OnlinePrimary`, khóa khi chưa chọn), Đăng ký ghế nóng với người xem, hoặc
  Từ chối với người được hỏi.
- **Thang điểm** (phải, rộng 116): ba quyền trợ giúp ở trên cùng, mỗi nút cao 44; quyền đã dùng ghi "Hết". Dưới là 15
  bậc: bậc hiện tại nền `#e5ac69`, mốc 5, 10, 15 chữ `#e5ac69`, bậc đã qua chữ `#9b9c91`.
- **Màn hẹp** (vùng an toàn rộng dưới 590): thang điểm thu thành nút "Tháp · Câu n / 15" ở thanh trên, ba quyền trợ
  giúp thành một hàng trên bốn ô, thầy hiện bằng chân dung 48×48 và bong bóng cao 20 px.
- **Sảnh**: bảng "Hàng chờ" có số thứ tự, tiêu đề đổi thành "Đến lượt bạn! Bấm Vào ghế nóng" hoặc "Đang mời <tên>",
  nút chính "Vào ghế nóng" (hoặc Đăng ký / Rời hàng chờ), dưới là Cách chơi, Bảng xếp hạng và Xem lại chia đều hàng.
  Khi chơi ngoại tuyến, bảng giới thiệu mục tiêu 1.000.000 điểm và báo không lưu điểm thay cho hàng chờ.
  Ở màn kết quả ngoại tuyến, hai nút "Chơi lại" và "Xem lại" chia đều hàng dưới cùng.
  **Kết quả**: điểm Bold 22, nhãn "KỶ LỤC MỚI!" nền `#e5ac69` khi có, lý do, ĐRL và hạng tuần, nhân vật của người
  chơi đứng trong bảng.
- Thẻ phủ (xác nhận Dừng hoặc Rời lớp, Cách chơi, Bảng xếp hạng "Tuần này" / "Mọi lúc", Xem lại, chọn bạn hoặc Hỏi
  NPC) là `OnlinePanel` trên nền mờ 86%. Bảng xếp hạng có bốn cột (hạng, tên canh trái, điểm, trợ giúp), mỗi dòng
  cao 18, dòng của người chơi nền `#e5ac69`.
- **Được nhờ giúp** (Hỏi lớp, Hỏi bạn): lời thầy gọi tên người nhờ, bốn ô nhấp nháy bốn nhịp và có một tiếng tích;
  ô đã bầu nền `#e5ac69` ghi "Phiếu". Ba giây cuối của người chơi chính: nút Chốt nhấp nháy. Giảm chuyển động tắt
  cả hai kiểu nhấp nháy.

Chọn ô rồi chốt riêng để tránh bấm nhầm. Sau khi chốt, khóa thao tác và phát tiếng chốt trước khi hiện đáp án.
Trên cảm ứng, nhãn nút không kèm tên phím. Khi thắng, phối hợp pháo giấy và âm thanh với cài đặt giảm chuyển động.

## 12. Chế độ cảm ứng (Android / Web di động, Figma A00–A42)

- **Nguyên tắc chung:** chỉ đổi kích thước/nhãn khi `TouchSettings.is_enabled()` bật; tắt cảm ứng giữ nguyên bố cục desktop.
  Vùng chạm chính ≥ 44×44 game px (`Close` góc phải đổi sang nút `Đóng`, thanh `BackPanel` đổi `Esc Quay lại` thành
  `‹ Quay lại` căn giữa theo cả hai chiều, bảng phím tắt `Key0…4` trong Cài đặt đổi sang `TouchGuide`, nhãn phím bàn phím `[E]`/`Tab`/`1–4`/`Space`
  đều ẩn).
- **Chọn phòng:** nút vào phòng, tạo phòng, chế độ phòng, Quay lại, Cài đặt, Đăng xuất và hai ô nhập có vùng chạm tối thiểu 44×44.
  Ba thẻ cao hơn để các nút nằm gọn trong thẻ. Ô tên hiển thị nằm bên dưới ba thẻ.
- **Tạo nhân vật:** nút xoay, Đi học, Thể thao, Ngẫu nhiên, Tiếp tục và ô nhập tên có vùng chạm tối thiểu 44×44.
- **Thẻ bạn bè và Cài đặt:** mỗi nút trên thẻ bạn bè có ô riêng ít nhất 44×44. Thẻ cuộn khi nội dung dài hơn vùng an
  toàn. Trang Cài đặt chính cuộn trong khung, có nút ít nhất 50×50 và thanh âm lượng cao 52 px. Hai cột cuộn cùng
  nhau. Mục Gợi ý nằm dưới tiêu đề Điều khiển, hướng dẫn thao tác nằm ngay dưới hàng Cảm ứng.
- **Discord:** Cài đặt › Liên kết dùng các nút ít nhất 44×44 và cuộn nội dung khi cần, giữ Quay lại ở cuối khung.
  Hai nút Bật/Tắt ở Thẻ SV có vùng chạm riêng. Trên thẻ thu nhỏ của bạn bè, ô Discord và nút Chép nằm cạnh Thẻ SV.
- **Bàn phím ảo & Compose Bar:** `TouchComposeBar` (`scripts/ui/touch/touch_compose_bar.gd`, gắn qua `TouchUi.ensure_compose_bar`) neo ở mép trên
  màn (`top = 8`) khi nhập tên nhân vật, mã/tên phòng hoặc tên bạn bè. Ô nhập và nút xác nhận cao ít nhất 44 px.
  Chạm ra ngoài thanh thì thanh đóng và cú chạm đó tới luôn nút bên dưới (gõ tên xong chạm Vào một lần là vào).
  `ChatPanel` cũng neo ở mép trên
  (`top = 8`, log 3 dòng) kèm nút `Gửi`; tiền tố nơi gửi cao 33. Ngăn emoji và ngăn Nói nhanh thay chỗ log.
  Ngăn emoji có hai hàng ô chạm 44×44, tối đa tám cột và tự giảm số cột theo chiều rộng vùng an toàn.
  Mở một trong hai ngăn sẽ cất bàn phím. Chọn emoji giữ ngăn mở để chạm tiếp. Chạm lại ô nhập sẽ đóng ngăn và mở bàn phím.
  Thanh soạn và khung chat chừa chiều cao bàn phím khi hệ điều hành hoặc vùng hiển thị của trình duyệt báo phần bị che.
- **HUD campus:** khi nghỉ, cần gạt ở góc trái dưới và mờ nhẹ để hạn chế che bản đồ. Khi khám phá ngoài sân hoặc trong nhà, chạm vào
  khoảng trống ở nửa trái, trong 45% chiều cao tính từ dưới lên, để đặt tâm cần ngay dưới ngón tay.
  Kéo dưới 14% bán kính thì đứng yên. Từ ngưỡng đó, nhân vật đi cùng tốc độ như dùng phím WASD dù kéo gần hay xa.
  Kéo quá bán kính thì tâm cần trượt theo ngón tay. Nhấc tay để dừng và đưa cần về góc cũ. Nút Tương tác 64×64 ở góc phải dưới, đổi sang động từ ngắn như Nói, Vào,
  Chơi, Xem khi đứng gần đối tượng. Chạm nhanh để tương tác, giữ để chạy nhanh. Nút nhảy **↑** 48×48 nằm cách
  mép trên nút Tương tác 6 px. Nút Chat 50×50 nằm liền bên trái nút Tương tác và chỉ hiện khi đã vào phòng. Nút Menu
  50×50 ở góc trên phải, cạnh đồng hồ. Không có nút Bản đồ riêng: mở Bản đồ từ Menu. Nhắc kéo cần gạt tắt sau khi người
  chơi đi được 32 px trong phiên.
- **Thể lực khi khám phá:** thanh 26×4 dưới chân nhân vật, viền mực, phần còn lại màu xanh `#a4bb72`. Khi cạn sức,
  thanh hồi màu cam `#c46c56`. Thanh ẩn khi đầy, lúc ngồi và khi màn khác giữ điều khiển.
- **Chat và emote trên cảm ứng:** 2 dòng chat gần nhất và nút "N tin riêng" cao 44 nằm phía trên cần gạt khi chat đóng.
  Hai dòng tự ẩn sau 8 giây. Nút `Chat` mở kênh phòng và ghi số tin chưa đọc ở góc trên phải (nền `#c46c56`,
  viền mực, chữ `#eee5cf`, cao 12, quá 9 thì "9+"). Bốn câu Nói nhanh nằm trong ngăn Nói nhanh của khung chat.
  Khi khung chat mở, kéo ngón tay trên log để cuộn; nhấc ngón sau khi kéo không tính là chạm vào tên người nói.
- **Chạm vào người chơi khác:** một cú chạm chọn người gần nhất có tâm hình nhân vật trong 22 px quanh điểm chạm
  (`PlayerPicker.TOUCH_RADIUS`); chuột vẫn phải trỏ đúng hình 16×34. Tên bị ẩn trong đám đông hiện lại ở điểm chạm gần
  nhất trên sân trường, không tính cú chạm lên cần gạt hay nút HUD.
- **Nhận vật phẩm:** ba nút Mở Tủ đồ, Mặc ngay và Nhận có vùng chạm ít nhất 44×44.
- **Minigame & Lớp học:** Shootout `PauseButton` 44×44 giữ để chạm lần 2 tiếp tục; `VersusHowTo` không có tab, trên
  cảm ứng chỉ hiện sơ đồ mini và chức năng từng nút, không có dòng mẹo (trò chưa có nút cảm ứng thì hiện một dòng báo cần bàn phím
  và ẩn `Đã hiểu, vào trận`, khung giấy thu vừa nội dung); Piano
  `II` 44×44, bốn làn chạm và ô hiệu chỉnh `CHẠM`. Màn Chọn bài nhắc chạm làn khi nốt tới vạch đỏ. Dòng bài hát,
  ô tìm, nút độ khó và nút chơi cao ít nhất 44 px. Các nút ở màn Tạm dừng, Kết quả và cuối lượt tập piano cũng cao ít nhất 44 px.
  Đàn tự do ghi tên nốt trên năm ô chạm và có nút chức năng cao 50 px. Khung Tạm dừng chung của bida, bóng rổ đối
  kháng, bóng đá, cầu lông và bóng bàn dùng nút cao ít nhất 50 px. Màn chọn chương Học chơi ghi `II` trên cảm ứng.
  Lớp học có nút Rời lớp, bốn ô đáp án, nút Chốt riêng và hàng trợ giúp. Xem mục 11.

## 13. Figma

File Figma `x5P1rmDvcDGn8Jp3A7Yxiz`. Kết nối Figma MCP với Claude Code: `claude mcp add --transport http figma
https://mcp.figma.com/mcp`, rồi `/mcp` để đăng nhập. Cài Be Vietnam Pro (và `UitersPixel-*.ttf` cho logo) lên máy để
Figma hiện đúng chữ.

### Quy tắc dựng UI từ Figma
- Đọc frame bằng `get_design_context` và `get_screenshot` theo node ID ở các bảng bên dưới.
- Frame Figma 1280×720 tương ứng viewport game 640×360, nên **mọi số đo chia đôi**. Nhiều frame cũ còn vẽ chữ bằng Uiters
  Pixel 32 px: không chép font hay cỡ chữ từ Figma, dùng biến thể theme theo bậc chữ ở mục 5.
- Khung gỗ dùng `NinePatchRect` với `ui_kit_wood_v1.png` (có file `.json` ghi margin), **không** dùng ảnh chụp Figma làm texture.
- Chữ lấy font và cỡ từ `ui_theme.tres` (Be Vietnam Pro, mục 5); chỉ logo dùng Uiters Pixel bản BMFont (`.fnt`), filter nearest.
- Màu lấy từ biến Figma "UI gỗ", đưa vào theme. **Không** thêm màu xanh dương.
- Chữ tiếng Việt chép nguyên văn từ Figma.
- Màn chưa có trong Figma: vẽ trong Figma trước, chủ dự án duyệt, rồi mới code.

### Chọn bài piano
Bố cục hai cột do chủ dự án duyệt từ bản phác, chưa vẽ lại trong Figma. Số đo theo màn 640×360.
- Thanh trên: Esc + Rời đàn bên trái, tên màn ở giữa, Đàn tự do bên phải.
- Thư viện `Card` (8, 48)–(368, 352): ô tìm, Yêu thích, Xếp; danh sách cuộn; dải phím. Bài đang chọn `Detail` (376, 48)–(632, 352): tên bài
  và nút tim, Nghe thử, độ khó, Chơi (nút chính duy nhất) và Chơi cùng bạn, `PianoBoard` chế độ gọn (`compact`: không khung, 5 dòng).
- Hàng bài cao 32 px (cảm ứng 40), tên đậm ở trên, tác giả `#674c3b` ở dưới; hàng đang chọn nền `#e5ac69` thì mọi chữ là `#222034`.
- Biến thể theme chỉ màn này dùng: `SongRow` (hàng), `SongInk` (chữ trên hàng), `SongScrollBar`. Hình tim: `UiMarks.draw_heart`.

### Node ID các màn PC
| Node | Màn |
|---|---|
| 2:15 | Thành phần (Nút/Chính 2:16, Nút/Phụ 2:18, Phím 2:20) |
| 10:32 | Kiểu chữ |
| 56:42 | 01 Vào game |
| 56:85 | 02 Tạo nhân vật |
| 15:548 | 03 Chọn phòng |
| 57:76 | 04 Trong trường (HUD) |
| 16:29 | 05 Minigame piano |
| 59:49 | 06 Kết quả piano |
| 97:118 | 20 Chọn bài piano (G7); frame cũ, game theo mục "Chọn bài piano" dưới đây |
| 98:123 | 21 Hiệu chỉnh độ trễ (G7) |
| 99:127 | 22 Tạm dừng piano (G7) |
| 100:140 | 23 Bạn bè (G10) |
| 101:150 | 24 Sổ tay (G10) |
| 17:38 | 07 Minigame bóng rổ (Ném bóng) |
| 59:146 | 08 Kết quả bóng rổ |
| 60:54 | 09 Bản đồ (M) |
| 60:168 | 10 Cài đặt |
| 61:49 | 11 Chọn trò ở sân |
| 61:150 | 12 Chọn kiểu đấu |
| 61:292 | 13 Đấu NPC: chọn độ khó (trong game đã gộp vào màn 12) |
| 62:58 | 14 Phòng chờ trận |
| 62:200 | 15 Hướng dẫn điều khiển |
| 63:75 | 16 HUD thi đấu PC |
| 63:201 | 17 HUD thi đấu Android |
| 64:81 | 18 Tạm dừng |
| 64:161 | 19 Kết quả trận + Elo |
| 109:151 | Section Đối kháng bóng rổ v2 (G8R) |
| 109:152 | 12 Chọn kiểu đấu v2 (G8R) |
| 109:287 | 13 Đấu NPC: chọn độ khó v2 (G8R; trong game đã gộp vào màn 12) |
| 109:386 | 14 Phòng chờ trận v2 (G8R) |
| 109:522 | 15 Hướng dẫn điều khiển v2 (G8R) |
| 109:642 | 19 Kết quả trận + Elo v2 (G8R) |
| 112:173 | 16 HUD thi đấu PC v2 (G8R) |
| 112:294 | 17 HUD thi đấu Android v2 (G8R) |
| 141:138 | Section Lớp học (phác thảo, chưa duyệt): màn 25–36, node từng màn xem trong Figma |
| 85:110 | 11 · Thẻ SV & Tủ đồ (G5b) – **cũ**, thay bằng 195:4218 và 195:4306 |
| 195:4218 | 25 Thẻ SV (G12c; số 25 của nhóm G12, khác số màn Lớp học) |
| 195:4306 | 26 Tủ đồ (G12d) |
| 208:4223 | 27 Thẻ thu nhỏ (G12c) |
| 207:4220 | 28 Nhận vật phẩm · Lên năm (G12b) |
| 209:4224 | 29 Tốt nghiệp (G12b) |
| 218:4224 | Section Đồng bộ nhân vật S1–S8 (ngoại hình người chơi quanh các minigame) |


### Màn cảm ứng (A00–A42)

File Figma `x5P1rmDvcDGn8Jp3A7Yxiz`, section **"Android – cảm ứng (A00–A42)"** (node `171:2740`, dưới các màn cũ),
flow prototype **"Android – cảm ứng"** bắt đầu ở A01.

- **Khung:** điện thoại 20:9 ngang 1600×720 (thang ×2: 1 px game = 2 px Figma). Vùng game 1280×720 ở giữa; viền đen
  160 px mỗi bên (máy 2400×1080). Có lỗ camera và thanh cử chỉ hệ thống ở giữa đáy: không đặt nút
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
| A10 Hội thoại + lựa chọn | `175:3083` | Ẩn nút phím tắt, lựa chọn cao 44 px game |
| A11 Biển hiệu cận cảnh | `175:3223` | Nút Đóng thay "[E] Đóng" |
| A12 Chat đang gõ + bàn phím | `175:3361` | Thanh soạn + nút Gửi |
| A13–A17 Menu (nay 6 tab) | `175:3563`, `175:3670`, `175:3794`, `175:3897`, `175:4078` | Nút Đóng 44 px; A17 có hàng "Cảm ứng: Tự động / Bật / Tắt" |
| A18 Bóng rổ · Ném bóng | `178:2902` | Nút II 44 px, gợi ý vuốt |
| A19 Bóng rổ đối kháng · HUD | `178:3156` | ← ↓ →; Ném (64), Nhảy, Cướp, Lướt, Siêu ném; II |
| A20 Bóng rổ · Cách chơi Android | `178:3292` | Sơ đồ theo HUD hiện tại và chức năng từng nút. Bố cục mới ở [BASKETBALL.md](../BASKETBALL.md#42-điều-khiển) |
| A21 Head Football · HUD | `178:3450` | ← →; Sút (64), Nhảy, Siêu sút; II |
| A22 Head Football · Cách chơi Android | `178:3498` | Như A20 |
| A23 Piano · Chọn bài | `179:2975` | Frame cũ. Màn cảm ứng bỏ dải phím, có nút Đóng, hàng bài 44 px và ô tìm mở thanh soạn |
| A24 Piano · HUD phím chạm | `179:3108` | Figma vẽ 7 phím; game dùng 4 phím rộng 70 px dưới 4 làn; II |
| A25 Piano · Hiệu chỉnh độ trễ | `179:3270` | Vùng chạm gõ nhịp |
| A26 Minigame · Tạm dừng | `179:3332` | Mẫu chung |
| A27 Lớp học · Hiệp 1 | `179:3529` | Bản cũ, xem mục 11 |
| A28 HUD có nhiệm vụ + thông báo | `186:3253` | Thẻ QuestHud; chip "Nhiệm vụ · chạm để mở" chạm được (thay "Nhiệm vụ · Tab"); toast "Đã có bản đồ trong Menu" |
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
| A39 Lớp học · Sảnh chờ | `190:3631` | Bản cũ, xem mục 11 |
| A40 Lớp học · Hiệp 2 | `190:3935` | Bản cũ, xem mục 11 |
| A41 Lớp học · Hiệp 3 | `190:4256` | Bản cũ, xem mục 11 |
| A42 Lớp học · Bục + kết quả buổi | `190:4352` | Bản cũ, xem mục 11 |

Nền Head Football (A21, A22, A36–A38) ghép từ art có sẵn đúng như `football_pitch_view.gd` vẽ: các lớp
`bb_side_v02_bg_*`, khung thành `fb_goal_v01`, cầu thủ `athlete_fb_*` (khung kick_drive 0), phóng ×2 không làm mịn.
Không vẽ art mới.

Còn để sau phần hướng dẫn từng bài của Head Football (`football_tutorial`).
