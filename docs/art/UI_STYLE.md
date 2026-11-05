# Phong cách UI: "Sổ tay gỗ" (UI-1)

Trạng thái: **đã chốt hướng** (UI-1, 06/11/2026). Đây là spec cho các slice UI sắp làm (HUD quest, hộp
thoại, prompt [E], Sổ tay, menu tạm dừng – xem [MVP_CAMPUS_TOUR.md](../MVP_CAMPUS_TOUR.md)). Chưa triển
khai: game chưa có font, `Theme` hay texture UI. Quy tắc pixel chung vẫn theo [STYLE_GUIDE.md](STYLE_GUIDE.md).

## 1. Quyết định UI-1 (06/11/2026)

- Hướng: **A · Sổ tay gỗ thuần**, **không dùng xanh dương** (đã bỏ dải xanh UIT ngày 06/11/2026). Bản sắc
  UIT thể hiện qua nội dung và địa danh, không qua màu UI.
- Mọi màu UI lấy từ `upl_core_v1`, không thêm màu mới. Alpha chỉ dùng cho lớp phủ menu tạm dừng.
- HUD quest: góc trên trái. Phím [E]: đỏ cam.

## 2. Bảng màu UI

| Vai trò | Màu | Chỉ dùng trên |
|---|---|---|
| Nền panel | `#eee5cf` | – |
| Nền phụ / tab chưa chọn / nút thường | `#dfbf8a` | – |
| Viền trong (gỗ), 3 px | `#674c3b` | – |
| Viền ngoài / mực, 1 px | `#222034` | – |
| Chữ chính, tiêu đề quest | `#3f3f55` | `#eee5cf`, `#dfbf8a` |
| Chữ phụ (buổi, nhãn, "???") | `#987051` | **chỉ** `#eee5cf` |
| Ô tên người nói, focus nút, highlight | `#e5ac69` | chữ trên nó `#222034` |
| Phím [E], ▼ | `#c46c56`, bóng `#914b4b` | ký tự trên phím `#222034` |
| Nút nhấn | `#c49a6c` | chữ trên nó `#222034` |
| Nút khóa | nền `#c7c7b3`, chữ `#696a6a`, viền `#9b9c91` | – |
| Hoàn thành / thanh tiến độ | `#527a49`, `#a4bb72` | `#eee5cf`, `#dfbf8a` |
| Nền menu tạm dừng | lớp phủ `#222034`, alpha 0.70 (179/255) | trên màn chơi |

Không dùng trong UI: nhóm cool accents (`#35566b`, `#558999`, `#8bbbc1`), nhóm skin ramp, `#365b3d`,
`#71936b`. Chúng vẫn dùng bình thường cho art trong thế giới.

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

## 4. Lưới và padding (viewport 640×360)

- Đơn vị **4 px** (ước của ô 16 px). Token khoảng cách: `2, 4, 8, 12, 16`. Kích thước panel là bội 4.
- Lề an toàn màn hình: **8 px** mọi phía.
- Padding trong khung: 4 px (chữ cách mép ngoài 8 px). Khoảng giữa hai khối nội dung: 4 px; giữa hai nhóm: 8 px.
- Khoảng giữa các nút trong danh sách: 4 px. Chiều cao nút: 16 px (1 ô).

## 5. Thang cỡ chữ

Cỡ là chiều cao em của font bitmap, chỉ dùng **bội nguyên** của cỡ gốc (không scale lẻ, không font vector
khử răng cưa).

| Bậc | Cỡ | Chiều cao dòng | Dùng cho |
|---|---|---|---|
| Nhãn | 8 px | 12 px | buổi, nhãn, phím, "???", chú thích |
| Thân | 8 px | 14 px | dòng thoại, bước quest, tên quest trên HUD, mục menu |
| Tiêu đề | 16 px (font ×2) | 20 px | tiêu đề menu tạm dừng, tiêu đề trang Sổ tay |

