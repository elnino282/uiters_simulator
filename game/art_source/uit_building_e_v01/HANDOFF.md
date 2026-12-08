# Tòa E v01: bàn giao (08/11/2026)

## Trạng thái
- Bản **draft** code-drawn. Chủ dự án đã duyệt ngày 08/11/2026 để đăng ký ở trạng thái concept, chưa duyệt cho bản
  production. Chỉ có sprite và dữ liệu, chưa sửa scene Godot nào.
- Manifest `docs/art/manifests/building_e_v01.json` (status `concept`, hiển thị "draft" trong index) có 10 file concept:
  9 PNG trong `export_draft/` và ảnh review 1x. `docs/art/ASSET_MANIFEST.json` đã sinh lại bằng
  `tools/art/build_asset_index.py`. Ghi chú về các điểm chưa xác minh nằm trong `docs/CAMPUS_REFERENCE.md`. Muốn dùng
  trong game thì phải chép sang `game/assets/campus/buildings/` rồi nâng lên `review`/`approved`.
- Hình khối lấy từ NewMap.glb (`building_04`). Đo bằng `blender/measure_e.py` → `blender/building_e_geometry_v01.json`:
  - khối slab dài chạy chéo trên màn hình (trục dài 44°). Mặt dài phía dưới-trái nhìn ra sân A–E (hướng tòa A), mặt
    ngắn phía dưới-phải. Cả hai mặt đều nhìn thấy từ camera game;
  - đầu tây-bắc có khối lõi vát góc nhô ra trước mặt slab, ốp nhôm (đây là "khối bo tròn" trong ảnh 360);
  - podium đá cao 32 px. Cầu thang thẳng trong mô hình đi lên sảnh nâng. Sảnh (tầng 1) cao từ 32 đến 69, sau đó
    11 tầng × 32 px, mái ở 421. **Module tầng của mô hình đúng bằng 32 px, như tòa B**, nên chiều cao giữ 1:1;
  - 6 cột tròn r ≈ 6.4, cao từ 3 đến 101 (hai tầng): 5 cột dọc mặt dài, 1 cột ở mặt ngắn. Cầu thang nằm giữa cột 1 và 2;
  - cầu thang xoắn ở đầu đông-nam (r 23, cao 451);
  - mái che kim loại trên các cột ngắn (432 → 440). Trong mô hình, mép trước mái che có một hàng chữ "TRƯỜNG ĐẠI HỌC CÔNG
    NGHỆ THÔNG TIN" quay ra sân A–E.
- Tổng 12 tầng, khớp "12 tầng" trên site UIT 3D. Chưa đếm được trên ảnh thật.
- **Nguồn bổ sung** (tìm theo yêu cầu ngày 08/11/2026):
  - tìm trên web không ra thông tin riêng về tòa E;
  - site UIT 3D cục bộ (`ai-website-cloner-template/src/components/sites/uit/source-data.ts`, building_04) ghi: tòa nhà
    cao nhất UIT, 12 tầng, có văn phòng các khoa và CELUiT (khoa Khoa học Máy tính ở tầng 5), Hội trường E ở tầng 12;
  - ảnh thật trên site đó (`public/sites/uit/images/locations/toae/1-480.webp`, chỉ xem, không chép) cho thấy:
    - chữ xanh "TRƯỜNG ĐẠI HỌC CÔNG NGHỆ THÔNG TIN" đứng trên mép mái, chạy dọc mặt kính, đúng như mô hình;
    - kính rèm lưới dày;
    - khối bên trái màu xám sáng, có cửa sổ nhỏ;
    - cột cờ trước sảnh;
    - biển vàng "UNIVERSITY OF INFORMATION TECHNOLOGY" ở tầng sảnh.
- Tỉ lệ 256 px/unit (≈ 11 px/m), giống cổng A và tòa B. Người 16×24.
- Màu (chủ dự án chọn ngày 08/11/2026: theo ảnh 360 cục bộ "Lối vào tòa E" và "Sân giữa tòa nhà A – E"):
  - kính rèm xanh ngọc, lưới khung dày (cột khung mỗi 4 px, thanh ngang giữa tầng, đường sàn mảnh), theo ảnh thật;
  - khối lõi ốp nhôm trắng bạc;
  - podium ốp đá xám, có biển vàng UIT giữa cột 2 và 3 (ảnh thật);
  - poster xanh ở tầng sảnh;
  - cột tròn màu bạc;
  - cầu thang đá xám, hai bên vách xanh.

  Cầu thang xoắn và mái che lấy từ mô hình vì không có ảnh 360 nào thấy.
