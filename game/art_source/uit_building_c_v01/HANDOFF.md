# Tòa C v01: bàn giao (08/11/2026)

## Trạng thái
- Bản **draft** code-drawn. Chủ dự án đã duyệt ngày 08/11/2026 để đăng ký ở trạng thái concept, chưa duyệt cho bản
  production. Chỉ có sprite và dữ liệu; chưa sửa scene Godot nào.
- Manifest `docs/art/manifests/building_c_v01.json` (status `concept`, hiển thị "draft" trong index) có 5 file concept:
  4 PNG trong `export_draft/` và ảnh review 1x. `docs/art/ASSET_MANIFEST.json` đã sinh lại bằng
  `tools/art/build_asset_index.py`. Ghi chú về các điểm chưa xác minh nằm trong `docs/CAMPUS_REFERENCE.md`. Muốn dùng
  trong game thì phải chép sang `game/assets/campus/buildings/` rồi nâng lên `review`/`approved`.
- Hình khối lấy từ NewMap.glb (`building_02`), đo bằng `blender/measure_c.py` → `blender/building_c_geometry_v01.json`.
  Tòa C vuông góc trong mô hình, nên mọi thứ đo theo hai trục: u dọc trục dài (tây → đông, trên màn hình đi lên-trái)
  và v ra khỏi mặt bắc (về phía tòa E và camera).
  - **Hai cánh dài song song**: cánh bắc và cánh nam, mỗi cánh 15 phòng ở đoạn tây (u 850–1427) và 4 phòng ở đoạn
    đông (u 1572–1727). Mái 104, tường chắn mái đến 105.
  - **Hành lang mở** rộng 19–20 px quanh hai sân trong: sân dài u 853–1403 và sân đông u 1596–1705. Sàn ở 35, 67, 99.
  - **Khối sảnh** (Sảnh C) u 1403–1596, mái 113. Tầng trệt mở, có 25 cột vuông. Tầng 2–3 mặt bắc là lô-gia có lan can.
  - **Khối tây** u 653–851, mái 99.
  - **3 tháp thang**, cao 124–126: trước khối sảnh, trong khối tây, ở đầu đông.
- **Số tầng**: trệt 35 px, rồi hai tầng 32 px, tổng 3 tầng ở mọi khối.
  - Khớp "3 tầng" trên site UIT 3D.
  - Ảnh thật `toac/1.webp` (chụp mặt nam) hình như có một khối 4 mức. Không theo ảnh này, vì chủ dự án chọn ngày
    08/11/2026: chiều cao đo từ mô hình.
- **Nhịp mặt bắc** (mô hình): mỗi nhịp 38.5 px giữa hai trụ áp tường.
  - Mỗi nhịp, mỗi tầng có 2 cửa sổ 10 px; kính cao 11–26 px tính từ chân tầng.
  - Có hộp che nắng nhô 5 px dưới mỗi sàn (29.4–34.7 px), hai vây bên dài 7 px.
  - Khớp ảnh 360 "Sân trước tòa C", nơi thấy rõ các hộp che nắng.
- Tỉ lệ 256 px/unit (≈ 11 px/m), giống cổng A, B, E. Người 16×24.
- **Màu** theo ảnh 360 cục bộ "Sân trước tòa C" và "Sảnh tòa C", và ảnh thật:
  - tường xanh da trời `cool3`, phía khuất `cool2`;
  - hộp che nắng `cool2`, mặt trên `cool3`;
  - kính `cool1`, khung trắng;
  - lam gió trắng ở đầu hồi các cánh (360);
  - cột sảnh ốp đá sáng;
  - tháp thang trắng, viền xanh (mô hình).

  Palette không có xanh da trời thật. Trong ảnh review, tường `cool3` vẫn tách được khỏi kính `cool2` của E.
- **Mái** theo ảnh vệ tinh (Esri World Imagery, chỉ xem trong browser ngày 08/11/2026; Google Maps trong pane không
  zoom được):
  - mái hai cánh màu sáng;
  - khối sảnh và khối tây mái đỏ cam (`warm2`), có vân ngói.

  Mô hình tô mái cánh màu xanh mint và khối sảnh màu mơ; không theo màu đó.
