# Uiters – ĐRL, Năm học, Thẻ SV, Tủ đồ

> Thiết kế ĐRL, năm học, thẻ SV, tủ đồ và sự kiện theo mùa (bước **G12**, xong và merge ở PR #103, 28/11/2026).
> Quyết định kiến trúc: PD-075, PD-076, PD-077 (Accepted 28/11). Những gì chốt thêm khi làm: §7.
> Figma: file `x5P1rmDvcDGn8Jp3A7Yxiz`, màn **25 Thẻ SV** (`195:4218`), **26 Tủ đồ** (`195:4306`), **27 Thẻ thu nhỏ**
> (`208:4223`), **28 Nhận vật phẩm · Lên năm** (`207:4220`), **29 Tốt nghiệp** (`209:4224`).
> Ảnh chụp repo trước G12 (§0), lộ trình G12 (§4) và prompt từng bước (§5) đã bỏ vì đã làm xong; bản cũ:
> [PROGRESSION.md @ 50a2307](https://github.com/elnino282/uiters_simulator/blob/50a2307/docs/PROGRESSION.md).

---

## 1. Quyết định đã chốt

| # | Hạng mục | Quyết định |
|---|---|---|
| 1 | Vòng lặp | 3 tầng: phiên chơi (minigame, gặp bạn) · ngày/tuần (thử thách, điểm danh) · dài hạn (năm học, sưu tầm, danh hiệu) |
| 2 | Tiền tệ | **Chỉ ĐRL**. Xu, căng tin, đồ ăn uống: **để sau** |
| 3 | Bản chất ĐRL | Chỉ tăng, không bao giờ giảm. Server tính và cộng, client chỉ hiển thị |
| 4 | Năm học | **Mỗi năm 200 ĐRL**: Năm 2 = 200, Năm 3 = 400, Năm 4 = 600, Tốt nghiệp = 800 |
| 5 | Nhịp | Chơi đủ trần mỗi ngày: Năm 2 sớm nhất ngày 3, tốt nghiệp sau khoảng 12–13 ngày (§2.2). Mục tiêu hiển thị 40 ĐRL/ngày, phần vượt vẫn tính |
| 6 | Phần thưởng | **Chỉ trang trí** (cosmetic), không tăng sức mạnh. BXH và Elo không bị ảnh hưởng |
| 7 | Mốc thưởng | Theo bảng §2.3, phản ánh đời sinh viên UIT thật |
| 8 | Hiển thị năm | **Huy hiệu số trước tên** trên đầu nhân vật (số 1–4, tốt nghiệp = mũ cử nhân); di chuột/nhấn vào người khác thì hiện **thẻ SV thu nhỏ** |
| 9 | Dây thẻ | Màu dây hiện xanh navy, có thể khác theo khoa. **Không dùng màu dây để báo năm** |
| 10 | Điểm danh | Lần quẹt thẻ ở cổng đầu tiên trong ngày = điểm danh (server chỉ tính khi người chơi đứng gần cổng). Đủ 5 dấu thì thưởng, không gắn với tuần (§2.6) |
| 11 | Sự kiện theo mùa | Có; viết bằng dữ liệu; **Giáng sinh làm trước** |
| 12 | Thẻ SV | **Giống thẻ thật UIT** (mẫu thẻ mới). MSSV **lấy thật từ tên gmail** `@gm.uit.edu.vn`; người ngoài UIT được cấp MSSV ngẫu nhiên; Khoá suy ra từ MSSV (§2.8) |
| 13 | Menu | **Thẻ SV** và **Tủ đồ** là hai tab riêng của menu (07/12/2026, thay hai tab con) |
| 14 | Tủ đồ | Hiện cả đồ **chưa mở khóa** (xám + ổ khóa + điều kiện). Nhấn là mặc ngay; đóng menu thì lưu |
| 15 | Ngoại hình | Tạo nhân vật thì đổi được nhiều kiểu; sau đó đổi được kính, tóc và màu tóc trong Tủ đồ (PD-078), **không đổi màu da** |
| 16 | Thẻ thực tập | Năm 4 mở; người chơi **tự chọn đeo thẻ SV hay thẻ thực tập** |

---

## 2. Thiết kế

### 2.1 Luật ĐRL
- Mỗi lần cộng là một **sự kiện** ghi trên server: nguồn, mã tham chiếu, số điểm, ngày (giờ VN), thời điểm.
- **Chống cộng trùng:** mỗi sự kiện có khóa `(player_id, source, ref)` duy nhất (ví dụ nguồn `daily`, ref `<số ngày>:daily_piano_play`; nguồn `explore`, ref `loc_toa_a_lobby`). Ngày là số ngày giờ VN (`DailyRules.day_of`).
- **Trần theo ngày** (giờ VN, đổi lúc 00:00):
  - Minigame: tối đa 20 ĐRL/ngày.
  - Lớp học: tối đa 2 buổi/ngày được cộng.
  - Thử thách ngày, điểm danh, khám phá, nhiệm vụ đầu, thẻ điểm danh: không tính vào trần (đã tự giới hạn).
  - Không có trần tổng theo ngày: `DrlRules.DAY_TARGET` (40) chỉ là mục tiêu hiện cho người chơi ("32 / 40 ĐRL"), không lớn hơn mức tối đa
    của ngày thường (`DrlRules.ordinary_day_max()`, `drl_test` kiểm).
- **Chơi cùng bạn +20%** (làm tròn lên): lượt minigame/trận online có ít nhất 1 người trong danh sách bạn bè cùng chơi, hoặc có bạn gửi phiếu hay gợi ý cho mình trong lượt Ghế nóng.
- Chỉ cộng khi **đang online trong một phòng**, giống thử thách ngày.
- **Thông báo luôn có lý do:** "+3 ĐRL · điểm danh"; nhiều nguồn cùng lúc thì liệt kê ("+18 ĐRL · điểm danh, đủ 5 dấu"). Server gửi mã
  nguồn (`reasons`), tên hiển thị là `DrlRules.NAMES`. Lần đầu tài khoản có ĐRL thì viết đủ "điểm rèn luyện (ĐRL)".
- **Bảng "Cách nhận điểm rèn luyện"** (`DrlTable`): bấm ô "Hôm nay" ở tab Thẻ SV để xem mỗi việc được bao nhiêu và hôm nay còn bao nhiêu.
  Mọi con số đọc từ `DrlRules`.
- ĐRL tổng = tổng các sự kiện. Năm học = `min(4, 1 + floor(ĐRL / 200))`, tốt nghiệp khi ĐRL ≥ 800.

### 2.2 Nguồn ĐRL

| Nguồn | ĐRL | Giới hạn |
|---|---|---|
| Xong nhiệm vụ "Trở thành Uiter" | +30 | Một lần |
| Tem địa điểm (lần đầu tới một trong 10 nơi của `data/exploration/places.tres`) | +3 mỗi nơi (tối đa 30) | Một lần mỗi nơi |
| Bí mật UIT (điểm ẩn) — **chưa có**: luật có nguồn `secret` nhưng chưa có điểm ẩn nào và chưa nối (§7) | +10 mỗi cái | Một lần mỗi cái |
| Một lượt/trận minigame đã lưu lên server (Ném bóng Arcade, Piano, bóng rổ, bóng đá, cầu lông) | +2; +1 nếu đạt kỷ lục cá nhân hoặc thắng | Trần 20/ngày |
| Mỗi thử thách ngày | +5 (chủ dự án chỉnh được từ 1 đến 10 cho từng thử thách trên trang quản trị, PD-125); đủ 3 thì thêm +5 | Theo thử thách |
| UITERS BILLIONAIRE | Nhận điểm ở bậc 5–9, 10–14 hoặc 15 được lần lượt +3, +5 hoặc +8 ĐRL. Thủ khoa tuần +10 một lần/tuần | 2 lượt có thưởng/ngày |
| Điểm danh | +3/ngày | Một lần/ngày |
| Đủ 5 dấu điểm danh (§2.6) | +15 | Một lần mỗi thẻ 5 dấu |
| Quay lại sau ≥ 3 ngày vắng | +5 | Một lần mỗi lần quay lại |
| Chơi cùng bạn | +20% của sự kiện đó | |

Nhịp theo số hiện tại (`DrlRules`), khi chơi đủ mọi trần:
- **Ngày đầu tối đa 119 ĐRL**: nhiệm vụ 30 + 10 nơi 30 + minigame 20 + 3 thử thách 20 + 2 lượt thắng Ghế nóng 16 + điểm danh 3
  (123 nếu cả 2 lượt được bạn trợ giúp). Thủ khoa và thưởng quay lại không thể có trong ngày đầu.
- **Các ngày sau tối đa khoảng 59 ĐRL** (63 nếu học cùng bạn), cộng +15 vào ngày đủ 5 dấu điểm danh.
  59 = điểm danh 3 + 3 thử thách 20 + minigame 20 + 2 lượt Ghế nóng 16; không chơi Ghế nóng thì tối đa 43.
- **Mục tiêu 40** vừa với một buổi chơi: điểm danh 3 + 3 thử thách 20 + ít nhất ba lượt minigame để xong chúng 6–9 là 29–32,
  thêm 3–6 lượt minigame (hoặc một lượt Ghế nóng +8 và tối đa hai lượt minigame) thì đủ. Số phút thật chưa đo, chờ playtest.
- Vì vậy **Năm 2 sớm nhất vào ngày 3** và **tốt nghiệp sau khoảng 12–13 ngày**; người chơi 15–20 phút/ngày sẽ chậm hơn.
- Các số này là tạm, chốt sau playtest (giống ngưỡng thử thách ngày); có chỉnh để lên Năm 2 nhanh hơn hay không là câu
  hỏi mở ([GDD.md](GDD.md) §8).

### 2.3 Mốc thưởng

| ĐRL | Mốc | Phần thưởng |
|---|---|---|
| 0 | **Năm 1** | Áo khoa, balo UIT (đỏ và vàng), mũ bảo hiểm, khung chân dung. Thẻ SV + dây, polo UIT và mũ tân SV đến từ nhiệm vụ "Trở thành Uiter", không từ mốc này |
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
- Danh hiệu là vật phẩm sở hữu: "Qua môn", "Sinh viên 5 tốt", "Đạt chuẩn đầu ra ngoại ngữ" (ĐRL); "Chăm chỉ" (thử thách ngày: xong đủ 3 thử thách của một ngày là giữ luôn); "Thủ khoa Ghế nóng" (Lớp học, theo tuần).
- Người chơi **chọn 1 danh hiệu** trong Tủ đồ (slot Danh hiệu) hoặc chọn **"Tự động"** (mặc định).
- **"Tự động"** = luật hiện tại: Thủ khoa > Chăm chỉ > danh hiệu ĐRL cao nhất (chủ dự án duyệt 28/11).
- Danh hiệu theo tuần ("Thủ khoa") hết hạn thì tự rơi về lựa chọn kế tiếp.

### 2.5 Bảng tên và thẻ thu nhỏ
- Trên đầu: `[huy hiệu năm] Tên`. Danh hiệu không hiện trên đầu; xem ở Thẻ SV, thẻ thu nhỏ và Tủ đồ.
  - Huy hiệu là ô pixel 9×9 trong game, nền `nhấn/highlight`, viền mực, số 1–4. Tốt nghiệp: icon mũ cử nhân.
  - Phân biệt bằng **số/hình**, không chỉ bằng màu.
- Di chuột (PC) hoặc nhấn (cảm ứng) vào người chơi khác → **thẻ SV thu nhỏ**: chân dung, tên, ngành, năm, danh hiệu, ĐRL. Có nút "Kết bạn" nếu chưa là bạn. Figma 27 (`208:4223`).

### 2.6 Điểm danh
- Ghi bằng sự kiện ĐRL `checkin:<ngày>` khi quẹt thẻ ở `GateCheckpoint` lần đầu trong ngày (đang online trong phòng). Có thẻ thì
  tới gần cổng là tự quẹt, cổng mở, bảo vệ chào tên; không phải bấm E (PX-46). Cổng đang mở sẵn (vào bằng giấy báo, hoặc để tab
  qua ngày) thì tới gần vẫn tính điểm danh, bảo vệ không chào lại.
- **Thẻ 5 dấu, không gắn với tuần:** mỗi ngày điểm danh thêm một dấu; đủ 5 dấu thì +15 (`checkin_week:card:<số thứ tự>`; mã nguồn giữ
  tên cũ) và lần điểm danh sau bắt đầu thẻ mới. Dấu không hết hạn, nghỉ bao lâu cũng còn.
- Số dấu suy ra từ sổ `drl_events`, không có cột riêng: số lần điểm danh từ `DrlRules.CARDS_SINCE` trừ 5 × số thẻ đã đủ.
  `CARDS_SINCE` là thứ Hai của tuần đổi luật (21/12/2026): dấu của tuần đó được giữ, thưởng tuần đã nhận tính là một thẻ đủ, các
  tuần trước không trả lại lần nữa.
- Lần đầu vào phòng trong ngày, người đã có thẻ thấy một thẻ nhỏ 6 giây: trò chơi lần trước, số thử thách hôm nay, sự kiện đang
  có; **Chơi tiếp** đưa về trò đó. Thẻ không nói đã vắng bao lâu và bỏ qua thì không mất gì.
- Hiển thị ở tab Thẻ SV, ô "Hôm nay": 5 ô dấu, ô đã có thì ✓, "4/5 dấu · +15 ĐRL". Ngày vừa đủ thẻ vẫn hiện 5/5.
- Lỡ ngày không bị phạt, không có chuỗi liên tục.

### 2.7 Sự kiện theo mùa
- File dữ liệu `data/events/events.tres` (`SeasonalEvent`): `event_id`, tên, ngày đầu/cuối (giờ VN), có lặp lại mỗi năm không (`yearly`), thử thách sự kiện, vật phẩm giới hạn, hệ số ĐRL và các minigame được nhân. Trang trí (cây thông, đèn) là node đặt sẵn trong scene campus và nội thất Tòa A, chỉ hiện trong thời gian sự kiện; dữ liệu sự kiện không chứa trang trí.
- Trong thời gian sự kiện: 1 thử thách sự kiện **thay** 1 trong 3 thử thách ngày; món giới hạn nhận được thì có thông báo "Nhận: <tên món>" và **giữ vĩnh viễn**.
- **Ai lỡ thì năm sau có lại:** sự kiện `yearly` tự chạy lại đúng ngày đó mỗi năm; chi tiết món giới hạn trong Tủ đồ ghi "Quay lại mỗi
  tháng 12" (tháng lấy từ ngày đầu của sự kiện). Không đếm ngược.
- **Giáng sinh** (`xmas_2026`, 15/12–31/12 mỗi năm, từ 2026, trong `events.tres`): thử thách "vào 10 quả trong một lượt Ném bóng", mũ Noel; cây thông + đèn ở Sân cờ và sảnh tòa A; ×1,5 ĐRL chỉ cho Ném bóng và vẫn nằm trong trần minigame 20/ngày.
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
| MSSV dưới ảnh (`19520324`) | Email `@gm.uit.edu.vn`: **phần trước `@`**, nếu đúng 8 chữ số (`^\d{8}$`); không khớp thì để trống và Khoá theo năm tạo tài khoản. Tài khoản Google khác: **`YY99xxxx`** (hai số cuối của năm, `99`, bốn số ngẫu nhiên), cấp ở lần đăng nhập đầu rồi giữ nguyên |
| Dải xanh chân thẻ "http://www.uit.edu.vn" | Giữ |
| Hoa văn chìm | Vòng tròn mờ đơn giản |

- **Thẻ thật không có năm học/danh hiệu**: các thông tin game nằm ở dải **"Hồ sơ Uiter"** dưới thẻ (huy hiệu năm, danh hiệu + nút Đổi, các huy hiệu 1·2·3·4·TN).
- **Màn đăng nhập** đang là thẻ SV của Đậu Đậu (ảnh và tên) → dùng **chung một scene thẻ** (`StudentCard`) cho đăng nhập, tab Thẻ SV, thẻ thu nhỏ.
- **Thẻ thực tập (Năm 4):** cùng bố cục; dải đầu đổi thành tên công ty giả lập, tiêu đề "THẺ THỰC TẬP SINH".
- **Thẻ trên dây (sprite):** vài pixel: nền trắng, vạch xanh trên, chấm ảnh.
- MSSV là dữ liệu tài khoản: server lấy từ ID token lúc đăng nhập, lưu cột `players.mssv`. **Chỉ chủ thẻ thấy MSSV của mình**; server không gửi MSSV cho người khác (chủ dự án chốt 08/12/2026).
- Người ngoài UIT chọn ngành ở ô **Ngành** như mọi người khi tạo nhân vật; "Cùng khóa" không tính họ.

### 2.9 Tủ đồ
Hai cột (số đo: [art/UI_STYLE.md](art/UI_STYLE.md), "Trang Tủ đồ"):
- **Trái – Sân khấu:** nhân vật ×5, xoay 4 hướng, bảng tên giống trong thế giới, nút Đi học / Thể thao.
- **Phải – Kho đồ:** 10 mục (Mũ, Áo, Quần, Balo, Cầm tay, Thẻ, Danh hiệu, Kính, Tóc, Màu tóc), mỗi mục hiện món đang mặc; bộ đếm "đã có x/y", lưới 6 cột, ô chi tiết (tên, nguồn, câu mô tả vui, Mặc/Cởi).

| Slot | Luật |
|---|---|
| Mũ | Mũ tân SV, mũ bảo hiểm, mũ cử nhân, mũ Noel…; bỏ trống được |
| Áo | Luôn có 1 áo. **Áo cử nhân là đồ cả bộ**, che áo + quần |
| Quần | Luôn có |
| Balo | Đăng nhập lại giữ nguyên balo đã chọn hoặc để trống nếu chưa đeo hay đã tháo. Nhận áo UIT không tự đeo balo. |
| Cầm tay | 1 món mỗi lúc: ổ cắm, khóa luận, bằng… (lớp paperdoll mới) |
| Thẻ | Dây luôn đeo; chọn thẻ SV hoặc thẻ thực tập |
| Danh hiệu | 1 danh hiệu hoặc "Tự động" |
| Kính | Bỏ trống được |
| Tóc, Màu tóc | Luôn có 1 kiểu và 1 màu |

| Trạng thái ô | Hiển thị |
|---|---|
| Đang mặc | Viền đậm + ✓ |
| Mới nhận | Chấm đỏ trên ô và trên tab menu, mất khi đã xem |
| Chưa mở khóa | Bóng xám + ổ khóa + điều kiện ("Năm 3", "Tốt nghiệp", "Sự kiện") |
| Đồ sự kiện | Nhãn "Giới hạn" |

- Trong hộp quà, **Mặc ngay** chỉ áp dụng cho các món hiển thị (tối đa 4 món). Các món còn lại vẫn vào Tủ đồ.
- Phím: Q/E đổi mục, mũi tên chọn ô, Enter mặc/cởi. Cảm ứng: chạm.
- Màu da: **không đổi** sau khi tạo nhân vật.
- Lưu bộ đồ phối sẵn: **để sau**.

### 2.10 Dữ liệu và server
- Bước G12 thêm vào DB (schema 5; schema hiện tại xem `AccountStore.SCHEMA_VERSION`):
  - `drl_events(id, player_id, source, ref, amount, day, created_at)`, `UNIQUE(player_id, source, ref)`, index `(player_id, day)`.
  - `players.mssv TEXT DEFAULT ''`, `players.drl_total INTEGER DEFAULT 0` (cache, tính lại được từ `drl_events`).
- Vật phẩm sở hữu và đang mặc: tiếp tục trong `progress_json` / `avatar_json` (cơ chế G5); server **tự trao** vật phẩm khi ĐRL vượt mốc (kiểm khi đăng nhập và sau mỗi lần cộng).
- Danh hiệu đang chọn: trong `avatar_json` (`title: "auto" | id`).
- Bảng mốc: file dữ liệu `data/progression/drl_milestones.tres` (ĐRL → danh sách item/danh hiệu), để chỉnh không cần sửa code.
- Server gửi cho client: `{drl, year, next_milestone, today_drl, today_cap, gained, reasons, card_stamps, awards, …}` (đủ khóa: `ServerDrl.state`); client hiện toast "+N ĐRL · lý do" và hộp nhận vật phẩm khi qua mốc.

---

### 2.11 Sao đấu với máy

Mỗi môn đối kháng, mỗi mức có ba sao, mỗi sao lấy riêng và giữ mãi (`StarRules`). Tổng 5 × 3 × 3 = 45 sao. Sao không đổi ra ĐRL
hay đồ. Trong phòng, server tính sao từ các trận đã lưu; ngoài phòng là sao của máy này.

| Môn | Sao 1 | Sao 2 | Sao 3 |
|---|---|---|---|
| Bóng rổ | Thắng | Thắng, ném vào từ 50% | Thắng, có một cú chặn |
| Bóng đá | Thắng | Thắng hơn 2 bàn trở lên | Thắng, có một cú vô-lê hoặc móc bóng |
| Cầu lông | Thắng | Thắng hơn 3 điểm trở lên | Thắng, có 3 cú đập Hoàn hảo |
| Bida | Thắng | Thắng, không phạm lỗi | Thắng, ăn liền 3 bi |
| Bóng bàn | Thắng | Thắng hơn 4 điểm trở lên | Thắng, có một loạt 6 chạm |

## 3. Art
Các món dưới đây đã vẽ bằng code trong G12 (`make_paperdoll.py` và các script trong `game/art_source/`), kèm icon 24×24 cho lưới Tủ đồ; trạng thái trong manifest và ghi chú màu ở §7. Paperdoll sau đó lên v03 (PR #105, PD-078…080).

| Nhóm | Món |
|---|---|
| Năm 1 | Áo khoa, balo UIT, mũ bảo hiểm, khung chân dung |
| Áo | Áo CLB, áo thanh niên Đoàn, áo mưa, áo Mùa hè xanh, áo Xuân yêu thương, áo cử nhân (cả bộ) |
| Mũ | Mũ cử nhân, mũ Noel |
| Cầm tay (lớp mới) | Ổ cắm điện, quyển khóa luận, bằng tốt nghiệp |
| Thẻ | Thẻ thực tập (trên dây + thẻ lớn) |
| UI | Huy hiệu năm 1–4 + mũ cử nhân (9×9), ổ khóa, ✓, chấm mới (7×7) |
| Sự kiện | Cây thông, đèn, mũ Noel |

---

## 6. Còn mở [MỞ]
1. **Luật danh hiệu "Tự động"**: Thủ khoa > Chăm chỉ > danh hiệu ĐRL cao nhất, người chơi có thể chọn cố định một danh hiệu — **chủ dự án duyệt 28/11**.
2. **Ngày sự kiện Giáng sinh**: dữ liệu đang đặt 15–31/12, lặp lại mỗi năm từ 2026; chủ dự án xác nhận.
3. **Số liệu ĐRL** (§2.2): chốt sau playtest; nhịp hiện tại là Năm 2 sớm nhất ngày 3.
4. **Đồ Năm 1** (áo khoa, balo UIT, mũ bảo hiểm, khung chân dung): **chủ dự án cung cấp ảnh thật** để vẽ theo (28/11). Balo UIT (navy, viền đỏ hoặc vàng) và mũ bảo hiểm UIT: đã có ảnh quảng bá của UIT (28/11, `game/references/uit_gear/`), art vẽ bằng code chờ duyệt. Áo khoa và khung chân dung: vẽ theo mẫu chung, chờ ảnh.
5. **Thẻ thực tập**: tên công ty **giả lập** (chốt 28/11).
6. **Khoá khi không có MSSV**: theo năm tạo tài khoản (chốt 28/11).
7. Để sau: Xu + căng tin + đồ ăn uống, lưu bộ đồ phối sẵn, thử thách tuần cả phòng, giờ vàng, rủ bạn, thời tiết (áo mưa có tác dụng).

---

## 7. Ghi chú triển khai (chốt khi duyệt plan, 28/11)
- **Figma:** Claude vẽ 3 màn còn thiếu (thẻ thu nhỏ, hộp Nhận vật phẩm / Lên năm, thông báo Tốt nghiệp) trong file Figma, chủ dự án duyệt.
- **Art:** vẽ hết bằng code (`make_paperdoll.py` và các script trong `game/art_source/`), trạng thái `review`. Balo UIT: thân luôn navy,
  viền đổi màu (đỏ, vàng; thêm màu viền là thêm một dòng `BAG_TRIMS`). Áo thanh niên Đoàn vẽ lại theo ảnh thật chủ dự án gửi
  (28/11, `game/references/uit_gear/youth_union_shirt_reference.png`): xanh dương đậm, cổ sơ mi, nẹp nút, hai túi nắp, huy hiệu
  đỏ ngực trái. Màu áo Mùa hè xanh, Xuân yêu thương, áo CLB, áo khoa vẫn là phỏng đoán. Chủ dự án thấy art ổn (28/11); nhân vật
  và vật phẩm sẽ được refactor ở một bước sau.
- **Chơi cùng bạn (+20%)**: chỉ tính khi có người thật khác **cùng chơi**: trận đối kháng online (đối thủ hoặc đồng đội là bạn) và
  lượt Ghế nóng có bạn tham gia trợ giúp. Lượt chơi một mình (Ném bóng, Piano, đấu với máy) không có người cùng chơi nên không có thưởng này.
- **Bí mật UIT**: game chưa có điểm ẩn nào; nguồn `secret` có trong luật nhưng chưa nối. Tem địa điểm là 10 nơi của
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
2. Vào phòng: toast "Nhận N món mới · xem trong Tủ đồ" và chấm đỏ trên tab menu (đồ Năm 1); toast "+N điểm rèn luyện (ĐRL) · …" nếu có tiến độ cũ. Esc → Thẻ SV: thẻ có tên in hoa, MSSV 26520001,
   Khoá 2026; ĐRL, 9 mốc, ô Hôm nay. Bấm ô Hôm nay: bảng cách nhận ĐRL, "Quay lại" về thẻ.
3. Chơi một trận bóng rổ với máy: "+2 ĐRL · minigame" (thắng hoặc kỷ lục: +3). Chơi tiếp tới khi hết cộng (20/ngày).
4. Ra cổng, tới gần bốt gác khi đã có thẻ (tự quẹt): "+3 ĐRL · điểm danh", thêm một dấu ✓ trên thẻ điểm danh.
5. Để trống ô Balo, nhận áo UIT ở tòa A rồi đăng xuất và đăng nhập lại. Balo UIT vẫn có trong Tủ đồ, nhân vật không đeo balo.
   Đeo balo, đóng Tủ đồ rồi đăng nhập lại để kiểm tra đúng màu đã chọn. Tháo balo và lặp lại để kiểm tra ô trống.
   Thử thêm mũ bảo hiểm và đổi thẻ. Sau khi đóng menu, người chơi kia thấy đồ mới. Di chuột vào người chơi kia để xem thẻ thu nhỏ và nút Kết bạn.
6. Với `--event-now=xmas_2026`: cây thông ở Sân cờ và sảnh tòa A, thử thách thứ 3 là thử thách Giáng sinh, xong thì có mũ Noel. Chi tiết mũ Noel trong Tủ đồ ghi "Quay lại mỗi tháng 12".
- **Logo trên thẻ SV** dùng `ui_logo_uit_mark_v02` đã có trong repo.
- **Game đang chạy thật** trên VPS. Deploy một bản có đổi schema (như migration 4 → 5 của G12) phải sao lưu DB trên VPS trước (xem [DEPLOYMENT.md](DEPLOYMENT.md)).
