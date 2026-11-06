# Cổng A v04 – bàn giao từ chat Claude (06/11/2026)

## Trạng thái
- Bố cục đã duyệt (trái → phải, đứng ngoài đường): hàng rào trắng + trụ vàng (~4.8 m) · trụ cổng · cổng xếp 2 cánh (~13.8 m) · trụ cổng · nhà bảo vệ (sát trái biển) · biển đá (~6.8 m) · hàng rào.
- Tỉ lệ: ≈ 23 m/unit mô hình → ≈ 11 px/m (layout 256 px/unit). Nhân vật 16×24 theo STYLE_GUIDE.
- Biển: mặc định biến thể `current` (chữ bạc, P. Linh Xuân). `classic` giữ để tham chiếu.

## File
- `uit_gate_v04.blend`: Blender 5.2, collection `Gate_Main`, parent `Gate_Proj` scale (1, √2, √2) + camera ortho nghiêng 45° = phép chiếu 3/4. Text `rg_build` = script cổng xếp. Không xoá mô hình trường trong file.
- `codeart/` (Python + Pillow, chạy từ thư mục codeart):
  - `retractable_gate_v04.py`: cổng xếp (6 px/khoang, cánh 72×21, đầu máy 6×21), trụ 7×24, mannequin.
  - `gate_a_props_v04.py`: hàng rào (cao 14), nhà bảo vệ 31×56, ghép toàn cảnh `review/gate_a_full_v04_{1x,4x}.png`.
  - `sign_v04.py` + `sign_text_v04.json`: biển 77×37 trên bản đồ (2 dòng chính đọc được, 3 dòng nhỏ là nét theo nhịp từ, không phải chữ) và bản cận cảnh 384×148 đủ 5 dòng. Dòng 2–3 dùng DejaVu Serif (`game/art_source/fonts/`, giấy phép tự do); dòng 1/4/5 dùng font bitmap 5×7 vẽ tay trong `sign_font_v04.py` để không mất dấu tiếng Việt. Script báo lỗi nếu có màu ngoài upl_core_v1.
  - `touchup/`: chỉnh tay bằng Pixelorama cho biến thể `current`. Mỗi file `.pxo` có layer `base_generated` (tham chiếu) và `touchup`; `.png` là riêng layer `touchup`, được `sign_v04.py` phủ lên sau cùng nên chạy lại script không mất. Cận cảnh: vẽ lại N/M/G ở dòng 1 và 4. Sprite 77 px: mở chữ N, xoá vết đá dính chữ.
  - Toạ độ overlay gắn với chữ hiện tại: nếu đổi dòng 1, 4 hoặc font thì phải vẽ lại overlay.
  - Quy trình sửa: mở `.pxo`, vẽ trên layer `touchup`, ẩn `base_generated`, xuất PNG đè file cũ, chạy lại script. Nạp nền mới bằng `Image.load_from_file`; `import_image` của bridge làm sai pixel ở sprite 77×37.
  - `gate_a_full_v04_{1x,4x}.png`: toàn cảnh ở trên, bản cận cảnh 1x ở dưới.
  - Thứ tự chạy: `python sign_v04.py && python gate_a_props_v04.py`.
- `export_draft/`: PNG đã xuất (palette upl_core_v1, alpha nhị phân). `review/`: ảnh duyệt. `render_1x/`: render Blender 1x để đo kích thước.
- Ảnh thật: `game/references/uit_gate/gate_a_*.png`.

## Việc còn mở
- Biển: ở 77 px không thể đọc đủ 5 dòng (dòng 5 có 62 ký tự, cần ~230 px với font 3×5). Đủ 5 dòng chỉ có ở bản cận cảnh; trong game nhấn E trước biển để xem.
- Biến thể `classic` chưa có overlay nên N/M/G ở dòng 1 và 4 còn dính nét; chỉ giữ để tham chiếu.
- Chỉnh tay trong Pixelorama nếu cần: chữ "Cổng A" trên trụ.
- G-5 xong (06/11/2026): bản runtime ở `game/assets/campus/uit_gate/*_v04.png`, là bản chép từ `export_draft/`. Sửa art thì chép lại và đổi tên `_vNN` theo STYLE_GUIDE. Cánh đóng 15 khoang (96 px) vì lối đi trong game rộng 184 px. Hàng rào v04 chưa dùng; game vẫn dùng `uit_fence_*_v01`.
- Mặt tiền xong (06/11/2026): `main.tscn` dùng bộ v02 trong `game/art_source/uit_fence_v02/` (Pixelorama, `.pxo`) qua `FenceRun`, thay cho `uit_fence_*_v01` và `uit_gate_fence_panel_v04`. Trụ vẫn là `uit_gate_pillar_v04`. Cánh đỗ v04 ẩn trong main; khi mở cổng hiện `uit_gate_retractable_stack_v01` sát trụ.
