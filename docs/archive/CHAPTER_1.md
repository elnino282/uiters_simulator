> Đã thay thế 15/11/2026 – xem [ONLINE_PLAN.md](../ONLINE_PLAN.md)

# Chương 1 – Nhập học và khám phá khuôn viên

Trạng thái: **thiết kế đã duyệt (owner, 2026-11-11). Đã làm đủ bước 0–6, màn hoàn thành và autosave (PR 1.1–1.4, VS4–VS6); còn VS7 (polish, playtest, Web).** Quyết định: PD-032…036 trong
[PATTERN_DECISIONS.md](../PATTERN_DECISIONS.md). Tài liệu này thay §4 của [MVP_CAMPUS_TOUR.md](MVP_CAMPUS_TOUR.md).
Mọi NPC, tên và lời thoại đều hư cấu.

## 1. Mục tiêu trải nghiệm
- Chương mở đầu tuyến tính, dài 10–15 phút. Đi đúng đường chính mất khoảng 8 phút; phần còn lại là ảnh tuỳ chọn, NPC phụ
  và thoại.
- Campus nhỏ (đi từ cổng tới Tòa A mất khoảng 7 giây), nên thời lượng đến từ **nội dung chứ không từ quãng đường**.
  Phải đo lại khi playtest.
- Cảm xúc: hồi hộp ở cổng → được chào đón ở bàn phát thẻ → tò mò, muốn sưu tầm khi chụp ảnh → thấy mình thuộc về
  trường khi mặc áo.

## 2. Luồng nhiệm vụ (`quest_orientation_day`, `auto_start = true`)

| Bước | Kind | Mục tiêu | Marker bản đồ | Phần thưởng khi xong (PD-032) | Dòng HUD |
|---|---|---|---|---|---|
| 0 | TALK_TO | `npc_gate_guard` (dùng thoại của cổng; objective không gắn dialogue) | — (bản đồ còn khoá) | — | Trình giấy báo ở cổng A |
| 1 | VISIT | `loc_courtyard_a_e` | — | — | Đến bàn phát thẻ ở sân A - E |
| 2 | TALK_TO | `npc_guide_an` | `loc_courtyard_a_e` | `give_items = [item_student_card]`, `set_flags = [map_unlocked, letter_processed]` | Gặp chị An ở bàn phát thẻ |
| 3 | PHOTOGRAPH | `loc_toa_e_door` | `loc_toa_e_door` | — | Chụp lối vào Tòa E (nhấn C) |
| 4 | PHOTOGRAPH | 3 trong `[loc_gate_a_arrival, loc_toa_b_door, loc_toa_c_door, loc_nha_an_door, loc_cafe_voi]` (`target_ids`, `required_count = 3`) | mọi landmark chưa chụp; ! chỉ cái gần nhất | — | Chụp ảnh 3 địa điểm (x/3) |
| 5 | TALK_TO | `npc_guide_an` | `loc_courtyard_a_e` | `give_items = [item_uit_shirt]` | Quay lại bàn phát thẻ gặp chị An |
| 6 | EQUIP | `item_uit_shirt` | — | `set_flags = [chapter_1_completed]` | Mặc áo đồng phục (nhấn I) |

Sau bước 6: màn "Chương 1 hoàn thành" (số ảnh x/6, thời gian chơi), autosave, và một câu móc sang Chương 2 (thời khoá
biểu). Chế độ chơi (PD-033): `EXPLORE ⇄ DIALOGUE | MAP | PHOTO | MENU`. Pause chồng lên mọi chế độ.

## 3. Địa điểm và NPC
- **Bàn phát thẻ:** bàn 2 người ở **Sân giữa tòa nhà A – E**, cạnh cửa hông Tòa A nhìn sang Tòa E.
  - Nơi chốn đã kiểm chứng: cảnh 360 số 07, SOURCES S29/S30.
  - Cái bàn là sự kiện hư cấu.
  - Anchor `loc_courtyard_a_e`; toạ độ đo khi làm PR 1.1, kèm test reachability.
- **Dàn NPC (≤5, chưa cần PD-023):**
  - Bảo vệ ở booth cổng A: chỉ để hiển thị; tương tác vẫn đi qua `GateCheckpoint`.
  - Chị An: `npc_guide_an`, chuyển từ cổng về bàn phát thẻ.
  - Nhân viên thứ hai ở bàn: tên hư cấu, chọn lúc viết thoại.
  - Bình: bạn cùng khoá, đứng trước Canteen (VS4), gợi ý chỗ chụp ảnh.
  - Chi: ambient, cạnh lối vào Nhà ăn (VS4).