- **Cửa** (chủ dự án chọn: vẽ ở mặt bắc, mặt nam chỉ ghi):
  - `main_entrance`: lỗ mở của sảnh ở mặt bắc, phía tây tháp thang;
  - `lobby_opening_east`: lỗ mở thứ hai, phía đông tháp;
  - `south_exit`: lối ra mặt nam, chỉ ghi trong JSON;
  - tất cả `verified=false`.

## Chỗ nối với tòa khác (chưa vẽ phần chung)
- **Mái che xanh sang tòa E**:
  - trong mô hình là mái trên cột (vật liệu `UIT_Wall_Azure_PBR`), mái cao 41–45 px, rộng 52 px;
  - bám vào mặt bắc cánh bắc ở u 1040–1092, rồi chạy thẳng về phía bắc qua đầu đông-nam của tòa E (v −1233 → −712), có
    một nhánh ở E;
  - ghi trong landmarks là `link_canopy_to_toa_e`. Không vẽ, không đặt prop dưới mái che.
- **Sân bậc đá giữa C và E** (`structure_unidentified_682910eb`):
  - cao tới ~33 px, có bậc và ghế đá (360 "Sân trước tòa C");
  - mép nam cách mặt bắc ~41 px, nên không dính vào tòa C;
  - là phần chung, không vẽ.
- Mái che xanh cạnh Café Vối cách đầu đông 180 px, không nối với C.
- Mảng "kính" phẳng trên mặt đất trước sảnh (u 1427–1573) trong mô hình: chưa rõ là gì (nước? mái kính?), không vẽ.

## Kích thước
| File (`export_draft/`) | Kích thước | Ghi chú |
|---|---|---|
| `uit_building_c_base_v01.png` | 907×977 | Tầng trệt (phần cao < 35 px), cột sảnh, lòng sảnh. Vẽ dưới player |
| `uit_building_c_upper_v01.png` | 907×977 | Tầng 2–3, mái, mặt trên hộp che nắng, tháp thang. Cùng canvas và offset với base |
| `uit_building_c_footprint_v01.png/.json` | 907×977 | Footprint layout Phase 01 (`building_02`) có lỗ sân trong, RDP 1.5 px |
| `uit_building_c_landmarks_v01.json` | — | Pivot, ranh base/upper, ghi chú Y-sort, cửa, bảng tin, chỗ nối, tầng |
| `uit_building_c_surroundings_v01.json` | — | Vị trí (theo pivot) của apron và prop dùng lại; danh sách phần không vẽ |
| `uit_building_c_apron_v01.png` | 926×729 | Decal mặt đất: lối dọc mặt bắc, sân lát đá trước sảnh, quanh khối tây |

- Kích thước dự kiến báo trước khi vẽ: ≈ 905×1000. Render mô hình được 904×970; sprite cuối 907×977 (hộp che nắng nhô
  thêm vài px).
- Pivot = (43, −1375) trong khung game (giống `building_sprites.json` của `building_02`), tức (452, 975) trong sprite.
  Góc trên trái sprite ở (−409, −2350).
- Mô hình so với footprint layout: lệch tối đa 45.5 px (`model_blocks_max_offset_px`), chủ yếu ở khối tây và đầu đông.
  Collision nên dựa trên footprint layout; đối chiếu lại khi tích hợp.
- Dùng lại nguyên trạng, chỉ đọc, chỉ ghi đường dẫn: `uit_bench_v01`, `uit_notice_board_v01` (street),
  `uit_bin_v01`, `uit_street_lamp_v01`, `uit_shrub_bed_v01` (gate_demo).
  - Không thêm cây: quanh tòa C đã có cây sinh tự động (`World/Trees`, từ các bản ghi cây của mô hình).