- Chiều cao dòng chừa 3–4 px trên chữ hoa cho dấu tiếng Việt chồng ("ệ", "ỗ", "Ặ"); không cắt dấu.
- Không chữ nhỏ hơn 5 px (STYLE_GUIDE). Chữ là node `Label`, không nướng vào texture.
- **Mục mở:** chọn một font pixel có giấy phép mở và đủ ký tự tiếng Việt; ghi nguồn và giấy phép vào
  manifest trước khi tích hợp.

## 6. Bố cục

```
0,0 ───────────────────────────────────────────────────────── 640
│ ┌ HUD quest (8,8) 160×52 ┐                                   │
│ │ Sáng · Nhiệm vụ        │                                   │
│ │ Tuần đầu tân sinh viên │                                   │
│ │ Nhận thẻ sinh viên     │            ┌─┐                    │
│ └────────────────────────┘            │E│  ← prompt          │
│                                       └─┘                    │
│                                       [NPC]                  │
│   ┌ Tên ┐                                                    │
│ ┌─┴─────┴──────────────────────────────────────────────────┐ │
│ │ Hộp thoại (8,280) 624×72                                 │ │
│ │                                                       ▼  │ │
│ └──────────────────────────────────────────────────────────┘ │
360 ───────────────────────────────────────────────────────────
```

### HUD quest (góc trên trái)

- Vị trí (8, 8), rộng 160 (10 ô), cao 52 = khung 4 + padding 4 + 3 dòng × 12 + padding 4 + khung 4.
- Dòng 1: buổi và nhãn, "Sáng · Nhiệm vụ", bậc Nhãn, `#987051`.
- Dòng 2: tên quest, bậc Thân, `#3f3f55`.
- Dòng 3: bước hiện tại, bậc Thân, `#3f3f55`. Chữ dài thì xuống dòng và panel cao thêm 12 px mỗi dòng.
- Xong một bước: dấu ✓ `#527a49` trước dòng 3 trong một nhịp ngắn, rồi hiện bước mới. Thanh tiến độ (nếu
  có) cao 4 px, ngay dưới dòng 3.

### Hộp thoại (đáy màn)

- Vị trí (8, 280), rộng 624, cao 72; đáy cách mép 8 px. Vùng chữ 608×56 = 4 dòng bậc Thân.
- **Ô tên người nói** nhô lên trên khung: cao 16, lệch trái 16 px so với mép hộp, đỉnh ô cao hơn cạnh trên
  của hộp 12 px (đè 4 px vào khung). Nền `#e5ac69`, viền 1 px `#222034`, chữ bậc Nhãn `#222034`, padding
  ngang 4 px.
- **▼** (5×3 px) ở góc dưới phải trong vùng chữ, `#c46c56` với bóng 1 px `#914b4b` lệch xuống; nhấp nháy
  hoặc nhún 1 px khi chờ người chơi bấm tiếp. Ẩn khi chữ còn đang chạy.

### Prompt [E] (trên đầu đối tượng)

- Phím 11×11: viền 1 px `#222034`, mặt `#c46c56`, bóng 1 px ở đáy `#914b4b`, ký tự "E" `#222034`.
- Căn giữa theo trục ngang của đối tượng, đáy phím cách đỉnh sprite 4 px. Nhún 1 px theo nhịp chậm; vị trí
  luôn nguyên pixel.
- Nhãn hành động (tùy chọn, ví dụ "Nói chuyện") nằm bên phải phím, cách 2 px, trong ô `#eee5cf` viền 1 px
  `#222034`, chữ bậc Nhãn `#3f3f55`.
- Chỉ hiện cho mục tiêu đang được `InteractionDetector` chọn; không hiện khi hộp thoại hay menu đang mở.

### Sổ tay

- Panel chuẩn (mục 3). Tab đang chọn: nền `#eee5cf`, nối liền panel (không có viền dưới). Tab chưa chọn:
  nền `#dfbf8a`, chữ `#3f3f55`.
- Mục chưa khám phá hiện "???" bằng `#987051`, chỉ trên nền `#eee5cf`.
- Mục đã xong: ✓ `#527a49`.

### Menu tạm dừng

- Lớp phủ `#222034` alpha 0.70 phủ toàn màn chơi (HUD quest cũng bị phủ).
- Panel chuẩn ở giữa màn, tiêu đề bậc Tiêu đề `#3f3f55`, các nút theo mục 7 xếp dọc cách nhau 4 px.

