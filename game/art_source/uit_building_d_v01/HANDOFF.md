# Tòa D v01: bàn giao (08/11/2026)

## Trạng thái
- v01 là bản draft code-drawn. Chủ dự án đã duyệt, không có góp ý, ngày 08/11/2026. v02 đã vào game (xem mục cuối).
- **Bản nháp đang có trong game:**
  - `World/BuildingArt/building_01` trong `CampusPixelArt.tscn` (scene sinh tự động), PNG `building_01_draft_v01.png`
    291×244, pivot (135, −2471);
  - collision `Phase02/Buildings/building_01`;
  - được tham chiếu trong `building_sprites.json`, `campus_3d/assets_manifest.json`, `Campus2DPrototype.tscn` và manifest
    `building_01_draft_v01.json`.
  - Các scene sinh tự động vẫn dùng PNG nháp, nên ở v02 bản nháp chỉ được **ẩn bằng override**, không xoá.
- Hình khối lấy từ NewMap.glb (`building_01`), đo bằng `blender/measure_d.py` → `blender/building_d_geometry_v01.json`,
  theo trục riêng của D: u dọc trục dài (xoay 24.9° so với C), w ra khỏi mặt dài phía trước.
  - Khối tường: u 572–828 (256 px), w −2544…−2416 (128 px), tường cao 26 px, mái chìa 5 px ở 28 px.
  - Mặt trước, nhìn thấy được: một cửa kính đôi (u 626–647, cao 18 px) và 3 cặp cửa sổ (cao 5.4–17.7 px). Mặt ngắn ở u
    nhỏ cũng nhìn thấy được.
- **Lựa chọn của chủ dự án** (08/11/2026), theo ảnh thật `toad/1.webp` và cảnh 360 "Cổng B":
  - **mái hông xanh**, chân mái ở 28 px, nóc ở 55 px (bằng đỉnh gờ của mô hình). Mô hình là mái bằng có gờ viền xanh;
  - **hiên trắng trên 2 cột** đặt trước cửa đôi mặt dài, có băng rôn đỏ ở diềm hiên. Hiên ở đầu hồi của mô hình không vẽ
    (ghi trong landmarks).
- **Màu theo ảnh:** tường xanh nhạt (`cool3` / `cool2`), diềm và hiên trắng, cửa kính khung trắng, mái xanh (`cool2` /
  `cool1`) có hàng ngói và đường nóc / đường hông sáng. Biển trắng đặt trên tường giữa cặp cửa sổ đầu và cửa, là lựa
  chọn của game.
- **Chỗ nối:** không có mái che hay lối có mái nào nối D với C; giữa hai tòa là sân bóng. Mô hình có hai trụ cao 26 px
  sau đầu xa (có lẽ khung biển "SAY HI UIT K2025" trong ảnh); ghi lại, chưa vẽ.
- Tỉ lệ 256 px/unit (≈ 11 px/m), người 16×24, palette upl_core_v1.

## Kích thước (`export_draft/`)
| File | Kích thước | Ghi chú |
|---|---|---|
| `uit_building_d_base_v01.png` | 300×247 | Tường dưới 12 px (chân tường, bậu cửa). Vẽ dưới player |
| `uit_building_d_upper_v01.png` | 300×247 | Phần tường còn lại, hiên, diềm, mái. Cùng canvas |
| `uit_building_d_footprint_v01.png/.json` | 300×247 | Footprint layout `building_01`; khối tường của mô hình lệch tối đa 0.5 px |
| `uit_building_d_landmarks_v01.json` | — | Pivot, ranh base/upper, ghi chú Y-sort (PD-028), cửa chính, bảng tin, hiên, hiên của mô hình (không vẽ), chỗ nối |
| `uit_building_d_surroundings_v01.json` | — | Apron và prop dùng lại (bồn cây, ghế, thùng rác, đèn, bảng tin) |
| `uit_building_d_apron_v01.png` | 307×155 | Decal mặt đất: dải lát trước nhà và ở đầu nhìn thấy được, sân trước hiên có mép bậc |

- Kích thước dự kiến đã báo: ≈ 315×265; sprite cuối 300×247.
- Pivot (135, −2471) giống bản nháp, tức (151, 239) trong sprite.

## File và thứ tự chạy
```
cd blender
blender -b --factory-startup --python build_d_proj.py -- <đường dẫn NewMap.glb>
python measure_d.py
cd ../codeart
python building_d_v01.py && python surroundings_d_v01.py && python review_d_v01.py
```
- Module kit mới: `pitched_roof` (`hip_roof`, `paint_tiles`). Đã chạy lại các script của B, E, C và phần nối C–E: không
  có ảnh nào đổi.
- Chạy lại cho ra file giống hệt: 12/12 file trùng sha256.
- Review:
  - `review/building_d_v01_{1x,4x}.png`: D cùng C v02, E v02 và phần nối C–E, đặt đúng toạ độ;
  - cây sinh tự động, dải cổng A;
  - 3 mannequin: ở cửa, trước mặt dài, sau lưng D;
  - thêm `building_d_door_v01_4x.png` và `building_d_layers_v01_1x.png`.

## Cần sửa tay trong Pixelorama (qua bridge, ở v02)
1. Mái: đường hông ở hai đầu, chỗ mái gặp diềm.
2. Hiên: cột và chỗ nối mái hiên với tường; chữ trên băng rôn đang là đốm.
3. Biển trắng: chữ đang là đốm.
4. Mặt ngắn nhìn thấy được: đang trơn. Ảnh không thấy rõ mặt này.
5. Bồn cây trước nhà: đang là hàng thẳng, ảnh thấy bụi thấp không đều.

