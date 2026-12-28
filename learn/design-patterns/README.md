# Vấn đáp 9 pattern

Trang học tương tác để ôn thi vấn đáp 9 design pattern trong 6 giờ, gắn với code của UITERS SIMULATOR.

**Dùng:** mở `dist/index.html` bằng trình duyệt. Không cần cài đặt hay chạy server. Tiến độ lưu trong chính trình duyệt đó.

Mỗi pattern có ba chặng chính: hiểu bản chất, dùng trong game, vấn đáp. Đường chính chỉ nói ý chính, nhằm bốn câu thầy cô hay hỏi: là gì, vì sao dùng, dùng ở đâu, khác pattern nào. UML, sơ đồ tuần tự, code đầy đủ và phần báo cáo lệch code nằm ở tab **Đào sâu**, không bắt buộc và không tính vào tiến độ.

## Cấu trúc

| Chỗ | Nội dung |
|---|---|
| `content/<pattern>.mjs` | Bài học, sơ đồ, thẻ, trắc nghiệm, câu vấn đáp và rubric chấm của một pattern. Quy tắc viết: `content/SCHEMA.md` |
| `content/easy/<pattern>.mjs` | Đường chính cho người mới: câu chuyện, code rút gọn, ai làm gì, khi nào dùng, khác pattern nào, khung câu tập nói. Kèm code Java chạy từng dòng và lời dịch code game cho tab Đào sâu |
| `content/easy/base.mjs`, `terms.mjs` | Sáu bài nền tảng, hai bài đọc thêm và từ điển thuật ngữ |
| `content/compare.mjs` | Bảng so sánh các cặp pattern dễ nhầm, bài học và trang So sánh dùng chung |
| `content/general.mjs` | Lộ trình 360 phút, bảng tổng hợp, tình huống nhận diện, câu hỏi chung, chỗ tài liệu lệch nhau |
| `src/js/` | Giao diện, bộ chấm (`grader.js`), lịch ôn (`scheduler.js`), lưu tiến độ (`store.js`) |
| `src/sims/` | Mô phỏng gameplay của từng pattern |
| `assets/` | Ảnh game lấy từ báo cáo đồ án |
| `build.mjs` | Kiểm tra nội dung rồi gộp tất cả thành một file |

## Sửa và dựng lại

```bash
node build.mjs
```

Bước dựng trích code trực tiếp từ `game/` theo tên file và số dòng, rồi dừng nếu một class hay hàm được nhắc tới không còn trong code, nếu câu mẫu không đạt điểm theo rubric của chính nó, nếu đường chính dài quá mức cho phép, hoặc nếu lộ trình không đủ 360 phút. Đặt `BOOK_TXT=<bản text của Head First>` để đối chiếu thêm số trang sách.

## Kiểm thử

```bash
node --test test/
```

```bash
PLAYWRIGHT=<thư mục playwright-core> node test/ui.mjs
```

Lệnh đầu thử bộ chấm, lịch ôn và nội dung, đồng thời biên dịch và chạy thật mọi đoạn Java của phần cho người mới (bỏ qua nếu máy không có JDK; đặt `JAVA_BIN` nếu nằm chỗ khác). Lệnh sau thử các luồng chính trong Chromium.

## Chấm điểm

Máy chấm theo từ khóa của từng ý, nên có thể bỏ sót cách nói khác; người học tick lại được. Khi trang mở trên claude.ai, có thêm nút nhờ Claude chấm theo nghĩa. Không có khóa API nào trong trang.
