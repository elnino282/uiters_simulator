> Đã thay thế 15/11/2026 – xem [BASKETBALL.md](../../BASKETBALL.md)

# Kế hoạch triển khai: minigame Đối kháng bóng rổ

Mỗi giai đoạn là một PR nhỏ, kiểm được, theo READ → ANALYZE → PLAN → IMPLEMENT → VERIFY → REVIEW → DOCUMENT
(AGENTS.md). Chưa giai đoạn nào được bắt đầu. G0 xong (2026-11-15): owner đã chấp nhận PD-038, PD-039, PD-040, PD-042.

Tham chiếu: [MECHANICS_SPEC.md](MECHANICS_SPEC.md), [PARAMETERS.md](PARAMETERS.md),
[GODOT_ARCHITECTURE.md](GODOT_ARCHITECTURE.md), [FIGMA_REVIEW.md](FIGMA_REVIEW.md).

| Giai đoạn | Nội dung | Tiêu chí chấp nhận | Kiểm tra mới (thêm vào `validate.yml`) |
|---|---|---|---|
| **G0. Quyết định** (xong 2026-11-15) | Owner duyệt PD-038 (mode MINIGAME + host), PD-039 (sim tất định + nguồn input), PD-040 (thống kê trong save). Mọi câu hỏi trong FIGMA_REVIEW đã chốt; phạm vi online được chấp nhận (PD-041), thiết kế kỹ thuật online để G10. Đã chốt 2026-11-15: góc ngang, siêu kỹ năng ở G8, luật 2:00 + hiệp phụ 15 s, 2v2 không chuyền bóng, vạch 3 điểm như tham chiếu, kèm sát không ảnh hưởng độ chính xác, online + Android có làm sau offline. Xác minh vị trí sân bóng rổ thật trong `CAMPUS_REFERENCE.md` hoặc đánh dấu hư cấu. | PD ở trạng thái `Accepted` hoặc đã sửa. | — |
| **G1. Sân + cầu thủ** | `BasketballPhysics`, `BasketballPlayerSim`, `BasketballMatch` bước 60 Hz, sân placeholder 640×360, một cầu thủ điều khiển bằng `bb_p1_*`: chạy, nhảy, lái trên không, dash, đứng chặn. Scene test riêng (không vào campus). | Bay 0,82–0,89 s, đỉnh 100–106 px; dừng ≤ 2 bước; dash 0,37 s + hồi 1 s. Cảm giác: owner thử 5 phút. | `bb_player_sim_test` |
| **G2. Bóng + ném** | `BasketballBallSim`, `BasketballHoop` (vành 3 điểm, bảng, cảm biến), `BasketballShotModel`; nhặt bóng, ném nhảy/đứng, úp, nảy sàn, ghi điểm 2/3. Vòng canh thời điểm trên player view. | Xác suất ném chuẩn khớp bảng §3.4 (±3% trên 10 000 mẫu). Bóng ném chuẩn vào rổ ≥ 98% khi không bị chặn. | `bb_shot_model_test`, `bb_ball_sim_test` |
| **G3. Phòng thủ + kỹ năng** | Cướp (trượt, tầm 44, choáng 1,1 s), chặn khi nhảy, đứng chặn, giả ném. Siêu kỹ năng **chưa** làm (owner 2026-11-15: giai đoạn sau). | Hành vi đúng đặc tả §4. | `bb_steal_block_test` |
| **G4. Luật trận 1v1** | `BasketballMatchSim`: đếm ngược, tung bóng, đồng hồ 120 s (dừng đúng lúc), giao bóng sau bàn, chờ bóng cuối, hiệp phụ 15 s, `target_score` tuỳ chọn. 2 người cùng bàn phím. | Trận 1v1 chơi trọn vẹn bằng hai bàn tay. | `bb_match_sim_test` |
| **G5. AI** | `BasketballAI` với 6 chiến lược, 3 loại bộ hẹn giờ, 8 bậc `.tres`; Dễ/Vừa/Khó = bậc 1–2/3–4/5–6. | Cùng seed → cùng trận. Tỉ lệ thắng của AI bậc 6 trước AI bậc 2 ≥ 70% trên 50 trận giả lập. Owner thắng được Dễ trong lần chơi đầu. | `bb_ai_test` |
| **G6. 2v2** | Đồng đội AI (phòng thủ không kèm bóng, điểm chờ 200), cướp chọn người gần nhất, giao bóng luân phiên. | Trận 2v2 với NPC chạy ổn định 10 trận giả lập không kẹt. | mở rộng `bb_match_sim_test`, `bb_ai_test` |
| **G7. Vào từ campus + màn hình** | Sân trong `main.tscn` (`Interactable court_basketball`), `ModeController.MINIGAME`, `BasketballWiring`, màn 11/12/13/15/16/18/19 theo Figma đã cập nhật, thống kê vào `GameState` + autosave. Art: placeholder đến khi có sprite được duyệt (pixel-art-integration). | Từ campus vào trận, thắng/thua, quay lại đúng chỗ; save có thống kê; Esc tạm dừng. Hướng dẫn chơi thủ công trong `GAMEPLAY_LOOP_PLAYTEST.md`. | `bb_flow_test` (`--fixed-fps 60`), cập nhật `save_test` |
| **G8. Siêu kỹ năng** | Năng lượng (người 18 s), một siêu kỹ năng trên sân cùng lúc, đồng hồ dừng khi dùng; 4 kỹ năng với tên và hiệu ứng riêng của dự án; AI dùng 2 kỹ năng như tham chiếu. Mở ô thanh năng lượng đã chừa trên HUD. | Đúng đặc tả §4; không phá cân bằng lõi (owner playtest). | `bb_super_test` |
| **G9. Giải đấu (tuỳ chọn)** | 8 đội sinh viên, loại trực tiếp, độ khó tăng theo vòng, bảng điểm giải. | Chơi trọn một giải, lưu/tiếp tục. | `bb_tournament_test` |
| **G10. Online** | Phòng chờ, mời bạn trong phòng, 1v1/2v2 online (NPC lấp chỗ), Elo, bảng xếp hạng (Figma 12, 14, 18, 19). Trong phạm vi (PD-041, owner 2026-11-15). Thiết kế: [ONLINE_DESIGN.md](ONLINE_DESIGN.md) (PD-042 `Accepted`, PD-043 hoãn; bước N0–N5). Thứ tự (owner): phòng tối giản → bóng rổ online → online campus. Định danh/Elo hoãn; máy chủ thật có sau (thử trên LAN). PD-042 đã duyệt và GDD đã ghi phạm vi online (2026-11-15). | Hai máy chơi trọn một trận không lệch trạng thái; rời trận bị trừ Elo có xác nhận. | `bb_net_sync_test` (mô phỏng hai đầu cùng seed) |
| **G11. Android** | HUD cảm ứng (Figma 17), `BasketballTouchInput`, export APK. | Chơi trọn trận trên điện thoại; vùng an toàn 48 px. | `bb_touch_input_test` |

## Rủi ro

| Rủi ro | Giảm thiểu |
|---|---|
| Va chạm bóng–vành tự viết cho cảm giác khác game tham chiếu. | G2 có scene thử nghiệm bắn hàng loạt; tinh chỉnh hệ số hồi phục trong `.tres`. |
| Bóng 29 px (k = 0,8) quá to so với pixel art 16 px. | Bán kính là dữ liệu; thử 10–12 px và chỉnh độ rộng cảm biến tương ứng. |
| Thêm `MINIGAME` vào `ModeController` ảnh hưởng mọi overlay. | PD-038, test `mode_controller_test` mở rộng. |
| Tăng `SCHEMA_VERSION` làm hỏng save cũ. | Migrate 1 → 2 (thiếu khoá → rỗng) + test. |
| Tên/hình gần giống game tham chiếu. | Nhân vật là sinh viên/NPC dự án, tên kỹ năng tiếng Việt riêng, logo và sân UIT; review trước khi merge art. |
| Phím 2 người cùng bàn phím xung đột (ghosting). | Chọn cụm phím cách xa; cho đổi phím ở màn Cài đặt (Figma 10). |
