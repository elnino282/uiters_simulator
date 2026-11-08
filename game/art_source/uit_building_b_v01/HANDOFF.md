# Tòa B v01: bàn giao (08/11/2026)

## Trạng thái
- Bản **draft** code-drawn, chưa duyệt. Chỉ có sprite và dữ liệu; chưa sửa scene Godot nào và chưa có manifest
  (bước 4 làm sau khi duyệt).
- Hình khối lấy từ NewMap.glb (building_06):
  - nửa vòng tròn gồm 6 khối, mỗi khối ≈27.5°;
  - bán kính ngoài 379.5 px, trong 191.8 px, tâm (−778.2, −1831.4) theo khung game `gate_demo_conversion`;
  - số tầng (ước tính từ mô hình): trệt + 9 / 8 / 7 / 6 / 5 / 4 tầng trên, tức tổng 10 → 5;
  - khối cao nhất ở phía đông, gần cổng A.
- Tỉ lệ 256 px/unit (≈ 11 px/m nếu lấy 23 m/unit) giống cổng A và Tòa A. Một tầng = 32 px, trệt = 27 px, tường chắn mái 15 px.
- Màu (chủ sở hữu chọn ngày 08/11/2026) theo ảnh UIT Tour 360 "Sảnh nhà B": tường trắng/kem, chân tường xanh lá,
  dải kính đứng xanh ngọc viền xanh dương, hành lang có lan can ở mặt lõm. Texture GLB (xanh nhạt/cyan) và
  cs.uitmap.site (navy) mâu thuẫn với ảnh nên không dùng.
- Cửa (chủ sở hữu chọn "vẽ cả hai"):
  - **Sảnh chính** ở mặt lõm, chân bậc thềm giữa khối 3 và khối 4. Chỉ ghi trong JSON vì camera mặc định không thấy.
  - **Cửa phụ** ở mặt lõm, giữa khối 5 và 6. Có vẽ vì nhìn thấy được.
  - **Cửa mặt lồi** ở giữa khối 2: lựa chọn của game để người chơi đi từ cổng A vào là thấy. Mô hình không có cửa ở mặt này.
  - Tất cả `verified=false`.

## Kích thước
| File (`export_draft/`) | Kích thước | Ghi chú |
|---|---|---|
| `uit_building_b_base_v01.png` | 575×814 | Phần tường có chiều cao 3D < 35 px: chân tường, tầng trệt, dải tường dưới cửa sổ tầng 2. Vẽ dưới player |
| `uit_building_b_upper_v01.png` | 575×814 | Phần còn lại (tầng trên, mái, pergola). Vẽ trên player theo Y-sort. Cùng canvas và offset với base |
| `uit_building_b_footprint_v01.png/.json` | 575×814 | Footprint layout (Phase 01): polygon RDP 1.5 px (toạ độ sprite và theo pivot), kèm phương án cung tròn |
| `uit_building_b_landmarks_v01.json` | — | Pivot, đường ranh base/upper, 3 cửa, bảng thông tin, 6 khối |
| `uit_building_b_surroundings_v01.json` | — | Vị trí (theo pivot) của prop mới và prop dùng lại, thứ tự vẽ |
| `uit_steps_b_v01.png` | 22×13 | Bậc thềm cửa mặt lồi |
| `uit_planter_arc_b_{right,left}_v01.png` | 233×63, 285×307 | Bồn cây cong theo mặt lồi (bán kính R+6 … R+13, cao 6 px) |
| `uit_building_b_apron_v01.png` | 620×541 | Decal mặt đất: vỉa hè lát gạch vành ngoài rộng 24 px |
| `uit_motorbike_side_{red,blue}_v01.png`, `uit_motorbike_front_v01.png` | 20×14, 9×13 | Xe máy đỗ |

- Pivot = (−871, −1450) trong khung game, giống `building_sprites.json` của bản nháp `building_06`. Toạ độ trong sprite là (289, 815).
- Góc trên trái của sprite ở (−1160, −2265).
- Dùng lại nguyên trạng, chỉ đọc: `uit_tree_round_v01`, `uit_tree_tall_v01`, `uit_street_lamp_v01`, `uit_bin_v01` (gate_demo),
  `uit_bench_v01`, `uit_notice_board_v01` (street).

## File và thứ tự chạy
- `uit_building_b_v01.blend`: Blender 5.2.
  - Collection `Ref_ToaB_FromModel` chứa Tòa B tách từ NewMap.glb; `Ref_ToaB_Context` chứa vùng xung quanh.
  - `Building_B_Main` gồm `Building_B_Proj` (scale 1, √2, √2) và camera ortho (45°, 0, 0).
  - Text `b_build` = bản sao của script dựng.
  - File gốc NewMap.glb chỉ được đọc (đã kiểm sha256 `adf68211…`).
- Chạy lại toàn bộ:
  ```
  cd blender
  blender -b --factory-startup --python build_b_proj.py -- <đường dẫn NewMap.glb>   # .blend, ref_toab_faces.json, ../render_1x/
  python measure_b.py                                                                # building_b_geometry_v01.json
  cd ../codeart
  python building_b_v01.py && python surroundings_b_v01.py && python review_b_v01.py
  ```