- **Biển tên trên mái theo mô hình** (chủ dự án yêu cầu ngày 08/11/2026; ảnh thật xác nhận):
  - chữ xanh `cool1` đứng tự do trên mép trước của mái che (z 443–453), chạy chéo theo mặt kính, căn giữa theo vị trí
    chữ trong mô hình;
  - vẽ theo phép chiếu thật: nét dọc vẫn thẳng đứng, mỗi cột pixel của chữ tụt xuống theo độ dốc của mép, nên chân chữ
    dốc giống render mô hình;
  - font hẹp 4×7 vẽ tay, có đủ dấu, dài 143 px. Mép chỉ dài khoảng 145 px trên màn hình; chữ 5×7 sẽ cần 184–212 px;
  - có thêm hàng chữ thứ hai trên mép sau. Hàng này nhìn từ phía sau nên bị ngược, như trong mô hình;
  - viền `ink` quanh phần chữ nổi lên nền trời. Gân mái quanh chữ được xoá để chữ nổi rõ; không có bóng đổ (bóng làm
    nhoè nét chéo).
- **Cột cờ** có cờ đỏ sao vàng (ảnh thật) đứng trên bãi cỏ bên phải cầu thang, trước sảnh. Vị trí là ước lượng.
- Cửa chính (chủ dự án chọn "mặt hướng tòa A"): chân cầu thang `main_entrance` và cửa sảnh `lobby_door` ở đầu cầu thang
  (cao 32 px). Cả hai đều `verified=false`.

## Kích thước
| File (`export_draft/`) | Kích thước | Ghi chú |
|---|---|---|
| `uit_building_e_base_v01.png` | 332×719 | Podium đá và chân cột (phần cao < 33 px). Vẽ dưới player |
| `uit_building_e_upper_v01.png` | 332×719 | Phần còn lại: sảnh, tháp, mái, mái che, hai hàng chữ trên mái. Cùng canvas và offset với base |
| `uit_building_e_footprint_v01.png/.json` | 332×719 | Footprint layout Phase 01 (`building_04`): polygon RDP 1.5 px, theo toạ độ sprite và theo pivot |
| `uit_building_e_landmarks_v01.json` | — | Pivot, ranh base/upper, ghi chú Y-sort, cửa chính, cửa sảnh, bảng tin, biển vàng UIT, cầu thang xoắn, chữ trên mái |
| `uit_building_e_surroundings_v01.json` | — | Vị trí (theo pivot) của prop mới và prop dùng lại, thứ tự vẽ |
| `uit_steps_e_v01.png` | 43×83 | Cầu thang 10 bậc lên sàn sảnh (32 px), vách hai bên màu xanh |
| `uit_topiary_round_v01.png` | 22×27 | Bụi cây tỉa hình chuông, hai bên chân cầu thang |
| `uit_palm_v01.png` | 32×64 | Cây cọ trước mặt kính |
| `uit_letters_uit_v01.png` | 40×28 | Tượng chữ UIT trên bãi cỏ |
| `uit_flagpole_v01.png` | 13×62 | Cột cờ có cờ đỏ sao vàng (ảnh thật) |
| `uit_building_e_apron_v01.png` | 241×310 | Decal mặt đất: lối lát đá từ chân cầu thang và dải lát dọc chân podium |

- Kích thước đã báo trước khi vẽ: dự kiến ≈ 330×750, đo từ render mô hình được 334×717, sprite cuối 332×719.
- Pivot = (37, −1085) trong khung game (giống `building_sprites.json` của `building_04`), tức (179, 719) trong sprite.
  Góc trên trái sprite ở (−142, −1804).
- Dùng lại nguyên trạng, chỉ đọc, chỉ ghi đường dẫn trong layout:
  - `uit_tree_round_v01`, `uit_tree_tall_v01`, `uit_street_lamp_v01`, `uit_bin_v01`, `uit_shrub_bed_v01` (gate_demo);
  - `uit_bench_v01`, `uit_notice_board_v01` (street).

