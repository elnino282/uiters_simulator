# Minigame Lớp học (Tòa C) – University Pixel Life

> Ngày 22/11/2026, sửa 23/11 và 24/11 (chủ dự án bỏ hiệp 3, buổi học còn 2 hiệp, 10 câu) · Trạng thái: **đang làm** (C1, C2 đã merge; C3 có code). Thiết kế kỹ thuật: **PD-067 (Accepted 23/11)**.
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
- [11. Ghi chú kỹ thuật cho bước sau](#11-ghi-chú-kỹ-thuật-cho-bước-sau)
- [12. Còn mở [MỞ]](#12-còn-mở-mở)
- [13. Phác thảo Figma (22/11)](#13-phác-thảo-figma-2211)
- [14. Lộ trình C1–C9](#14-lộ-trình-c1c9)

## 1. Quyết định từ brainstorm (22/11)
| # | Hạng mục | Quyết định |
|---|---|---|
| 1 | Kiểu chơi | **Cả lớp cùng thi kiểu Kahoot**: ai đúng và nhanh được nhiều điểm hơn; cuối buổi top 3 lên bục |
| 2 | Bắt đầu buổi | **Đổi 23/11:** bỏ "giờ học chính". Mọi buổi như nhau: có người ngồi vào thì **đếm ngược 60 giây**, thiếu người thì **NPC bạn học** lấp cho đủ **12** |
| 3 | Cách trả lời | **2 hiệp/buổi** (đổi 24/11: bỏ hiệp 3 chạy thảm): (1) bấm đáp án 4 ô màu · (2) **giơ tay giành quyền** (Space; sai thì nhường người thứ 2) |
| 4 | Nội dung câu hỏi | ~**70% IT dễ–vừa**, ~**30% đời sống UIT**; **đổi môn theo thứ** (mục 2) |
| 5 | Phần thưởng | **Sổ điểm + điểm danh** (đủ buổi → qua môn → **bằng khen** trong hồ sơ) + **danh hiệu trên đầu** cho top tuần (vd "Thủ khoa Mạng máy tính"). Không dùng phụ kiện cho lớp học |
| 6 | Chỗ ngồi | Chỉ để ngồi, **ai vào trước chọn trước**, không ảnh hưởng điểm |
| 7 | Vị trí | **Tòa C**, phòng nội thất đầu tiên của tòa C. Gần 2 sân bóng rổ sau tòa C, nên khu C thành điểm tụ tập |
| 8 | Bố cục phòng | **Phòng học CLC nhà C** theo UIT Tour 360 (mục 3) |
| 9 | Sự kiện ngẫu nhiên | Bản đầu có 2 sự kiện: **Điểm danh bất chợt** và **Câu hỏi vàng** (mục 8.1). Để sau: cúp điện, thầy ra ngoài |
| 10 | Độ dài buổi | **~4 phút**, **5 câu/hiệp**, tổng **10 câu** (đổi 24/11; trước là 15 câu, 3 hiệp) |
| 11 | Ngân hàng câu hỏi | **Bản đầu: Claude soạn sẵn bộ cố định** (~210 câu, chia theo môn), chủ dự án duyệt, lưu dạng file dữ liệu. Người chơi đóng góp câu hỏi: để sau |
| 12 | Giảng viên | **Một giảng viên NPC cố định** (nhân vật hư cấu, không dùng tên hay hình giảng viên thật), đọc câu hỏi và nói thoại vui |
| 13 | Thời gian trả lời | Hiệp 1: **10 giây** · Hiệp 2: **5 giây giành quyền + 8 giây trả lời** |
| 14 | Điểm thưởng | **Đổi 23/11:** bỏ buổi giờ chẵn ×2 và chuông. Điểm thưởng chỉ đến từ **câu ngẫu nhiên trong buổi** (câu vàng, mục 8.1) |
| 15 | Thử thách ngày | **Rút ngẫu nhiên chung** với các minigame khác; 3 thử thách trong ngày thuộc 3 minigame khác nhau. Mẫu: *đúng 6 câu trong một buổi* · *giành quyền giơ tay 3 lần*. Hệ thống thử thách ngày đã có từ 24/11 (GDD mục 2d, PD-070) |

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

Ngân hàng câu hỏi bản đầu: **6 môn × 25 câu = 150** + **60 câu đời sống UIT** ≈ **210 câu**. Mỗi môn chỉ dùng 1 ngày/tuần nên 25 câu đủ cho vài tuần mà không lặp nhiều. Ưu tiên rút câu mà người đó chưa gặp.

Sổ điểm theo môn:
- Mỗi buổi đúng **≥ 50%** = 1 buổi đạt của môn đó.
- **5 buổi đạt** → **qua môn** → bằng khen môn trong hồ sơ.
- **Danh hiệu tuần** theo môn: top 1 điểm tuần của môn → "Thủ khoa <môn>" (giữ đến hết tuần sau). Chủ nhật: "Thủ khoa Ôn tập".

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
  - Phòng nằm gọn trong khung 640×360 (40×22,5 ô), với **camera cố định** như phòng Tòa A (`toa_a_interior.tscn`).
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
| **So kè xã hội** | "Mình hơn bạn kia 200 điểm" | Bảng tạm sau mỗi câu; "cách hạng trên X điểm"; bục top 3; danh hiệu tuần trên đầu; người đứng xem ở cửa |
| **Bất ngờ** | "Ơ, câu vàng!" | Câu vàng, điểm danh bất chợt |
| **Hài thể chất** | "Ai giơ tay nhanh thế!" | Giơ tay giành quyền, đoán Đúng/Sai bạn đang trả lời, NPC ngủ gật |

Hai hiệp tăng dần độ "động": ngồi bấm → giơ tay giành quyền. (Hiệp 3 đứng dậy chạy thảm đã bỏ ngày 24/11.)

## 5. Nhịp buổi
**Cả buổi (đường cong căng thẳng):**

| Giai đoạn | Thời gian | Cảm giác | Nội dung |
|---|---|---|---|
| Sảnh chờ | 60 giây từ khi người đầu tiên ngồi | Háo hức | Chọn chỗ ngồi, chat; thầy bước vào, máy chiếu bật, công bố môn của ngày |
| Hiệp 1 – Khởi động | ~2 phút | Ấm máy | Ngồi bấm 4 ô màu, ai cũng được trả lời; có thể có câu xem clip; câu 5 là đuổi hình bắt chữ |
| Hiệp 2 – Giành quyền | ~1,5 phút | Căng | Phản xạ; một người trả lời, cả lớp đoán Đúng/Sai |
| Bục | ~20 giây | Vinh danh | Top 3 lên bục trước màn chiếu, sau đó là màn kết quả (GDD dòng 17) |

**Mỗi câu hỏi:**
1. **Đọc (3 giây):** thầy đọc, câu hỏi hiện lên nhưng **chưa có đáp án**. Như vậy điểm tốc độ đo tốc độ nghĩ, không đo tốc độ đọc tiếng Việt.
2. **Trả lời:** đáp án hiện ra, đồng hồ chạy (10 giây ở hiệp 1; 5 giây giơ tay + 8 giây trả lời ở hiệp 2).
3. **Lật đáp án (2 giây):** ô đúng sáng lên, kèm **% người chọn mỗi ô**.
4. **Bảng tạm (2 giây):** top 5, hạng của mình, "cách hạng trên X điểm".
5. **Một câu thoại** của thầy, theo kết quả câu vừa rồi (mục 8.3).

Mỗi câu mất khoảng 17–25 giây, 10 câu mất khoảng 3,5 phút. Cộng sảnh chờ và bục thì buổi học khoảng 4 phút.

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
- **Câu 5 là câu đuổi hình bắt chữ** (mục 9.3). Ngoài ra, hiệp 1 và hiệp 2 có tổng cộng 2–3 **câu xem clip** (mục 9.2). Cả hai loại vẫn trả lời bằng 4 ô và chấm điểm như câu thường của hiệp.

### 7.2 Hiệp 2 – Giơ tay giành quyền
- Câu hỏi hiện ra thì có **5 giây** để bấm Space giơ tay. Nhân vật giơ tay thật trong phòng.
- **Bấm trước khi câu hỏi hiện** thì bị khóa 1 giây, để chống bấm bừa.
- Người thứ nhất được trả lời trong **8 giây**. Sai thì người thứ 2 (theo thứ tự giơ tay) có 8 giây.
- **Cả lớp còn lại đoán Đúng/Sai** cho người đang trả lời. Phải khóa lựa chọn trước khi lật đáp án; đoán trúng được +100. Có cược thì 19 người kia cũng có lý do để căng thẳng theo, thay vì ngồi xem. Người đang trả lời thấy tỉ lệ đoán Đúng/Sai của cả lớp ngay trong lúc trả lời (quyết định 20).
- Không ai giơ tay: thầy tự trả lời ("Không ai à? Đáp án là…"), không ai được điểm.
- Thứ tự giơ tay tính theo **thời điểm server nhận** (server có quyền quyết định). Rủi ro độ trễ: xem mục 10.

## 8. Sự kiện, NPC bạn học, giảng viên
### 8.1 Sự kiện ngẫu nhiên
- **Điểm danh bất chợt:** tối đa 1 lần/buổi. Chỉ xảy ra trong lúc **lật đáp án hoặc bảng tạm**, không xảy ra lúc đang trả lời, để không tranh phím. Tên hiện lên → bấm "Có!" trong 3 giây.
- **Câu vàng:** tối đa 1 câu/buổi. Khi có câu vàng, đèn phòng tối đi và màn chiếu viền vàng.

### 8.2 NPC bạn học
- Lấp chỗ khi thiếu người, để lớp luôn trông đông. Tổng người thật và NPC luôn **ít nhất 12** (chốt 23/11).
- **4 tính cách**, mỗi tính cách có tỉ lệ đúng và cách hành xử riêng:

| Tính cách | Tỉ lệ đúng | Hành xử |
|---|---|---|
| Mọt sách | ~75% | Bấm nhanh, hay giơ tay ở hiệp 2 |
| Ngủ gật | ~40% | Bấm chậm, đôi khi lỡ điểm danh (để thầy có cớ nói đùa) |
| Hay giơ tay sai | ~50% | Giơ tay rất nhanh nhưng hay trả lời sai, tạo cơ hội cho người thứ 2 |
| Theo đám đông | ~55% | Trung bình ở mọi mặt (vai "chạy theo thảm đông người" đã bỏ cùng hiệp 3) |

- NPC được xếp hạng bình thường, nên bục có thể có NPC. Nhưng NPC **không nhận phần thưởng, danh hiệu, hay chỗ trên bảng xếp hạng server**. Tỉ lệ đúng tối đa ~75% để người chơi giỏi luôn thắng được NPC.

### 8.3 Giảng viên NPC (hư cấu)
Tên tạm trong phác thảo: **Thầy Biến** (hư cấu). Thoại ngắn (1 dòng), rút ngẫu nhiên theo sự kiện:
- Mở buổi.
- Chuỗi đúng 3 câu ("Bạn X hôm nay ăn gì mà giỏi vậy?").
- Cả lớp sai.
- Cả lớp đúng.
- Câu vàng.
- Không ai giơ tay.
- Kết buổi.

Thoại là dữ liệu, sửa được mà không cần sửa code.

## 9. Cảm giác và giao diện trong phòng
- **Màn chiếu là sân khấu:**
  - Vào buổi thì máy chiếu bật, màn chiếu trong phòng sáng lên. Màn chiếu chiếu được clip dựng trong game (mục 9.1).
  - Chữ 16 px trên màn chiếu trong phòng không đọc được, nên câu hỏi hiện trên **khung HUD kiểu "màn chiếu"** ở nửa trên màn hình. Khung theo UI v2: gỗ và sổ tay (GDD dòng 12).
- **Âm thanh:**
  - Tiếng máy chiếu bật.
  - Tích tắc 3 giây cuối.
  - "Ting" khi đúng, "bụp" khi sai.
- **Ánh sáng:** đèn tối đi khi có câu vàng. Ánh sáng cửa sổ theo buổi thật trong ngày (GDD dòng 13).
- **Người ngoài:** người đứng ở hành lang hoặc cửa nhìn vào thấy lớp đang thi (GDD dòng 11), nên lớp học tự quảng cáo cho mình.

### 9.1 Màn chiếu chiếu clip dựng trong game
Mục tiêu: màn chiếu không chỉ hiện chữ, mà "chiếu video" để lớp học sinh động hơn (quyết định 21).

**Vì sao không dùng file video:**
- PD-065 đã chốt không dùng file video.
- Bản Web đã khoảng 50 MB (`index.wasm` cộng `index.pck`).
- STYLE_GUIDE cấm ảnh chụp.
- Game không được tải gì qua mạng, nên cũng không nhúng YouTube được.

**Cách làm:**
- Mỗi "clip" là một hoạt hình pixel do code vẽ.
- Clip được vẽ trong một `SubViewport`. `ViewportTexture` của nó hiện cùng lúc ở 2 nơi:
  - **màn chiếu trong phòng**, khoảng 6×1,5 ô. Người vào sau, đứng xem ở cửa, cũng thấy (hành lang Tòa C chưa phải là level, nên người ở ngoài phòng không nhìn vào được);
  - **khung HUD "màn chiếu"**, phóng to bằng nearest-neighbor để đọc được.
- Clip được sinh **xác định từ (loại clip, seed, tham số)**:
  - server chỉ gửi seed, nên mọi máy chiếu cùng một clip;
  - đáp án đúng do lõi thuần tính ra, kiểm thử được;
  - gần như không tốn dung lượng, và nội dung không giới hạn.

### 9.2 Câu hỏi "xem clip"
Có 2 kiểu:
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

**Phác thảo:** màn 35.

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
- **Phác thảo:** màn 36.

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

## 11. Ghi chú kỹ thuật cho bước sau
Đây chưa phải thiết kế kỹ thuật. Thiết kế kỹ thuật cần một PD riêng.
- Đây là trò **nhiều người thi cùng lúc đầu tiên**. Hiện chỉ có Đối kháng bóng rổ 1v1 chạy trên server (`MatchSim`). Buổi học cần server điều khiển câu hỏi, đồng hồ, chấm điểm và thứ tự giơ tay.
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
  - `SubViewport` cộng `ViewportTexture`, cùng một texture hiện trên prop màn chiếu và trên khung HUD. Đây sẽ là màn hình đầu tiên trong game hiển thị nội dung thay đổi.
  - Bộ sinh clip là lõi thuần, nhận (loại, seed, tham số) và trả ra các bước vẽ và đáp án, nên kiểm thử được trên headless.
  - View chỉ vẽ lại các bước đó.
  - Không dùng file video, nên không đụng PD-065.
  - Thiết kế kỹ thuật ở **PD-067**, chủ dự án duyệt ngày 23/11.

## 12. Còn mở [MỞ]
- Vị trí cửa, tầng và số chỗ thật của phòng CLC (mục 3.1).
- Thử thách ngày và danh hiệu trên bảng tên đã có chung cho các minigame (24/11, GDD mục 2d, PD-070); lớp học sẽ có thử thách riêng khi C7 lưu điểm. Lớp học đã có thử thách riêng từ C7 (24/11). Danh hiệu tuần "Thủ khoa" đã có trên bảng tên (C7, chủ dự án chốt 24/11). Bằng khen và hồ sơ: vẫn chưa quyết.
- Minigame gõ code C++ ở phòng máy: chưa có trong GDD.
- Phòng: xác minh số hàng, số chỗ thật và kiểu cửa sau (mục 3.1).
- Màn chiếu, để sau:
  - "Bản tin UIT" khi chờ trong sảnh;
  - giờ chiếu phim ngoài giờ học;
  - file video thật: chỉ khi có clip được phép dùng, và phải có PD mới thay PD-065.
- Hình pixel cho câu đuổi hình bắt chữ: cần chủ dự án yêu cầu vẽ.
- Bộ clip của từng môn: chốt danh sách `kind` cho bản đầu.

## 13. Phác thảo Figma (22/11)
File `x5P1rmDvcDGn8Jp3A7Yxiz`, section `141:138` "Lớp học – minigame quiz phòng CLC Tòa C". Là bản phác thảo (greybox), **chưa duyệt**. Mỗi màn có một dòng chú thích ngay bên dưới.

| Node | Màn |
|---|---|
| 141:139 | Thành phần lớp học: nền phòng CLC `141:141` (16×22 ô theo tour 360, vẽ lại ngày 22/11; màn chiếu là lớp `Màn chiếu`), bạn học `141:297`, ô đáp án `141:345`, thảm hiệp 3 `141:346` (không dùng: hiệp 3 đã bỏ) |
| 142:142 | 25 Sảnh chờ |
| 142:410 | 26 Hiệp 1 (bấm đáp án) |
| 143:559 | 27 Hiệp 2 (giơ tay + đoán Đúng/Sai) |
| 143:858 | 28 Hiệp 3 (chạy thảm) — không làm (bỏ 24/11) |
| 144:1042 | 29 Lật đáp án + bảng tạm (+ điểm danh bất chợt) |
| 144:1379 | 30 Câu hỏi vàng |
| 145:1406 | 31 Bục + kết quả buổi |
| 150:1571 | 32 Hiệp 2 (bạn giành quyền) |
| 150:1873 | 33 Hiệp 3 (bạn bị loại) — không làm (bỏ 24/11) |
| 151:2005 | 34 Bảng xếp hạng (Tuần này / Mọi lúc, thủ khoa từng môn, bằng khen) |
| 162:2277 | 35 Câu hỏi xem clip |
| 162:2593 | 36 Đuổi hình bắt chữ IT |

## 14. Lộ trình C1–C9
Mỗi bước là một PR nhỏ, có test, và dừng ở cổng duyệt trước khi sang bước sau. Chỉ bắt đầu C1 khi PD-067 được duyệt.

| Bước | Nội dung | Cổng duyệt |
|---|---|---|
| C1 | Phòng Tòa C greybox (16×22 ô, 2 cửa) là level dùng chung, cửa đi vào từ campus, nhiều người thấy nhau trong phòng | Đi vào và ra được. **Code xong 23/11** (`toa_c_classroom.tscn`, `classroom_room_test`); ghế vẽ bằng code theo ảnh ghế thật (`prop_class_chair_{back,front}_v01`, chủ dự án duyệt 23/11), chờ chơi thử |
| C2 | Lõi thuần (`ClassRules`, `QuestionBank`, `ClassSchedule`, `ClassBot`), định dạng file câu hỏi, khoảng 30 câu mẫu, test | Test xanh. **Code xong 23/11** (`classroom_core_test`, `check_questions.py`, 30 câu mẫu; 6 câu UIT chờ chủ dự án xác nhận ở C9) |
| C3 | `ClassSession` trên server và hiệp 1 online (HUD theo màn 25, 26, 29), NPC lấp cho đủ 12 | Chơi thử hiệp 1. **Code xong 23/11** (buổi chỉ có hiệp 1, 5 câu; NPC ngồi trên ghế; `classroom_session_test`, `classroom_online_test`), chờ chơi thử (mục 14.2) |
| C4 | Hiệp 2: giơ tay, đoán Đúng/Sai, tỉ lệ đoán (màn 27, 32) | Chơi thử. **Code xong 24/11** (`classroom_session_test`, `classroom_round2_test`; mục 14.4), chờ chơi thử |
| C5 | ~~Hiệp 3: đứng dậy chạy thảm, loại người~~ | **Bỏ khỏi kế hoạch** (chủ dự án, 24/11). Buổi học còn 2 hiệp × 5 câu |
| C6 | Thầy Biến và thoại, câu vàng (màn 30), điểm danh bất chợt, bục | Chơi thử. **Code xong 24/11** (`classroom_events_test`; mục 14.5), chờ chơi thử và duyệt thoại |
| C7 | Ghi điểm phía server, bảng Tuần này (tổng) / Mọi lúc (cao nhất), sổ điểm, thủ khoa (màn 31, 34) | Test và chơi thử. **Code xong 24/11** (`classroom_scores_test`; mục 14.3), chờ chơi thử |
| C8 | Màn chiếu: `SubViewport`, `ProjectorClip`, câu xem clip (màn 35); câu bắt chữ (màn 36) cần hình, chỉ vẽ khi được yêu cầu | Chơi thử |
| C9 | Ngân hàng câu hỏi đầy đủ (khoảng 150 câu môn + 60 câu đời sống UIT), Claude soạn, chủ dự án duyệt | Chủ dự án duyệt nội dung |

### 14.0 Lõi C2 (23/11)
- **Mã nguồn:** `game/scripts/minigames/classroom/core/`. Chưa có node và chưa nối vào game; C3 sẽ dùng các lớp này trong `ClassSession` trên server.
  - `ClassParams`: bảng điểm mục 6, sĩ số tối thiểu, ngưỡng sổ điểm, số liệu 4 tính cách NPC. Lưu ở `data/minigames/classroom/classroom.tres`.
  - `ClassRules`: tính điểm từng hiệp, câu vàng, điểm danh, sổ điểm.
  - `ClassSchedule` và `ClassSubject`: lịch môn ở `data/minigames/classroom/class_schedule.tres`. Ngày đổi lúc 0 giờ giờ Việt Nam.
  - `QuestionBank` và `ClassQuestion`: đọc và kiểm chặt file câu hỏi, rút câu cho buổi học.
  - `ClassBot`: NPC bạn học theo tính cách, có seed riêng nên chơi lại y hệt.
- **Định dạng câu hỏi (format 1):** mỗi môn một file `data/minigames/classroom/questions/<môn>.json`. Mã môn gồm `prog`, `dsa`, `net`, `db`, `os`, `ai` và `uit` (đời sống UIT).
  - Khung file: `{"format": 1, "subject": "net", "questions": [...]}`.
  - Mỗi câu gồm:
    - `id`: dạng `q_<môn>_NNN`, không trùng;
    - `kind`: tạm thời chỉ có `text`; `clip` và `rebus` thêm ở C8;
    - `text`: tối đa 140 ký tự;
    - `choices`: 4 đáp án khác nhau, mỗi đáp án tối đa 48 ký tự;
    - `answer`: số thứ tự đáp án đúng, từ 0 đến 3;
    - `note`: ghi chú cho người duyệt, không hiện trong game.
  - CI kiểm bằng `python tools/check_questions.py --check`, cùng luật với loader.
- **Rút câu:**
  - Mỗi buổi 10 câu (từ 24/11; trước là 15): 7 câu môn của ngày và 3 câu UIT. Chủ nhật lấy 5 câu trộn 6 môn và 5 câu UIT.
  - Ưu tiên câu cả lớp chưa gặp, và mỗi lần rút thì xáo lại thứ tự đáp án.
  - Môn thiếu câu thì lấy bù từ môn khác. Ngân hàng hiện có 66 câu nên buổi nào cũng đủ 10 câu.

### 14.1 Chơi thử C1
1. Chạy server dev và vào game (theo [NETWORK_DEV.md](NETWORK_DEV.md)), đăng nhập, vào phòng UIT.
2. Đi tới sảnh mở của Tòa C (lối vào phía tây, cạnh hai sân bóng rổ). Đứng ở khe sảnh, lời nhắc hiện "Vào lớp học CLC"; bấm E.
3. Trong lớp: camera cố định thấy cả phòng; mình đứng cạnh cửa trước, quay mặt vào lớp. Thấy màn chiếu, một bảng trắng bên phải,
   bàn giảng viên và bàn gỗ ở góc cửa sổ, 6 hàng bàn, lối đi giữa, cửa sau ở cuối tường trái.
4. Đi qua lối giữa và giữa các hàng bàn: bàn chặn, ghế đi xuyên được; không ra khỏi tường. Đứng ở ghế nào (cả ghế giảng
   viên) thì nhân vật luôn vẽ trước ghế, mặt ghế không đè lên người; đứng sát sau một bàn thì bàn che chân. Ghế sinh viên
   nhìn từ phía sau (tựa lưng navy, tay vịn đen, khung inox đế trượt), ghế giảng viên nhìn từ phía trước.
5. Mở client thứ hai cùng phòng, cũng vào lớp: hai người thấy nhau, tên trên đầu và bong bóng chat hiện bình thường.
6. Đứng ở cửa trước hoặc cửa sau, lời nhắc "Ra ngoài"; bấm E thì về campus ở khe sảnh Tòa C, quay mặt ra ngoài.

### 14.2 C3: buổi học hiệp 1 online (23/11)
**Cách chạy** (chi tiết ở PD-067 và [ARCHITECTURE.md](ARCHITECTURE.md)):
- **Server** (`ServerClassroom`) giữ một `ClassSession` cho mỗi phòng mạng.
  - Ghế: ai ngồi trước được trước. Server chỉ cho ngồi khi người chơi đang ở trong lớp và đứng gần ghế đó.
  - Người thật đầu tiên ngồi xuống thì bắt đầu đếm ngược 60 giây. Nếu mọi người đứng dậy hết thì dừng đếm.
  - **Vào học ngay (audit Sprint 3, 24/11):** người đang ngồi bấm nút này ở sảnh chờ. Khi mọi người thật đang ngồi đều đã bấm thì buổi học mở ngay, NPC lấp chỗ như thường. Một mình thì bấm là vào. Người đã bấm mà đứng dậy thì không còn chặn người khác. Không ai bấm thì vẫn đợi đủ 60 giây.
  - Hết giờ đếm: NPC ngồi vào các ghế trống cho đủ 12 người, mỗi NPC có tên "Bot <tính cách>".
  - Buổi học ở C3 chỉ có **hiệp 1, gồm 5 câu**. Mỗi câu: đọc 3 giây (chưa hiện đáp án) → 10 giây trả lời → lật đáp án 2 giây → bảng tạm 2 giây.
  - Sau câu 5: màn kết quả 10 giây (hạng, đúng mấy câu, có đạt buổi không), rồi mở sảnh chờ mới. NPC rời lớp, người thật vẫn ngồi.
  - Ai ngồi vào khi lớp đang học thì xem, và học từ buổi sau.
  - Nếu không còn người thật nào ngồi, buổi học dừng ngay.
- **Client** (`ClassroomWiring`):
  - Đi tới trước ghế, bấm **E "Ngồi vào chỗ"** để ngồi. Nhân vật ngồi quay lên bảng và không đi lại được.
  - HUD thay đổi theo từng giai đoạn: sảnh chờ (màn 25) → câu hỏi (màn 26, phím **1–4** hoặc bấm chuột, chỉ chọn được một lần) → lật đáp án và bảng tạm (màn 29) → kết quả.
  - **Esc** để đứng dậy.
  - NPC được vẽ ngồi trên ghế. Người khác trong phòng thấy bạn ngồi, và bạn cũng thấy họ ngồi.
- **Ngân hàng câu hỏi (24/11):** 66 câu: mỗi môn 10 câu, thêm 6 câu về UIT.
- **Để sau:**
  - hiệp 2: đã có ở C4 (mục 14.4); hiệp 3 (C5) đã bỏ ngày 24/11;
  - Thầy Biến, câu vàng, điểm danh, bục: đã có ở C6 (mục 14.5);
  - ghi điểm và sổ điểm: đã có ở C7 (mục 14.3), kể cả cột "Sổ điểm" của màn 25.

**Chơi thử C3:**
1. Chạy server dev và vào game (theo [NETWORK_DEV.md](NETWORK_DEV.md)), đăng nhập, vào phòng UIT, rồi vào lớp CLC ở Tòa C.
2. Đi tới trước một ghế bất kỳ: lời nhắc hiện "Ngồi vào chỗ" (không có icon con mắt trên ghế). Bấm E: nhân vật ngồi quay lên bảng, tựa lưng che nửa người dưới.
3. HUD bên trái hiện "Lớp học", thứ và môn hôm nay, "Tự mở · tối thiểu 12", đồng hồ "Vào học sau" đếm từ 1:00, và số người.
4. Bấm **Vào học ngay** (hoặc đợi hết 60 giây): 11 NPC ngồi vào các ghế trống. Câu 1 hiện, ban đầu chưa có đáp án, sau 3 giây mới hiện 4 ô màu A–D.
5. Bấm phím 1–4 (hoặc bấm chuột): ô đã chọn giữ màu, các ô còn lại chuyển xám đặc. Chip "x/12 đã trả lời" tăng dần.
6. Hết giờ: bảng đáp án hiện % người chọn mỗi ô, ô đúng có nhãn "Đúng", và điểm của bạn. Kèm theo là bảng tạm top 5, hạng của bạn và khoảng cách tới hạng trên.
7. Sau câu 5: màn "Hết giờ học!" với hạng và số câu đúng, đếm "Buổi mới sau 10 giây". Sau đó NPC rời lớp và sảnh chờ đếm lại.
8. Client thứ hai cùng phòng vào lớp và ngồi ghế bên cạnh: client kia thấy nhân vật này ngồi. Nếu bấm E ở ghế đã có người, sẽ hiện thông báo "Chỗ này có người ngồi rồi".
9. Bấm Esc: nhân vật đứng dậy trước ghế và đi lại được.

### 14.3 C7: lưu điểm, bảng xếp hạng, sổ điểm, Thủ khoa (24/11)
**Cách chạy** (PD-067 điểm 7; chi tiết ở [ARCHITECTURE.md](ARCHITECTURE.md) "Lớp học C7"):
- Hết buổi, server tự lưu điểm của **từng người thật** học tới cuối buổi, theo môn của buổi đó. NPC không được lưu. Người đứng dậy giữa buổi không được lưu.
- **Tuần này** = tổng điểm các buổi trong tuần của môn (thứ Hai 00:00 giờ Việt Nam). **Mọi lúc** = điểm cao nhất của một buổi.
- **Sổ điểm:** buổi đúng từ 50% số câu là một buổi đạt; đủ 5 buổi đạt của một môn là qua môn. Tính từ điểm đã lưu, không có bảng dữ liệu riêng.
- **Thủ khoa:** người đứng đầu tổng điểm **tuần trước** của một môn mang danh hiệu "Thủ khoa <tên ngắn của môn>" trên bảng tên suốt tuần này (ví dụ "Thủ khoa Mạng", "Thủ khoa Ôn tập"). Có nhiều môn thì lấy môn đầu theo thứ tự trong tuần. Danh hiệu này được ưu tiên hơn "Chăm chỉ".
- **Màn hình:** sảnh chờ có cột **Sổ điểm** bên phải (buổi đạt x/5 hoặc "Đã qua môn", điểm cao nhất, tổng tuần và hạng, thủ khoa tuần trước). Màn kết quả ghi "Đã lưu · kỷ lục mới!" hoặc "Đã lưu · cao nhất …", tổng tuần và hạng, số buổi đạt, kèm bảng xếp hạng hai tab bên phải.
- **Thử thách ngày** có thêm: "Lớp học: học trọn một buổi", "Lớp học: đúng 5 câu trong một buổi" (3 câu khi buổi còn 5 câu; đổi thành 5 từ C4).
- **Chưa có:** bằng khen khi qua môn (chưa có màn hồ sơ để hiện).

**Chơi thử C7:**
1. Vào lớp CLC, ngồi xuống: bên phải có **Sổ điểm** của môn hôm nay, lần đầu ghi "Buổi đạt 0/5", "Cao nhất: chưa có".
2. Bấm **Vào học ngay**, trả lời 5 câu. Màn kết quả: "Đã lưu · kỷ lục mới!", "Tuần này: … điểm · hạng 1", "Buổi đạt 1/5" (nếu đúng từ 3 câu), bên phải là bảng xếp hạng có tên bạn; bấm **Mọi lúc** để đổi tab.
3. Sảnh chờ mới: Sổ điểm đã cập nhật. Học thêm một buổi: tổng tuần cộng dồn, "Cao nhất" giữ buổi tốt nhất.
4. `python tools/playtest_report.py --db <uiters.db>` có bảng "Lớp học".
5. Thủ khoa chỉ thấy từ tuần sau: tài khoản đứng đầu tổng điểm tuần này của một môn sẽ có nhãn "Thủ khoa …" trên bảng tên.

### 14.4 C4: hiệp 2, giơ tay giành quyền (24/11)
**Cách chạy** (luật ở mục 7.2 và bảng điểm mục 6; chi tiết ở [ARCHITECTURE.md](ARCHITECTURE.md) "Lớp học C4"):
- Buổi học giờ có đủ 10 câu: câu 1–5 là hiệp 1, câu 6–10 là hiệp 2.
- Mỗi câu hiệp 2: đọc 3 giây → **5 giây giơ tay** (Space hoặc nút "Giơ tay") → người giơ tay đầu có **8 giây** trả lời, những người đang học còn lại bấm **1 (Đúng)** hoặc **2 (Sai)** để đoán → nếu sai hoặc hết giờ thì nghỉ 1,5 giây rồi tới người giơ tay thứ hai → lật đáp án 3,5 giây → bảng tạm.
- Các chi tiết chốt khi code (chưa có trong thiết kế, cần chủ dự án xem lại khi chơi thử):
  - **Người giơ tay thứ hai làm cửa sổ giơ tay đóng ngay**, vì chỉ hai người đầu được trả lời.
  - Bấm Space trong lúc đọc câu hỏi: bị khóa 1 giây kể từ lúc được phép giơ tay.
  - **Sổ điểm ở hiệp 2:** một câu tính là "đúng" cho người trả lời đúng **hoặc đoán trúng** ở một lượt của câu đó (mỗi câu tính một lần). Nếu chỉ tính người trả lời thì gần như không ai đạt nổi 50% của 10 câu.
  - Người đang trả lời rời ghế: lượt đó kết thúc, chuyển cho người thứ hai nếu có.
  - Hết giờ mà chưa trả lời: 0 điểm (không tính là sai), vẫn chuyển lượt.
- NPC giơ tay rất nhanh (nhóm "Hăng hái" từ 0,25 giây), nên người thật phải bấm ngay mới giành được lượt. Số này nằm trong `classroom.tres`, chỉnh sau playtest.
- Trong phòng, người giơ tay có một **dấu bàn tay** cạnh đầu (vàng: đang giơ; đỏ gạch: đang trả lời). Nhân vật chưa có khung hình giơ tay.

**Chơi thử C4:**
1. Vào lớp CLC, ngồi, bấm **Vào học ngay**. Trả lời 5 câu hiệp 1 như trước.
2. Câu 6: chip ghi "Hiệp 2 · Giơ tay giành quyền". Hết 3 giây đọc, bốn đáp án hiện ra (chưa bấm được) và có nút **Giơ tay · Space**. Bấm Space ngay: nút đổi thành "Đã giơ tay · thứ 1" (hoặc thứ 2), dòng dưới ghi thứ tự giơ tay.
3. Tới lượt bạn: bốn ô đáp án bấm được, chip "Cả lớp đoán: Đúng x · Sai y" đổi dần. Chọn một đáp án.
4. Lượt của người khác: hai nút **1 · Đúng** và **2 · Sai**; bấm một lần là khóa.
5. Màn lật đáp án: đáp án đúng, từng lượt ("Lượt 1 · Bot …: chọn B, sai (−300)"), cả lớp đoán thế nào, và "Câu này của bạn: +100 điểm".
6. Thử bấm Space sớm trong lúc đọc: tới lúc giơ tay, phải chờ 1 giây mới giơ được.
7. Hết câu 10: màn kết quả ghi "… · 10 câu" và "Đúng x/10 câu".

### 14.5 C6: thầy Biến, câu vàng, điểm danh, bục (24/11)
**Cách chạy** (thiết kế ở mục 8; chi tiết ở [ARCHITECTURE.md](ARCHITECTURE.md) "Lớp học C6"):
- **Câu vàng:** mỗi buổi có nhiều nhất một câu, không bao giờ là câu 1. Trả lời đúng được nhân 3 điểm của câu đó (không nhân thưởng chuỗi); trả lời sai bị −500; không trả lời thì 0 điểm. Có thể rơi vào hiệp 1 hoặc hiệp 2.
- **Điểm danh bất chợt:** mỗi buổi nhiều nhất một lần, hiện ở bảng tạm của một câu (bảng đó kéo dài 3 giây). Thầy gọi tên một người thật trong buổi, và thêm một NPC nếu lớp có NPC. Người bị gọi bấm **Space** hoặc nút **Có!** trong 3 giây; không kịp thì −200.
- **Thầy Biến** (hư cấu) đứng cạnh bàn giảng viên. Thầy nói một câu ngắn khi: mở buổi, có bạn đúng 3 câu liền, cả lớp sai, cả lớp đúng, tới câu vàng, không ai giơ tay, điểm danh, có bạn vắng khi điểm danh, kết buổi. Câu thoại hiện ở bong bóng trên đầu thầy (ai đứng trong lớp cũng thấy) và ở một thanh dưới cùng HUD của người đang ngồi.
- **Bục:** sau câu cuối, top 3 hiện trên bục trong 6 giây (NPC có thể lên bục), rồi tới màn kết quả. Từ 29/11 (đồng bộ nhân vật S6) mỗi bậc có paperdoll ×2 đúng look: người thật theo `avatar_json` server gửi trong dòng `top` (`look`), NPC theo `look_seed` như lúc ngồi; hạng 1 giơ tay.
- Các số chốt khi code, chủ dự án xem lại khi chơi thử: **60%** số buổi có câu vàng, **60%** số buổi có điểm danh (`golden_chance`, `roll_call_chance` trong `classroom.tres`); bục 6 giây (thiết kế ghi khoảng 20 giây cho cả bục và kết quả; kết quả hiện 10 giây).
- **Thoại** nằm trong `game/data/minigames/classroom/teacher_lines.tres`, mỗi sự kiện 2–3 câu. Đây là **bản nháp do Claude viết, cần chủ dự án duyệt hoặc sửa**; sửa file là đổi thoại, không cần sửa code. Câu của sự kiện "chuỗi đúng" và "vắng điểm danh" có một `%s` là tên người chơi.
- **Chưa có:** đèn phòng tối đi và màn chiếu viền vàng khi có câu vàng (phòng chưa có lớp ánh sáng); nhân vật bước lên bục trong phòng; thoại riêng cho từng môn.

**Chơi thử C6:**
1. Vào lớp CLC: **thầy Biến** đứng ở phía trên, cạnh bàn giảng viên. Tới gần bấm E: thầy nói một câu.
2. Ngồi và bấm **Vào học ngay**: thanh dưới cùng ghi "Thầy Biến: …" (câu mở buổi), vài giây thì ẩn.
3. Khi gặp câu vàng: chip tên môn đổi thành chip tối chữ vàng **"Câu vàng ×3 · sai -500"**, thầy nhắc "câu vàng". Trả lời đúng: điểm nhân ba; sai: −500.
4. Khi có điểm danh: dưới bảng tạm hiện "Điểm danh bất chợt!" và tên người bị gọi. Nếu có tên bạn: bấm **Space** trong 3 giây, thông báo "Điểm danh: có mặt". Thử không bấm ở buổi khác: "Điểm danh: vắng, trừ 200 điểm" và thầy nhắc tên bạn.
5. Sau câu 10: **Bục vinh danh** với ba bậc, nhân vật đứng trên mỗi bậc (đúng quần áo, mũ, kính của từng người; hạng 1 giơ tay), tên và điểm top 3, "Hạng của bạn: n/12", rồi màn kết quả.
6. Không phải buổi nào cũng có câu vàng và điểm danh (60% mỗi loại).
