# Uiters – ĐRL, Năm học, Thẻ SV, Tủ đồ: thiết kế + kế hoạch triển khai (28/11/2026)

> Gom mọi quyết định từ buổi bàn 26–28/11 và đối chiếu với repo `uiters_simulator` (main tới `24adfa8`, 28/11).
> Đây là bước **G12** của lộ trình online, chép vào repo ở bước G12-0 (28/11). Quyết định kiến trúc: PD-075, PD-076, PD-077
> (Accepted 28/11, chủ dự án duyệt plan G12 trong chat). Những gì plan triển khai chốt thêm: §7.
> Figma: file `x5P1rmDvcDGn8Jp3A7Yxiz`, màn **25 Thẻ SV** (node `195:4218`) và **26 Tủ đồ** (node `195:4306`).

---

## 0. Hiện trạng repo liên quan (28/11)

| Đã có | Ghi chú cho G12 |
|---|---|
| G0–G11 xong; game đã deploy (Docker + Caddy + Cloudflare Tunnel) | G12 làm trên nền đang chạy, cần migration DB không mất dữ liệu |
| Minigame: Ném bóng, Piano, Bóng rổ đối kháng (NPC + online, Elo), Bóng đá đầu (NPC), Cầu lông (NPC), Lớp học (Kahoot, C1–C7) | Tất cả đều là nguồn ĐRL |
| Thử thách ngày (PD-070, `ServerDaily`, `DailyRules`): 3/ngày, danh hiệu tạm "Chăm chỉ"; Lớp học có "Thủ khoa <môn>" | ĐRL cộng khi xong thử thách. Phải gộp 2 danh hiệu tạm này vào hệ danh hiệu mới |
| `AccountStore` SQLite schema 4: `players` (có `progress_json`), `scores`, `ratings`, `matches`, `match_players`, `friendships` | G12 nâng lên schema 5 |
| `ServerProgress` + `InventorySystem` + `ItemDefinition` (6 vật phẩm: giấy báo, thẻ SV, áo UIT, mũ tân SV, băng đô, tai nghe) | Vật phẩm thưởng theo mốc dùng lại cơ chế này |
| `WardrobeScreen` (G5b, Figma cũ 85:110): thẻ, xem trước, chuyển áo/quần, phụ kiện. **Tóc và da giữ như lúc tạo** | Làm lại theo Figma 26. Luật "không đổi tóc sau khi tạo" đã đúng |
| `AvatarCatalog`: skin, hair_style, hair_colour, top (tee, shirt, hoodie, uit_polo), bottom (jeans, kaki), accessory (freshman_cap, headband, headphones) | Cần thêm slot **mũ, balo, cầm tay, thẻ** và các món mới |
| `OverheadLabels`: tên + 1 dòng danh hiệu | Thêm huy hiệu năm trước tên |
| Màn đăng nhập đã là **thẻ SV màu xanh UIT** (Đậu Đậu làm ảnh, có ô MSSV) | Thẻ SV trong menu phải cùng một mẫu với thẻ này |
| STYLE_GUIDE: **UIT brand ramp** `#0f2c96` `#0954d3` `#7fa0e6`, chỉ dùng cho đồ mang thương hiệu UIT | Thẻ SV dùng đúng ramp này (Figma 25 đang dùng xanh gần đúng, code theo ramp) |
| Nhánh `feat/production-polish` (sau playtest 28/11) | Đã merge vào main (PR #102, 28/11) |

**Chưa có trong repo nhưng chủ dự án coi là đồ Năm 1:** áo khoa, balo UIT, mũ bảo hiểm, khung chân dung thẻ SV. G12 thêm các món này (xem §3).

---

## 1. Quyết định đã chốt

| # | Hạng mục | Quyết định |
|---|---|---|
| 1 | Vòng lặp | 3 tầng: phiên chơi (minigame, gặp bạn) · ngày/tuần (thử thách, điểm danh) · dài hạn (năm học, sưu tầm, danh hiệu) |
| 2 | Tiền tệ | **Chỉ ĐRL**. Xu, căng tin, đồ ăn uống: **để sau** |
| 3 | Bản chất ĐRL | Chỉ tăng, không bao giờ giảm. Server tính và cộng, client chỉ hiển thị |
| 4 | Năm học | **Mỗi năm 200 ĐRL**: Năm 2 = 200, Năm 3 = 400, Năm 4 = 600, Tốt nghiệp = 800 |
| 5 | Nhịp | Ngày đầu lên Năm 2; ~2 tuần chơi đều thì tốt nghiệp; trần ~60 ĐRL/ngày |
| 6 | Phần thưởng | **Chỉ trang trí** (cosmetic), không tăng sức mạnh. BXH và Elo không bị ảnh hưởng |
| 7 | Mốc thưởng | Theo bảng §2.3, phản ánh đời sinh viên UIT thật |
| 8 | Hiển thị năm | **Huy hiệu số trước tên** trên đầu nhân vật (số 1–4, tốt nghiệp = mũ cử nhân); di chuột/nhấn vào người khác thì hiện **thẻ SV thu nhỏ** |
| 9 | Dây thẻ | Màu dây hiện xanh navy, có thể khác theo khoa. **Không dùng màu dây để báo năm** |
| 10 | Điểm danh | Lần quẹt thẻ ở cổng đầu tiên trong ngày = điểm danh. Đủ 5/7 ngày trong tuần thì thưởng |
| 11 | Sự kiện theo mùa | Có; viết bằng dữ liệu; **Giáng sinh làm trước** |
| 12 | Thẻ SV | **Giống thẻ thật UIT** (mẫu thẻ mới). MSSV **lấy thật từ tên gmail** `@gm.uit.edu.vn`; Khoá suy ra từ MSSV |
| 13 | Menu | Tab "Thẻ SV & Tủ đồ" tách **2 tab con**: Thẻ SV · Tủ đồ |
| 14 | Tủ đồ | Hiện cả đồ **chưa mở khóa** (xám + ổ khóa + điều kiện). Nhấn là mặc ngay; đóng menu thì lưu |
| 15 | Ngoại hình | Tạo nhân vật thì đổi được nhiều kiểu; **sau khi tạo không đổi tóc, màu tóc, da nữa** |
| 16 | Thẻ thực tập | Năm 4 mở; người chơi **tự chọn đeo thẻ SV hay thẻ thực tập** |

---

## 2. Thiết kế

### 2.1 Luật ĐRL
- Mỗi lần cộng là một **sự kiện** ghi trên server: nguồn, mã tham chiếu, số điểm, ngày (giờ VN), thời điểm.
- **Chống cộng trùng:** mỗi sự kiện có khóa `(player_id, source, ref)` duy nhất (ví dụ `daily:2026-11-28:c2`, `explore:tem_toa_a`).
- **Trần theo ngày** (giờ VN, đổi lúc 00:00):
  - Minigame: tối đa 20 ĐRL/ngày.
  - Lớp học: tối đa 2 buổi/ngày được cộng.
  - Thử thách ngày, điểm danh, khám phá, nhiệm vụ đầu, mốc tuần: không tính vào trần (đã tự giới hạn).
- **Chơi cùng bạn +20%** (làm tròn lên): lượt minigame/trận online có ít nhất 1 người trong danh sách bạn bè cùng chơi, hoặc cùng buổi Lớp học.
- Chỉ cộng khi **đang online trong một phòng**, giống thử thách ngày.
- ĐRL tổng = tổng các sự kiện. Năm học = `min(4, 1 + floor(ĐRL / 200))`, tốt nghiệp khi ĐRL ≥ 800.

### 2.2 Nguồn ĐRL

| Nguồn | ĐRL | Giới hạn |
|---|---|---|
| Xong nhiệm vụ "Trở thành Uiter" | +30 | Một lần |
| Tem địa điểm (khám phá một nơi, theo `JournalSystem`) | +3 mỗi nơi | Một lần mỗi nơi |
| Bí mật UIT (điểm ẩn) | +10 mỗi cái | Một lần mỗi cái |
| Một lượt/trận minigame đã lưu lên server (Ném bóng Arcade, Piano, bóng rổ, bóng đá, cầu lông) | +2; +1 nếu đạt kỷ lục cá nhân hoặc thắng | Trần 20/ngày |
| Mỗi thử thách ngày | +5; đủ 3 thì thêm +5 | Theo thử thách |
| Một buổi Lớp học trọn vẹn | +5; top 3 buổi +3; "Thủ khoa" tuần +10 một lần/tuần | 2 buổi/ngày |
| Điểm danh | +3/ngày | Một lần/ngày |
| Đủ 5/7 ngày điểm danh trong tuần (T2–CN) | +15 | Một lần/tuần |
| Quay lại sau ≥ 3 ngày vắng | +5 | Một lần mỗi lần quay lại |
| Chơi cùng bạn | +20% của sự kiện đó | |

Nhịp ước tính: phiên đầu 150–200 ĐRL (nhiệm vụ + khám phá + vài lượt) → lên Năm 2; sau đó ~50/ngày → tốt nghiệp sau 12–14 ngày. Các số này là tạm, chốt sau playtest (giống ngưỡng thử thách ngày).

### 2.3 Mốc thưởng

| ĐRL | Mốc | Phần thưởng |
|---|---|---|
| 0 | **Năm 1** | Thẻ SV + dây (màu theo khoa), polo UIT, áo khoa, mũ tân SV, balo UIT, mũ bảo hiểm, khung chân dung |
| 100 | Mốc nhỏ | Danh hiệu **"Qua môn"** |
| **200** | **Năm 2** | Áo CLB, áo thanh niên Đoàn |
| 300 | Mốc nhỏ | Áo mưa, ổ cắm điện (cầm tay) |
| **400** | **Năm 3** | Áo Mùa hè xanh, áo Xuân yêu thương |
| 500 | Mốc nhỏ | Danh hiệu **"Sinh viên 5 tốt"** |
| 550 | Mốc nhỏ | Danh hiệu **"Đạt chuẩn đầu ra ngoại ngữ"** |
| **600** | **Năm 4** | Thẻ thực tập (đeo thay thẻ SV, tự chọn) |
| 700 | Mốc nhỏ | Quyển khóa luận (cầm tay) |
| **800** | **Tốt nghiệp** | Áo cử nhân + mũ cử nhân, bằng tốt nghiệp (cầm tay); pháo giấy cho cả phòng; thông báo toàn server |

- Phụ kiện thưởng theo thành tích minigame **giữ song song** (tai nghe piano, băng đô bóng rổ…). Đồ năm học không dùng lại các món này.
- Năm học **không khóa minigame hay tính năng xã hội nào**, chỉ mở thêm đồ.

### 2.4 Danh hiệu
- Danh hiệu là vật phẩm sở hữu: "Qua môn", "Sinh viên 5 tốt", "Đạt chuẩn đầu ra ngoại ngữ" (ĐRL); "Chăm chỉ" (thử thách ngày, tạm); "Thủ khoa <môn>" (Lớp học, theo tuần).
- Người chơi **chọn 1 danh hiệu** trong Tủ đồ (slot Danh hiệu) hoặc chọn **"Tự động"** (mặc định).
- **"Tự động"** = luật hiện tại: Thủ khoa > Chăm chỉ > danh hiệu ĐRL cao nhất (chủ dự án duyệt 28/11).
- Danh hiệu tạm hết hạn thì tự rơi về lựa chọn kế tiếp.

### 2.5 Bảng tên và thẻ thu nhỏ
- Trên đầu: `[huy hiệu năm] Tên`, dòng dưới là danh hiệu (nếu có).
  - Huy hiệu là ô pixel 7×7 trong game, nền `nhấn/highlight`, viền mực, số 1–4. Tốt nghiệp: icon mũ cử nhân.
  - Phân biệt bằng **số/hình**, không chỉ bằng màu.
- Di chuột (PC) hoặc nhấn (cảm ứng) vào người chơi khác → **thẻ SV thu nhỏ**: chân dung, tên, ngành, năm, danh hiệu, ĐRL. Có nút "Kết bạn" nếu chưa là bạn. *Figma chưa có màn này: vẽ bằng prompt F trước.*

### 2.6 Điểm danh tuần
- Ghi bằng sự kiện ĐRL `checkin:<ngày>` khi quẹt thẻ ở `GateCheckpoint` lần đầu trong ngày (đang online trong phòng).
- Hiển thị ở tab Thẻ SV, ô "Hôm nay": 7 ô T2–CN, ô hôm nay viền đậm, "4/5 → +15".
- Lỡ ngày không bị phạt, không có chuỗi liên tục.

### 2.7 Sự kiện theo mùa
- File dữ liệu `data/events/*.tres` (hoặc JSON): `id, tên, ngày bắt đầu/kết thúc (giờ VN), trang trí (danh sách prop + vị trí), thử thách sự kiện, vật phẩm giới hạn, minigame được ×1,5 ĐRL`.
- Trong thời gian sự kiện: 1 thử thách sự kiện **thay** 1 trong 3 thử thách ngày; món giới hạn nhận được thì **giữ vĩnh viễn**.
- **Giáng sinh** (khoảng 15/12–31/12, chủ dự án chốt ngày): mũ Noel; cây thông + đèn ở Sân cờ và sảnh tòa A.
- Lịch gợi ý sau: mùa thi cuối kỳ (danh hiệu "Sống sót mùa thi"), Tết (áo dài, bao lì xì), 26/3 (huy hiệu Đoàn), sinh nhật UIT (bánh kem, cần kiểm ngày), ngày hội tân SV.

### 2.8 Thẻ SV (giống thẻ thật)
Mẫu: thẻ SV mới của UIT (không dùng mẫu cũ "Khóa 8 - 2013").

| Thành phần thẻ thật | Trong game |
|---|---|
| Thẻ ngang nền trắng, bo góc, tỉ lệ CR80 (85,6 × 54) | Giữ tỉ lệ; trong game ~240 × 151 px |
| Biểu tượng UIT góc trên trái (không có chữ) | File logo chính thức chủ dự án gửi, chỉ phần biểu tượng |
| Dải xanh đầu thẻ, nhạt dần sang trái; "ĐẠI HỌC QUỐC GIA THÀNH PHỐ HỒ CHÍ MINH" (chữ đỏ nhỏ) và "TRƯỜNG ĐẠI HỌC CÔNG NGHỆ THÔNG TIN" (chữ trắng đậm) | Giữ nguyên, dùng UIT brand ramp |
| "THẺ SINH VIÊN" chữ xanh lá | Giữ |
| Họ tên in hoa, đậm | Tên hiển thị, in hoa (thứ tự họ trước như `LoginRules.name_from_claims`) |
| "Khoá 2019" | **Khoá = 2000 + 2 số đầu MSSV** |
| Ngành ("Kỹ thuật Phần mềm") | Ngành chọn lúc tạo nhân vật (`MajorList`). Thẻ ghi **ngành, không ghi khoa** |
| Ảnh thẻ viền xanh mảnh | Chân dung tự cắt từ paperdoll |
| MSSV dưới ảnh (`19520324`) | **Phần trước `@` của email**, nếu đúng 8 chữ số (`^\d{8}$`). Không khớp thì hiện "—" và Khoá theo năm tạo tài khoản |
| Dải xanh chân thẻ "http://www.uit.edu.vn" | Giữ |
| Hoa văn chìm | Vòng tròn mờ đơn giản |

- **Thẻ thật không có năm học/danh hiệu**: các thông tin game nằm ở dải **"Hồ sơ Uiter"** dưới thẻ (huy hiệu năm, danh hiệu + nút Đổi, các huy hiệu 1·2·3·4·TN).
- **Màn đăng nhập** đang là thẻ SV (Đậu Đậu làm ảnh) → dùng **chung một scene thẻ** (`StudentCard`) cho đăng nhập, tab Thẻ SV, thẻ thu nhỏ.
- **Thẻ thực tập (Năm 4):** cùng bố cục; dải đầu đổi thành tên công ty giả lập, tiêu đề "THẺ THỰC TẬP SINH".
- **Thẻ trên dây (sprite):** vài pixel: nền trắng, vạch xanh trên, chấm ảnh.
- MSSV là dữ liệu tài khoản: server lấy từ ID token lúc đăng nhập, lưu cột `players.mssv`; gửi cho người khác qua thẻ thu nhỏ (chủ dự án đã chọn hiện MSSV thật).

### 2.9 Tủ đồ
Bố cục theo Figma 26 (`195:4306`):
- **Trái – Xem trước:** nhân vật ×4, xoay 4 hướng, bảng tên giống trong thế giới, thanh ĐRL năm hiện tại.
- **Giữa – Đang mặc:** 7 ô: Mũ · Áo · Quần · Balo · Cầm tay · Thẻ · Danh hiệu. Nhấn một ô → lưới nhảy tới mục đó.
- **Phải – Kho đồ:** mục (Mũ, Áo, Quần, Balo, Cầm tay, Thẻ, Danh hiệu), bộ đếm "đã có x/y", lưới 6 cột, ô chi tiết (tên, nguồn, câu mô tả vui, ngày nhận, Mặc/Cởi).

| Slot | Luật |
|---|---|
| Mũ | Mũ tân SV, mũ bảo hiểm, mũ cử nhân, mũ Noel…; bỏ trống được |
| Áo | Luôn có 1 áo. **Áo cử nhân là đồ cả bộ**, che áo + quần |
| Quần | Luôn có |
| Balo | Bỏ trống được |
| Cầm tay | 1 món mỗi lúc: ổ cắm, khóa luận, bằng… (lớp paperdoll mới) |
| Thẻ | Dây luôn đeo; chọn thẻ SV hoặc thẻ thực tập |
| Danh hiệu | 1 danh hiệu hoặc "Tự động" |

| Trạng thái ô | Hiển thị |
|---|---|
| Đang mặc | Viền đậm + ✓ |
| Mới nhận | Chấm đỏ trên ô và trên tab menu, mất khi đã xem |
| Chưa mở khóa | Bóng xám + ổ khóa + điều kiện ("Năm 3", "Tốt nghiệp", "Sự kiện") |
| Đồ sự kiện | Nhãn "Giới hạn" |

- Phím: Q/E đổi mục, mũi tên chọn ô, E mặc/cởi. Cảm ứng: chạm.
- Tóc, màu tóc, da: **không đổi** sau khi tạo nhân vật.
- Lưu bộ đồ phối sẵn: **để sau**.

### 2.10 Dữ liệu và server
- **Schema 5** (migration từ 4, giữ dữ liệu):
  - `drl_events(id, player_id, source, ref, amount, day, created_at)`, `UNIQUE(player_id, source, ref)`, index `(player_id, day)`.
  - `players.mssv TEXT DEFAULT ''`, `players.drl_total INTEGER DEFAULT 0` (cache, tính lại được từ `drl_events`).
- Vật phẩm sở hữu và đang mặc: tiếp tục trong `progress_json` / `avatar_json` (cơ chế G5); server **tự trao** vật phẩm khi ĐRL vượt mốc (kiểm khi đăng nhập và sau mỗi lần cộng).
- Danh hiệu đang chọn: trong `avatar_json` (`title: "auto" | id`).
- Bảng mốc: file dữ liệu `data/progression/drl_milestones.tres` (ĐRL → danh sách item/danh hiệu), để chỉnh không cần sửa code.
- Server gửi cho client: `{drl, year, next_milestone, today_drl, today_cap, week_checkins}`; client hiện toast "+N ĐRL" và hộp nhận vật phẩm khi qua mốc.

---

## 3. Art cần làm (song song với logic)
Vẽ bằng `make_paperdoll.py` (lớp 16×32, 4 hướng, đủ khung) + icon 24×24 cho lưới Tủ đồ; chủ dự án duyệt trong Pixelorama (manifest trạng thái `review`).

| Nhóm | Món |
|---|---|
| Năm 1 (đang thiếu) | Áo khoa, balo UIT, mũ bảo hiểm, khung chân dung |
| Áo | Áo CLB, áo thanh niên Đoàn, áo mưa, áo Mùa hè xanh, áo Xuân yêu thương, áo cử nhân (cả bộ) |
| Mũ | Mũ cử nhân, mũ Noel |
| Cầm tay (lớp mới) | Ổ cắm điện, quyển khóa luận, bằng tốt nghiệp |
| Thẻ | Thẻ thực tập (trên dây + thẻ lớn) |
| UI | Huy hiệu năm 1–4 + mũ cử nhân (7×7), ổ khóa, ✓, chấm mới |
| Sự kiện | Cây thông, đèn, mũ Noel |

---

## 4. Lộ trình G12

| Bước | Nội dung | Ngày | Phụ thuộc | Figma |
|---|---|---|---|---|
| **G12-0** | Commit/merge `feat/production-polish`; chép tài liệu này vào `docs/PROGRESSION.md`; ghi PD-075…077 (Proposed); cập nhật GDD, ONLINE_PLAN, PROJECT_STATUS | 0,5 | – | – |
| **G12a** | Lõi ĐRL: `DrlRules` (thuần), schema 5, `ServerDrl` ghi sự kiện từ mọi nguồn, trần ngày, +20% bạn bè, gửi trạng thái về client, toast "+N ĐRL" | 2 | G12-0 | – |
| **G12b** | Năm học + mốc: bảng mốc dữ liệu, trao vật phẩm/danh hiệu, hộp nhận vật phẩm, huy hiệu năm trên bảng tên, lên năm/tốt nghiệp (pháo giấy + thông báo) | 1,5 | G12a | 25 (dải Hồ sơ) |
| **G12c** | Thẻ SV: MSSV từ email (server), Khoá; scene `StudentCard` dùng chung (đăng nhập, tab Thẻ SV, thẻ thu nhỏ); tab con Thẻ SV theo Figma 25; điểm danh tuần; thẻ thu nhỏ khi di chuột/nhấn | 2 | G12b | 25 + màn thẻ thu nhỏ (vẽ F) |
| **G12d** | Tủ đồ mới theo Figma 26: slot mới (mũ, balo, cầm tay, thẻ, danh hiệu), lưới + trạng thái, chọn danh hiệu, lớp paperdoll "cầm tay", áo cả bộ | 2–3 | G12b, art | 26 |
| **G12e** | Sự kiện theo mùa: khung dữ liệu + Giáng sinh (trang trí, thử thách, mũ Noel, ×1,5) | 1–1,5 | G12a | – |
| **Art** | Theo §3, làm song song, trước G12d | 2–3 | – | – |

**Tổng ~9–12 ngày.** Thứ tự ưu tiên nếu thiếu thời gian: G12a → G12b → G12e (kịp Giáng sinh) → G12c → G12d.

### Quyết định kiến trúc (ghi ở G12-0; Accepted 28/11)
- **PD-075 – Sổ ĐRL:** ĐRL là sổ sự kiện chỉ thêm (`drl_events`), server là nguồn duy nhất, trần theo ngày giờ VN, khóa chống trùng `(player, source, ref)`. `DrlRules` thuần, không node.
- **PD-076 – Slot trang phục và mốc bằng dữ liệu:** `AvatarCatalog` thêm slot `hat`, `bag`, `held`, `card`, `title`; áo có cờ `full_body`; mốc ĐRL là Resource dữ liệu; trao vật phẩm trên server.
- **PD-077 – Sự kiện theo mùa bằng dữ liệu:** Resource sự kiện theo khoảng ngày giờ VN; không code riêng cho từng sự kiện.

---

## 5. Prompt cho Claude Code

### Mở đầu chung (giữ như ONLINE_PLAN)
```
Đọc AGENTS.md, docs/PROJECT_STATUS.md, docs/ONLINE_PLAN.md, docs/GDD.md, docs/PROGRESSION.md và mọi file sẽ sửa.
Làm đúng một bước, trên nhánh hiện tại. Nêu plan (file đụng tới, tiêu chí xong, rủi ro), chờ tôi duyệt rồi mới code.
Xong thì chạy check theo AGENTS.md, báo kết quả thật, nêu rõ check nào chưa chạy. Không push main.
```
Bước có UI thì thêm khối "UI theo Figma" của ONLINE_PLAN §7 (file `x5P1rmDvcDGn8Jp3A7Yxiz`, frame 1280×720 = ×2 viewport, khung gỗ NinePatch, màu biến "UI gỗ", chữ tiếng Việt chép nguyên văn). Ngoại lệ màu: thẻ SV dùng UIT brand ramp của STYLE_GUIDE.

### G12-0 – Tài liệu và dọn nhánh (chỉ docs, không code mới)
```
Dùng skill godot-architecture. Chỉ sửa docs.
1. Kiểm tra feat/production-polish: nếu còn thay đổi chưa commit, báo tôi danh sách để tôi commit/merge trước. Không tự commit.
2. Chép tài liệu "ĐRL, Năm học, Thẻ SV, Tủ đồ" (tôi dán ở dưới) vào docs/PROGRESSION.md, giữ mục lục.
3. PATTERN_DECISIONS.md: thêm PD-075 (sổ ĐRL), PD-076 (slot trang phục + mốc bằng dữ liệu), PD-077 (sự kiện theo mùa bằng dữ liệu), trạng thái Proposed, nội dung theo PROGRESSION §4.
4. GDD.md: thêm mục 2f "ĐRL & năm học" tóm tắt + link PROGRESSION.md; sửa mục 5 (Mức 3: balo đã chuyển lên Năm 1; slot mới); mục 8 thêm các [MỞ] của PROGRESSION §6.
5. ONLINE_PLAN.md: thêm dòng G12-0…G12e vào bảng lộ trình và các prompt G12 vào §7; ghi màn Figma 25 (195:4218) và 26 (195:4306) vào §6.4, đánh dấu 85:110 là cũ.
6. PROJECT_STATUS.md: thêm đoạn ngắn "G12 ĐRL: đã lên kế hoạch".
Chạy python tools/validate_repo.py. Báo danh sách file đổi.
```

### G12a – Lõi ĐRL
```
Dùng skill godot-architecture rồi gameplay-feature. Chỉ làm khi PD-075 đã Accepted. Theo docs/PROGRESSION.md §2.1, §2.2, §2.10.
1. scripts/progression/drl_rules.gd (RefCounted, thuần): bảng điểm theo nguồn, trần ngày (minigame 20, lớp học 2 buổi),
   +20% khi chơi cùng bạn (làm tròn lên), năm học từ tổng ĐRL (200/năm, tốt nghiệp 800), ngày theo giờ VN
   (dùng lại hàm ngày của DailyRules, không viết thêm cách tính ngày thứ hai).
2. AccountStore schema 5: bảng drl_events(id, player_id, source, ref, amount, day, created_at),
   UNIQUE(player_id, source, ref), index (player_id, day); cột players.drl_total. Migration 4→5 giữ nguyên dữ liệu,
   test migration từ DB schema 4 có dữ liệu.
3. ServerDrl: add_event(player_id, source, ref, base_amount, with_friend) → áp trần và chống trùng, cập nhật drl_total,
   trả số thực cộng. Gọi từ: lưu điểm minigame (mọi trò đang lưu vào scores/matches), ServerDaily (mỗi thử thách
   và đủ 3), ServerClassroom (buổi trọn vẹn, top 3, Thủ khoa tuần), ServerProgress (xong nhiệm vụ đầu, tem/bí mật
   khám phá), quay lại sau ≥3 ngày. Chưa làm điểm danh (G12c).
4. Gửi client {drl, year, today_drl, today_cap}; client hiện toast "+N ĐRL" (dùng Toast có sẵn), không thêm autoload.
Test: DrlRules (điểm, trần, làm tròn, năm học ở 199/200/799/800), chống trùng, migration, mỗi nguồn cộng đúng một lần,
không cộng khi offline. Không đổi UI ngoài toast.
Kiểm tra tay: chạy server + client dev-login, chơi 1 lượt Ném bóng, thấy "+2 ĐRL"; chơi tới trần, thấy hết cộng.
```

### G12b – Năm học và mốc thưởng
```
Dùng skill gameplay-feature. Chỉ làm khi PD-076 Accepted. Theo docs/PROGRESSION.md §2.3–2.5.
1. data/progression/drl_milestones.tres: ĐRL → item_id/danh hiệu theo bảng §2.3. Vật phẩm chưa có art: tạo
   ItemDefinition với cờ placeholder, Tủ đồ hiện icon tạm.
2. Server trao vật phẩm/danh hiệu khi drl_total vượt mốc (kiểm lúc đăng nhập và sau mỗi add_event), lưu như G5
   (progress_json), không trao trùng.
3. Client: hộp "Nhận vật phẩm" (dùng lại hộp thoại có sẵn nếu có; nếu Figma chưa có màn thì dừng, báo tôi chạy prompt F);
   lên năm: toast lớn "Lên Năm 3!"; tốt nghiệp: pháo giấy cho cả phòng + dòng thông báo trong chat của mọi phòng.
4. OverheadLabels: huy hiệu năm trước tên (ô 7×7, số 1–4, mũ cử nhân khi tốt nghiệp), đồng bộ qua mạng như danh hiệu.
5. Danh hiệu: avatar_json.title = "auto" | id. "auto" = Thủ khoa > Chăm chỉ > danh hiệu ĐRL cao nhất. Sửa ServerDaily
   để lấy danh hiệu qua luật này, không đổi hành vi hiện tại khi người chơi chưa có danh hiệu ĐRL.
Test: trao đúng ở 100/200/…/800, không trao trùng, vào lại game vẫn đúng, huy hiệu đồng bộ cho người khác,
luật danh hiệu "auto" và khi chọn tay.
```

### G12c – Thẻ SV, MSSV, điểm danh, thẻ thu nhỏ
```
Dùng skill gameplay-feature. Theo docs/PROGRESSION.md §2.6, §2.8. UI theo Figma node 195:4218 (25 Thẻ SV).
1. Server: lúc đăng nhập Google, lấy phần trước @ của email; nếu khớp ^\d{8}$ thì lưu players.mssv. Dev-login: tham số
   --dev-mssv. Khoá = 2000 + 2 số đầu MSSV; không có MSSV thì "—" và Khoá theo năm created_at.
2. Scene dùng chung scenes/ui/student_card.tscn (StudentCard): đúng bố cục thẻ thật (logo, dải đầu 2 dòng, THẺ SINH VIÊN,
   tên in hoa, Khoá, ngành, ảnh viền xanh, MSSV, dải chân thẻ uit.edu.vn), màu UIT brand ramp. Màn đăng nhập dùng lại
   scene này (giữ Đậu Đậu làm ảnh khi chưa đăng nhập). Logo: tôi đặt file biểu tượng UIT vào ref/; đăng ký manifest,
   không tự vẽ lại logo.
3. Menu: tab "Thẻ SV & Tủ đồ" có 2 tab con Thẻ SV · Tủ đồ. Tab Thẻ SV: thẻ + dải "Hồ sơ Uiter" (huy hiệu năm, danh hiệu,
   nút Đổi → mở Tủ đồ ở mục Danh hiệu, huy hiệu 1·2·3·4·TN) bên trái; bên phải: ĐRL, thanh tới năm sau, lộ trình 9 mốc
   (✓ / Tiếp theo / ổ khóa), ô Hôm nay (ĐRL hôm nay / trần, 7 ô điểm danh).
4. Điểm danh: lần quẹt thẻ ở GateCheckpoint đầu tiên trong ngày (online, trong phòng) → sự kiện checkin:<ngày> +3;
   đủ 5/7 ngày (T2–CN, giờ VN) → +15 một lần/tuần.
5. Thẻ thu nhỏ: di chuột (PC) / nhấn (cảm ứng) vào người chơi khác → StudentCard thu nhỏ + năm, danh hiệu, ĐRL,
   nút Kết bạn nếu chưa là bạn. Figma chưa có màn này: dừng, báo tôi chạy prompt F.
Test: MSSV hợp lệ/không hợp lệ, Khoá, điểm danh 1 lần/ngày, thưởng tuần, thẻ thu nhỏ nhận đúng dữ liệu người khác,
chữ không tràn (test đo chữ như UI khác).
```

### G12d – Tủ đồ mới
```
Dùng skill pixel-art-integration rồi gameplay-feature. Theo docs/PROGRESSION.md §2.9. UI theo Figma node 195:4306 (26 Tủ đồ).
1. AvatarCatalog: thêm slot hat, bag, held, card, title; áo có cờ full_body (áo cử nhân che áo + quần); paperdoll thêm
   lớp "cầm tay" và "balo" đúng thứ tự vẽ, đủ 4 hướng và mọi khung.
2. Làm lại WardrobeScreen theo Figma 26: Xem trước (×4, xoay, bảng tên, thanh ĐRL) · Đang mặc (7 ô) · Kho đồ (mục, đếm x/y,
   lưới 6 cột, ô chi tiết). Trạng thái ô: đang mặc ✓, mới (chấm đỏ, cả trên tab menu), khóa (xám + ổ khóa + điều kiện),
   đồ sự kiện ("Giới hạn"). Nhấn là mặc ngay; đóng menu thì gửi avatar_json một lần.
3. Tóc, màu tóc, da: không có trong Tủ đồ (giữ luật hiện tại).
4. Server kiểm look: chỉ chấp nhận món đã sở hữu (mở rộng strict look check của ServerProgress cho slot mới).
5. Q/E đổi mục, mũi tên chọn ô, E mặc/cởi; cảm ứng chạm (theo TouchUi).
Art: chỉ dùng art đã có trạng thái review/approved trong manifest; món chưa có art hiện icon tạm, không tự sinh art mới
trừ khi tôi yêu cầu.
Test: mặc/cởi từng slot, áo cả bộ, món chưa sở hữu bị server từ chối, chấm "mới" mất khi xem, người khác thấy đúng.
```

### G12e – Sự kiện theo mùa + Giáng sinh
```
Dùng skill godot-architecture rồi gameplay-feature. Chỉ làm khi PD-077 Accepted. Theo docs/PROGRESSION.md §2.7.
1. Resource SeasonalEvent: id, tên, bắt đầu/kết thúc (giờ VN), danh sách trang trí (prop + anchor), thử thách sự kiện,
   item giới hạn, minigame ×1,5 ĐRL. Server và client cùng đọc; server quyết định sự kiện nào đang chạy.
2. Thử thách sự kiện thay thử thách thứ 3 của ngày trong thời gian sự kiện (ServerDaily).
3. Giáng sinh: ngày tôi chốt (mặc định 15/12–31/12/2026); mũ Noel nhận khi xong thử thách sự kiện; cây thông + đèn ở
   Sân cờ và sảnh tòa A (art placeholder nếu chưa duyệt); Ném bóng ×1,5 ĐRL.
4. Dev: cờ --event-now=<id> để test ngoài ngày.
Test: bật/tắt đúng ranh giới ngày giờ VN, thử thách thay đúng, món giới hạn giữ sau sự kiện, ×1,5 áp đúng trần.
```

### F – Vẽ màn còn thiếu trên Figma (dùng lại prompt F của ONLINE_PLAN)
Màn cần vẽ cho G12: **Thẻ thu nhỏ khi di chuột/nhấn người chơi**, **hộp Nhận vật phẩm / Lên năm**, **thông báo Tốt nghiệp**.

---

## 6. Còn mở [MỞ]
1. **Luật danh hiệu "Tự động"**: Thủ khoa > Chăm chỉ > danh hiệu ĐRL cao nhất, người chơi có thể chọn cố định một danh hiệu — **chủ dự án duyệt 28/11**.
2. **Ngày sự kiện Giáng sinh**: để sau (28/11).
3. **Số liệu ĐRL** (§2.2): để sau, chốt sau playtest (28/11).
4. **Đồ Năm 1 chưa có trong repo** (áo khoa, balo UIT, mũ bảo hiểm, khung chân dung): **chủ dự án cung cấp ảnh thật** để vẽ theo (28/11). Balo UIT (navy, viền đỏ hoặc vàng) và mũ bảo hiểm UIT: đã có ảnh quảng bá của UIT (28/11, `game/references/uit_gear/`), art vẽ bằng code chờ duyệt. Áo khoa và khung chân dung: vẽ theo mẫu chung, chờ ảnh.
5. **Thẻ thực tập**: tên công ty **giả lập** (chốt 28/11).
6. **Khoá khi không có MSSV**: theo năm tạo tài khoản (chốt 28/11).
7. Để sau: Xu + căng tin + đồ ăn uống, lưu bộ đồ phối sẵn, thử thách tuần cả phòng, giờ vàng, rủ bạn, thời tiết (áo mưa có tác dụng).

---

## 7. Ghi chú triển khai (chốt khi duyệt plan, 28/11)
- **Một nhánh** cho cả G12, thứ tự: G12-0 → Art → G12a → G12b → G12e → Figma (3 màn thiếu) → G12c → G12d.
- **Figma:** Claude vẽ 3 màn còn thiếu (thẻ thu nhỏ, hộp Nhận vật phẩm / Lên năm, thông báo Tốt nghiệp) trong file Figma, chủ dự án duyệt.
- **Art:** vẽ hết bằng code (`make_paperdoll.py` và các script trong `game/art_source/`), trạng thái `review`. Balo UIT: thân luôn navy,
  viền đổi màu (đỏ, vàng; thêm màu viền là thêm một dòng `BAG_TRIMS`). Áo thanh niên Đoàn vẽ lại theo ảnh thật chủ dự án gửi
  (28/11, `game/references/uit_gear/youth_union_shirt_reference.png`): xanh dương đậm, cổ sơ mi, nẹp nút, hai túi nắp, huy hiệu
  đỏ ngực trái. Màu áo Mùa hè xanh, Xuân yêu thương, áo CLB, áo khoa vẫn là phỏng đoán. Chủ dự án thấy art ổn (28/11); nhân vật
  và vật phẩm sẽ được refactor ở một bước sau.
- **Chơi cùng bạn (+20%)**: chỉ tính khi có người thật khác **cùng chơi**: trận đối kháng online (đối thủ hoặc đồng đội là bạn) và
  buổi Lớp học có bạn cùng học. Lượt chơi một mình (Ném bóng, Piano, đấu với máy) không có người cùng chơi nên không có thưởng này.
- **Bí mật UIT**: game chưa có điểm ẩn nào; nguồn `secret` có trong luật nhưng chưa nối. Tem địa điểm là 9 nơi của
  `data/exploration/places.tres` (lần đầu tới, server đã ghi trong `visited`).
- **Điểm danh** là lời của client (giống sự kiện "đã tới nơi" của nhiệm vụ): client báo lần quẹt thẻ ở cổng, server ghi
  `checkin:<ngày>` nếu đang trong phòng.
- **Bù điểm cho tiến độ cũ:** người đã xong nhiệm vụ đầu hoặc đã tới các nơi trước G12 được cộng khi vào phòng lần đầu sau khi
  cập nhật (khóa chống trùng giữ cho chỉ cộng một lần).
- **Quay lại sau ≥ 3 ngày** dựa trên cột mới `players.last_login` (ngày giờ VN của lần đăng nhập trước).
- **Slot Mũ** gộp các phụ kiện đầu cũ (mũ tân SV, băng đô, tai nghe) và đồ mới (mũ bảo hiểm, mũ cử nhân, mũ Noel). Khi làm G12d
  giữ luôn ID kind `accessory` cho slot Mũ (không đổi thành `hat`), nên `avatar_json` đã lưu đọc y như cũ; PD-076 đã ghi lại.
- **Tủ đồ:** phím **Q / E đổi mục**, mũi tên di chuyển, **Enter** (hoặc nhấn) để mặc. Figma 26 ghi "E mặc" nhưng E đã dùng để
  đổi mục nên mặc bằng Enter. Màn tạo nhân vật vẫn chỉ liệt kê 3 phụ kiện như Figma 56:85.
- **Đồ Năm 1:** lần đầu vào phòng sau khi cập nhật, mọi tài khoản nhận đồ Năm 1 (mốc 0 ĐRL). Đồ nhận lúc vừa vào phòng chỉ báo
  bằng toast "Nhận N món mới · xem trong Tủ đồ" và chấm đỏ trên tab menu (không bật hộp, để không chặn người vừa vào); hộp
  "Nhận vật phẩm / Lên năm" chỉ bật khi đạt mốc trong lúc chơi.
- **Figma (Claude vẽ 28/11, chủ dự án thấy ổn cùng ngày):** 27 Thẻ thu nhỏ `208:4223`, 28 Nhận vật phẩm · Lên năm `207:4220`,
  29 Tốt nghiệp `209:4224`. Code đã làm theo ba màn này.
- **Để sau (chủ dự án, 28/11):** nội dung Bí mật UIT (chưa đưa vào kế hoạch), xác nhận ngày Giáng sinh, chơi thử bằng tay §7.1.

### 7.1 Chơi thử bằng tay (G12)
1. Server: `godot --headless --path game res://scenes/net/server_main.tscn -- --port 9090 --dev-login --dev-mssv 26520001 --db /tmp/g12.db`
   (thêm `--event-now=xmas_2026` để thử Giáng sinh). Hai client: `godot --path game -- --server ws://127.0.0.1:9090`, đăng nhập dev.
2. Vào phòng: toast "Nhận N món mới · xem trong Tủ đồ" và chấm đỏ trên tab menu (đồ Năm 1); toast "+N ĐRL" nếu có tiến độ cũ. Esc → Thẻ SV: thẻ có tên in hoa, MSSV 26520001,
   Khoá 2026; ĐRL, 9 mốc, ô Hôm nay.
3. Chơi một trận bóng rổ với máy: "+2 ĐRL" (thắng hoặc kỷ lục: +3). Chơi tiếp tới khi hết cộng (20/ngày).
4. Ra cổng, quẹt thẻ (E ở bốt gác khi đã có thẻ): "+3 ĐRL", ô điểm danh hôm nay sáng.
5. Tủ đồ: mặc balo UIT, mũ bảo hiểm, đổi thẻ; đóng menu: client kia thấy đồ mới. Di chuột vào người chơi kia: thẻ thu nhỏ, Kết bạn.
6. Với `--event-now=xmas_2026`: cây thông ở Sân cờ và sảnh tòa A, thử thách thứ 3 là thử thách Giáng sinh, xong thì có mũ Noel.
- **Logo trên thẻ SV** dùng `ui_logo_uit_mark_v02` đã có trong repo.
- **Không deploy** trong G12: migration schema 5 cần sao lưu DB trên VPS trước (xem DEPLOYMENT.md).