## Module (bảng sau khi đo)
| Phần của tòa C | Module | Loại |
|---|---|---|
| Palette, lưu, nhiễu | `upl_pixel` | dùng lại |
| Z-buffer 3/4 | `projection` | dùng lại |
| Khối theo polygon | `facade.extrude_polygon`, `LIGHT` | dùng lại |
| Vật liệu riêng `c_*` | `ramps.register()` | dùng lại |
| Cửa sổ (2 cửa mỗi nhịp) | `window_bay.paint_bays` | **biến thể**: thêm tham số `mat=` (mặc định giữ ramp cũ của B) |
| Hành lang mở, lan can | `railing.paint_corridor` | dùng lại |
| Mái bằng, tường chắn | `roof.paint_flat_roof` | dùng lại |
| Cột sảnh | `solids.box`, `edge_distance` | dùng lại |
| Tách base/upper, RDP | `helpers.split`, `tones`, `rdp` | dùng lại |
| Hộp che nắng | **`sunshade.hood_boxes`** (mới, vào kit) | dùng được cho mọi mặt tiền thẳng |
| Lam gió đầu hồi | **`louver.paint_louvers`** (mới, vào kit) | |
| Sảnh mở có cột, lô-gia, sân trong, tháp thang | trong `building_c_v01.py` | riêng cho C |

- Bỏ khỏi plan: máy lạnh trong `window_bay`. Không cần đổi kit cho máy lạnh; đã đưa vào danh sách sửa tay.
- Không dùng: `curtain_wall`, `sign_font`, `stairs`, `steps`, `column`, `pergola_arc`, `arc_prism`, `cylinder`.
- Sau khi đổi kit, đã chạy lại 6 script codeart của B và 6 của E: `git status` sạch cho `uit_building_{b,e}_v01/`, tức
  ảnh giống hệt.

## File và thứ tự chạy
- `uit_building_c_v01.blend` (Blender 5.2):
  - `Ref_ToaC_FromModel` chứa tòa C tách từ NewMap.glb; `Ref_ToaC_Context` chứa vùng xung quanh;
  - `Building_C_Main` gồm `Building_C_Proj` (scale 1, √2, √2) và camera ortho (45°, 0, 0);
  - text `c_build` là bản sao của script dựng;
  - file .glb chỉ được đọc (đã kiểm sha256 `adf68211…`).
- Chạy lại toàn bộ:
  ```
  cd blender
  blender -b --factory-startup --python build_c_proj.py -- <đường dẫn NewMap.glb>   # .blend, ref_toac_*.json, ../render_1x/
  python measure_c.py                                                                # building_c_geometry_v01.json
  cd ../codeart
  python building_c_v01.py && python surroundings_c_v01.py && python review_c_v01.py
  ```
- `blender/ref_toac_faces.json` (11 MB) và `ref_toac_links.json` là file trung gian, sinh lại được và đã nằm trong
  `.gitignore`.
  - `ref_toac_links.json` chứa các mặt mái che xanh trên toàn mô hình, được quét trước khi script xoá phần campus còn lại.
- Chạy lại cho ra file giống hệt: đã kiểm sha256 trùng cho 12/12 file trong `export_draft/`, `review/` và file geometry.
- `review/`:
  - `building_c_full_v01_{1x,4x}.png` (2208×1383 và 8832×5532):
    - B v02 và E v02 (atlas, props, scene dùng lại; chỉ đọc) đặt đúng toạ độ game, vẽ theo thứ tự Godot;
    - C v01 vẽ theo thứ tự mong muốn;
    - có cây campus sinh tự động;
    - dải cổng A v04 ở bên phải để so tỉ lệ (chủ dự án chọn);
    - 4 mannequin: A ở cửa chính, B trước cánh bắc, C sau cánh nam (bị che), D trên lối đi cạnh ghế (khuất sau tháp E);
  - `building_c_door_v01_4x.png`: cận cảnh cửa chính;
  - `building_c_layers_v01_1x.png`: full / base / upper + footprint.
- Tháp E đứng gần camera hơn, nên che phần tây của mặt bắc tòa C (u ~650–1040). Đây là hình học đúng, không phải lỗi.

## Cần sửa tay trong Pixelorama
Tạo `.pxo` có hai layer `base_generated` và `touchup` như B và E. Xuất ra file `_v02`, không ghi đè `_v01`.
1. **Lô-gia khối sảnh (mặt bắc, tầng 2–3)**: lan can đang là dải trắng có song đứng. Ảnh thật (mặt nam) có hoa văn quả
   trám; mặt bắc chưa có ảnh. Vẽ lại cho đọc được ở 1x, thêm bóng sàn trong lô-gia.