## File và thứ tự chạy
- `uit_building_e_v01.blend` (Blender 5.2):
  - `Ref_ToaE_FromModel` chứa tòa E tách từ NewMap.glb theo footprint `building_04`; `Ref_ToaE_Context` chứa vùng xung quanh;
  - `Building_E_Main` gồm `Building_E_Proj` (scale 1, √2, √2) và camera ortho (45°, 0, 0);
  - text `e_build` là bản sao của script dựng;
  - file .glb chỉ được đọc (đã kiểm sha256 `adf68211…`).
- Chạy lại toàn bộ:
  ```
  cd blender
  blender -b --factory-startup --python build_e_proj.py -- <đường dẫn NewMap.glb>   # .blend, ref_toae_faces.json, ../render_1x/
  python measure_e.py                                                                # building_e_geometry_v01.json
  cd ../codeart
  python building_e_v01.py && python surroundings_e_v01.py && python review_e_v01.py
  ```
- `blender/ref_toae_faces.json` là file trung gian, sinh lại được và đã nằm trong `.gitignore`.
- `measure_e.py` lấy mặt cắt mặt bằng từ các mặt hướng lên (sàn, mái), vì mặt cắt qua tường bị hở giữa các ô kính. Nó
  fit vòng tròn cho trục cầu thang xoắn bằng RANSAC có seed cố định, gom các mặt cong để tìm cột, và lấy bậc thang theo
  vật liệu `UIT_Road_Enhanced_Main`.
- Chạy lại cho ra file giống hệt: đã kiểm sha256 trùng cho mọi file trong `export_draft/` và `review/` (16/16).
- Module dùng chung nằm ở `game/art_source/_building_kit/codeart/building_kit/` (xem README ở đó). Mới thêm cho E:
  `curtain_wall`, `solids`, `stairs`, `helpers`, `sign_font` (font hẹp 4×7 có dấu, vẽ tay; hàng chữ nhìn từ sau thì lật gương), `curtain_wall` thêm `transom`, và
  `ramps.register()`.
- `review/`:
  - `building_e_full_v01_{1x,4x}.png`:
    - tòa E và cảnh quan, tòa B v02 (atlas, chỉ đọc) đặt cạnh trên cùng đường nền, dải cổng A v04;
    - mannequin 16×24: A ở chân cầu thang, B trên chiếu nghỉ trước cửa sảnh, C nửa khuất sau đầu đông, D ở cửa mặt lồi tòa B;
  - `building_e_door_v01_4x.png`: cận cảnh lối vào;
  - `building_e_layers_v01_1x.png`: full / base / upper + footprint.

## Cần sửa tay trong Pixelorama
Tạo `.pxo` có hai layer `base_generated` và `touchup` như tòa B. Xuất ra file `_v02`, không ghi đè `_v01`.
1. **Chữ trên mái**: chữ nghiêng theo mép chéo nên đọc được nhưng chưa sắc. Soi ở 1x các chữ đầu "TRƯỜNG" ở góc mái và
   các dấu (Ờ, Ệ); cân nhắc nắn tay từng chữ. Hàng chữ ngược ở mép sau có thể làm mảnh hơn để không tranh với hàng trước.
   Thêm chân đỡ chữ (mô hình có trụ nhỏ).
2. **Cầu thang**: mũi bậc đang gợn sóng. Vẽ lại thành bậc 3 px đều nhau. Vách xanh hai bên đang là khối tam giác phẳng,
   cần thêm đường tay vịn và mạch ô kính như ảnh 360.
3. **Cầu thang xoắn**: hiện đọc như chồng vòng tròn. Nghiêng dải lan can để thấy xoắn, thêm vài bậc và trụ giữa.
4. **Poster tầng sảnh**: đang là nhiễu chấm. Vẽ 2–3 tấm poster có thanh tiêu đề sáng.
5. **Khối lõi nhôm**: các góc vát có răng cưa. Mạch tấm và cửa sổ đôi đang theo mô hình; đối chiếu lại ảnh 360 (ở phía
   sân có thể là dải kính).
