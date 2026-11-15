> Đã thay thế 15/11/2026 – xem [BASKETBALL.md](../../BASKETBALL.md)

# Rà soát Figma "Uiters Online – Wireframe UI"

File: `x5P1rmDvcDGn8Jp3A7Yxiz`, trang "Page 1". Rà soát ngày 2026-11-15 sau khi phân tích cơ chế
([BASKETBALL_STARS_ANALYSIS.md](BASKETBALL_STARS_ANALYSIS.md)). Đã đọc: `Thành phần`, `Kiểu chữ`, frame
`Uiters Online – UI v2` (màn 01–10) và section `Đối kháng bóng rổ (11–19)`.

## Đã làm trong Figma

- **Không sửa frame cũ** (01–19 giữ nguyên; đã kiểm section 11–19 vẫn 9 frame, 27 phần tử).
- Thêm section **"Đối kháng bóng rổ – đề xuất v3 (sau phân tích, góc ngang)"** ngay dưới section 11–19, cùng khổ
  4320 px, cùng kiểu tiêu đề (Be Vietnam Pro) và khung gỗ, phím `Phím`, nút `Nút/Chính` có sẵn (nhân bản từ màn cũ):

| Frame v3 | Thay đổi so với bản cũ |
|---|---|
| 12v3 · Chọn kiểu đấu | Thẻ "Bạn bè 1v1" → **2 người cùng máy** (Offline). Thẻ online đổi thành "Online trong phòng · Giai đoạn sau", làm mờ. |
| 13v3 · Đấu NPC: độ khó + luật | Mô tả Dễ/Vừa/Khó theo bậc AI 1–2 / 3–4 / 5–6. Luật: 2:00 đồng hồ dừng sau mỗi bàn, hoà → hiệp phụ 15 s, giậm nhảy từ sân nhà = 3 điểm, không phạm lỗi, siêu kỹ năng giai đoạn sau. |
| 15v3 · Cách chơi (PC, góc ngang) | A D (nhấn đúp = lướt), giữ J nhảy / thả ném, S giả ném, L nhảy/chặn, K cướp, Shift lướt (hồi 1 s), úp rổ tự động (J), U siêu kỹ năng (sau). Tab Android làm mờ. |
| 16v3 · HUD thi đấu (PC, góc ngang) | Vẽ lại sân **góc ngang**: rổ ở hai mép, khán đài, sàn, mốc 3 điểm của mỗi đội, vạch giữa. Bảng điểm có đồng hồ 1:24. Vòng canh thời điểm quanh người ném + chú thích vùng xanh 0,22–0,67 s. Ô siêu kỹ năng khoá. Thanh hồi lướt dưới chân. Bỏ ping online. Chú thích phím chuyển lên trái trên. |
| 19v3 · Kết quả trận (đấu NPC) | Tỉ số theo đồng hồ (14–10). Khung Elo → **thành tích** ở chế độ/độ khó này và "Trận gần đây"; Elo + BXH chỉ khi có online. |
| 20 · Ghi chú rà soát 01–19 | Tóm tắt các điểm dưới đây ngay trong file. |

## Quyết định của owner (2026-11-15)

1. Trận Đối kháng dùng **góc nhìn ngang** như game tham chiếu. Thiết kế top-down ở 15/16/17 cũ không dùng cho trận.
2. **Siêu kỹ năng có**, làm ở giai đoạn sau (G8 trong [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md)); HUD chừa ô.
3. Phạm vi: offline trước (1v1, 2v2 với NPC, 2 người cùng máy), chừa chỗ online.
4. Luật mặc định: **2:00, đồng hồ dừng sau mỗi bàn, hoà thì hiệp phụ 15 s** (lặp tới khi có đội thắng). "Chạm 11"
   chỉ là tuỳ chọn `target_score` trong `BasketballRules`, mặc định tắt. Màn 11 cũ cần đổi chữ theo luật này.
5. **Không có chuyền bóng** trong 2v2, như tham chiếu: đồng đội AI tự chạy chỗ, tranh bật bảng và phòng thủ. Bỏ phím
   "I Chuyền" (màn 15, 16) và nút "Chuyền" (màn 17) khỏi thiết kế.
6. **Vạch 3 điểm như tham chiếu:** tính theo điểm giậm nhảy, cách tường sau rổ đích ≥ 400 px (dự án; gốc 500), tức
   ≈ 356 px từ tâm vành, sâu hơn giữa sân 80 px. Ném 3 điểm là ván bài rủi ro cao; dải 490–540 px gốc vẫn là "điểm ngọt".