2. **Sảnh mở tầng trệt**: gần như bị tháp thang và cánh bắc che. Thêm chiều sâu: ánh sáng từ lối mở phía nam, nền gạch
   sáng (360 "Sảnh tòa C"), bóng của cột.
3. **Tháp thang**: hộp trắng với khe cửa sổ là lựa chọn của game; không có ảnh 360 nào thấy. Đối chiếu lại; cân nhắc
   thêm gạch thông gió.
4. **Hộp che nắng**: soi ở 4x chỗ vây của hai nhịp kề nhau chạm nhau, và hàng trên cùng sát tường chắn mái. Thêm vài
   cục máy lạnh (360 thấy máy lạnh dưới cửa sổ).
5. **Hành lang quanh sân trong**: đang xám nặng và lan can thành sọc đứng đều. Làm nhẹ màu, thêm cửa phòng có khung
   xanh. Sân trong có cây cọ (360 "Sảnh tòa C", hướng trái) nhưng chưa vẽ.
6. **Mái ngói khối sảnh và khối tây**: vân ngói đang lấm tấm. Làm vân đều theo hàng. Vệ tinh cho thấy mái ngói; mô hình là
   mái bằng, nên chưa đổi hình khối.
7. **Mái hai cánh**: còn trơn. Đối chiếu vệ tinh rồi thêm hoặc bỏ bồn nước, máy lạnh (chưa xác minh).
8. **Mặt tây khối tây**: cửa giữa tầng trệt là lựa chọn của game (mô hình có một mảng tối cao 10–28 px). Tầng trệt mặt
   bắc khối tây đang trống; kiểm lại.
9. **Lam gió đầu hồi**: mỗi tầng một tấm. Đối chiếu với ảnh 360 "Sân trước tòa C" (hướng sau), nơi lam gió chạy thành cột.
10. **Chỗ cánh gặp khối sảnh** (u 1403–1427 và 1572–1596): kiểm đường nối mái và tường chắn.
11. **Ranh base/upper (35 px)**: soi ở 4x quanh chân cột sảnh và chân hộp che nắng tầng trệt xem có vệt nối không.
12. **Biển nhỏ trên mặt bắc khối tây** (mô hình có mảng `Azure` ở u 825–829, cao 68–73): chưa rõ là gì, chưa vẽ.

## Việc còn mở
- **Y-sort**: tòa chạy chéo và rộng 907 px. Khi tích hợp cần cắt upper thành dải dọc trục dài, mỗi dải sort ở một điểm
  trên mặt bắc (như PD-025 của E). Ảnh review đang vẽ theo thứ tự mong muốn, chưa theo Godot.
- **Phần chung với E** (mái che xanh, sân bậc đá): cần quyết định vẽ ở đâu (asset riêng hay thuộc E) trước khi tích hợp.
- **Từ mô hình hoặc ước lượng, chưa xác minh**:
  - số tầng (ảnh thật có thể là 4 mức ở một khối);
  - lô-gia và tháp thang;
  - lòng sảnh;
  - mảng kính trước sảnh;
  - vị trí bảng tin, ghế, thùng rác, đèn, bồn cây.
- `render_1x/` chỉ để xem (ảnh render mô hình). Việc đo dùng `ref_toac_faces.json`, không dùng ảnh. Chưa kiểm
  `building_c_cls.png` có bị lỗi màu phẳng như ở B và E hay không.

## v02 và tích hợp (08/11/2026)

### Quyết định
- PD-026 (chủ dự án chọn ngày 08/11/2026): Y-sort theo cách của PD-025.
  - `Base` (tầng trệt, cột sảnh, lòng sảnh; cao < 35 px) có z −2; `Apron` có z −3.
  - Upper cắt thành 70 dải 16 px dọc trục dài (`UpperS00`…`UpperS69`). Mỗi dải đặt ở điểm mặt đất gần camera nhất của
    các khối trong dải.
  - Mặt tây khối tây cắt thành 8 hàng (`UpperW00`…`UpperW07`).
  - Tất cả nằm trong một atlas `uit_building_c_v02.png` (1581×2661).
