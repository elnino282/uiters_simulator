> Đã thay thế 15/11/2026 – xem [ONLINE_PLAN.md](../ONLINE_PLAN.md)

# MVP – Tham quan trường UIT (Game Design Doc)

> **2026-11-11:** Chương 1 "Nhập học và khám phá khuôn viên" ([CHAPTER_1.md](CHAPTER_1.md), PD-032…036) thay nhiệm vụ ở §4
> (giữ id `quest_orientation_day`) và quyết định #5 (An là nhân viên đứng tại bàn phát thẻ). `TimeSystem` dời sang Chương 2.
> Các mục khác của tài liệu này vẫn áp dụng khi không mâu thuẫn với Chương 1.

## 1. Tầm nhìn MVP
- Mục tiêu: **khám phá trường và tương tác**. Chưa có GPA, lịch học, quan hệ, kinh tế (để mở rộng sau).
- Động lực chơi: nhiệm vụ **"Tuần đầu tân sinh viên"** làm phần hướng dẫn, sau đó mở **Sổ tay khám phá** để người chơi tự do đi tiếp.
- Nguyên tắc: mọi hệ thống làm sẵn "chỗ cắm" để mở rộng sau mà không phải viết lại.

## 2. Các quyết định đã chốt
| # | Hạng mục | Quyết định |
|---|---|---|
| 1 | Cốt lõi | Khám phá + tương tác trước, phát triển thêm sau |
| 2 | Động lực | Chuỗi nhiệm vụ dẫn đường + Sổ tay khám phá |
| 3 | Tòa nhà | Một số tòa trọng điểm vào được bên trong, các tòa còn lại chỉ có bên ngoài kèm bảng thông tin |
| 4 | Tương tác | Bảng thông tin, NPC, check-in/chi tiết ẩn |
| 5 | Nhân vật | Tân sinh viên tự tạo; **không có NPC dẫn đường** (*2026-11-11: An là nhân viên đứng yên tại bàn phát thẻ, PD-036; tạo nhân vật dời sau Chương 1*) |
| 6 | Tìm đường | Bản đồ toàn trường (phím M) + biển chỉ dẫn trong game. **Không** có bản đồ nhỏ góc màn hình, **không** có mũi tên (*2026-11-11: thay bằng PD-037: dấu ! trên mục tiêu, mũi tên ở mép màn hình và dấu trên bản đồ*) |
| 7 | Thời gian | Đổi buổi theo tiến trình nhiệm vụ (Sáng → Trưa → Chiều), không có đồng hồ chạy |
| 8 | Cổng trường | Nhấn **E** để trình thẻ mới được vào |
| 9 | Sổ tay | 2 mục: **Địa điểm** (% theo khu) và **Người quen** |
| 10 | Giọng thoại | NPC chính ấm áp, có ích; sinh viên đi ngang thì hài hước |
| 11 | Hệ thống thoại | **Giữ `DialogueRunner` có sẵn**, mở rộng để rẽ nhánh theo điều kiện. Chưa dùng plugin (xem lại Dialogue Manager 4 khi làm hệ thống quan hệ) |
| 12 | Engine | **Godot 4.7.2**, renderer Compatibility |
| 13 | Lưu game | **Tự động lưu, 1 slot** |
| 14 | Kiến trúc | **Không thêm autoload** (PD-018). Mọi hệ thống mới do `GameplayRoot` tạo và nối signal |

## 3. Tạo nhân vật (tối thiểu)
- Tên, 2–4 ngoại hình có sẵn, chọn ngành (9 ngành UIT).
- MVP: ngành chỉ hiện trên thẻ sinh viên. Sau này: mở tuyến nhiệm vụ riêng theo ngành.

## 4. Nhiệm vụ "Tuần đầu tân sinh viên"

> Thay bằng Chương 1 (PD-036). Bảng dưới giữ lại để tham khảo cho các chương sau.

Làm bằng cách **mở rộng quest có sẵn `quest_orientation_day`**, không tạo quest mới. Người chơi bắt đầu với vật phẩm **Giấy báo nhập học**.

| Buổi | Bước | Địa điểm | Sự kiện hoàn thành | Kết quả |
|---|---|---|---|---|
| Sáng | 1. Trình giấy báo nhập học ở cổng | Cổng chính | `talked_to` bảo vệ | Bảo vệ chỉ đường; mở bản đồ (M) |
| Sáng | 2. Nhận thẻ sinh viên | Văn phòng nhận thẻ [TBD tòa] | `talked_to` cán bộ | Giấy báo → Thẻ SV; từ đây cổng kiểm tra thẻ |
| Sáng | 3. Tìm phòng học đầu tiên | Tòa học [TBD] (có bên trong) | `visited` phòng học | Gặp NPC bạn cùng lớp |
| Trưa | 4. Ăn trưa | Căng tin (có bên trong) | `visited` căng tin | Bạn cùng lớp kể về CLB |
| Chiều | 5. Ghé một nơi tùy chọn | Bảng tin CLB / sân | `visited` một trong các nơi | Tạo cảm giác tự do |
| Chiều | 6. Ra về | Cổng / nhà xe | `visited` cổng | **Mở Sổ tay khám phá** |

