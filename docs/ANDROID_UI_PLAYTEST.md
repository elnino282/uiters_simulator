# Hướng dẫn chạy thử Giao diện cảm ứng (Cách 1 & Cách 3)

Tài liệu hướng dẫn test tay **Pha 1** (PD-068) trên PC bằng chuột (Cách 1) và trên trình duyệt điện thoại thật với bản Web trong `builds/web/` (Cách 3). Mọi lệnh chạy từ thư mục gốc repository `uiters_simulator`.

---

## Cách 1: Test trực tiếp trên PC (bằng chuột)

### A. Chạy nhanh offline (không cần server)
1. Mở PowerShell tại thư mục gốc repo và chạy:
   ```powershell
   C:\Users\ACER\Tools\Godot\Godot_v4.7.2-stable_win64.exe --path game
   ```
2. Ở màn tiêu đề, bấm **Bắt đầu** (nếu không chạy server, game sẽ vẫn vào được cổng trường để test offline).
3. Nhấn `Esc` → chọn tab **Cài đặt** → ở dòng **Cảm ứng**, bấm chọn **Bật** → bấm **Lưu** → nhấn `Esc` đóng menu.
4. Lúc này `KeyHints` bàn phím ở góc dưới phải sẽ ẩn đi, thay bằng **cần gạt ảo** (trái dưới) và **các nút cảm ứng** (`E`, `M`, `Menu`) ở phải dưới. Dùng chuột trái giữ-kéo cần gạt và click vào các nút để kiểm tra.

*(Lưu ý: Nếu chỉ muốn test nhanh trong campus mà không qua Title Screen, có thể chạy thẳng `res://scenes/main/game.tscn`:)*
```powershell
C:\Users\ACER\Tools\Godot\Godot_v4.7.2-stable_win64.exe --path game res://scenes/main/game.tscn
```

### B. Chạy kèm server dev (để test nút Chat & vị trí cần gạt khi trong phòng)
1. **Cửa sổ PowerShell 1** — bật server local cho phép đăng nhập nhanh (`--dev-login`):
   ```powershell
   C:\Users\ACER\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path game res://scenes/net/server_main.tscn -- --dev-login
   ```
2. **Cửa sổ PowerShell 2** — mở game:
   ```powershell
   C:\Users\ACER\Tools\Godot\Godot_v4.7.2-stable_win64.exe --path game
   ```
3. Bấm **Bắt đầu** → nhập tên đăng nhập dev → tạo nhân vật (nếu lần đầu) → chọn phòng **UIT**.
4. Vào `Esc` → **Cài đặt** → **Cảm ứng: Bật** → **Lưu** để kiểm tra cần gạt tự nhích lên phía trên `ChatPanel` và nút **Chat**.

---

## Cách 3: Test bản Web trên trình duyệt điện thoại thật (`builds/web/`)

> Bản Web đã được xuất sẵn tại `builds/web/`. Nếu bạn vừa sửa code/scene mới, hãy xuất lại trước khi test:
> ```powershell
> C:\Users\ACER\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path game --export-release "Web" ../builds/web/index.html
> ```

### Trường hợp 1: Điện thoại và máy tính dùng chung Wi-Fi (test qua mạng LAN)
1. **Lấy địa chỉ IP LAN của máy tính:**
   ```powershell
   ipconfig
   ```
   *(Tìm dòng `IPv4 Address` ở mục Wi-Fi/Ethernet, ví dụ `192.168.1.15`.)*
2. **Cửa sổ PowerShell 1** — chạy server game local (nếu muốn test online/phòng):
   ```powershell
   C:\Users\ACER\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path game res://scenes/net/server_main.tscn -- --dev-login
   ```
3. **Cửa sổ PowerShell 2** — mở web server phục vụ thư mục `builds/web/` trên cổng `8060`:
   ```powershell
   .\.venv\Scripts\python.exe -m http.server 8060 --directory builds/web
   ```
   *(Nếu Windows Firewall hỏi quyền truy cập mạng, chọn **Allow** cho mạng Private.)*
