> Đã thay thế 15/11/2026 – xem [BASKETBALL.md](../../BASKETBALL.md)

# Thông số vật lý và gameplay

Nguồn và nhãn: xem [BASKETBALL_STARS_ANALYSIS.md](BASKETBALL_STARS_ANALYSIS.md#0-nhãn-độ-tin-cậy). Đơn vị gốc là
pixel logic của game tham chiếu (sân rộng 800 px, y hướng xuống) và giây.

## Quy đổi sang dự án

Dự án dùng viewport 640×360 và lưới 16 px. Chọn hệ số **k = 0,8**:
- sân 800 px → **640 px**, vừa đúng chiều rộng màn hình, không cần cuộn camera;
- sàn y 420 → **336**, còn 24 px dưới sàn cho viền sân;
- vành cao hơn sàn 220 → **176 px = 11 ô**.

Mọi độ dài, vận tốc và gia tốc nhân k; thời gian, xác suất và hệ số không đổi. Cột "Dự án" là giá trị khởi điểm cho
`BasketballRules` / `BasketballPhysics` (xem [GODOT_ARCHITECTURE.md](GODOT_ARCHITECTURE.md)); tinh chỉnh khi playtest,
không coi là bất biến. Nếu art cần kích thước khác (ví dụ bóng nhỏ hơn cho pixel art), đổi trong `.tres`, không đổi mã.

## 1. Thế giới và sân

| Thông số | Gốc | Nhãn | Dự án (×0,8) | Ghi chú |
|---|---|---|---|---|
| Bước logic | 0,025 s (40 Hz) | [XM] | 1/60 s | Các hằng số tính theo giây nên đổi tần số an toàn. |
| Chiều rộng sân | 800 | [XM] | 640 | |
| Mặt sàn y | 420 | [XM] | 336 | |
| Tường bóng | x 0–5 và 795–800 | [XM] | 0–4, 636–640 | Bóng bật lại. |
| Tường cầu thủ | x −40 và 840 | [XM] | −32, 672 | Cầu thủ được đi lố mép màn hình. Đề xuất cho dự án: kẹp ở 8…632 [GT]. |
| Tâm vành cách tường | 55 | [XM] | 44 | |
| Độ cao vành y | 200 (220 trên sàn) | [XM] | 160 (176 trên sàn) | |
| Bán kính vành | 30 | [XM] | 24 | Ba điểm va chạm tròn r 7 → 5,6. |
| Bảng | 12×120, từ y 100 tới 220 | [XM] | 9,6×96, y 80–176 | |
| Cảm biến trên / dưới | rộng 50; y −10…−5 / +15…+20 so với vành | [XM] | rộng 40; −8…−4 / +12…+16 | Phải qua trên rồi dưới. |
| Vạch 3 điểm (điểm giậm nhảy) | ≥500 tính từ tường sau rổ đích (≈445 từ tâm vành) | [XM] [ĐO] | ≥400 (≈356 từ vành) | Vượt giữa sân 80 px. Owner chốt giữ như tham chiếu (2026-11-15). |
| Vùng úp rổ | 100–200 từ tường và tâm thân y ≤ 280; hoặc <100 và y ≤ 300 | [XM] | 80–160 và y ≤ 224; <80 và y ≤ 240 | |
| Vị trí giao bóng sau bàn | cách tường sân nhà 50, y 385 | [XM] | 40, y 308 | |
| Vị trí tung bóng | cầu thủ 400 ± 30; bóng (400, 300) | [XM] | 320 ± 24; bóng (320, 240) | 2v2: người thứ hai 400 ± 200 → 320 ± 160. |

## 2. Cầu thủ

| Thông số | Gốc | Nhãn | Dự án | Ghi chú |
|---|---|---|---|---|
| Thân (va chạm) | 20×70, tâm đứng y 385 | [XM] | 16×56, tâm y 308 | |
| Cảm biến tay | 30×80 | [XM] | 24×64 | |
| Thanh chặn khi nhảy | 10×70 trên tâm | [XM] | 8×56 | |
| Tốc độ chạy | 250 px/s | [XM] (đo ≈238) | 200 | Không gia tốc. |
| Tốc độ chạy khi cầm bóng | 212,5 px/s (85%) | [XM] | 170 | |
| Lái trên không | 100% tốc độ chạy | [XM] | 100% | |
| Hệ số giảm khi thả phím | ×0,95 mỗi bước (40 Hz) + ma sát | [XM] | dừng trong ≤ 2 bước | Giữ cảm giác dừng ngay. |
| Vận tốc nhảy | 600 px/s | [XM] | 480 | |
| Trọng lực cầu thủ | 1350 lý thuyết, ≈1450 đo | [XM] [ĐO] | 1080…1160 | Mục tiêu tinh chỉnh: bay 0,82–0,89 s. |
| Đỉnh nhảy | 125–133 px | [ĐO] [ƯL] | 100–106 | |
| Khoá sau tiếp đất | 0,23 s | [XM] | 0,23 s | |
| Dash: vận tốc | 425 px/s | [XM] | 340 | |
| Dash: thời lượng | 0,37 s | [XM] | 0,37 s | Quãng ≈156 → 125 px. |
| Dash: hồi | 1,0 s sau khi kết thúc | [XM] | 1,0 s | |
| Dash: nhấn đúp | khoảng nhả→nhấn < 460 ms | [XM] | 0,46 s | Thêm phím dash riêng cho bàn phím [GT]. |
| Cướp: tầm | 55 px phía trước | [XM] | 44 | Đối thủ phải đứng đất. |
| Cướp: đòn trúng | sau 0,27 s; animation 0,43 s | [XM] | như gốc | |
| Cướp: ma sát trượt | 0,08 | [XM] | trượt theo đà | |
| Choáng khi bị cướp | 1,10 s | [XM] | 1,10 s | |
| Đứng chặn: vào thế | 0,10 s; thoát 0,17 s | [XM] | như gốc | |
| Giả ném: lên / xuống | 0,13 s / 0,13 s | [XM] | như gốc | |
| Ném đứng: nhả bóng | 0,13 s sau khi nhấn | [XM] | như gốc | |
| Điểm nhả bóng | lùi 35 (ném đứng 20), cao 50 trên tâm | [XM] | 28 (16), 40 | |
| Tỉ lệ úp thành công | người 0,9; máy 0,4–0,9 | [XM] | 0,9 / theo bậc | |
| Đứng yên cầm bóng → dắt bóng | sau 3–4 s | [XM] | như gốc | Chỉ trình diễn. |

## 3. Bóng

| Thông số | Gốc | Nhãn | Dự án | Ghi chú |
|---|---|---|---|---|
| Bán kính | 18 | [XM] | 14,4 | Có thể 8–10 cho pixel art. |
| Trọng lực bóng | 900 px/s² (450 × 2) | [XM] | 720 | |
| Nảy sàn | vy đặt cứng −400 | [XM] | −320 | Nảy đều ≈89 → 71 px. |
| Tung đầu trận | vy −500 | [XM] | −400 | Đỉnh sau 0,56 s. |
| Độ nảy vật liệu: bóng / vành / bảng / sàn | 0,6 / 0,35 / 0,5 / 0,4 | [XM] | dùng làm hệ số hồi phục | Engine khác nên kết quả va vành khác [GT]. |
| Độ cao đỉnh trên vành theo khoảng cách n | ≤150: 70; ≤250: 100; ≤350: 0,3n+40; ≤540: 150; >540: 130; ±10% ngẫu nhiên; tối đa 185 | [XM] | ×0,8 cả n và độ cao | |
| Ném dư | ×1,035 vận tốc ngang | [XM] | ×1,035 | |
| Ngưỡng trượt rõ | \|D\| > 0,08 → nhắm lệch 30 px | [XM] | 24 px | |
| Bóng văng khi bị cướp | vx = 400 + 200·d/55, vy −100 | [XM] | vx 320–480, vy −80 | |
| Bóng rơi khỏi tay (ăn mừng) | vx 150·hướng, vy −100 | [XM] | 120, −80 | |
| Úp hỏng | đặt bóng ở vành, v (−550·hướng, 400) | [XM] | (−440, 320) | |

## 4. Độ chính xác ném (hệ số sai số D)

| Thành phần | Giá trị | Nhãn |
|---|---|---|
| Nền | 0,01 | [XM] |
| Độ cao nhả (y bóng lúc nhả) | y < 235: 0; y ≥ 295: 0,1; giữa: tuyến tính | [XM] |
| Tương đương trên cầu thủ | đã lên ≥100 px: 0; lên ≤40 px: 0,1 | [ƯL] |
| Cửa sổ "nhả chuẩn" theo thời gian | 0,22–0,67 s sau khi giậm (đỉnh 0,44 s) | [ƯL] |
| Khoảng cách n | ≤100: 0; ≤200: 0,01; ≤300: 0,02; ≤400: 0,03; ≤490: 0,04; ≤540: 0,01 (điểm ngọt 3 điểm); >540: 0,07 | [XM] |
| Đang chạy | 0,1 · \|vx\| / 212,5 | [XM] |
| Độ chính xác nhân vật | người 0,01; máy 0,14 → 0,01 | [XM] |
| Ném chuẩn | \|D\| ≤ 0,02 | [XM] |

Xác suất ném chuẩn và trượt rõ theo tình huống (người chơi, đứng yên khi giậm): xem
[MECHANICS_SPEC.md §3.4](MECHANICS_SPEC.md#34-xác-suất-theo-tình-huống).

## 5. Siêu kỹ năng

| Thông số | Gốc | Nhãn | Dự án |
|---|---|---|---|
| Hồi năng lượng người chơi | 18 s | [XM] | 18 s |
| Hồi năng lượng máy | 48 / 48 / 35 / 35 / 28 / 28 / 28 / 28 s (bậc 1–8) | [XM] | như gốc |
| Một siêu kỹ năng trên sân cùng lúc | có | [XM] | có |
| Đồng hồ trận khi đang dùng | dừng | [XM] | dừng |
| Úp rổ siêu tốc: tốc độ bay | 700 × 1,333 ≈ 933 px/s, tối thiểu 0,3 s | [XM] | 747 px/s |
| Khiên: thời lượng / kích thước | 3 s / 70×10 | [XM] | 3 s / 56×8 |
| Chuyền bổng: dịch chuyển | 0,4 s biến mất + 0,4 s hiện ra | [XM] | như gốc |
| Phản công nhanh: tốc độ, điểm đến | 600 × 1,333 ≈ 800 px/s; x 150 hoặc 650 | [XM] | 640 px/s; x 120 / 520 |

## 6. Trận đấu

| Thông số | Gốc | Nhãn | Dự án |
|---|---|---|---|
| Thời gian trận | 120 s | [XM] | 120 s (data) |
| Hiệp phụ | 15 s, lặp | [XM] | 15 s |
| Đếm ngược mở màn | 3 nhịp/s, 4 nhịp | [XM] | 1,33 s |
| Chuyển cảnh sau bàn thắng | 0,5 s (luyện tập 0,25 s) | [XM] | 0,5 s |
| Ăn mừng + giao bóng lại | ≈1,5–2 s đồng hồ dừng | [ƯL] | 1,5 s |
| Trễ trước màn kết quả | 1,5 s | [XM] | 1,5 s |
| Điểm thường / 3 điểm / úp | 2 / 3 / 2 | [XM] | 2 / 3 / 2 |
| Đích điểm | không có | [XM] | tuỳ chọn `target_score` (Figma cũ: 11), mặc định tắt (owner chốt 2026-11-15) |

## 7. AI

Bảng 8 bậc: [BASKETBALL_STARS_ANALYSIS.md §7.2](BASKETBALL_STARS_ANALYSIS.md#72-độ-khó-bảng-kỹ-năng). Hằng số chung **[XM]**:

| Hằng số | Gốc | Dự án | Ý nghĩa |
|---|---|---|---|
| Khoảng kèm người | 60 (50 khi đối thủ bay) | 48 (40) | Đứng trước đối thủ, về phía rổ nhà. |
| Vùng tấn công | 120–350 từ tường đích | 96–280 | Ăn bật bảng trong vùng này thì ném lại ngay. |
| Vùng dash | 300–700 | 240–560 | AI chỉ dash qua người trong vùng này. |
| Điểm ném 3 của AI | x 510 từ tường đích | 408 | Chỉ khi đang ở sân nhà, xác suất 0,2 (đồng đội 0,08). |
| Điểm chặn chờ (cầu thủ 1 / 2) | 280 / 400 từ tường | 224 / 320 | Dâng ép toàn sân sau 5 s đứng chờ. |
| Điểm phòng thủ người không kèm bóng | 250 | 200 | 2v2. |
| Trễ nhảy tranh bóng lý tưởng | 0,5 s | 0,5 s | ± `jumpBall`. |
| Trễ ném lý tưởng sau giậm | `attack` + U(0; 0,41) s | như gốc | Đỉnh nhảy ở 0,44 s. |
| Khoảng cách phản ứng | cướp 80; né cướp 80/140; nhảy chặn 180; theo giả ném 90; chặn dash 40–180 | ×0,8 | |
