# Nhà ăn v01: bàn giao (09/11/2026)

## Trạng thái
- v01 là bản draft code-drawn. Chủ dự án đã duyệt, không có góp ý, ngày 09/11/2026. v02 đã vào game (xem mục cuối).
- **Bản nháp đang có trong game:**
  - sprite `World/BuildingArt/building_05` trong `CampusPixelArt.tscn` (scene sinh tự động), PNG
    `building_05_draft_v01.png` 449×519, pivot (−1468, −2092);
  - collision `Phase02/Buildings/building_05`. Chỉ `Footprint0` là collision; `Hitbox0–2` là Line2D để xem;
  - được tham chiếu trong `building_sprites.json`, scene sinh tự động và manifest `building_05_draft_v01.json`.
  - Ở v02 bản nháp được **ẩn bằng override** trong `main.tscn`, không xoá.
- **Quest, NPC, location:** repo chưa có id nào cho căng tin. Chủ dự án chọn (09/11/2026):
  - tạo `loc_nha_an_door` và Interactable `door_nha_an` với thoại tạm "Đang chuẩn bị";
  - chưa thêm bước 4 hay NPC. MVP bước 2 sẽ nối vào các id này.
- **Hình khối** lấy từ NewMap.glb (`building_05`), đo bằng `blender/measure_canteen.py` → `canteen_geometry_v01.json`:
  - mặt bằng = footprint Phase 01; hai cung trụ thay bằng đường tròn khớp (trụ lớn r 128.7, trụ nhỏ r 78.9, sai
    tối đa 1.1 px);
  - 2 tầng: chân nhà 0–7 px, kính tầng trệt 14–31, gờ 38–41, kính tầng trên 49–65, gờ 73–76, tường chắn mái tới
    91, mái bằng màu mơ;
  - kính đặt đúng chỗ mô hình có kính (144 mặt kính, khoảng cách mặt bằng < 1.6 px).
- **Cửa và hành lang vòm** (chủ dự án chọn, 09/11/2026):
  - cửa thật ở phía đông bắc, cuối hành lang dài 264 px. Camera game không thấy cửa vì trụ lớn che, nên điểm vào đặt
    ở **đầu hành lang có bậc** (phía đông nam), đúng chỗ đứng cảnh 360 "Trước nhà phục vụ sinh viên";
  - hành lang lấy **số đo mô hình** (dài 264, rộng 52.5, đỉnh 29.7 px, sườn vòm ở các vạch của mô hình) và **dáng theo
    ảnh**: vòm thép đỏ tròn chân chạm đất, tấm lợp trắng từ 10 px trở lên;
  - hai sườn mô hình cách nhau 7 px ở miệng hành lang được gộp còn một (giữ sườn ở đầu). Còn 6 vòm.
- **Màu theo ảnh 360:** tường xanh nhạt (`cool3` / `cool2`), lam ngang trắng ở gờ các tầng và ở mép mái, kính tối có
  rèm trắng hạ tới độ cao khác nhau theo từng ô, lan can trắng, vòm đỏ (`warm2` / `warm1`), tấm lợp trắng có xà dọc đỏ.
  Mái màu mơ (`earth4`) theo vật liệu mô hình; ảnh không thấy mái.
- **Mặt đất** (cảnh quan) lấy từ mô hình (`ref_canteen_context.json`):
  - vành lát quanh nhà, lối đi trên nền cao 6.5 px, vỉa hè thấp hơn 15 px, dốc giữa hai mức, sàn hành lang;
  - nền game phẳng nên tất cả vẽ thành một decal; cỏ để trong suốt cho tile campus hiện ra;
  - vỉa hè gạch, dốc gạch cỏ, 3 bậc đá và luống hoa lá trước lan can lấy theo ảnh 360.
- Tỉ lệ 256 px/unit (≈ 11 px/m), người 16×24, palette upl_core_v1.