- Mái che xanh nối sang E và sân bậc đá: để thành task riêng, v02 không vẽ.

### Thay đổi của v02 (trong generator, `building_c_v02.py`)
- Lô-gia khối sảnh: lan can thấp có song đứng, tường trong có cửa, bóng dưới sàn tầng trên.
- Lòng sảnh: nền gạch sáng, ánh sáng từ lối mở phía nam giữa các cột, bóng cột.
- Hành lang quanh sân trong: lòng sáng hơn (`n2`), cửa khung xanh, lan can trắng song thưa, mép sàn ở dưới.
- Mái ngói đỏ cam: hàng ngói đều dọc trục u, mạch so le.
- Máy lạnh trên một số hộp che nắng tầng 1–2.
- Bỏ hộp che nắng ở nhịp lẻ hẹp hơn nửa nhịp ở đầu khối, vì vây của nó thò ra ngoài mép cánh.
  - Đây là tham số `min_hood` của `building_c_v01.build()`. Mặc định là 0, nên ảnh v01 không đổi.

### Sửa tay trong Pixelorama (08/11/2026)
- File `codeart/touchup/building_c_touchup_v02.pxo` có hai layer:
  - `base_generated`: ảnh `building_c_generated_v02.png`, nạp bằng `Image.load_from_file`;
  - `touchup`: 963 pixel, vẽ bằng một đoạn GDScript chạy trong Pixelorama qua bridge.
- `building_c_v02.py` phủ `touchup/building_c_touchup_v02.png` lên sau cùng. Các region của atlas không đổi.
- Các chỗ đã sửa:
  - bóng của khối sảnh trên mái cánh tây, dải 3 px dọc chân tường tây của sảnh (`n2`);
  - bóng chân tháp thang khối tây trên mái ngói (`earth1`);
  - gờ sáng dưới mỗi khe cửa sổ của ba tháp thang;
  - gạch thông gió trên mặt khuất (mặt tây) của các tháp. Đây là lựa chọn của game; không có ảnh 360 nào thấy tháp.
- Mép tường chắn mái và chỗ vây hộp che nắng kề nhau: soi ở 4x thấy đã đều, không sửa.
- Các mục sửa tay còn lại từ danh sách v01: 7 (đồ trên mái), 8 (cửa mặt tây khối tây), 9 (lam gió), 11 (ranh
  base/upper), 12 (mảng nhỏ trên mặt bắc khối tây).
- **Nếu bridge không lên sau khi Pixelorama bị crash:**
  - Pixelorama tự chuyển extension sang `%APPDATA%/Pixelorama/give_in_bug_report/`, nhưng `config.ini` vẫn ghi
    `PixMcpBridge=true`;
  - chép `PixMcpBridge.pck` từ thư mục đó trở lại `%APPDATA%/Pixelorama/extensions/` rồi mở lại Pixelorama;
  - log phải có `[pix-MCP] HTTP server listening on 127.0.0.1:7373`.

### Prop (`surroundings_c_v02.py`)
- Atlas `uit_building_c_props_v02.png` chỉ có `apron`. Các prop còn lại là scene dùng lại, đặt theo toạ độ v01, trừ những
  chỗ sau:
  - **bảng tin:** dời ra góc đông của sân trước sảnh. Ở v01 nó đứng giữa lối đi dọc mặt bắc và chặn đường tới cửa;
  - **ghế và thùng rác cạnh tường sân bậc:** lùi 3 px về phía tường;
  - **đèn ở u ≈ 1010:** dời 12 px ra khỏi lối đi;
  - **đèn phía đông sảnh:** dời 40 px về phía đông, vì ở v01 nó chồng lên thùng rác.
- `loc_toa_c_door` cách lối mở phía tây của sảnh 14 px ra phía bắc.