- Thư viện: tạm chỉ có bên ngoài + bảng thông tin (sẽ cập nhật sau).
- Mô tả nhiệm vụ phải **ghi rõ địa điểm**, và mục tiêu được **đánh dấu trên bản đồ M** (vì không có mũi tên).
- Mỗi bước đi ngang 1–2 chi tiết ẩn để người chơi biết là có thứ để đi tìm.

## 5. Cổng trường – `GateCheckpoint`
Là một `Interactable` có sẵn cộng thêm script kiểm tra thẻ. Nhấn E tại cổng:
- **Có thẻ SV**: **không mở hộp thoại**; thẻ hiện nhanh, barrier mở ngay.
- **Chỉ có giấy báo** (lần đầu): `DialogueRunner` chạy thoại `gate_no_card`, bảo vệ chỉ đường, rồi cho vào.
- **Không có gì**: thoại từ chối (dành cho sự kiện "Quên thẻ" sau này).

Mỗi ngày mới bắt đầu ở **ngoài cổng**. MVP chỉ cần một dải nhỏ ngoài cổng (vỉa hè, cây, biển trạm xe buýt), làm thành **scene riêng `Outside_Gate`**, không vẽ chung vào bản đồ trường. Kiểm tra `scenes/world/entrance` có sẵn trước khi tạo mới.

Ngoại lệ tạm (2026-11-06, chủ dự án đồng ý): `gate_street.tscn` và `World/GateFrontage/Street` trong `main.tscn` vẽ đường Hàn Thuyên, vỉa hè và cây trước cổng. Phần này chỉ để hiển thị, chưa phải khu ngoài cổng của gameplay. Khi có `Outside_Gate`, hãy chuyển nó sang scene đó hoặc gỡ đi.

## 6. Sổ tay khám phá
- **Địa điểm**: các tòa/khu, % hoàn thành theo từng khu.
  - Đọc bảng thông tin = đã ghé; nội dung bảng xem lại được trong trang của tòa.
  - Chi tiết ẩn = các ô "???" trong trang của từng khu, giúp tăng %.
- **Người quen**: NPC đã nói chuyện + một dòng giới thiệu (mầm của hệ thống quan hệ).
- Phần thưởng hoàn thành: **[TBD]**. Ý tưởng: trang trí thẻ SV, cảnh "Chào mừng Uiter" khi đạt 100%.

## 7. Dàn NPC MVP
| NPC | Vị trí | Vai trò | Giọng |
|---|---|---|---|
| Bảo vệ cổng | Cổng | Kiểm tra thẻ, chỉ đường lần đầu | Ấm áp |
| Cán bộ văn phòng | Chỗ nhận thẻ | Phát thẻ SV | Ấm áp, có ích |
| Bạn cùng lớp | Phòng học, căng tin | Người quen đầu tiên, kể về CLB | Ấm áp |
| Cô căng tin | Căng tin | Thoại gắn với món ăn | Ấm áp, vui |
| 3–5 SV đi ngang | Rải khắp trường | Mẹo vặt, gợi ý chi tiết ẩn | Hài hước |

Tất cả là nhân vật hư cấu theo kiểu người, không dựa trên người thật. Đối chiếu với 3 NPC đã có trong `data/npcs/`.

## 8. Kiến trúc kỹ thuật (Godot 4.7.2)

### 8.1 Hiện trạng project (kiểm kê 05/11/2026)
- **Không có autoload**, **không có plugin**. PD-018 (thay PD-009) → không thêm autoload mới; chuyển scene giữ state bằng scene vỏ `game.tscn` + `LevelHost`.
- Kiến trúc mediator: `scripts/gameplay/gameplay_root.gd` tạo `GameState`, `DialogueRunner`, `QuestTracker` và nối signal giữa chúng.
- `GameState` (RefCounted, `class_name GameState`): `quest_status`, `quest_step`, `event_counts`.
- `QuestTracker`: bắt đầu / tiến bước / hoàn thành quest theo sự kiện `talked_to` / `visited`.
- `Interactable` (Area2D): `subject_id`, `prompt`, `dialogue`, signal `interacted`. `InteractionDetector` của Player chọn mục tiêu gần nhất.
- `Player` (CharacterBody2D): polling `Input.get_vector`, `move_speed = 120`, `set_controls_enabled(false)` khi hội thoại.
- Input: `move_*` (WASD/mũi tên), `interact` (E). **Chưa có** action mở bản đồ (M).
- Lớp vật lý: 1 = player, 2 = world, 3 = interaction.
- Hiển thị: viewport 640x360, cửa sổ 1280x720, integer scale, renderer Compatibility.
- Dữ liệu: `data/npcs` (3), `data/quests` (`quest_orientation_day`), `data/dialogue`, `data/locations` (2).
- Test: 11 suite `*_test.gd` → mọi thay đổi phải giữ các test này chạy qua.