- **Giọng thoại:** nhân viên ấm áp; sinh viên hài hước. Lựa chọn hội thoại chỉ có một tầng và chỉ để tạo không khí,
  không làm thay đổi state.
- Lời bảo vệ dựa trên quy định đã kiểm chứng: phải đeo thẻ SV khi vào trường; không có thẻ có thể bị từ chối hoặc phải
  trình CCCD (UIT CITD, 2024-01-10; xem [CAMPUS_REFERENCE.md](../CAMPUS_REFERENCE.md)).

## 4. Album (PD-035): 6 ô trên trang "Địa điểm" của Sổ tay

| Ô | Landmark | `loc_*` | Tên cảnh 360 |
|---|---|---|---|
| 1 | Lối vào Tòa E (ảnh hướng dẫn, bắt buộc) | `loc_toa_e_door` | 41 "Lối vào tòa nhà E" |
| 2 | Cổng A và biển đá | `loc_gate_a_arrival` | 01 "Cổng A" |
| 3 | Tòa nhà B | `loc_toa_b_door` | (identity B đã xác minh) |
| 4 | Sảnh Tòa C | `loc_toa_c_door` | 30 "Sảnh tòa nhà C" |
| 5 | Nhà ăn | `loc_nha_an_door` | (identity theo vị trí) |
| 6 | Canteen | `loc_cafe_voi` | (identity suy ra từ vị trí) |

- Mỗi trang Album có:
  - **tên đã xác minh**;
  - **1 dòng mô tả ngoại hình** lấy từ [campus/APPEARANCE_EVIDENCE.md](../campus/APPEARANCE_EVIDENCE.md);
  - **1 dòng "ghi chú tân sinh viên"** hư cấu, ghi rõ là hư cấu.
- Không ghi chức năng phòng ban.
- Ảnh trong Album là `AtlasTexture` cắt từ art có sẵn. Không lưu ảnh chụp ra đĩa.
- Chụp thành công khi người chơi đứng trong `photo_radius` quanh `photo_subject`. Khung ngắm cố định quanh người chơi,
  không phải ngắm (owner, 2026-11-11).
- Chụp hỏng thì hiện lý do, không phạt.
- Khi chụp ảnh, camera khoá zoom 1:1. Các phím debug zoom vẫn bật ở chế độ khác (owner).

## 5. Vật phẩm (PD-034)
- `item_admission_letter`: có sẵn từ đầu. Sau bước 2 được giữ lại kèm cờ `letter_processed`.
- `item_student_card`: nhận ở bước 2. Từ đó cổng cho đi thẳng (nhánh PASS).
- `item_uit_shirt`: áo polo UIT trắng, cổ và viền tay xanh, logo UIT trên ngực (mẫu `shirt_polo_uit_v01`). Owner xác
  nhận là áo trường và cho phép dùng chữ/logo UIT (2026-11-11). Mặc vào thì đổi ngoại hình player.

## 6. Phím (InputMap)
| Phím | Hành động |
|---|---|
| E | Tương tác, lật thoại, chụp ảnh khi đang ngắm |
| Tab | Mở / thu gọn thẻ nhiệm vụ (tự thu sau 4 s; [UX_AUDIT.md](../UX_AUDIT.md)) |
| M | Bản đồ (khoá cho tới khi nhận thẻ) |
| C | Chế độ chụp ảnh |
| I | Túi đồ |
| J | Sổ tay / Album |
| Esc | Đóng lớp đang mở, hoặc Pause |

## 6b. Dẫn đường (PD-037, 2026-11-11)
- Dấu **!** vàng nhấp nhô trên mục tiêu khi mục tiêu nằm trong màn hình. Khi đứng đủ gần để hiện [E] thì dấu ! ẩn.
- **Mũi tên** ở mép màn hình (8 hướng) khi mục tiêu ngoài màn hình.
- Bản đồ (M) có ghim **"Bạn"** nhấp nháy và dấu ◆ **Nhiệm vụ**.
- Gợi ý tương tác: bóng thoại (người) hoặc con mắt (biển, quầy, cửa) trong khoảng 6 ô.
- Mục tiêu theo bước: bước 0 → `loc_gate_a_check`; bước 1 → `loc_courtyard_a_e`; bước 2 → chị An.