## Kích thước (`export_draft/`)
| File | Kích thước | Ghi chú |
|---|---|---|
| `uit_canteen_base_v01.png` | 467×573 | Tường dưới 12 px và lan can. Vẽ dưới player |
| `uit_canteen_upper_v01.png` | 467×573 | Phần tường còn lại, lam, mái. Cùng canvas |
| `uit_canteen_footprint_v01.png/.json` | 467×573 | Footprint layout `building_05`; tường lệch tối đa 0.9 px |
| `uit_canteen_walkway_roof_v01.png` | 151×186 | Mái hành lang (tấm lợp, phần vòm trên 10 px). z_index 1, mờ dần. Phần trụ lớn che đã bỏ |
| `uit_canteen_walkway_props_v01.png` | 98×26 | Chân vòm dưới 10 px (mỗi chân một vùng), giá bảng, hai má bậc. Y-sort |
| `uit_canteen_walkway_v01.json` | — | Vị trí mái, vùng mờ, vùng atlas và điểm neo của từng prop |
| `uit_canteen_apron_v01.png` | 653×531 | Decal mặt đất, z −3 |
| `uit_canteen_landmarks_v01.json` | — | Pivot, ranh base/upper, ghi chú Y-sort, cửa vào, vùng trigger, bảng, chỗ đứng cô căng tin, cửa thật (khuất), hành lang, bậc |
| `uit_canteen_surroundings_v01.json` | — | Decal, cây dùng lại, `loc_nha_an_door`, `door_nha_an` |

- Kích thước dự kiến đã báo: ≈ 480×580. Sprite tòa cuối cùng 467×573 (gồm lan can).
- Pivot (−1468, −2092) giống bản nháp, tức (227, 544) trong sprite.

## Mốc
| id | game px | Nguồn |
|---|---|---|
| `main_entrance` = `visited_trigger` (r 32) | (−1119, −2193) | Trước bậc ở đầu hành lang (chủ dự án) |
| `info_board` | giá bảng trong miệng hành lang, bên phải khi nhìn vào | Ảnh 360 |
| `canteen_staff_spot` | cạnh bậc, phía tây nam, ngoài mái | Lựa chọn của game; không phải dữ liệu campus |
| `real_door` | đầu trong hành lang | Mô hình; khuất, không tương tác |

## File và thứ tự chạy
```
cd blender
blender -b --factory-startup --python build_canteen_proj.py -- <đường dẫn NewMap.glb>
python measure_canteen.py
cd ../codeart
python building_canteen_v01.py
python surroundings_canteen_v01.py
python review_canteen_v01.py
```
- `build_canteen_proj.py` chỉ đọc NewMap.glb (kiểm sha256 `adf68211…`). Nó ghi `uit_canteen_v01.blend` (LFS),
  `render_1x/`, `render_frame_v01.json` và các file tham chiếu bị gitignore: `ref_canteen_{faces,links,context,trees}.json`.
  `surroundings_canteen_v01.py` cần `ref_canteen_context.json`, nên phải chạy Blender trước.
- Chạy lại hai lần các script codeart cho ra sha256 trùng (đã kiểm 09/11/2026, 15 file).
- **Kit:** thêm `building_kit/awning.py` và `building_kit/easel.py` (module mới, không sửa module cũ), nên ảnh của B, C,
  D, E và phần nối C–E không đổi.

## Review (`review/`)
- `canteen_v01_1x.png`: Nhà ăn cùng Tòa B v02 (chỉ đọc) và bản nháp Café Vối, đúng vị trí layout, vẽ theo thứ tự Godot
  dự kiến. Phần upper cắt thành cột 16 px, mỗi cột neo ở điểm chạm đất gần camera nhất của tường trong cột đó (PD-029,
  đề xuất). Mái hành lang ở z 1.
- `canteen_v01_4x.png`: riêng khu Nhà ăn. `canteen_door_v01_4x.png`: cận cảnh đầu hành lang.
- `canteen_v01_faded_1x.png`: mái hành lang mờ 35 %, như khi player đứng dưới.
- `canteen_layers_v01_1x.png`: full / base / upper (+ footprint).
- **Mannequin:**
  - A ở cửa vào: đứng trước bậc, nhìn thấy;
  - B dưới mái hành lang: bị mái che, hiện ra khi mái mờ;
  - C trước trụ lớn, D cạnh trụ nhỏ: vẽ trên tòa;
  - E sau khối sau, F ở đoạn trong hành lang: bị trụ lớn che hết.