### 8.2 Mở rộng thay vì tạo mới
| Nhu cầu | Cách làm |
|---|---|
| Cờ thẻ / giấy báo / buổi | **Mở rộng `GameState`**: `has_admission_letter`, `has_student_card`, `period` |
| Chuỗi nhiệm vụ | **Mở rộng `QuestTracker`** và `quest_orientation_day` |
| Tương tác | **Dùng lại `Interactable`**; `GateCheckpoint` = Interactable + script kiểm tra thẻ |
| Thoại rẽ nhánh | **Mở rộng `DialogueRunner`**: hỗ trợ điều kiện đọc cờ từ `GameState` |
| Thời gian | **`TimeSystem` (RefCounted, mới)** do `GameplayRoot` tạo; nghe tín hiệu xong bước của QuestTracker → đổi `GameState.period` → phát `period_changed` |
| Sổ tay | **`JournalSystem` (RefCounted, mới)** do `GameplayRoot` tạo; nghe `visited` / `talked_to` |
| Lưu game | **`SaveService` (RefCounted, mới)** do `GameplayRoot` tạo (xem 8.3) |
| Bản đồ M | Thêm input action `toggle_map` (M), thay physical keycode trong `campus_pixel_map.gd`. MVP không mở bản đồ khi ở trong tòa |

### 8.3 Lưu game
- `GameState.to_snapshot()` / `restore()` (PD-019). `JournalSystem` **không** có hàm lưu riêng: tiến độ Sổ tay nằm trong `GameState` (PD-021).
- Dữ liệu lưu (đều nằm trong `GameState`): `schema_version`, quest, cờ/vật phẩm, buổi, tiến độ Sổ tay, scene (level) hiện tại, vị trí người chơi.
- File: `user://save_slot_1.json`, có `schema_version` trong file; chỉ `SaveService` (PD-022) đọc/ghi.
- Thời điểm lưu: xong một bước quest, đổi buổi, đi qua cổng.
- Web: `user://` nằm trong bộ nhớ trình duyệt; kiểm tra `OS.is_userfs_persistent()`, nếu false thì báo cho người chơi.
- Màn hình bắt đầu: có save → hiện nút "Tiếp tục". Tải game: vào đúng scene và vị trí đã lưu; "ngày mới bắt đầu ngoài cổng" chỉ áp dụng khi sang ngày.

### 8.4 Dữ liệu
Dùng định dạng có sẵn trong `data/` (npcs, quests, dialogue, locations), chỉ bổ sung trường khi cần:
- Địa điểm: thêm khu, nội dung bảng thông tin, ảnh tham chiếu, danh sách chi tiết ẩn.
- NPC: thêm dòng giới thiệu (cho Sổ tay), các buổi xuất hiện.

### 8.5 Scene
Bản đồ trường chính, `Outside_Gate`, phần bên trong của tòa học và căng tin. Mỗi tòa có bên trong là một scene riêng, nối bằng cửa. Các scene này là level được đổi dưới `LevelHost` trong scene vỏ `game.tscn` (PD-018).

## 9. Mẫu thông tin cho mỗi tòa (điền khi hoàn thiện)
> Tên tòa · Chức năng thực tế · Có bên trong không (có/không) · 1–2 phòng tiêu biểu · Ảnh tham chiếu · Một chi tiết "chỉ dân UIT mới biết"

## 10. Thứ tự triển khai đề xuất
1. Mở rộng `GameState` (cờ thẻ/giấy báo) + `GateCheckpoint` + thoại rẽ nhánh ở cổng.
   *Xong 2026-11-06* (xem `ARCHITECTURE.md`): chưa có `Outside_Gate`, chưa đổi giấy báo → thẻ, chưa có hình thẻ (chỉ signal `card_shown`), barrier chỉ là collision.
2. Mở rộng `quest_orientation_day` theo 6 bước + `TimeSystem`.
3. `SaveService` (tự động lưu).
4. `JournalSystem` + giao diện Sổ tay.
5. Bản đồ toàn trường (M) + đánh dấu mục tiêu.
6. Tạo nhân vật tối thiểu.

## 11. Còn để ngỏ / mở rộng sau
- [TBD] Gán bước nhiệm vụ vào tòa thực tế (nhận thẻ, phòng học đầu tiên).
- [TBD] Phần thưởng Sổ tay.
- Ý tưởng để sau: sự kiện "Quên thẻ", phần bên trong thư viện, nhiệm vụ theo ngành, lịch học/GPA, quan hệ NPC (xem lại Dialogue Manager 4), mở rộng khu ngoài cổng (KTX, xe buýt).
