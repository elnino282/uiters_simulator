# Phần nối C–E v01 (mái che xanh, sân bậc đá): bàn giao (08/11/2026)

## Trạng thái
- Bản draft code-drawn. Chủ dự án đã duyệt và cho tích hợp ngày 08/11/2026 (PD-027). Đã vào game ở `World/LinkCE`
  trong `main.tscn`. Manifest: `docs/art/manifests/c_e_link_v01.json` (decal sân), `c_e_link_roof_v01.json` và
  `c_e_link_props_v01.json`, tất cả status `integrated`.
- Hình khối lấy từ NewMap.glb, đo bằng `blender/measure_link.py`, ghi ra `blender/link_c_e_geometry_v01.json` và bản đồ
  nhãn mặt bằng `blender/link_c_e_plan_v01.png`. Toạ độ theo trục mặt tiền của tòa C: u dọc trục dài của C, v ra khỏi
  mặt bắc của C. Chiều cao tính theo mặt đất của C.
- **Mái che xanh:**
  - u 1040.5–1091.7 (rộng 51 px), v −1232.5 → −712.9 (dài 520 px), từ mặt bắc C (v −1224) tới con đường;
  - đáy mái cao 41 px, đỉnh 45.3 px;
  - 10 nhịp, 2 hàng cột ở u 1043.7 và 1088.2, tổng 20 cột, nhịp 51.15 px;
  - mép tây của mái áp sát mặt đông của E (u 1041.1);
  - nhánh mái ở u 937–989 nằm trong footprint của E, nên thuộc tòa E và không nằm trong phần này.
- **Sân bậc đá:**
  - lối đi của C cao 2.6 px; bậc lên tới 15.4; bãi cỏ 20.5; quảng trường 21.8; bồn và bờ 27;
  - hai chỗ bậc, mỗi chỗ 5 bậc (cao 2.5 px, sâu 5 px), lên theo hướng bắc về phía E: một chỗ ngay dưới mái che, một chỗ
    ở góc đông (u 1475–1525);
  - 4 bồn thấp trên lối đi; bồn chạy dọc đỉnh tường chắn; 4 bồn cây và các dải cỏ trên quảng trường;
  - 6 dù trên quảng trường (mô hình có 6; lúc hỏi mình nói nhầm là 5). Màu xanh theo ảnh 360, chủ dự án chọn ngày
    08/11/2026.
- **Mặt đất trong game phẳng** (chủ dự án chọn ngày 08/11/2026):
  - sân, lối đi và bậc là decal dưới player, không chặn;
  - các bậc vẽ thành mặt bậc. Mặt đứng của bậc quay về phía C nên camera không thấy.
- **Bị che:** tháp 12 tầng của tòa E đứng giữa camera và gần hết mái che. Vì vậy trên màn hình chỉ thấy đầu phía bắc
  của mái (gần đường), 12 cột phía bắc bị che kín, và bồn thấp đầu tiên trên lối đi cũng bị che.
  - Khi vẽ, khối của C và E được đưa vào z-buffer làm vật che. Pixel nào của mái, cột hay bồn bị che thì bỏ đi, nên mái
    (z 1) không bao giờ đè lên C hay E.
  - Các phần bị che kín vẫn giữ collision, nhưng không có sprite (`hidden_by` trong atlas JSON).
- Tỉ lệ 256 px/unit, người 16×24. Palette upl_core_v1, alpha nhị phân.

## Kích thước (`export_draft/`)
| File | Kích thước | Ghi chú |
|---|---|---|
| `c_e_link_roof_v01.png` | 160×207 | Lớp mái, z 1 (vẽ trên player); mờ về alpha 0.35 khi player đứng dưới (PD-027) |
| `c_e_link_props_v01.png` + `.atlas.json` | 486×511 | 20 cột, 5 bồn (một bồn bị che), 7 bồn và tường, 6 dù; mỗi phần có `node_pos_game_px` (điểm mặt đất gần camera nhất), offset và polygon collision |
| `c_e_link_terrace_v01.png` | 713×714 | Decal mặt đất, z −4 (dưới apron của C và E ở z −3) |
| `c_e_link_layout_v01.json` | — | Mái (vị trí, vùng mờ = hình chiếu mái xuống mặt đất, alpha và thời gian mờ), decal, các bậc, các mép chạm |

- Kích thước dự kiến đã báo: mái ≈ 400×420 trước khi bị che; decal ≈ 700×700.
- Collision: chân cột và chân dù 4×4 px; bồn và tường theo polygon; thêm một dải tường mảnh ("wall_edge") giữa bậc dưới
  mái che và bồn đỉnh tường. Bậc và sân không có collision.

## File và thứ tự chạy
```
cd blender
blender -b --factory-startup --python build_link_proj.py -- <đường dẫn NewMap.glb>   # .blend, ref_link_faces.json, ../render_1x/
python measure_link.py
cd ../codeart
python link_c_e_v01.py && python review_link_v01.py
```
- Module kit mới: `canopy` (tấm mái, cột, gân theo nhịp) và `terrace` (lát nền, mặt bậc trên decal, bồn nổi). Đã chạy lại
  các script của B, E và C: không có ảnh nào đổi.
- Chạy lại cho ra file giống hệt: 10/10 file trùng sha256.
- Review:
  - `review/c_e_link_v01_{1x,4x}.png`: C v02, E v02, cây sinh tự động và phần nối, vẽ theo thứ tự Godot, đúng toạ độ;
  - `c_e_link_v01_faded_1x.png`: mái ở alpha 0.35, chỉ để xem; màu pha ở đây không phải màu palette;
  - 4 mannequin: dưới mái ở đầu phía C (bị tháp E che), trên quảng trường, ở chân bậc phía đông, sau một cột.

## Cần sửa tay trong Pixelorama (gợi ý)
1. Mép đường ở đầu bắc mái che: chỗ lối dưới mái gặp đường campus.
2. Dù: thêm bóng tán trên nền sân.
3. Bồn trên đỉnh tường: mép bồn chạy dài, cân nhắc chia đoạn.
4. Mặt sân: so màu lát đá với ảnh 360 (đang dùng `n4` / `n3`).

## Trong game (08/11/2026)
- Asset nằm ở `game/assets/campus/c_e_link/`: mái, atlas prop, decal sân.
- `World/LinkCE` (bật y-sort):
  - `Terrace`: decal, z −4;
  - `Post00`…`Post19`, `Planter*`, `Bed*`, `WallEdge`, `Umbrella0`…`Umbrella5`: StaticBody2D trên layer 2, mỗi cái có
    polygon `Footprint`. Phần bị E che kín thì không có `Sprite2D`;
  - `CanopyFade` (`scripts/world/canopy_fade.gd`): Area2D theo hình chiếu mái, chỉ theo dõi layer player. Bên trong có
    `Roof` (z 1).
  - Các node được viết ra từ `c_e_link_layout_v01.json` và `c_e_link_props_v01.atlas.json` bằng một script tạm.
- Test:
  - `game/tests/canopy_fade_test.gd` (10 check);
  - `game/tests/c_e_link_test.gd` (112 check): nạp `main.tscn`, kiểm thứ tự lớp, collision nhỏ ở chân cột và dù, đi
    qua được hai chỗ bậc và lối dưới mái, bồn đỉnh tường chặn được, mái mờ khi player đứng dưới và hiện lại khi ra, mép
    mái khít mặt C và mặt E;
  - cả hai đã thêm vào CI.

## Việc còn mở
- Chưa xác minh (từ mô hình): vị trí và số dù, hình dáng bồn, cao độ các mặt. Màu sân theo ảnh 360.