## 7. Bốn trạng thái nút

| Trạng thái | Nền | Chữ | Viền | Khác |
|---|---|---|---|---|
| Thường | `#dfbf8a` | `#3f3f55` | ngoài `#222034` 1 px + trong `#674c3b` | – |
| Focus / hover | `#e5ac69` | `#222034` | như thường | con trỏ ▸ `#222034` bên trái nhãn |
| Nhấn | `#c49a6c` | `#222034` | như thường | nhãn dịch xuống 1 px khi giữ |
| Khóa | `#c7c7b3` | `#696a6a` | `#9b9c91` (không có viền `#222034`) | không nhận bấm |

- Focus không chỉ dựa vào màu: luôn có con trỏ ▸. Bàn phím/tay cầm và chuột dùng chung trạng thái focus.
- Nút khóa có thể nhận focus để đọc lý do khóa; khi đó vẫn giữ màu khóa và chỉ thêm ▸.
- Trong nút cao 16 px, viền trong `#674c3b` thu còn 1 px (khung 2 px) để vừa chữ bậc Thân.

## 8. Độ tương phản tối thiểu

Tính theo công thức relative luminance của WCAG 2.x.

- Chữ thân và tên quest: **≥ 4.5:1**.
- Nhãn phụ, chữ bậc Tiêu đề, biểu tượng (✓, ▼, ký tự phím): **≥ 3:1**.
- Nút khóa được miễn theo WCAG nhưng dự án vẫn yêu cầu ≥ 3:1.

| Chữ / biểu tượng | Nền | Tỉ lệ | Kết luận |
|---|---|---|---|
| `#222034` | `#eee5cf` | 12.64 | ✓ mọi cỡ |
| `#222034` | `#dfbf8a` | 9.03 | ✓ mọi cỡ |
| `#3f3f55` | `#eee5cf` | 8.15 | ✓ mọi cỡ |
| `#222034` | `#e5ac69` | 7.88 | ✓ mọi cỡ (ô tên, focus) |
| `#222034` | `#a4bb72` | 7.50 | ✓ |
| `#222034` | `#c49a6c` | 6.18 | ✓ (nút nhấn) |
| `#3f3f55` | `#dfbf8a` | 5.82 | ✓ mọi cỡ (nút thường, tab) |
| `#674c3b` | `#dfbf8a` | 4.47 | chỉ viền/hoa văn, không dùng cho chữ thân |
| `#222034` | `#c46c56` | 4.25 | ✓ ký tự trên phím [E] |
| `#3f3f55` | `#c49a6c` | 3.99 | không dùng: chữ trên nút nhấn là `#222034` |
| `#527a49` | `#eee5cf` | 3.95 | ✓ biểu tượng ✓; không dùng cho chữ thân |
| `#987051` | `#eee5cf` | 3.51 | chỉ nhãn phụ ngắn; thông tin quan trọng phải có ở chữ chính |
| `#696a6a` | `#c7c7b3` | 3.16 | ✓ nút khóa |
| `#eee5cf` | `#c46c56` | 2.98 | **cấm**: không dùng chữ sáng trên phím [E] |
| `#987051` | `#dfbf8a` | 2.51 | **cấm**: chữ phụ không đặt trên nền phụ / tab chưa chọn |

**Thanh tiến độ:** viền 1 px `#674c3b`, rãnh `#dfbf8a`, phần đầy `#a4bb72`, hàng pixel dưới của phần đầy
`#527a49`. Ô/bước đã hoàn thành tô `#527a49`.

## 9. Không làm

- Không xanh dương hay màu lạnh trong UI; không màu ngoài `upl_core_v1`.
- Không gradient, khử răng cưa, bo góc mượt, bóng mờ, chữ nướng vào texture hay scale lẻ.
- Không đặt UI gameplay vào scene campus sinh tự động: HUD thuộc shell `scenes/main/game.tscn` (PD-018;
  trước khi có shell thì ở `scenes/main/main.tscn`).
