# Café Vối v01: bàn giao (09/11/2026)

## Trạng thái
- v01 là bản draft code-drawn. Chủ dự án đã duyệt, không có góp ý, ngày 09/11/2026. v02 đã vào game (xem mục cuối).
- **Bản nháp trong game:**
  - `World/BuildingArt/building_03` trong `CampusPixelArt.tscn`, PNG `building_03_draft_v01.png` 273×340, pivot
    (−553, −2229);
  - collision `Phase02/Buildings/building_03`.
  - Ở v02 bản nháp chỉ bị ẩn bằng override trong `main.tscn`, không xoá.
- **Id** (chủ dự án chọn, 09/11/2026; trước đó repo chưa có id nào cho café):
  - `loc_cafe_voi` (trigger visited ở khe bồn gạch trước cửa);
  - Interactable `counter_cafe_voi` (quầy, thoại "Đang chuẩn bị") và `board_cafe_voi` (bảng, 3 câu công khai trong
    `source-data.ts`).
  - Sổ tay dùng cơ chế có sẵn: đọc bảng ghi `TALKED_TO(board_cafe_voi)`, vào cửa ghi `VISITED(loc_cafe_voi)`.
- **Hình khối** lấy từ NewMap.glb (`building_03`). Đo bằng `blender/measure_cafe_voi.py` →
  `cafe_voi_geometry_v01.json`, theo trục riêng: u dọc nhà về phía đông bắc, w ra mặt trước (đông nam).
  - Chiều cao tính từ bục nhà, vì bục cao hơn điểm thấp nhất của mô hình 12.9 px và nền game là phẳng.
  - Sảnh: u 1212–1444, w −2022…−1958, một tầng cao. Mái tôn hai mái: chân mái 46 px, chìa 13 px; nóc 66.5 px; đầu hồi
    chìa 7 px.
  - Nhà phụ phía sau: mái một mái 25.5–30.8 px, khuất. Đầu tây nam có thêm một mái thấp 12.7–17.9 px.
  - Mặt trước: cửa đôi u 1299–1318, 5 cửa sổ; 4 đoạn bồn gạch đỏ ở mép dải lát, chỗ hở trùng cửa.
- **Bố cục** (chủ dự án chọn, 09/11/2026):
  - bàn, ghế và dù ở dải lát mặt trước, giữa tường và bồn gạch, dưới mái hiên và cây;
  - cầu thang, chiếu nghỉ và mái bạt ở đầu đông bắc, đúng chỗ mô hình có mái nhỏ (cao 20.5 px). Mô hình không có bàn
    ghế, dù hay cầu thang.
- **Màu theo ảnh:**
  - tường xanh ngọc nhạt có viền trắng; mái tôn xanh có sóng; cửa kính khung trắng;
  - bàn trống phi trắng có đai, ghế vàng; dù sẫm diềm sáng (**không vẽ chữ**: chữ trên diềm là thương hiệu);
  - bồn gạch đỏ có lá, mái bạt sẫm.
  - Ảnh không có biển tên nên không vẽ biển.
- Cây trước nhà là cây sinh tự động sẵn có (`World/Trees`), trùng vị trí cây trong mô hình, nên không thêm cây.
- Tỉ lệ 256 px/unit (≈ 11 px/m), người 16×24, palette upl_core_v1.

## Kích thước (`export_draft/`)
| File | Kích thước | Ghi chú |
|---|---|---|
| `uit_cafe_voi_base_v01.png` | 269×284 | Tường dưới 12 px, bậc dưới của cầu thang. Vẽ dưới player |
| `uit_cafe_voi_upper_v01.png` | 269×284 | Phần tường còn lại, mái, chiếu nghỉ, lan can. Cùng canvas |
| `uit_cafe_voi_footprint_v01.png/.json` | 269×284 | Footprint layout `building_03`; khối mô hình lệch tối đa 1.3 px |
| `uit_cafe_voi_outdoor_v01.png` | 251×85 | Atlas: 5 bàn, 10 ghế, 3 cán dù, 4 bồn gạch, quầy, bảng, 2 chậu cây, 2 cột bạt; 3 tán dù và mái bạt (z 1, mờ dần) |
| `uit_cafe_voi_outdoor_v01.json` | — | Vùng atlas, điểm neo, collision chân (bàn 5×4, ghế 3×3, cán dù 2×2), vùng mờ của dù và bạt |
| `uit_cafe_voi_apron_v01.png` | 367×318 | Decal mặt đất z −3: dải lát mặt trước, vỉa hè, đường viền bậc |
| `uit_cafe_voi_landmarks_v01.json` | — | Pivot, ranh base/upper, ghi chú Y-sort (PD-030, đề xuất), cửa vào, trigger, quầy, bảng, chân cầu thang, bàn |
| `uit_cafe_voi_surroundings_v01.json` | — | Decal, `loc_cafe_voi`, hai Interactable cùng thoại |

- Kích thước dự kiến đã báo: tòa ≈ 300×290. Kết quả nhỏ hơn: 269×284.
- Pivot (−553, −2229) giống bản nháp, tức (121, 282) trong sprite.

## File và thứ tự chạy
```
cd blender
blender -b --factory-startup --python build_cafe_voi_proj.py -- <đường dẫn NewMap.glb>
python measure_cafe_voi.py
cd ../codeart
python building_cafe_voi_v01.py
python surroundings_cafe_voi_v01.py
python review_cafe_voi_v01.py
```
- `build_cafe_voi_proj.py` chỉ đọc NewMap.glb (kiểm sha256). Nó ghi `uit_cafe_voi_v01.blend` (LFS), `render_1x/`, và các
  file tham chiếu bị gitignore `ref_cafe_voi_{faces,links,context,trees}.json`.