### File và thứ tự chạy
```
python building_c_v02.py && python surroundings_c_v02.py && python review_c_v02.py
```
- Chép `export_draft/uit_building_c_v02.png` sang `game/assets/campus/buildings/`, và
  `export_draft/uit_building_c_props_v02.png` sang `game/assets/campus/toa_c/`.
- `World/ToaC` trong `main.tscn` được viết từ `uit_building_c_v02.atlas.json`, `uit_building_c_props_v02.atlas.json` và
  `uit_building_c_surroundings_v02.json`. Khi đổi vị trí thì sửa các JSON này rồi cập nhật node tương ứng.
- Chạy lại cho ra file giống hệt: 12/12 file v02 trùng sha256; v01 không đổi.
- Review:
  - `review/building_c_full_v02_{1x,4x}.png` vẽ đúng thứ tự Godot, có B, E, cây sinh tự động và 4 mannequin;
  - `building_c_door_v02_4x.png`, `building_c_west_v02_4x.png`;
  - `ingame_toa_c_entrance_v02.png`: ảnh chụp `main.tscn` trong Godot, player ở `loc_toa_c_door`.

### Trong game
- `main.tscn` ẩn `World/BuildingArt/building_02` và thêm `World/ToaC`.
- Collision vẫn là footprint sinh tự động `Phase02/Buildings/building_02`.
- Mốc vị trí: `loc_toa_c_door`.
- Test: `game/tests/toa_c_area_test.gd` (334 check), đã thêm vào CI. Test kiểm:
  - sort dựa trên pixel thật của atlas, với player ở cửa, trước cánh bắc, cạnh mặt tây và sau lưng tòa;
  - collision;
  - mốc vị trí nằm trên mặt đất trống;
  - lối từ phía bắc và từ phía đông vào cửa thông thoáng.

### Còn mở
- **Gai va chạm:**
  - footprint sinh tự động có một gai tường mảnh ở chỗ cánh bắc gặp sảnh (u ≈ 1427, ra khoảng 60 px), và một gai nữa ở
    u ≈ 1573;
  - vì vậy đi dọc lối mặt bắc từ phía tây không tới thẳng được cửa sảnh;
  - đây là dữ liệu sinh tự động, PD-026 giữ nguyên collision. Muốn sửa thì phải sửa dữ liệu bố cục.
- **Lối đi hẹp:** giữa collision của cánh bắc và ghế cạnh sân bậc chỉ còn khoảng 8 px dư cho player.
- **Mái che xanh C–E và sân bậc đá:** đã làm ngày 08/11/2026 (`game/art_source/uit_link_c_e_v01/`, PD-027). Landmarks
  JSON của C v01 vẫn ghi "not drawn" vì đó là file sinh ra lúc làm v01, giữ nguyên.
- **Pixelorama:** các mục sửa tay còn lại (xem trên).

## v03 (10/11/2026): khối sảnh cao thêm một tầng
- Pano 40 "Sân bóng đá" cho thấy khối giữa cao hơn hai cánh một tầng. Chủ dự án cho nâng riêng khối sảnh thêm 32 px
  (mái ở 144.8 thay vì 112.8), không vẽ gì khác: nan, lam đất nung, chữ đỏ nằm ở mặt quay ra sân bóng, tức mặt sau của C,
  camera không thấy.
- `codeart/building_c_v03.py`: chạy nguyên pipeline v02, chỉ đổi `LOBBY["roof_z"]` trong tiến trình (file geometry JSON
  không đổi, nên mái che C–E không bị ảnh hưởng) và tô tầng thêm (99–131 px) bằng chính mẫu tầng của sảnh (khung xanh,
  lô-gia). Canvas 907×977, touch-up v02, tên vùng và vị trí node đều giữ nguyên (script assert); 15 vùng cao lên nên
  atlas xếp lại, `region_rect` và `offset` trong `World/ToaC` được viết lại từ `export_draft/uit_building_c_v03.atlas.json`.
- Chạy: `python building_c_v03.py` (không dùng `-I`). Script tự chép atlas sang `game/assets/campus/buildings/`.
- Ghi nhận: tháp cầu thang trước sảnh (124.1 px) giờ thấp hơn sảnh; giữ nguyên vì không có bằng chứng.
