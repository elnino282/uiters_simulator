# Minigame Lớp học (Tòa C) – University Pixel Life

> Ngày 22/11/2026, sửa 23/11 và 24/11 (chủ dự án bỏ hiệp 3, buổi học còn 2 hiệp, 10 câu) · Trạng thái: **đã có trong game**
> (C1–C4, C6, C7 đã merge qua PR #80–#82, #89); C5 bỏ; C8 mới có **một câu màn chiếu** (mục 9.1); **chưa làm** phần còn lại của C8 (thêm câu xem clip, câu bắt chữ) và C9 (ngân
> hàng câu đầy đủ). Thiết kế kỹ thuật: **PD-067 (Accepted 23/11)** và [ARCHITECTURE.md](ARCHITECTURE.md) "Lớp học".
> Phác thảo Figma (greybox, chưa duyệt): file `x5P1rmDvcDGn8Jp3A7Yxiz`, section `141:138`. Nhật ký dựng C2–C7 (mục 14.0–14.5)
> và phác thảo Figma (mục 13) đã bỏ khỏi tài liệu; bản cũ: [CLASSROOM.md @ 50a2307](https://github.com/elnino282/uiters_simulator/blob/50a2307/docs/CLASSROOM.md).
> Gộp từ brainstorm `classroom-minigame-brainstorm.md` (22/11, ngoài repo), cộng bố cục phòng đọc từ UIT Tour 360
> ("Phòng học CLC nhà C") và phân tích độ cuốn hút. Mục **[MỞ]** là phần còn thảo luận.
> Lớp học thuần **trả lời câu hỏi** để không trùng minigame gõ code C++ ở phòng máy. Minigame đó chưa có trong GDD.

## Mục lục
- [1. Quyết định từ brainstorm (22/11)](#1-quyết-định-từ-brainstorm-2211)
- [2. Lịch môn theo thứ (đã duyệt 23/11)](#2-lịch-môn-theo-thứ-đã-duyệt-2311)
- [3. Bố cục phòng CLC Tòa C](#3-bố-cục-phòng-clc-tòa-c)
- [4. Vì sao cuốn hút: 4 động lực](#4-vì-sao-cuốn-hút-4-động-lực)
- [5. Nhịp buổi](#5-nhịp-buổi)
- [6. Điểm số (duyệt 23/11)](#6-điểm-số-duyệt-2311)
- [7. Chi tiết từng hiệp](#7-chi-tiết-từng-hiệp)
- [8. Sự kiện, NPC bạn học, giảng viên](#8-sự-kiện-npc-bạn-học-giảng-viên)
- [9. Cảm giác và giao diện trong phòng](#9-cảm-giác-và-giao-diện-trong-phòng)
- [10. Rủi ro và cách đo](#10-rủi-ro-và-cách-đo)
- [11. Ghi chú kỹ thuật](#11-ghi-chú-kỹ-thuật)
- [12. Còn mở [MỞ]](#12-còn-mở-mở)
- [14. Lộ trình C1–C9](#14-lộ-trình-c1c9)

## 1. Quyết định từ brainstorm (22/11)
| # | Hạng mục | Quyết định |
|---|---|---|
| 1 | Kiểu chơi | **Cả lớp cùng thi kiểu Kahoot**: ai đúng và nhanh được nhiều điểm hơn; cuối buổi top 3 lên bục |
| 2 | Bắt đầu buổi | **Đổi 23/11:** bỏ "giờ học chính". Mọi buổi như nhau: có người ngồi vào thì **đếm ngược 60 giây**, thiếu người thì **NPC bạn học** lấp cho đủ **12** |
| 3 | Cách trả lời | **2 hiệp/buổi** (đổi 24/11: bỏ hiệp 3 chạy thảm): (1) bấm đáp án 4 ô màu · (2) **giơ tay giành quyền** (Space; sai thì nhường người thứ 2) |
| 4 | Nội dung câu hỏi | ~**70% IT dễ–vừa**, ~**30% đời sống UIT**; **đổi môn theo thứ** (mục 2) |
| 5 | Phần thưởng | **Sổ điểm + điểm danh** (đủ buổi → qua môn → **bằng khen** trong hồ sơ; bằng khen chưa làm, mục 2) + **danh hiệu** cho top tuần (vd "Thủ khoa Mạng") + **ĐRL**: buổi trọn vẹn +5, top 3 buổi +3, học cùng bạn +20%, tối đa 2 buổi/ngày; Thủ khoa tuần +10 ([PROGRESSION.md](PROGRESSION.md) §2.2). Không dùng phụ kiện cho lớp học |
| 6 | Chỗ ngồi | Chỉ để ngồi, **ai vào trước chọn trước**, không ảnh hưởng điểm |
| 7 | Vị trí | **Tòa C**, phòng nội thất đầu tiên của tòa C. Gần 2 sân bóng rổ sau tòa C, nên khu C thành điểm tụ tập |
| 8 | Bố cục phòng | **Phòng học CLC nhà C** theo UIT Tour 360 (mục 3) |
| 9 | Sự kiện ngẫu nhiên | Bản đầu có 2 sự kiện: **Điểm danh bất chợt** và **Câu hỏi vàng** (mục 8.1). Để sau: cúp điện, thầy ra ngoài |
| 10 | Độ dài buổi | **~4 phút**, **5 câu/hiệp**, tổng **10 câu** (đổi 24/11; trước là 15 câu, 3 hiệp) |
| 11 | Ngân hàng câu hỏi | **Bản đầu: Claude soạn sẵn bộ cố định** (~210 câu, chia theo môn), chủ dự án duyệt, lưu dạng file dữ liệu. Người chơi đóng góp câu hỏi: để sau |
| 12 | Giảng viên | **Một giảng viên NPC cố định** (nhân vật hư cấu, không dùng tên hay hình giảng viên thật), đọc câu hỏi và nói thoại vui |
| 13 | Thời gian trả lời | Hiệp 1: **10 giây** · Hiệp 2: **5 giây giành quyền + 8 giây trả lời** |
| 14 | Điểm thưởng | **Đổi 23/11:** bỏ buổi giờ chẵn ×2 và chuông. Điểm thưởng chỉ đến từ **câu ngẫu nhiên trong buổi** (câu vàng, mục 8.1) |
| 15 | Thử thách ngày | **Rút ngẫu nhiên chung** với các minigame khác; 3 thử thách trong ngày thuộc 3 minigame khác nhau. Thử thách đang có: *học trọn một buổi* · *đúng 5 câu trong một buổi*. Hệ thống thử thách ngày đã có từ 24/11 (GDD mục 2d, PD-070) |

Chốt thêm qua hỏi–đáp ngày 22/11 (sau khi có ảnh phòng; 19–20 chốt sau phác thảo Figma; 21–23 chốt khi bàn về màn chiếu):
| # | Hạng mục | Quyết định |
|---|---|---|
| 16 | Xuất phát hiệp 3 | **Bỏ 24/11** cùng hiệp 3 |
| 17 | Bị loại ở hiệp 3 | **Bỏ 24/11** cùng hiệp 3 |
| 18 | Người chờ ở hiệp 2 | Trong lúc một người trả lời, những người còn lại **đoán Đúng/Sai** để lấy ít điểm |
| 19 | Bảng xếp hạng "Mọi lúc" | Theo **điểm cao nhất của một buổi**, không cộng dồn, để không ai đứng đầu chỉ nhờ chơi nhiều. "Tuần này" vẫn là tổng điểm tuần của môn (để chọn thủ khoa) |
| 20 | Tỉ lệ đoán ở hiệp 2 | Người đang trả lời **thấy tỉ lệ cả lớp đoán Đúng/Sai** trong lúc trả lời, để tăng sức ép |
| 21 | Màn chiếu "chiếu video" | Chiếu **hoạt hình dựng trong game** (clip pixel do code vẽ), **không dùng file video**: giữ PD-065, không làm nặng bản Web, không tải gì qua mạng, đúng phong cách pixel (mục 9.1) |
| 22 | Câu hỏi "xem clip" | 2–3 câu mỗi buổi ở hiệp 1–2: clip chạy trên màn chiếu, đoán khi clip còn chạy hoặc đoán bước tiếp theo khi clip dừng hình (mục 9.2) |
| 23 | Đuổi hình bắt chữ IT | Câu 5 (câu cuối hiệp 1) là câu bắt chữ: 2–3 hình hiện dần ghép thành một thuật ngữ IT (mục 9.3) |

## 2. Lịch môn theo thứ (đã duyệt 23/11)
Nguyên tắc:
- **Cả ngày học một môn**: mọi buổi trong ngày dùng môn của ngày. Như vậy sổ điểm theo môn rõ ràng và người chơi bàn tán cùng một chủ đề.
- Mỗi buổi 10 câu = **7 câu môn của ngày + 3 câu đời sống UIT** (giữ tỉ lệ 70/30; Chủ nhật 5 + 5).
- Chọn môn **cơ sở ngành mà sinh viên năm 1–2 đều học**, để ngành nào cũng chơi được; độ khó dễ–vừa.
- Bảng môn là **dữ liệu** (sửa file, không sửa code); đổi ngày theo giờ VN.

| Thứ | Môn | Ví dụ câu hỏi |
|---|---|---|
| Thứ 2 | **Nhập môn lập trình** (C/C++) | Vòng lặp nào luôn chạy ít nhất 1 lần? |
| Thứ 3 | **Cấu trúc dữ liệu & giải thuật** | Độ phức tạp tìm kiếm nhị phân? |
| Thứ 4 | **Mạng máy tính** | HTTPS mặc định dùng cổng nào? |
| Thứ 5 | **Cơ sở dữ liệu** | Lệnh SQL nào lọc nhóm sau GROUP BY? |
| Thứ 6 | **Hệ điều hành** | Deadlock cần mấy điều kiện đồng thời? |
| Thứ 7 | **AI & Dữ liệu** | Overfitting là gì? |
| Chủ nhật | **Ôn tập tổng hợp** | Trộn 6 môn, nhiều câu đời sống UIT hơn (~50/50) |

Ngân hàng câu hỏi bản đầu: **6 môn × 25 câu = 150** + **60 câu đời sống UIT** ≈ **210 câu** (C9, chưa làm). Mỗi môn chỉ dùng 1 ngày/tuần nên 25 câu đủ cho vài tuần mà không lặp nhiều. Hiện có **67 câu** (mỗi môn 10, thêm 1 câu màn chiếu của CTDL, đời sống UIT 6); môn thiếu câu thì lấy bù từ môn khác. Ưu tiên câu cả lớp chưa gặp; mỗi lần rút thì xáo lại thứ tự đáp án.

Sổ điểm theo môn:
- Mỗi buổi đúng **≥ 50%** = 1 buổi đạt của môn đó. Ở hiệp 2, một câu tính là "đúng" cho người trả lời đúng **hoặc đoán trúng** ở một lượt của câu đó (mỗi câu tính một lần); chỉ tính người trả lời thì gần như không ai đạt nổi 50%.
- **5 buổi đạt** → **qua môn** → bằng khen môn trong hồ sơ. Hiện chỉ có phần đếm: số buổi đạt hiện thành chip trên màn lớp học (`ClassRules.subject_passed` có nhưng chưa dùng ngoài test); bằng khen, màn hồ sơ và phần thưởng khi qua môn chưa có (câu hỏi mở ở [GDD.md](GDD.md) §8).
- Server lưu điểm của từng người thật học tới cuối buổi, theo môn của buổi đó; NPC và người đứng dậy giữa buổi không được lưu. **Tuần này** = tổng điểm các buổi trong tuần của môn (tuần bắt đầu thứ Hai 00:00 giờ Việt Nam); **Mọi lúc** = điểm cao nhất của một buổi.
- **Danh hiệu tuần** theo môn: người đứng đầu tổng điểm **tuần trước** của môn mang "Thủ khoa <tên ngắn của môn>" trên bảng tên suốt tuần này (ví dụ "Thủ khoa Mạng"; Chủ nhật: "Thủ khoa Ôn tập"). Nhiều môn thì lấy môn đầu theo thứ tự trong tuần. Danh hiệu này ưu tiên hơn "Chăm chỉ".

## 3. Bố cục phòng CLC Tòa C
### 3.1 Những gì thấy trong tour 360
Nguồn: UIT Tour 360 (tuyensinh.uit.edu.vn), cảnh "Phòng học CLC nhà C". Ngày 22/11 có 2 ảnh chụp màn hình do chủ dự án gửi, và cùng ngày đã xoay xem đủ các hướng trong tour. Chỉ mô tả bằng lời, không tải hay sao chép ảnh. Ngày 23/11 chủ dự án xác nhận thêm số cửa và số bảng trắng.
- **Hình dạng:** phòng chữ nhật dài; tường vàng kem, len chân tường.
- **Trần:** trần thạch cao ô vuông khoảng 60×60; máng đèn huỳnh quang có lưới tản quang; miệng gió vuông; **máy chiếu treo trần ở giữa phòng**.
- **Sàn:** gạch men lớn màu be, bóng.
- **Tường trước:**
  - **màn chiếu kéo** lớn ở giữa, có hộp cuốn phía trên;
  - **một bảng trắng** khung nhôm ở bên phải màn chiếu, phía cửa sổ (chủ dự án xác nhận chỉ có 1 bảng).
- **Cửa ra vào:** có **2 cửa, cùng trên tường phía hành lang** (bên trái khi nhìn lên bảng); chủ dự án xác nhận.
  - **Cửa trước** ở góc trước, sát tường bảng (thấy trong tour):
    - cửa kính đôi khung nhôm, 4 ô kính, có ô kính phía trên;
    - trên cửa có một hộp nhỏ, chưa rõ là gì (có thể là loa);
    - cạnh cửa có hộp công tắc điện.
  - **Cửa sau** ở góc sau. Kiểu cửa chưa xem trong tour; phác thảo tạm vẽ giống cửa trước.
- **Tường phía hành lang:** dải **cửa sổ cao** sát trần chạy dọc tường.
- **Tường phía cửa sổ** (bên phải khi nhìn lên bảng):
  - cửa sổ kính lớn, **rèm xanh lá kiểu khoen** treo trên thanh inox;
  - **máy lạnh treo tường đặt ngay trên cửa sổ**, có 2 cái.
- **Góc trước, phía cửa sổ:**
  - **bàn giảng viên** là bàn xanh, cùng loại với bàn sinh viên (bút lông, khăn lau, cáp VGA);
  - **bàn phụ gỗ nâu** có rổ nhựa xanh.
- **Bàn:** mặt xanh, cạnh và chân vàng.
- **Ghế:** **bọc nệm xanh, khung inox chân quỳ**.
- **Cách xếp:** **2 dãy và lối đi ở giữa**. Dãy phía cửa sổ là bàn 2 chỗ; dãy phía hành lang rộng hơn, khoảng 4 chỗ (2 bàn ghép). Có khoảng 6 hàng.
- **Tường sau:** để trống.
- **Chưa xác minh** (cũng ghi ở [CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md)):
  - số hàng và số chỗ chính xác;
  - kiểu cửa sau;
  - tầng và số phòng.

### 3.2 Sơ đồ pixel đề xuất
- **Kích thước:** phòng chữ nhật **16 ô ngang × 22 ô dọc** (16 px), kể cả tường.
  - Phòng nằm gọn trong khung 640×360 (40×22,5 ô), với **camera cố định**.
  - Phòng hẹp hơn bản vuông 21×21 cũ, nên hai bên còn chỗ cho các bảng HUD.
- **Tường:**
  - tường trước ở trên, cao 2 ô (mặt tường nhìn từ trên xuống, góc 3/4), có màn chiếu và bảng trắng bên phải;
  - màn chiếu khoảng 6×1,5 ô;
  - tường trái là phía hành lang, có **cửa trước** ở góc trên, **cửa sau** ở góc dưới, và dải cửa sổ cao ở giữa;
  - người chơi vào lớp từ cả 2 cửa; cửa sau ở ngay cạnh khu sau.
  - tường phải là phía cửa sổ, có 3 cửa sổ lớn, rèm xanh và 2 máy lạnh.
- **Khu trước** sâu 4 ô:
  - bàn giảng viên và bàn gỗ ở góc phải, phía cửa sổ;
- **Bàn ghế:**
  - dãy trái (phía hành lang) gồm 2 bàn 2 chỗ ghép lại, tức 4 chỗ;
  - lối đi rộng 2 ô;
  - dãy phải (phía cửa sổ) gồm 1 bàn 2 chỗ;
  - mỗi chỗ rộng 2 ô, mỗi hàng sâu 2 ô;
  - **6 hàng × 6 chỗ = 36 chỗ**.
  - Phòng mạng tối đa 20 người, nên NPC bạn học lấp chỗ để lớp luôn trông đông (mục 8.2).
- **Khu sau** sâu 2 ô, để trống.
- Máy chiếu treo trần ở giữa phòng, vẽ mờ bằng nét đứt. Khi chiếu thì có tia sáng hắt lên màn chiếu.
- Sơ đồ (không đúng tỉ lệ ô, chỉ để thấy vị trí):

```
 hành lang        cửa sổ (rèm, máy lạnh)
 ┌─────── tường trước ───────┐
 │     [MÀN CHIẾU] [bảng]    │
 ╞═══════════════════════════╡
 ▯                 [ghế GV]  │  ▯ = cửa trước (góc trước, phía hành lang)
 ▯               [bàn GV][gỗ]│
 │                           │  khu trước
 │  ▬▬ ▬▬  ▬▬ ▬▬  ┊  ▬▬ ▬▬   │  hàng 1
 │  ▬▬ ▬▬  ▬▬ ▬▬  ┊  ▬▬ ▬▬   │  hàng 2
 │  ▬▬ ▬▬  ▬▬ ▬▬  ┊  ▬▬ ▬▬   │  hàng 3
 │                           │  lối ngang giữa hàng 3 và hàng 4
 │  ▬▬ ▬▬  ▬▬ ▬▬  ┊  ▬▬ ▬▬   │  hàng 4
 │  ▬▬ ▬▬  ▬▬ ▬▬  ┊  ▬▬ ▬▬   │  hàng 5
 │  ▬▬ ▬▬  ▬▬ ▬▬  ┊  ▬▬ ▬▬   │  hàng 6
 ▯                           │  khu sau; ▯ = cửa sau (góc sau, phía hành lang)
 └──────── tường sau ────────┘
   ▬▬ = 1 chỗ (bàn + ghế)   ┊ = lối đi giữa
```

- Hàng 3 và hàng 4 cách nhau 1 ô (một lối ngang). Khu xuất phát và 4 thảm của hiệp 3 đã bỏ cùng hiệp 3 (24/11).

## 4. Vì sao cuốn hút: 4 động lực
Mỗi tính năng phải phục vụ ít nhất một động lực. Không phục vụ động lực nào thì bỏ.

| Động lực | Người chơi cảm thấy | Tính năng phục vụ |
|---|---|---|
| **Năng lực** | "Mình biết câu này!" | Câu dễ–vừa; thầy đọc trước rồi mới tính giờ (mục 5); sổ điểm ≥ 50%; qua môn; bằng khen |
| **So kè xã hội** | "Mình hơn bạn kia 200 điểm" | Bảng tạm sau mỗi câu; "cách hạng trên X điểm"; bục top 3; danh hiệu tuần trên thẻ; người đứng xem ở cửa |
| **Bất ngờ** | "Ơ, câu vàng!" | Câu vàng, điểm danh bất chợt |
| **Hài thể chất** | "Ai giơ tay nhanh thế!" | Giơ tay giành quyền, đoán Đúng/Sai bạn đang trả lời, NPC ngủ gật |

Hai hiệp tăng dần độ "động": ngồi bấm → giơ tay giành quyền. (Hiệp 3 đứng dậy chạy thảm đã bỏ ngày 24/11.)

## 5. Nhịp buổi
**Cả buổi (đường cong căng thẳng):**

| Giai đoạn | Thời gian | Cảm giác | Nội dung |
|---|---|---|---|
| Sảnh chờ | 60 giây từ khi người thật đầu tiên ngồi; mọi người thật đang ngồi bấm **Vào học ngay** thì mở luôn | Háo hức | Chọn chỗ ngồi (E "Ngồi vào chỗ" trước ghế, Esc đứng dậy), chat; công bố môn của ngày. Bảng ghi "1/2 bạn sẵn sàng · tự mở sau 18 giây" và "2 bạn thật · 10 bạn NPC sẽ vào cho đủ 12". Hết giờ chờ thì NPC ngồi vào ghế trống cho đủ 12 |
| Hiệp 1 – Khởi động | ~2 phút | Ấm máy | Ngồi bấm 4 ô màu, ai cũng được trả lời; có thể có câu xem clip; câu 5 là đuổi hình bắt chữ |
| Hiệp 2 – Giành quyền | ~1,5 phút | Căng | Phản xạ; một người trả lời, cả lớp đoán Đúng/Sai |
| Bục | 6 giây bục + 10 giây kết quả | Vinh danh | Top 3 lên bục (NPC cũng có thể lên; mỗi bậc là nhân vật đúng look, hạng 1 giơ tay), sau đó là màn kết quả rồi sảnh chờ mới (GDD dòng 17) |

**Mỗi câu hỏi:**
1. **Đọc (3 giây):** thầy đọc, câu hỏi hiện lên nhưng **chưa có đáp án**. Như vậy điểm tốc độ đo tốc độ nghĩ, không đo tốc độ đọc tiếng Việt.
2. **Trả lời:** đáp án hiện ra, đồng hồ chạy (10 giây ở hiệp 1; 5 giây giơ tay + 8 giây trả lời ở hiệp 2).
3. **Lật đáp án (2 giây):** ô đúng sáng lên, kèm **% người chọn mỗi ô** và một dòng "Vì sao" nếu câu đó có.
4. **Bảng tạm (2 giây):** top 5, hạng của mình, "cách hạng trên X điểm".
5. **Một câu thoại** của thầy, theo kết quả câu vừa rồi (mục 8.3).

**Một quy tắc đồng hồ** cho trả lời, giơ tay, đoán và điểm danh: server chốt hết giờ trước rồi mới nghe lượt bấm, tính theo lúc server nhận (không bù ping). Bấm xong màn hình báo **Đang gửi**, rồi **Đã nhận** hoặc **Hết giờ** theo câu trả lời của server; đồng hồ trên màn hình về 0 thì khóa nút. Tab bị ẩn rồi mở lại thì lấy lại đồng hồ của server.

Mỗi câu mất khoảng 17–25 giây, 10 câu mất khoảng 3,5 phút. Cộng sảnh chờ và bục thì buổi học khoảng 4 phút. Không còn người thật nào ngồi thì buổi học dừng ngay; người ngồi vào giữa buổi đọc "Đang học câu 6/10 · bạn vào buổi sau", chọn **Xem lớp** (thu bảng lại để nhìn phòng) hoặc **Ra sảnh** (đứng dậy, ra cửa lớp). Đang trong buổi (từ câu 1 tới bảng kết quả), Esc hoặc nút **Rời lớp** (cảm ứng) mở thẻ nhỏ "Rời lớp? Điểm buổi này sẽ không được lưu" với **Ở lại** (chọn sẵn) và **Rời lớp**; Esc lần nữa đóng thẻ, buổi vẫn chạy phía sau. Ở sảnh chờ, kết quả và lúc xem lại câu hụt thì Esc rời ngay.

**Mất kết nối giữa buổi:** server giữ ghế, điểm và lượt giơ tay của người đó 30 giây theo tài khoản; buổi học chạy tiếp cùng NPC, kể cả khi đó là người thật duy nhất. Game tự nối lại và vào lại lớp trong 30 giây thì người chơi ngồi lại đúng ghế, thấy câu đang hỏi, và hết buổi điểm được lưu như thường. Quá 30 giây thì ghế được trả lại (không còn người thật nào thì buổi dừng); buổi kết thúc lúc người đó chưa vào lại thì điểm buổi đó không được lưu. Mất kết nối ở sảnh chờ, hay khi chỉ đang xem buổi, thì đứng dậy như trước.

Màn kết quả có nút **Xem lại N câu hụt** (tối đa 2: câu trả lời sai trước, rồi câu bỏ trống). Bấm thì người chơi rời ghế, đọc lại câu hỏi, đáp án của mình, đáp án đúng và vì sao, không giới hạn giờ; buổi sau vẫn mở đúng giờ và không kéo người đang đọc vào.

## 6. Điểm số (duyệt 23/11)
Chủ dự án duyệt bảng này ngày 23/11. Các con số nằm trong `data/minigames/classroom/classroom.tres` (`ClassParams`), sửa được mà không cần sửa code.

| Hiệp | Trường hợp | Điểm |
|---|---|---|
| 1 | Đúng | 600 + tối đa 400 theo tốc độ (giảm tuyến tính trong 10 giây) |
| 1 | Chuỗi đúng liên tiếp | +100 mỗi câu liên tiếp, trần +300 (chỉ tính trong hiệp 1) |
| 2 | Người giành quyền thứ nhất trả lời đúng | 1000 |
| 2 | Người thứ nhất trả lời sai | −300, nhường người thứ 2 |
| 2 | Người thứ 2 trả lời đúng | 700 |
| 2 | Đoán Đúng/Sai trúng | +100 |
| – | Câu vàng | Điểm câu đó ×3; sai bị −500 |
| – | Điểm danh bất chợt không bấm kịp | −200 |

Lý do chọn các con số:
- **Điểm tốc độ tối đa 40%:** người chậm nhưng đúng vẫn được phần lớn số điểm. Kahoot cho tốc độ tới 50%, nhưng câu hỏi tiếng Việt dài hơn.
- **Hiệp 2 tạo cú lật ngược:** tối đa 5000 điểm (5 × 1000), gần bằng hiệp 1 (tối đa 5900), và giơ tay sai mất 300. Người đang dẫn sau hiệp 1 vẫn có thể bị vượt.
- **Sổ điểm tách khỏi xếp hạng:** người yếu không lên được bục vẫn có mục tiêu riêng (≥ 50% để đạt buổi).
- Điểm âm chỉ có ở câu vàng, khi giành quyền rồi trả lời sai, và khi lỡ điểm danh, tức là chỉ khi người chơi chủ động mạo hiểm hoặc lơ là.

Cách hiểu khi code (`ClassRules`, C2, chủ dự án duyệt 23/11):
- **Chuỗi:** câu đúng thứ 2, 3, 4 liên tiếp được +100, +200, +300; từ câu thứ 5 giữ +300. Hiệp 1 tối đa 5 × 1000 + 900 = 5900.
- **Câu vàng:** nhân 3 điểm của chính câu đó, không nhân phần thưởng chuỗi. Trả lời sai câu vàng (kể cả người giơ tay thứ 2) bị −500, thay cho mức phạt thường.
- **Không trả lời** không tính là sai: được 0 điểm, kể cả ở câu vàng.
- Người giơ tay thứ 2 trả lời sai: 0 điểm.

## 7. Chi tiết từng hiệp
### 7.1 Hiệp 1 – Bấm đáp án
- 4 ô màu cố định, bấm chuột hoặc phím 1–4. Màu lấy từ biến "UI gỗ", không dùng xanh dương (quy tắc UI v2). Mỗi ô có thêm ký hiệu hình để người mù màu vẫn phân biệt được:
  - A: đỏ gạch (`nhấn/phím E`), tam giác;
  - B: cam (`nhấn/highlight`), hình thoi;
  - C: xanh lá (`trạng thái/xong`), hình tròn;
  - D: tím than (`chữ/chính`), hình vuông.
- **Bộ màu và vị trí này dùng chung cho cả 2 hiệp**, để người chơi không phải học lại.
- Sau khi chọn thì khóa luôn, không đổi được. Cách này giữ áp lực "nhanh hay chắc".
- **Câu màn chiếu** (mục 9.1): hiện có một câu, chỉ ra ở hiệp 1. Dự kiến về sau: câu 5 là câu đuổi hình bắt chữ (mục 9.3), thêm 2–3 câu xem clip (mục 9.2). Các loại này vẫn trả lời bằng 4 ô và chấm điểm như câu thường của hiệp.

### 7.2 Hiệp 2 – Giơ tay giành quyền
- Câu hỏi hiện ra thì có **5 giây** để bấm Space giơ tay. Nhân vật giơ tay thật trong phòng.
- **Bấm trong lúc đọc câu hỏi** thì bị khóa 1 giây kể từ lúc được phép giơ tay, để chống bấm bừa.
- Người thứ nhất được trả lời trong **8 giây**. Sai thì nghỉ 1,5 giây rồi người thứ 2 (theo thứ tự giơ tay) có 8 giây. Người giơ tay thứ 2 làm cửa sổ giơ tay đóng ngay, vì chỉ hai người đầu được trả lời. Hết giờ mà chưa trả lời: 0 điểm (không tính là sai), vẫn chuyển lượt; người đang trả lời rời ghế thì lượt đó kết thúc. Lật đáp án ở hiệp 2 kéo dài 3,5 giây.
- **Cả lớp còn lại đoán Đúng/Sai** cho người đang trả lời. Phải khóa lựa chọn trước khi lật đáp án; đoán trúng được +100. Có cược thì 19 người kia cũng có lý do để căng thẳng theo, thay vì ngồi xem. Người đang trả lời thấy tỉ lệ đoán Đúng/Sai của cả lớp ngay trong lúc trả lời (quyết định 20).
- Mỗi lượt có một dòng lớn nói việc của người chơi: "Lượt của bạn · chọn 1–4" hoặc "Minh đang trả lời · bạn đoán 1 Đúng / 2 Sai". Lật đáp án ghi riêng "Bạn đoán đúng · +100" hoặc "Bạn đoán sai", tách khỏi điểm của người trả lời.
- Không ai giơ tay: thầy tự trả lời ("Không ai à? Đáp án là…"), không ai được điểm.
- Thứ tự giơ tay tính theo **thời điểm server nhận** (server có quyền quyết định). Rủi ro độ trễ: xem mục 10.

## 8. Sự kiện, NPC bạn học, giảng viên
### 8.1 Sự kiện ngẫu nhiên
- **Điểm danh bất chợt:** tối đa 1 lần/buổi, khoảng 60% số buổi (`roll_call_chance`). Hiện ở **bảng tạm** của một câu (bảng đó kéo dài 3 giây), không xảy ra lúc đang trả lời, để không tranh phím. Thầy gọi tên một người thật trong buổi, và thêm một NPC nếu lớp có NPC → bấm **Space** hoặc nút **Có!** trong 3 giây; không kịp thì −200.
- **Câu vàng:** tối đa 1 câu/buổi, khoảng 60% số buổi (`golden_chance`), không bao giờ là câu 1; rơi vào hiệp 1 hoặc hiệp 2. Chip tên môn đổi thành "Câu vàng ×3 · sai -500". Đèn phòng tối đi và màn chiếu viền vàng: chưa làm (phòng chưa có lớp ánh sáng).

### 8.2 NPC bạn học
- Lấp chỗ khi thiếu người, để lớp luôn trông đông. Tổng người thật và NPC luôn **ít nhất 12** (chốt 23/11).
- **4 tính cách**, mỗi tính cách có tỉ lệ đúng và cách hành xử riêng:

| Tính cách | Tỉ lệ đúng | Hành xử |
|---|---|---|
| Mọt sách | ~75% | Bấm nhanh, hay giơ tay ở hiệp 2 |
| Ngủ gật | ~40% | Bấm chậm, đôi khi lỡ điểm danh (để thầy có cớ nói đùa) |
| Hay giơ tay sai (tên trong game: Hăng hái) | ~50% | Giơ tay nhanh nhất (từ 0,8 giây sau khi được giơ tay) nhưng hay trả lời sai, tạo cơ hội cho người thứ 2 |
| Theo đám đông | ~55% | Trung bình ở mọi mặt (vai "chạy theo thảm đông người" đã bỏ cùng hiệp 3) |

- NPC được xếp hạng bình thường, nên bục có thể có NPC. Nhưng NPC **không nhận phần thưởng, danh hiệu, hay chỗ trên bảng xếp hạng server**. Tỉ lệ đúng tối đa ~75% để người chơi giỏi luôn thắng được NPC.

### 8.3 Giảng viên NPC (hư cấu)
Tên trong game: **Thầy Toàn** (hư cấu; ID dữ liệu vẫn là `npc_lecturer_bien`). Thoại ngắn (1 dòng), rút ngẫu nhiên theo sự kiện:
- Mở buổi.
- Chuỗi đúng 3 câu ("Bạn X hôm nay ăn gì mà giỏi vậy?").
- Cả lớp sai.
- Cả lớp đúng.
- Câu vàng.
- Không ai giơ tay.
- Điểm danh, và có bạn vắng khi điểm danh.
- Kết buổi.

- Thầy đứng cạnh bàn giảng viên; tới gần bấm E thì thầy nói một câu. Câu thoại hiện ở bong bóng trên đầu thầy (ai trong lớp cũng thấy) và ở một thanh dưới cùng HUD của người đang ngồi.
- Thoại là dữ liệu (`game/data/minigames/classroom/teacher_lines.tres`, mỗi sự kiện 2–3 câu), sửa được mà không cần sửa code. Câu của "chuỗi đúng" và "vắng điểm danh" có một `%s` là tên người chơi. Đây là **bản nháp do Claude viết, chờ chủ dự án duyệt**. Chưa có thoại riêng cho từng môn.

## 9. Cảm giác và giao diện trong phòng
- **Màn chiếu là sân khấu:**
  - Vào buổi thì máy chiếu bật, màn chiếu trong phòng sáng lên. Màn chiếu chiếu được clip dựng trong game (mục 9.1).
  - Chữ 16 px trên màn chiếu trong phòng không đọc được, nên câu hỏi hiện trên **khung HUD kiểu "màn chiếu"** ở nửa trên màn hình. Khung theo UI v2: gỗ và sổ tay (GDD dòng 12).
- **Âm thanh** (`ClassroomAudio` trong HUD, bus SFX nên thanh Hiệu ứng chỉnh được độ to):
  - Tiếng máy chiếu bật khi câu 1 của buổi hiện ra.
  - Tích tắc ở 3, 2 và 1 giây cuối của thời gian trả lời, giơ tay và đoán (theo đồng hồ đếm ngược, đồng hồ này theo server).
  - Lúc lật đáp án: "ting" khi câu trả lời của chính người chơi đúng, "bụp" khi sai, im nếu không trả lời. Ở hiệp 2 là câu
    trả lời trong lượt của mình, không có lượt thì là lần đoán Đúng/Sai cuối cùng.
  - Bốn file ở `game/assets/audio/classroom/` do `tools/audio/make_cl_sfx.py` tổng hợp bằng script từ sóng sin và nhiễu
    có seed (không dùng bản thu hay mẫu ngoài, giống bộ âm giao diện và cầu lông). Trên Web, âm được giao cho trình duyệt
    lúc mở màn (PD-051). Chưa ai nghe thử: âm và mức to chọn theo số đo.
- **Phản hồi chung** (`GameFeel`, giống bida và bóng bàn): chọn đáp án là mức nhỏ (một tiếng gõ duy nhất dù bấm phím hay chạm, không có tia đè lên
  các ô đáp án); lật đáp án mà mình đúng là mức vừa nhưng không khựng, không rung: "+N" bay lên cạnh dòng kết quả và
  tiếng "ting" cao dần một nửa cung mỗi câu đúng liên tiếp (tối đa 5 nấc, sai thì về lại); vào top 3 ở bục vinh danh là
  mức lớn (pháo giấy, băng "TOP 3!" bấm để bỏ qua, nhạc thắng, nhạc nền nhỏ đi 6 dB).
- **Ánh sáng:** đèn tối đi khi có câu vàng. Ánh sáng cửa sổ theo buổi thật trong ngày (GDD dòng 13).
- **Người ngoài:** cạnh cửa CLC ở hành lang hiện nhãn **"Lớp đang học"** khi buổi đang chạy. Không hiện câu hỏi hay đáp án, không hiện thông báo, không chặn người đi qua. Người đứng trong lớp thì thấy màn chiếu.

### 9.1 Màn chiếu chiếu clip dựng trong game
Mục tiêu: màn chiếu không chỉ hiện chữ, mà "chiếu video" để lớp học sinh động hơn (quyết định 21).

**Vì sao không dùng file video:**
- PD-065 đã chốt không dùng file video.
- Bản Web đã khoảng 50 MB (`index.wasm` cộng `index.pck`).
- STYLE_GUIDE cấm ảnh chụp.
- Game không được tải gì qua mạng, nên cũng không nhúng YouTube được.

**Cách làm:**
- Mỗi "clip" là một hoạt hình pixel do code vẽ, tính **xác định từ dữ liệu của câu hỏi**: mọi máy chiếu cùng một clip, đáp án đúng do lõi thuần tính ra nên kiểm thử được, gần như không tốn dung lượng.
- Clip hiện ở 2 nơi, mỗi nơi tự vẽ theo trạng thái server gửi (nhịp mấy, bắt đầu bao lâu rồi):
  - **màn chiếu trong phòng**, khoảng 6×1,5 ô, chỉ có ô màu và con trỏ. Người vào sau, đứng xem, cũng thấy đúng đoạn đang chiếu;
  - **khung câu hỏi của HUD**, có số và một dòng chữ để đọc được.

**Câu đã có: tìm kiếm nhị phân, hai nhịp** (`q_dsa_011`, câu 5 của bộ demo):
1. **Nhịp 1** (lúc đọc): bảy số lần lượt hiện ra, con trỏ chạy tới số giữa rồi dừng. Thầy hỏi "Lượt sau tìm về bên nào?". Cả lớp chọn 1–4 như câu thường.
2. **Nhịp 2** (lúc lật đáp án, 3,5 giây): nửa bị loại tối đi, con trỏ chạy tiếp tới khi thấy số cần tìm, kèm lời giải thích.

Câu màn chiếu chỉ ra ở hiệp 1 (rút trúng hiệp 2 thì đổi chỗ với câu cuối hiệp 1) và không bao giờ là câu vàng. Bật "Giảm chuyển động (mọi môn)" thì mỗi nhịp hiện thẳng hình cuối.

### 9.2 Câu hỏi "xem clip"
Mới có một câu kiểu Dừng hình (mục 9.1); phần còn lại của mục này là dự kiến. Có 2 kiểu:
- **Đoán khi đang chạy:** clip chạy trong lúc trả lời. Ai nhận ra sớm thì bấm sớm, nên điểm tốc độ của hiệp tự thưởng cho người hiểu bài.
- **Dừng hình!:** clip dừng ở khoảnh khắc quyết định, người chơi đoán bước tiếp theo.

Mỗi môn một nhóm clip, khớp lịch môn ở mục 2:

| Thứ | Môn | Clip mẫu | Câu hỏi |
|---|---|---|---|
| 2 | Nhập môn lập trình | Dò code: từng dòng sáng lên, bảng biến đổi giá trị | "In ra gì?" |
| 3 | CTDL & giải thuật | Các thanh đang được sắp xếp; BFS/DFS tô đỉnh; stack/queue | "Thuật toán nào?" / "Đỉnh kế tiếp?" |
| 4 | Mạng máy tính | Gói tin bay giữa 2 máy (SYN, SYN-ACK…); gói đi qua router | "Gói tiếp theo là gì?" |
| 5 | Cơ sở dữ liệu | 2 bảng JOIN, các dòng ghép lại | "Kết quả có mấy dòng?" |
| 6 | Hệ điều hành | Biểu đồ Gantt chạy theo Round Robin / FCFS | "Tiến trình nào chạy tiếp?" |
| 7 | AI & Dữ liệu | Điểm dữ liệu dồn về các cụm (k-means) | "Điểm này thuộc cụm nào?" |
| CN | Ôn tập | Rút từ 6 nhóm trên | |

**Liều lượng và luật:**
- Bản đầu có 2–3 câu clip mỗi buổi, ở cả hai hiệp.
- Chấm như câu thường của hiệp đó. Câu clip không làm câu vàng.

**Dữ liệu:**
- Mỗi clip là một mục gồm `kind` (vd `sort_bars`, `graph_bfs`, `tcp_handshake`, `gantt_rr`), tham số, `pause_at` (nếu dừng hình), câu hỏi và 4 đáp án.
- Đáp án đúng do lõi tính từ seed, không nhập tay.

**Phác thảo:** Figma `162:2277` (màn 35).

### 9.3 Đuổi hình bắt chữ IT
- 2–3 hình pixel **hiện dần**, mỗi hình khoảng 2 giây, ghép lại thành một thuật ngữ IT theo kiểu chơi chữ tiếng Việt. Vẫn trả lời bằng 4 ô; đoán sớm thì điểm tốc độ cao.
- Ví dụ:
  - *em bé (con)* + *ngón tay chỉ (trỏ)* + *con chuột* → **Con trỏ chuột**;
  - *con ngựa (mã)* + *nguồn nước* → **Mã nguồn**;
  - *ngọn lửa* + *bức tường* → **Tường lửa**;
  - *cái bàn* + *phím đàn* → **Bàn phím**;
  - *ổ bánh mì* + *hòn đá (cứng)* → **Ổ cứng**;
  - *con sâu* + *máy tính* → **Sâu máy tính**.
- **Vị trí:** câu 5, câu cuối hiệp 1. Đây là khoảnh khắc giải lao, vui, trước khi vào hiệp 2 căng thẳng.
- **Hình:**
  - Hình cần pixel art. Chỉ vẽ khi chủ dự án yêu cầu rõ (AGENTS.md).
  - Phác thảo tạm dùng khung xám có ghi chữ.
- **Dữ liệu:** mỗi câu gồm danh sách id hình, đáp án và 3 đáp án nhiễu.
- **Phác thảo:** Figma `162:2593` (màn 36).

## 10. Rủi ro và cách đo
| Rủi ro | Hậu quả | Cách giảm |
|---|---|---|
| Chênh lệch kiến thức | Người yếu luôn đứng cuối rồi bỏ | Điểm tốc độ ≤ 40%; sổ điểm tách khỏi xếp hạng; câu dễ–vừa |
| Độ trễ mạng khi giơ tay (bản Web) | Người mạng chậm không bao giờ giành được quyền | Server nhận trước thì thắng; đo độ trễ khi playtest; nếu chênh lớn thì xét bù theo độ trễ đo được |
| Ít người chơi | Lớp vắng, không khí nhạt | NPC lấp cho đủ 12 người; buổi tự mở sau 60 giây nên không phải chờ |
| Lặp câu hỏi | Học thuộc đáp án, hết bất ngờ | Ưu tiên câu chưa gặp; xáo thứ tự đáp án; bổ sung câu theo tuần |
| Người vào giữa buổi | Không biết làm gì | Vào xem như khán giả, chơi từ buổi sau |

**Chỉ số cần đo khi playtest:**
- Tỉ lệ người chơi hết buổi.
- Tỉ lệ học tiếp buổi thứ hai liền sau.
- Phân bố điểm cuối buổi: khoảng cách giữa top 3 và trung vị.
- Tỉ lệ giơ tay ở hiệp 2.

**NPC không giành hết lượt (audit MG-classroom-03).** Không NPC nào giơ tay trước 0,8 giây sau khi được giơ tay (Hăng hái
0,8–2,2 giây, Mọt sách 1,2–3 giây; `bot_hand_min_ms`, `bot_hand_max_ms`). Mô phỏng 1 người + 11 NPC theo seed cố định,
tay người chơi tới server 900 ms sau khi được giơ tay: người chơi giơ tay **đầu tiên ở 810/1000 câu** (trước khi chỉnh:
1/1000) và là một trong hai người được trả lời ở 987/1000 câu. `classroom_session_test` kiểm 200 câu, đòi ít nhất 70%.

## 11. Ghi chú kỹ thuật
Thiết kế kỹ thuật ở **PD-067** (chủ dự án duyệt 23/11) và [ARCHITECTURE.md](ARCHITECTURE.md) "Lớp học". Tóm tắt:
- Đây là trò **nhiều người thi cùng lúc đầu tiên**. Server (`ServerClassroom`, một `ClassSession` cho mỗi phòng mạng) điều khiển câu hỏi, đồng hồ, chấm điểm, thứ tự giơ tay và NPC; số liệu trong `data/minigames/classroom/classroom.tres` (`ClassParams`).
- Câu hỏi: mỗi môn một file `data/minigames/classroom/questions/<môn>.json` (`format: 1`), kiểm bằng `python tools/check_questions.py --check` cùng luật với loader. Trường tùy chọn `why` (một dòng, tối đa 80 ký tự) nói vì sao đáp án đúng.
- **Bộ demo:** `data/minigames/classroom/demo_lesson.json` ghi 10 ID theo thứ tự (câu đầu về UIT, câu nào cũng có `why`). Server chạy với cờ `--class-demo` thì mọi buổi dùng đúng bộ này; không có cờ thì rút câu theo lịch môn như thường.
- Theo mẫu minigame hiện có (PD-044, PD-051, PD-056):
  - lõi thuần không có node trong `scripts/minigames/classroom/core/`;
  - màn hình trong `view/`;
  - một `Wiring`;
  - `ScoreGame` cho server;
  - điểm vào là `MinigameEntry`.
- Phòng nội thất mới cần:
  - `LevelDefinition`;
  - level scene có `LevelFacade` (PD-049, PD-050);
  - dòng trong `data/net/shared_levels.tres` để người chơi thấy nhau.
- Câu hỏi, lịch môn và thoại là dữ liệu (định dạng file: [MỞ]).
- **Màn chiếu (mục 9.1):**
  - `core/projector_clip.gd` là lõi thuần: nhận `clip` của câu hỏi (`kind`, `numbers`, `target`), trả ra các bước, đáp án và hình ở từng thời điểm, nên kiểm thử được trên headless.
  - `view/projector_view.gd` chỉ vẽ lại hình đó, dùng cho cả prop màn chiếu lẫn khung HUD.
  - Không dùng file video, nên không đụng PD-065.

## 12. Còn mở [MỞ]
- Vị trí cửa, tầng và số chỗ thật của phòng CLC (mục 3.1). Trong game, lớp học vào từ cửa CLC ở sảnh tầng 1 Tòa C (PD-090); chỗ này là lựa chọn của game, chưa xác minh.
- Bằng khen khi qua môn và nơi hiện nó (hồ sơ): chưa quyết. (Thử thách ngày của lớp học, "Lớp học: học trọn một buổi" và "Lớp học: đúng 5 câu trong một buổi", và danh hiệu "Thủ khoa" đã có từ C7.)
- Minigame gõ code C++ ở phòng máy: chưa có trong GDD.
- Phòng: xác minh số hàng, số chỗ thật và kiểu cửa sau (mục 3.1).
- Màn chiếu, để sau:
  - "Bản tin UIT" khi chờ trong sảnh;
  - giờ chiếu phim ngoài giờ học;
  - file video thật: chỉ khi có clip được phép dùng, và phải có PD mới thay PD-065.
- Hình pixel cho câu đuổi hình bắt chữ: cần chủ dự án yêu cầu vẽ.
- Bộ clip của từng môn: chốt danh sách `kind` cho bản đầu.

## 14. Lộ trình C1–C9
Mỗi bước là một PR nhỏ, có test. Chi tiết đã làm ở các mục trên; nhật ký dựng từng bước ở bản cũ (link ở đầu tài liệu).

| Bước | Nội dung | Trạng thái |
|---|---|---|
| C1 | Phòng Tòa C greybox (16×22 ô, 2 cửa) là level dùng chung, cửa đi vào từ sảnh tầng 1 Tòa C (PD-090), nhiều người thấy nhau trong phòng | Đã merge (`classroom_room_test`) |
| C2 | Lõi thuần (`ClassRules`, `QuestionBank`, `ClassSchedule`, `ClassBot`), định dạng file câu hỏi, câu mẫu | Đã merge (`classroom_core_test`, `check_questions.py`) |
| C3 | `ClassSession` trên server và hiệp 1 online, NPC lấp cho đủ 12 | Đã merge (`classroom_session_test`, `classroom_online_test`) |
| C4 | Hiệp 2: giơ tay, đoán Đúng/Sai, tỉ lệ đoán | Đã merge (`classroom_round2_test`) |
| C5 | ~~Hiệp 3: đứng dậy chạy thảm, loại người~~ | **Bỏ** (chủ dự án, 24/11) |
| C6 | Thầy Toàn và thoại, câu vàng, điểm danh bất chợt, bục | Đã merge (`classroom_events_test`); thoại chờ chủ dự án duyệt |
| C7 | Ghi điểm phía server, bảng Tuần này (tổng) / Mọi lúc (cao nhất), sổ điểm, thủ khoa | Đã merge (`classroom_scores_test`) |
| C8 | Màn chiếu: `ProjectorClip`, câu xem clip; câu bắt chữ cần hình, chỉ vẽ khi được yêu cầu | Có một câu (tìm kiếm nhị phân, mục 9.1); còn lại chưa làm |
| C9 | Ngân hàng câu hỏi đầy đủ (khoảng 150 câu môn + 60 câu đời sống UIT), Claude soạn, chủ dự án duyệt | Chưa làm (hiện 67 câu; 6 câu UIT chờ chủ dự án xác nhận) |

**Chơi thử C1–C7** (server dev và hai client theo [NETWORK_DEV.md](NETWORK_DEV.md), vào phòng UIT):
1. Tới sảnh mở của Tòa C (lối vào phía tây, cạnh hai sân bóng rổ), bấm E "Vào Tòa C": vào sảnh tầng 1. Tới cửa CLC bên
   trái cổng torii, bấm E "Vào lớp học CLC". Trong lớp: camera cố định, bàn chặn, ghế đi xuyên được, nhân vật luôn vẽ trước
   ghế. Client thứ hai cũng vào: hai người thấy nhau. Ở cửa, E "Ra sảnh" về trước cửa CLC.
2. Tới gần thầy Toàn bấm E: thầy nói một câu. Trước ghế bấm E "Ngồi vào chỗ": sảnh chờ hiện thứ, môn, số bạn sẵn sàng,
   giây còn lại, số bạn thật và NPC, cột **Sổ điểm**. Ghế có người thì báo "Chỗ này có người ngồi rồi". Esc để đứng dậy.
3. **Vào học ngay** (hoặc đợi 60 giây): 11 NPC ngồi vào. Hiệp 1: đọc 3 giây, rồi phím 1–4 hoặc chuột; lật đáp án có % mỗi ô,
   bảng tạm top 5 và khoảng cách tới hạng trên. Giữa câu bấm Esc: thẻ "Rời lớp?" hiện, đồng hồ vẫn chạy; Enter để ở lại.
4. Hiệp 2 (câu 6–10): Space giơ tay; tới lượt thì chọn đáp án và thấy tỉ lệ cả lớp đoán; lượt người khác thì đoán 1 · Đúng /
   2 · Sai. Bấm Space sớm lúc đọc thì phải chờ 1 giây mới giơ được.
5. Câu vàng và điểm danh (mỗi loại khoảng 60% số buổi): chip "Câu vàng ×3 · sai -500"; "Điểm danh bất chợt!" với tên bị gọi,
   bấm Space trong 3 giây.
6. Sau câu 10: bục 6 giây (đúng look, hạng 1 giơ tay), rồi kết quả "Đã lưu · kỷ lục mới!", tổng tuần và hạng, buổi đạt, bảng
   xếp hạng Tuần này / Mọi lúc, và nút "Xem lại 2 câu hụt" nếu có câu sai. `python tools/playtest_report.py --db <uiters.db>` có bảng "Lớp học". Thủ khoa chỉ thấy
   từ tuần sau.