## 7. Chống kẹt và khả năng tiếp cận
- HUD luôn ghi rõ bước tiếp theo **kèm địa điểm**. Từ bước 2 trở đi có marker trên bản đồ.
- Khi một mục tiêu VISIT/PHOTOGRAPH trở thành hiện tại, kiểm tra ngay người chơi có đang đứng trong vùng không. Trigger
  hiện tại chỉ bắt lúc đi vào vùng.
- Pause có thêm "Về bàn phát thẻ" (VS7): khoá cho tới khi qua cổng và khi đang có overlay khác; đưa người chơi về
  trước bàn rồi lưu. Autosave sau mỗi bước (PD-019/022).
- VS7: bước VISIT trở thành hiện tại khi người chơi đang đứng trong vùng thì xong ngay.
- Lựa chọn thoại dùng được bằng phím (↑/↓, E/Enter) và bằng chuột. Không có giới hạn thời gian.

## 8. Lộ trình
| Slice | Nội dung |
|---|---|
| VS0 | Quyết định PD-032…036, tài liệu này, baseline test (xong 2026-11-11) |
| PR 1.1 | `ItemDefinition`, `InventorySystem`, `GameState.items/flags`, quest `auto_start` + phần thưởng, bước 0–2, bàn phát thẻ (prop tạm) — xong 2026-11-11 |
| PR 1.2 | Lựa chọn hội thoại một tầng, bảo vệ đứng cạnh chốt cổng (chỉ hiển thị, có art) — xong 2026-11-11 |
| PR 1.3 | `ModeController` và marker (làm sớm ở vòng UX/PD-037); `toggle_map`, khoá bản đồ đến khi có thẻ, toast — xong 2026-11-11 |
| PR 1.4 | Chụp ảnh lối vào Tòa E, `JournalSystem`, Album tối thiểu — xong 2026-11-11 (tạm thời quest hoàn thành sau ảnh Tòa E, cho tới VS4) |
| VS4 | Đủ 6 landmark, NPC phụ — xong 2026-11-11: bước 4, album đủ 6 ô, Bình ở Canteen, Chi ở Nhà ăn (tạm thời quest hoàn thành sau bước 4, cho tới VS5) |
| VS5 | Túi đồ, áo, trang bị, màn hoàn thành chương — xong 2026-11-11 (áo: shader đổi màu tạm; túi chưa có icon; màn kết chương một nút "Tiếp tục khám phá") |
| VS6 | Autosave, nút "Tiếp tục" — xong 2026-11-11 ("Về bàn phát thẻ" chuyển sang VS7) |
| VS7 | Polish, playtest bấm giờ, build Web, "Về bàn phát thẻ" trong menu tạm dừng (§7) — code và build Web xong 2026-11-11; playtest bấm giờ chờ owner |

## 9. Track asset (Pixelorama + Agent Sprite Forge; owner cho phép 2026-11-11)
Quy trình:
1. Chạy `forge_doctor` (skill `generate2dmedia`) để biết route tạo ảnh. Không có route thì báo owner, **không** tự
   chuyển sang `codeart2d`.
2. Tạo master still bằng `generate2dsprite` ở pixel finish, rồi đưa owner duyệt.
3. Dựng file `.pxo` trong Pixelorama: remap về `upl_core_v1`, outline `#222034`, vẽ frame 16×24.
4. Export vào `game/assets/` và tạo manifest (`review` → `approved`).

Trong lúc chờ art, dùng placeholder (tint, prop có sẵn, chữ). Khi art xong chỉ thay hình, không đổi node path.

| Ưu tiên | Asset |
|---|---|
| P0 | `prop_help_desk_v01` + `prop_desk_banner_v01` (bàn 2 chỗ, băng rôn "CHÀO MỪNG TÂN SINH VIÊN", khăn có chữ UIT), `npc_guide_an_v01`, `npc_desk_staff_v01` — **đã làm 2026-11-11** (manifest `review`); `npc_gate_guard_v01` đã làm ở PR 1.2 |
| P0 | `char_player_uniform_v01` (player mặc polo UIT; dùng palette-swap shader tạm cho tới khi xong) |
| P1 | Icon `item_admission_letter_v01`, `item_student_card_v01`, `item_uit_shirt_v01`; `ui_photo_viewfinder_v01`, `ui_polaroid_frame_v01`, `ui_map_marker_v01` |
| P2 | Portrait 48×48 cho An và bảo vệ; SFX màn trập |