6. **Mái che**: sọc gân chéo gây nhiễu (moiré). Làm gân đều, kiểm bóng mái che đổ lên mái (đang lệch 7 px).
7. **Mặt ngắn đông-nam**: cùng kiểu kính với mặt dài, trong khi mô hình là kính sẫm (graphite). Cân nhắc làm tối hơn,
   và sửa chỗ nối gờ ở góc.
8. **Cột tròn**: đỉnh cột ở 101 chạm sàn mà không có mũ cột. Thêm bóng cột đổ lên mặt kính bên phải.
9. **Khối đá cạnh cầu thang**: phần podium ở đầu cầu thang (bậu thang trong mô hình) đang là một hộp đá; ảnh 360 không
   thấy hộp này. Kiểm lại.
10. **Cây cọ**: các cây đang giống hệt nhau. Lật hoặc đổi tán cho cây thứ hai và thứ ba.
11. **Tượng chữ UIT**: đáy chữ U còn thô. Thêm bóng đổ trên cỏ.
12. **Apron**: kiểm chỗ lối đi gặp chân cầu thang và mạch đá ở hai đầu dải lát.
13. **Biển vàng UIT và cột cờ**: chữ trên biển chỉ là nét gợi ý; cờ đang che một phần bụi tỉa bên phải, cân nhắc dời.
14. **Ranh base/upper (33 px)**: soi ở 4x quanh chân cột và cầu thang xem có vệt nối nào không.

## Việc còn mở
- **Y-sort**: slab chạy chéo. Nếu chỉ dùng một pivot ở góc gần camera, player đứng ở chân cầu thang (cao hơn khoảng
  100 px trên màn hình) sẽ bị cả upper che. Khi tích hợp cần tách upper thành các dải dọc trục dài, mỗi dải sort ở một
  điểm trên mép trước (giống PD-024), hoặc dùng một đường sort. Ảnh review đang vẽ theo thứ tự mong muốn, chưa theo Godot.
- Footprint layout (`building_04`) và podium đo từ mô hình lệch nhau tối đa 32.6 px, chủ yếu ở cánh thấp tây-bắc và quanh
  cầu thang. Collision nên dựa trên footprint layout; đối chiếu lại khi tích hợp.
- Vệ tinh (Google Maps, chỉ xem, ngày 08/11/2026): thấy slab dài, cánh thấp, đầu bo tròn và mái sáng. Ảnh bị nghiêng do
  tòa cao, nên không kiểm được đường viền chính xác.
- Từ mô hình hoặc ước lượng, chưa xác minh: cầu thang xoắn, mái che, hàng chữ sau trên mái, vị trí cột cờ và biển vàng, cánh thấp tây-bắc, vị trí cây
  cọ / bụi tỉa / tượng UIT / bảng tin.
- `render_1x/building_e_cls.png` ra màu phẳng (lỗi vertex colour khi chạy Blender 5.2 không giao diện). Lỗi này có sẵn từ
  script B; việc đo không dùng ảnh này.

## v02 và tích hợp (08/11/2026)

### Quyết định
- PD-025 (chủ dự án chọn ngày 08/11/2026): Y-sort cho khối slab chéo.
  - `Base` (podium, cao < 33 px) có z −2.
  - Upper cắt thành 19 dải 16 px dọc trục dài (`UpperS00`…`UpperS18`), mỗi dải ở điểm footprint gần camera nhất trong
    dải đó.
  - Mặt đông-nam cắt thành 7 hàng (`UpperE02`…`UpperE08`).
  - Cầu thang xoắn và 6 cột là sprite riêng.
  - Tất cả nằm trong một atlas `uit_building_e_v02.png`.

### Thay đổi của v02
- **Chữ trên mái:**
  - mỗi chữ đứng thẳng, chân chữ xuống bậc theo mép mái che. Kiểu nghiêng hẳn theo mép đọc không ra ở 1x;
  - hàng sau đọc xuôi như hàng trước (chủ dự án, 8/12; trước đó lật gương như mô hình);
  - chữ sáng (`n4`) trên nền bảng tối (`cool1`) xuống bậc theo chữ: dòng chữ đã dài 145 px, không đủ chỗ cho nét 2 px,
    nên độ rõ lấy từ tương phản;
  - khoảng cách giữa các từ là 2 px, chữ I rộng 1 px (tham số `slim_i` trong `sign_font`);
  - chữ bắt đầu cách góc mái 2 px.