## Cần chủ dự án xem
- **Hai mảng màu** phía tây nam trụ nhỏ (vật liệu mô hình `B03_Apricot_Glow`, `J05_Violet_Prism`, chưa rõ là gì):
  v01 vẽ thành luống cây thấp. Chủ dự án cho bỏ (09/12/2026) vì trông như một sân thứ hai cạnh sân bóng rổ:
  `surroundings_canteen_v02.py` (`without_patch`) xóa chúng khỏi apron, `main.tscn` ẩn `court_marking_164e8dea`.
- **Cây thông** trong ảnh 360 không có trong mô hình. Vị trí (−1196, −2170) ước từ ảnh; dùng tạm `uit_tree_tall`
  (không phải dáng thông).
- Cây của mô hình ở (−1040, −2172) bị Tòa B che trong góc nhìn game.
- Lối đi lát ra phía tây nam và nam bị cắt ở 60 px quanh tòa; ngoài đó là tile campus.
- Không vẽ: biển trên cửa thật (khuất), chậu cây ở miệng hành lang, đèn pha trên mái.

## v02 (trong game, 09/11/2026)
- **Sửa tay trong Pixelorama** (qua bridge MCP, `codeart/touchup/canteen_touchup_v02.pxo`, các layer `base_generated`,
  `touchup`, `erase`; xuất ra `canteen_touchup_v02.png` 145 px và `canteen_erase_v02.png` 178 px):
  - gờ mái tường đông bắc có 3 chỗ lồi, do footprint có bậc ở 3 cột của hành lang. Đã kéo thẳng mép tường chắn mái và
    xoá phần lồi.
  - Chưa sửa (để lần sau nếu bạn muốn): mép cong của dải lam ở khe chữ V, chỗ tấm lợp sát trụ lớn, rèm ở các ô kính hẹp
    của trụ nhỏ, mép decal chỗ lối đi bị cắt.
- **Script:** `building_canteen_v02.py` (atlas `uit_canteen_v02.png` 503×1103: `base` + 29 cột `upper_c00`…`upper_c28`),
  `surroundings_canteen_v02.py` (atlas `uit_canteen_props_v02.png` 653×719: apron, mái hành lang, 7 chân vòm nhìn thấy,
  giá bảng, 2 má bậc; 3 dải collision lan can), `review_canteen_v02.py` → `review/canteen_v02_{1x,4x}.png`,
  `canteen_door_v02_4x.png`, `canteen_v02_faded_1x.png`, `canteen_v02_full_1x.png`.
- **Thứ tự chạy:** sau các bước v01, `python building_canteen_v02.py`, `python surroundings_canteen_v02.py`,
  `python review_canteen_v02.py`. Chạy lại hai lần ra sha256 trùng (28 file); atlas trong `game/assets` trùng byte với
  `export_draft`.
- **Trong game** (`main.tscn`, PD-029):
  - `World/BuildingArt/building_05` bị ẩn;
  - `World/NhaAn`: `Apron` z −3, `Base` z −2, `UpperC00`…`UpperC28`, chân vòm / giá bảng / má bậc (StaticBody2D),
    `Rail0`…`Rail2` (chỉ collision), 2 cây dùng lại, `DoorInteract` (subject `door_nha_an`, thoại `nha_an_preparing`
    "Đang chuẩn bị"), `CanopyFade` + `Roof` z 1;
  - `World/Locations/NhaAnDoor` (`loc_nha_an_door`, r 32);
  - collision tòa vẫn là `Phase02/Buildings/building_05`.
- **Test:** `game/tests/canteen_area_test.gd` (trong `game/tests/suites.txt`).
- **Manifest:** `docs/art/manifests/canteen_v01.json` (concept), `canteen_v02.json` (atlas tòa), `uit_canteen_props_v02.json`.