7. **Kèm sát không làm hẹp vùng xanh**, như tham chiếu. Ghi chú "hẹp lại khi bị kèm sát" ở màn 16 cũ bị bỏ.
8. **Online và Android có làm**, sau phần offline (G10–G11; PD-041 chấp nhận phạm vi). Màn 14, 17, khung Elo ở 19 và
   thẻ online ở 12 được giữ cho giai đoạn đó. Thiết kế máy chủ, đồng bộ, tài khoản, Elo còn phải chốt.

## Đối chiếu từng màn

| Màn | Nhận xét | Đề xuất | Mức |
|---|---|---|---|
| 01–10 (Uiters Online) | Phòng nhiều người, chat, giờ thật, "Đang xem: 2 người" đều cần backend; GDD hiện ghi single-player, không backend. | Owner chốt phạm vi online (PD-041) trước khi làm các màn này. | Cao |
| 01, 08 | Frame cao 808, các frame v2 khác 832; section 11–19 dùng 1280×720 (đúng lớp UI 2× của 640×360). | Chuẩn hoá vùng game 1280×720, chú thích đặt ngoài frame. | Thấp |
| 07, 08 Ném bóng | Minigame khác (kéo chuột ném, 60 s). Không bị ảnh hưởng bởi phân tích; góc nhìn 3/4 của rổ khác góc ngang của Đối kháng, chấp nhận được vì là trò khác. | Giữ. | — |
| 11 Chọn trò | Thẻ Đối kháng ghi "Chạm 11 điểm" và "Elo: 1240". | Đổi thành "2:00 · hiệp phụ 15 s"; ẩn Elo khi chưa có online. (Chưa sửa frame cũ.) | Trung bình |
| 12 Kiểu đấu | Thiếu 2 người cùng máy (tham chiếu có, rất được ưa chuộng). Hai thẻ online cần backend. | 12v3. | Cao |
| 13 Độ khó | "Khó: hay giả ném" — AI tham chiếu không bao giờ giả ném. "Chạm 11" khác tham chiếu (đồng hồ 2:00). | 13v3. Nếu muốn AI giả ném: thiết kế mới, ghi rõ. | Trung bình |
| 14 Phòng chờ online | Cần backend. | Giai đoạn sau, giữ làm tham khảo. | — |
| 15 Hướng dẫn | (a) WASD 8 hướng → góc ngang chỉ trái/phải. (b) "Shift + J úp rổ" thừa: úp là tự động khi ném trong vùng sát rổ. (c) "Chạm nhanh J = giả ném" xung đột với "giữ J = nhảy": muốn phân biệt chạm/giữ thì phải chờ trước khi nhảy → trễ input. (d) Lướt hồi 1,5 s; tham chiếu 1 s. (e) "I chuyền" không có trong tham chiếu. | 15v3: giả ném = giữ S, bỏ Shift+J, hồi 1 s. Chuyền: bỏ (quyết định 5). | Cao |
| 16 HUD PC | (a) Top-down, camera cuộn → góc ngang, cả sân một màn. (b) Không có đồng hồ. (c) "Vùng xanh hẹp lại khi bị kèm sát" là cơ chế mới, không có trong tham chiếu; đã loại (quyết định 7, [MECHANICS_SPEC.md §3.5](MECHANICS_SPEC.md#35-vòng-canh-thời-điểm-thiết-kế-mới-của-dự-án)). (d) Ping online. (e) Chưa có thanh siêu kỹ năng, hồi lướt. | 16v3. | Cao |
| 17 HUD Android | Cần quyết định export Android. Khi làm: nút Ném giữ/thả, Lướt có vòng hồi, nút siêu kỹ năng, nút Chặn = nhảy khi không bóng. | Giai đoạn sau. | — |
| 18 Tạm dừng | Dùng được. Ghi chú "online: trận vẫn chạy" chỉ áp dụng khi có online; offline dùng `get_tree().paused`. | Giữ. | — |
| 19 Kết quả | Ghi chú nói đấu NPC không đổi Elo, nhưng bố cục vẫn chỉ có khung Elo. | 19v3 cho đấu NPC; giữ 19 cho online sau này. | Trung bình |

## Câu hỏi mở cho owner

1. ~~Luật mặc định~~: đã chốt 2:00 + hiệp phụ (quyết định 4 ở trên).
2. ~~Chuyền bóng trong 2v2~~: đã chốt không có (quyết định 5 ở trên).
3. ~~Vạch 3 điểm~~: đã chốt giữ như tham chiếu (quyết định 6 ở trên).
4. ~~Kèm sát làm hẹp vùng xanh~~: đã chốt không (quyết định 7 ở trên).
5. ~~Online~~: đã chốt có làm (quyết định 8). Còn mở: thiết kế kỹ thuật online (máy chủ, đồng bộ, tài khoản, Elo).