- **Cầu thang xoắn:** trong phần hở có mũi bậc. Phần sửa tay trong Pixelorama thêm trụ giữa và viền nắp.
- **Phần sửa tay:**
  - nằm ở `codeart/touchup/building_e_touchup_v02.pxo`, gồm hai layer `base_generated` và `touchup` (531 pixel);
  - `building_e_v02.py` đặt layer `touchup` lên sau cùng.
- **Cầu thang chính:**
  - dựng trên trục đúng 45°, 10 bậc lệch (2, −5) px mỗi bậc, nên mũi bậc là các đường chéo thẳng;
  - mạch kính trên vách xanh nằm ở `codeart/touchup/uit_steps_e_v02_touchup.png` (128 pixel).
  - **Chưa có `.pxo` cho cầu thang:** Pixelorama bị crash khi đang tạo canvas này. Sau khi mở lại, cổng bridge 7373
    không lên, nên file PNG được ghi trực tiếp với đúng các pixel đó. Khi bật lại PixMcpBridge thì tạo
    `uit_steps_e_v02.pxo` (`base_generated` = `uit_steps_e_v02_generated.png`).
- **Đạo cụ v02:**
  - cây cọ thứ hai lật gương và thấp hơn;
  - cột cờ đặt trên bãi cỏ bên phải lối đi;
  - tượng chữ UIT đặt trên bãi cỏ phía sân A–E;
  - bảng tin, đèn và thùng rác cách trục lối đi ít nhất 20 px;
  - không thêm cây: campus đã có cây sinh tự động sát chân cầu thang và ở góc nam (`World/Trees`).
- **Thứ tự vẽ:** apron z −3, base z −2, cầu thang z −1 (để cầu thang vẽ đè lên podium), mọi thứ khác z 0 sort theo y.

### File và thứ tự chạy
```
python building_e_v02.py && python surroundings_e_v02.py && python review_e_v02.py
```
- Chép `export_draft/uit_building_e_v02.png` sang `game/assets/campus/buildings/`, và
  `export_draft/uit_building_e_props_v02.png` sang `game/assets/campus/toa_e/`.
- `World/ToaE` trong `main.tscn` được sinh từ `uit_building_e_v02.atlas.json`, `uit_building_e_props_v02.atlas.json`
  và `uit_building_e_surroundings_v02.json`. Khi đổi vị trí thì sửa các JSON này rồi cập nhật node tương ứng.
- Review:
  - `review/building_e_full_v02_{1x,4x}.png` vẽ đúng thứ tự Godot, có cây sinh tự động. Có 4 mannequin: chân cầu thang,
    trước mặt dài, cạnh mặt đông-nam, sau lưng tòa (bị che hoàn toàn);
  - `building_e_door_v02_4x.png` và `building_e_southeast_v02_4x.png`.

### Trong game
- `main.tscn` ẩn `World/BuildingArt/building_04` và thêm `World/ToaE`.
- Collision của tòa vẫn là footprint sinh tự động `Phase02/Buildings/building_04`.
- Mốc vị trí: `loc_toa_e_door` (chân cầu thang).
- Test: `game/tests/toa_e_area_test.gd`, đã thêm vào CI.
  - Kiểm sort bằng cách đọc pixel của atlas: player đứng trước mặt dài, ở chân cầu thang và cạnh mặt đông-nam phải vẽ đè
    lên mọi sprite thực sự che họ; player đứng sau lưng tòa phải bị che.

### Còn mở
- Tạo `.pxo` cho cầu thang khi bridge Pixelorama hoạt động lại.
- Các mục còn lại trong danh sách sửa tay v01: 4 (poster), 5 (góc vát lõi), 6 (gân mái che), 7 (mặt đông-nam),
  8 (mũ cột), 9 (hộp đá cạnh cầu thang), 11–14.
- Cây sinh tự động che một phần chân tòa ở góc nam. Muốn dời thì phải sửa dữ liệu bố cục của campus, nằm ngoài phạm vi
  tòa E.
