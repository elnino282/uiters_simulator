# Tiến độ G7–G10

File này để một phiên làm việc mới tiếp tục được. Cập nhật cuối mỗi pha.
Plan tổng đã duyệt ở Cổng 1 (2026-11-17); các quyết định là PD-050…058 trong [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md).

## Trạng thái

| Pha | Nội dung | Nhánh | Trạng thái |
|---|---|---|---|
| 0 | Đọc tài liệu, plan tổng, Cổng 1 | – | Xong 2026-11-17 |
| 1 | Chuẩn bị: nhánh, mốc check, PD, file này | `feat/g7-piano` | Xong 2026-11-17 |
| 2 | Vẽ màn thiếu vào Figma (chọn bài piano, hiệu chỉnh, tạm dừng piano, Bạn bè, Sổ tay) | – | Chưa làm |
| 3 | G7 Piano | `feat/g7-piano` | Đang làm |
| 4 | G8 Đối kháng offline + art → Cổng 2 | `feat/g8-versus-offline` | Chưa làm |
| 5 | G9 Đối kháng online + Elo → Cổng 3 | `feat/g9-versus-online` | Chưa làm |
| 6 | G10 Menu 5 tab + bạn bè → Cổng 4 | `feat/g10-ui-friends` | Chưa làm |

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
- `gameplay_root.gd` đang 171 dòng (vượt 150 từ trước G7). G7–G9 không thêm dòng nào vào đó; G10 đưa về ≤150.

## Check đã chạy

| Ngày | Nhánh | Kết quả |
|---|---|---|
| 2026-11-17 | `main` (f9461fd), mốc trước khi sửa | 63/63 bước Godot của `validate.yml` thoát 0; Python: `validate_repo`, `build_uit_campus --check`, `build_asset_index --check` đạt, `unittest` 35 test OK |

## Việc còn lại của pha đang làm (G7)

1. Spike âm thanh Web, ghi kết quả vào PD-051.
2. Nội thất dùng chung (PD-050) + `interior_presence_test`.
3. `tools/midi_to_beatmap.py`, mẫu piano tổng hợp, 3 bài (Ode an die Freude, Für Elise phần A, Canon in D).
4. Core piano (`PianoChart`, `PianoJudge`, `PianoRules`) + `piano_core_test`.
5. Màn chơi, chọn bài, kết quả, hiệu chỉnh, tạm dừng; `piano_wiring.gd`; đặt đàn trong `toa_a_interior.tscn`.
6. Điểm piano trên server, BXH từng bài, mở khóa tai nghe.
7. Chuyển tiếp nốt cho người cùng level + `piano_relay_test`.
8. Art đàn, vách gỗ, cửa A116/A118 (script, manifest review).
9. Docs + thêm suite mới vào `validate.yml`.