- `blender/ref_toab_faces.json` (5.6 MB) là file trung gian sinh lại được, không cần commit.
- `render_1x/`: render workbench để đo, gồm `building_b_cls.png` (mã màu theo vật liệu/hướng) và các bản raw.
- `codeart/modules/` (dùng lại cho tòa khác):
  - `upl_pixel.py`: palette dạng chỉ số, lưu file kèm kiểm palette và alpha;
  - `projection.py`: z-buffer cho phép chiếu 3/4;
  - `facade.py`: `arc_prism`, `extrude_polygon`, `facade_s`;
  - `ramps.py`: ramp sáng/vừa/tối theo vật liệu;
  - `window_bay.py`, `column.py`, `railing.py`, `roof.py` (mái phẳng, pergola), `steps.py`.
- Mỗi PNG xuất ra đều qua `save()`. Hàm này báo lỗi nếu có màu ngoài upl_core_v1 hoặc alpha khác 0/255.
- `review/`:
  - `building_b_full_v01_{1x,4x}.png`: toàn cảnh, mannequin 16×24 ở cửa mặt lồi, mannequin bị upper che nửa người
    ở đầu đông khối 1, và dải cổng A v04 đặt trên cùng đường nền với cửa;
  - `building_b_door_v01_4x.png`: cận cảnh cửa;
  - `building_b_layers_v01_1x.png`: full / base / upper + footprint.

## Cần sửa tay trong Pixelorama
Tạo `.pxo` mới có layer `base_generated` và `touchup` như cổng A. Xuất dưới tên `_v02`, không ghi đè `_v01`.
1. **Bậc thềm cửa mặt lồi** đang trông như một khối trắng và che chân cửa kính. Cần vẽ lại mặt bậc/cổ bậc, thêm bóng bên phải, cho bậc hạ thấp để thấy cửa.
2. **Cửa mặt lồi**: mái che 4 px còn mỏng. Thêm bóng đổ dưới mái che và tay nắm. Không thêm chữ/biển tên khi chưa xác minh.
3. **Răng cưa ở cung**: viền tường chắn mái, đường sàn và vạch vỉa hè dọc cung có bậc không đều (rõ nhất ở mép mái khối 2–3 và đáy mặt lồi). Làm lại cho bước 1–2 px đều nhau.
4. **Bậc tường giữa khối 1 và 2** (mặt bên nhìn gần như ngang) đang thành một đường nét đứt sẫm. Nối liền thành nét 1 px, hoặc thêm 1–2 px tường sáng.
5. **Pergola**: chưa có bóng trên mái, dầm và cột mảnh dính vào nhau. Thêm bóng dầm (`#9b9c91`) lệch xuống phải 2–3 px và làm rõ cột.
6. **Hành lang mặt lõm** (khối 5–6, phía trên trái): lan can và cửa phòng dày đặc. Kiểm lại cho dễ đọc ở 1x, và đối chiếu thêm với ảnh "Sảnh nhà B".
7. **Dải kính xanh ngọc** ở đầu khối: ở góc nhìn này gần như bị che hết. Cân nhắc thêm dải kính ở chỗ nối khối trên mặt lõm (thấy được ở khối 5–6).
8. **Mái**: mỗi khối chỉ có một nắp kỹ thuật (lựa chọn của game). Đối chiếu vệ tinh rồi thêm hoặc xoá bồn nước, máy lạnh.
9. **Xe máy**: hình dáng còn thô (bánh, tay lái, yên). Vẽ lại và cân nhắc thêm hướng nhìn từ sau.
10. **Bồn cây cong**: thành bồn chỉ 1–2 px, chưa có chiều sâu. Bồn bên trái dài 285×307, nên tách thành đoạn ngắn để tái sử dụng.
11. **Vỉa hè (apron)**: mạch gạch theo cung có chỗ chồng nhau, nhất là ở hai đầu.
12. **Ranh base/upper (35 px)**: soi ở 4x xem có vệt nối nào không. Hiện chưa thấy.

## Việc còn mở
- Không có cảnh 360 nào thấy mặt lồi, nên cửa sổ, chân tường và cửa ở mặt lồi đều theo nhịp của mô hình và là lựa chọn của game.
- Số tầng mới là ước tính: mô hình cho trệt + 9 ở khối cao nhất. Ảnh 360 chưa đếm chắc được.
- Chưa xác định mét/unit. Mô hình có tầng = 0.125 unit, tức ≈ 2.9 m nếu lấy 23 m/unit, thấp so với thực tế.
- Y-sort: tòa hình cung bao quanh quảng trường nên một pivot không đủ cho người chơi đứng trong quảng trường.
  Khi tích hợp cần xem lại: tách upper theo khối hoặc dùng nhiều điểm sort.
- Bậc thềm và bồn tròn của quảng trường (mặt lõm) chưa vẽ vì bị tòa nhà che ở góc nhìn này.
- Manifest `docs/art/manifests/building_b_v01.json` đã ghi ngày 08/11/2026, status `concept` (hiển thị "draft"
  trong index). Có 11 file concept: 10 PNG trong `export_draft/` và ảnh review 1x. Chưa có file production; muốn
  dùng trong game phải chép sang `game/assets/campus/buildings/` rồi lên `review`/`approved`.