- Chạy lại hai lần ra sha256 trùng (14 file).
- **Kit:**
  - hàm mới `pitched_roof.gable_roof()` và `awning.shed()`;
  - module mới `parasol`, `dining`, `counter`, `planter_pot`.
  - Không sửa hàm cũ. Đã chạy lại toàn bộ script Nhà ăn và Tòa D: file không đổi.

## Review (`review/`)
- `cafe_voi_v01_1x.png`: Café Vối cùng Tòa B, C, D, E v02 và phần nối C–E (chỉ đọc), đúng vị trí layout, có cây sinh
  tự động.
- `cafe_voi_v01_4x.png`: riêng Café Vối. `cafe_voi_door_v01_4x.png`: cận cảnh cửa.
- `cafe_voi_v01_faded_1x.png`: dù và bạt mờ 35 %. `cafe_voi_layers_v01_1x.png`: full / base / upper.
- **Mannequin:**
  - A ở cửa vào (khe bồn gạch): nhìn thấy;
  - B giữa hai cụm bàn: một phần bị cây sinh tự động che;
  - C dưới dù: bị tán dù che, hiện ra khi dù mờ;
  - D trên vỉa hè trước nhà: nhìn thấy;
  - E sau nhà phụ: vẽ dưới tòa; đầu vẫn ló ra vì phần sau nhà thấp;
  - F dưới mái bạt đầu đông bắc.

## Cần chủ dự án xem
- Vị trí quầy (cạnh cửa, ngoài trời) và bảng (giá bảng ở khe bồn gạch) là lựa chọn của game; ảnh không có.
- Cầu thang và chiếu nghỉ ở đầu đông bắc phần lớn bị mái che; mái bạt chìa ra 30 px. Hướng thang là ước lượng.
- Số bàn (5), số dù (3), ghế vàng hay ghế xếp: ước từ hai ảnh.
- Lối đi: từ vỉa hè qua khe bồn gạch tới cửa và quầy là thông. Giữa các cụm bàn còn chừa lối, nhưng dải lát chỉ rộng
  23 px nên không đi dọc liền một mạch được.

## v02 (trong game, 09/11/2026)
- **Sửa tay trong Pixelorama** qua bridge MCP (`codeart/touchup/cafe_voi_touchup_v02.pxo`, các layer `base_generated`,
  `touchup`, `erase`, xuất ra `cafe_voi_touchup_v02.png` 159 px và `cafe_voi_erase_v02.png` 132 px): khối cầu thang
  đầu đông bắc vẽ lại thành bậc thang hở giữa hai thanh dầm.
  - Chưa sửa: hình dáng ghế (vẫn là khối vàng nhỏ), chỗ mái bạt gặp mái chính.
- **Đổi so với v01**, làm trong script v02; v01 giữ nguyên:
  - bàn thứ ba và cây dù giữa dời từ u 1338 sang u 1346, để ghế không đứng trước quầy;
  - điểm tương tác của quầy dời về đầu quầy phía cửa, của bảng về mép khe bồn gạch. Lý do: dải lát chỉ sâu 23 px,
    hộp va chạm của player trải khoảng 19 px theo trục chéo của café, nên không đứng ngay trước quầy hay bảng được. Cả
    hai đều trong tầm với (< 14 px) từ lối cửa;
  - collision bồn gạch ngắn hơn 1.5 px ở mỗi đầu, để player qua được khe cửa 19 px. Hình vẽ không đổi;
  - chậu cây cạnh cửa không còn collision (đồ trang trí sát tường);
  - cột sắp lớp neo ở mép tường (sảnh, nhà phụ, mái tây nam), không neo ở footprint.
- **Script:**
  - `building_cafe_voi_v02.py`: atlas `uit_cafe_voi_v02.png` 503×378, gồm `base` + 17 cột;
  - `surroundings_cafe_voi_v02.py`: atlas `uit_cafe_voi_props_v02.png` 475×368, gồm apron, 3 tán dù, mái bạt và 27 prop;
  - `review_cafe_voi_v02.py` → `review/cafe_voi_v02_{1x,4x}.png`, `cafe_voi_door_v02_4x.png`,
    `cafe_voi_v02_faded_1x.png`, `cafe_voi_v02_full_1x.png`.
- Chạy lại hai lần ra sha256 trùng (27 file). Atlas trong `game/assets` trùng byte với `export_draft`.
- **Trong game** (`main.tscn`, PD-030):
  - `World/BuildingArt/building_03` bị ẩn;
  - `World/CafeVoi`: `Apron`, `Base`, `UpperC00`…`UpperC16`, các prop StaticBody2D, `Pot0`/`Pot1` (chỉ sprite),
    `FadeUmbrella0`…`2` và `FadeTarp` (CanopyFade + Roof z 1), `CounterInteract`, `BoardInteract`;
  - `World/Locations/CafeVoiDoor` (`loc_cafe_voi`, r 32);
  - collision tòa giữ `Phase02/Buildings/building_03`. Footprint này dừng ở tường trước, nên dải lát đi được.
- **Test:** `game/tests/cafe_voi_area_test.gd` (trong `game/tests/suites.txt`).
- **Manifest:** `cafe_voi_v01.json`, `cafe_voi_v02.json`, `uit_cafe_voi_props_v02.json`.