4. **Trên điện thoại (Chrome Android / Safari iPhone):**
   - Test offline: mở `http://<IP_MÁY_TÍNH>:8060/`
   - Test kết nối server dev trong LAN: mở `http://<IP_MÁY_TÍNH>:8060/?server=ws://<IP_MÁY_TÍNH>:9080`
   - *(Lưu ý: Trên mạng `http://` IP LAN không có HTTPS, trình duyệt sẽ chặn Google Sign-In và một số API bảo mật; vì vậy test LAN nên bật `--dev-login` ở server để đăng nhập bằng tên nhanh.)*

### Trường hợp 2: Test đầy đủ như thật (HTTPS / WSS + Google Sign-In `@gm.uit.edu.vn`)
Nếu muốn test đăng nhập Google thật trên điện thoại (yêu cầu HTTPS và WSS), dùng `cloudflared` (chi tiết trong [NETWORK_DEV.md](NETWORK_DEV.md)):
1. Bật server game (không cần `--dev-login` nếu dùng Google Sign-In) và mở tunnel cho cổng `9080` để lấy URL `wss://<server-tunnel>.trycloudflare.com`.
2. Bật web server cổng `8060` như bước 3 ở trên và mở tunnel thứ hai cho `http://localhost:8060` để lấy URL `https://<web-tunnel>.trycloudflare.com`.
3. Trên điện thoại mở:
   `https://<web-tunnel>.trycloudflare.com/?server=wss://<server-tunnel>.trycloudflare.com`

---

## Checklist cần kiểm tra khi test tay (Pha 1 + Pha 0)

- [ ] **Tự động bật trên điện thoại:** Khi để mặc định `Tự động` trên điện thoại (hoặc chạm màn hình lần đầu), cần gạt và các nút phải tự hiện; trên PC không chạm thì vẫn ẩn.
- [ ] **Cài đặt trên PC:** Chọn `Bật` → Lưu → hiện nút ngay; chọn `Tắt` → Lưu → ẩn nút và hiện lại `KeyHints` (`M Bản đồ`, `Esc Menu`).
- [ ] **Di chuyển & Đa chạm (trên điện thoại):** Vừa giữ kéo cần gạt vừa bấm nút **E** hoặc **Menu** cùng lúc xem có bị nhảy/kẹt không.
- [ ] **Tương tác & Hội thoại:**
  - Đi lại gần NPC/cửa/biển hiệu: nút **E** đổi màu nổi bật, bấm **E** mở được thoại/vào Tòa A/mở biển hiệu.
  - Đang hiện thoại (`DialogueBox`): chạm trực tiếp vào khung thoại để hiện hết chữ / qua trang / qua câu; bấm chọn đáp án bằng chạm được.
  - Đang xem biển hiệu (`SignView`): chạm vào màn hình để đóng lại được.
- [ ] **Bản đồ & Menu:**
  - Bấm nút **M** mở bản đồ campus, chuyển tab hoặc bấm nút đóng hoạt động bình thường.
  - Bấm **Menu** mở 5 tab (`Thẻ SV & Tủ đồ`, `Bản đồ`, `Bạn bè`, `Sổ tay`, `Cài đặt`); trong lúc mở Menu/Thoại/Bản đồ thì cần gạt và nút cảm ứng tự ẩn, không bị kẹt hướng di chuyển.
- [ ] **Ghi chú riêng cho Web mobile (Pha 0 để chuẩn bị Pha 2–4):**
  - Kiểm tra khi bấm vào ô nhập tên / mã phòng / ô Chat: bàn phím ảo điện thoại có bật lên không (nếu không, cần bật `html/experimental_virtual_keyboard` trong `game/export_presets.cfg`).
  - Kiểm tra xoay ngang màn hình, thanh địa chỉ trình duyệt và hai dải đen hai bên trên màn hình dài (tỉ lệ 20:9) xem nút có bị khuất hoặc khó bấm không.