## Việc còn mở
- Bước v02 (sau khi duyệt): áp góp ý; sửa tay trong Pixelorama; cắt dải theo PD-028; `World/ToaD` và `loc_toa_d_door`;
  test `toa_d_area_test.gd`; manifest `building_d_v02.json`.
- Chưa xác minh: hình mái (ảnh), vị trí hiên (ảnh), biển, bảng tin, bồn cây, đèn, ghế.

## v02 và tích hợp (08/11/2026)

### Quyết định
- PD-028 (chủ dự án chọn ngày 08/11/2026): Y-sort theo cách của C và E.
  - `Base` (tường dưới 12 px) có z −2; `Apron` có z −3.
  - `UpperPorch`: mái hiên và 2 cột, sort ở mép trước hiên. Nhờ vậy player đứng dưới hiên được vẽ trước tường cửa
    nhưng sau mái hiên.
  - `UpperE00`…`UpperE08`: 9 hàng trên mặt ngắn nhìn thấy được.
  - `UpperS00`…`UpperS16`: 17 dải dọc trục dài.
  - Tất cả nằm trong atlas `uit_building_d_v02.png` (498×570).

### Sửa tay trong Pixelorama
- File `codeart/touchup/building_d_touchup_v02.pxo` có hai layer, `base_generated` và `touchup`. Layer `touchup` gồm
  83 pixel, vẽ bằng một đoạn GDScript chạy trong Pixelorama qua bridge:
  - bóng diềm mái trên đầu tường;
  - chữ trắng trên băng rôn đỏ của hiên;
  - hai dòng chữ xanh và một logo trên biển trắng.
- Cần mở lại Pixelorama thì bridge mới chạy (extension vẫn ở `extensions/`).
- **Còn cần sửa tay:**
  1. Đường hông mái ở hai đầu, chỗ mái gặp diềm.
  2. Cột hiên và chỗ nối mái hiên với tường.
  3. Mặt ngắn nhìn thấy được: đang trơn, ảnh không thấy rõ mặt này.
  4. Bồn cây trước nhà: đang là hàng thẳng.
  5. Bảng tin đang che một phần cặp cửa sổ đầu; cân nhắc dời ra xa tường hơn.

### File và thứ tự chạy
```
python building_d_v02.py && python surroundings_d_v02.py && python review_d_v02.py
```
- Chép `export_draft/uit_building_d_v02.png` sang `game/assets/campus/buildings/`, và
  `export_draft/uit_building_d_props_v02.png` sang `game/assets/campus/toa_d/`.
- `World/ToaD` được viết từ các JSON v02 bằng một script tạm. Khi đổi vị trí thì sửa JSON rồi cập nhật node tương ứng.
- Review:
  - `review/building_d_full_v02_{1x,4x}.png`: vẽ đúng thứ tự Godot, cùng C, E, phần nối C–E và cây sinh tự động;
  - 5 mannequin: ở cửa, dưới hiên, trước mặt dài, cạnh mặt ngắn, sau lưng tòa;
  - `building_d_door_v02_4x.png`, `ingame_toa_d_entrance_v02.png`.

### Trong game
- `main.tscn` ẩn `World/BuildingArt/building_01` (override) và thêm `World/ToaD` cùng `World/Locations/ToaDDoor`
  (`loc_toa_d_door`).
- **Bản nháp không xoá được:** `CampusPixelArt.tscn` và `Campus2DPrototype.tscn` (scene sinh tự động),
  `building_sprites.json` và `campus_3d/assets_manifest.json` vẫn tham chiếu `building_01_draft_v01.png`.
- Collision vẫn là `Phase02/Buildings/building_01`.
- Test `game/tests/toa_d_area_test.gd` (110 check), đã thêm vào CI.
- Manifest:
  - `building_d_v01.json` (concept);
  - `building_d_v02.json` (atlas tòa, approved từ 10/11/2026, không còn trong main.tscn);
  - `building_d_v03.json` (atlas tòa, integrated);
  - `uit_building_d_props_v02.json`.

## v03 (10/11/2026): mái bằng, gờ bậc, hiên trên cột tròn
- Chủ dự án xác nhận nhà một tầng ngay trong cổng B ở pano 53 chính là Tòa D, và chọn theo pano + mô hình 3D: mái bằng
  sau gờ viền xanh, gờ nâng hai bậc trên khoang cửa, bồn nước xanh trên mái, hiên tấm phẳng trên 3 cột tròn xanh nhạt,
  vẫn đặt trước cửa đôi. Băng rôn trên hiên đổi sang xanh. Thay cho mái hông và hiên hai cột ngày 08/11.
- `codeart/building_d_v03.py`: dùng lại `building_d_v01.py` (khối tường, cửa, cửa sổ, biển) với `build()` thay trong tiến
  trình, và mã chia vùng PD-028 của `building_d_v02.py`. `V1.OVERHANG = 0` nên lưới dải bắt đầu từ tường (24 pivot dời
  ~5 px). Mái tô một bậc tối hơn `paint_flat_roof` để không lẫn với nền lát quanh nhà.
- Touch-up v02 (83 px, đều nằm trên biển và băng rôn) được chép sang canvas mới theo toạ độ game; nền đỏ của băng rôn
  đổi sang xanh. Lưu ở `codeart/touchup/building_d_touchup_v03.png`.
- Chạy: `python building_d_v03.py` (không dùng `-I`, vì script import file cùng thư mục). Script tự chép atlas sang
  `game/assets/campus/buildings/`. `World/ToaD` được viết lại từ `export_draft/uit_building_d_v03.atlas.json`.
- Cao độ gờ (40 / 44 / 52 px), bồn nước (58 px) và vị trí hiên là lựa chọn của game.
