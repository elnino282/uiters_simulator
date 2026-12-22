# Cộng đồng Discord: sổ tay vận hành

Tài liệu này dành cho chủ dự án và Moderator của server Discord "UITERS SIMULATOR Community". Cách dựng server bằng
công cụ, quyền của bot và cách gửi patch note nằm ở [tools/discord/README.md](../tools/discord/README.md) và
[DEPLOYMENT.md](DEPLOYMENT.md) mục 10; ở đây chỉ nói việc con người làm hằng ngày.

## 1. Nguyên tắc

- **Ít kênh, có người trả lời.** Một kênh trống làm server trông vắng. Chỉ mở kênh mới khi một chủ đề đã chiếm chỗ
  của kênh chung nhiều ngày liền.
- **Đội phát triển có mặt.** Mỗi ngày trả lời bài mới ở `bao-loi`, `gop-y` và `#help` một lần. Chậm một ngày vẫn hơn
  im lặng.
- **Ghi công người báo.** Khi một lỗi do người chơi báo được sửa, nhắc tên họ trong bài đó. Người được ghi công sẽ báo
  tiếp.
- **Chỉ ping người đã chọn nhận.** Chỉ dùng hai role thông báo: Game Updates (patch note) và Tournament Ping (giải
  đấu). Không dùng `@everyone`.
- **Tên trong game là tên công khai.** Không đăng email, mã tài khoản hay nội dung báo cáo ra kênh công khai.

## 2. Kênh nào để làm gì

| Nhóm | Kênh | Ai đăng |
|---|---|---|
| 📢 THÔNG TIN | `welcome`, `rules`, `how-to-play` | Đậu Đậu (tin mẫu từ `tools/discord/config.json`) |
| | `announcements` | Founder, Developer: tin lớn (mở cửa, sự kiện, bảo trì) |
| | `changelog` | Đậu Đậu, tự động sau mỗi lần deploy có ghi chú |
| 💬 CỘNG ĐỒNG | `general`, `introductions`, `student-life`, `screenshots` | Mọi người |
| 🎮 GAMEPLAY | `looking-for-game` | Mọi người: rủ chơi, kèm link mời vào phòng |
| | `minigames` và kênh riêng từng minigame | Mọi người; kênh riêng hiện khi chọn minigame đó ở onboarding hoặc ở "Kênh & Vai trò" |
| | `leaderboard` | Chỉ đội phát triển và Đậu Đậu |
| | `tournaments` | Đăng ký và kết quả giải |
| 🛠 HỖ TRỢ | `bao-loi`, `gop-y` (forum) | Mọi người, mỗi lỗi hoặc ý tưởng một bài |
| | `help` | Hỏi đáp nhanh: đăng nhập, cách chơi, liên kết Discord |
| | `playtest` | Beta Tester |
| 🔒 QUẢN TRỊ | `admin-log`, `mod-chat`, `deploy-log` | Đội quản trị |

## 3. Nhịp hằng tuần

| Khi nào | Việc | Ai |
|---|---|---|
| Mỗi ngày | Trả lời bài mới ở `bao-loi`, `gop-y`, `#help`; khi `#admin-log` báo có báo cáo mới thì xem `deploy/ctl.sh mod reports` | Developer, Moderator |
| Thứ Hai, 08:00 | Server game tự đăng bảng xếp hạng tuần ở `#leaderboard`; nhắc lại ở `#general` nếu có kỷ lục đáng khoe | Tự động, Moderator |
| Sau mỗi lần deploy | Kiểm tra patch note ở `#changelog` đã được Publish (mục 4) | Người deploy |
| Thứ Sáu | Đêm playtest: thử bản mới cùng Beta Tester, gom lỗi vào `bao-loi` | Developer |
| Thứ Bảy | Giải đấu hoặc buổi chơi chung (mục 7) | Moderator |
| Chủ nhật | Đổi tag trạng thái cho các bài đã xử lý trong tuần, đóng bài trùng | Moderator |

Lịch thứ Sáu và thứ Bảy là hai sự kiện mẫu lặp hằng tuần trong `tools/discord/config.json`, cạnh Đêm khai trương (một lần); cả ba chỉ được tạo trên Discord sau khi
chủ dự án duyệt ngày giờ (`"approved": true`, rồi `setup.mjs --apply-events`).

## 4. Patch note

- Viết 3–6 gạch đầu dòng tiếng Việt cho người chơi: có gì mới, sửa gì họ từng gặp. Không ghi tiêu đề PR, số PR, mã
  quyết định hay mã commit.
- Deploy kèm file ghi chú: `UITERS_PATCH_NOTES=notes.md deploy/deploy.sh`. Không có file thì không có tin nào được đăng.
- Tin nhắc role Game Updates và được Publish sang các server đang theo dõi `#changelog`. Nếu lúc deploy có dòng cảnh
  báo "publish", mở tin đó trên Discord và bấm **Publish** bằng tay.
- Lỗi nghiêm trọng vừa sửa xong: viết thêm một dòng ở `#announcements`, không ping lần hai.

## 5. Forum `bao-loi` và `gop-y`

**Tag.** Người đăng chọn một tag chủ đề; tag trạng thái chỉ Moderator gắn (bật "Chỉ người kiểm duyệt mới được gắn"
cho từng tag trạng thái).

| Forum | Tag chủ đề | Tag trạng thái |
|---|---|---|
| `bao-loi` | Bida, Bóng bàn, Cầu lông, Bóng rổ, Bóng đá, Piano, Lớp học, Campus, Khác | Đã ghi nhận → Đang sửa → Đã xong; Trùng |
| `gop-y` | Gameplay, Minigame, Giao diện, Âm thanh, Khác | Đã ghi nhận → Đang làm → Đã xong; Chưa làm |

**Cách xử lý một bài.**

1. Trong một ngày: trả lời, hỏi thêm nếu thiếu thông tin, gắn "Đã ghi nhận".
2. Lỗi tái hiện được: gắn "Đang sửa". Ý tưởng được chọn làm: gắn "Đang làm". Ý tưởng chưa làm: gắn "Chưa làm" và nói
   lý do trong một câu.
3. Bản sửa đã lên game: gắn "Đã xong", trả lời bài bằng một câu cảm ơn có tên người báo, rồi đóng bài.
4. Bài trùng: gắn "Trùng", dán link bài gốc, đóng bài.

Bài `gop-y` được nhiều 👍 thì ưu tiên xem trước; đặt 👍 làm phản ứng mặc định của forum.

**Hướng dẫn đăng bài** (dán vào "Hướng dẫn đăng bài" của `bao-loi`):

```text
Mỗi lỗi một bài. Trước khi đăng, tìm thử xem đã có ai báo chưa.
Tiêu đề: nói ngắn lỗi gì, ở đâu. Ví dụ: "Bida: bi cái đứng yên sau khi đánh".
Trong bài ghi: bạn đang làm gì, điều gì xảy ra, bạn mong điều gì, thiết bị và trình duyệt.
Có ảnh hoặc video thì càng tốt. Đừng đăng email hay mật khẩu.
```

**Bài mẫu ghim** (đăng một bài ở `bao-loi`, ghim lại và khóa):

```text
Tiêu đề: [Mẫu] Cách báo một lỗi

1. Minigame hoặc khu vực: (ví dụ Bóng bàn, sân trường, lớp học)
2. Bạn đã làm gì: (các bước, theo thứ tự)
3. Điều đã xảy ra:
4. Điều bạn mong xảy ra:
5. Thiết bị và trình duyệt: (ví dụ điện thoại Android, Chrome)
6. Ảnh hoặc video: (kéo thả vào bài)

Đội phát triển sẽ trả lời và gắn tag: Đã ghi nhận → Đang sửa → Đã xong.
```

Với `gop-y`, hướng dẫn đăng bài: "Mỗi ý tưởng một bài. Nói bạn muốn gì và vì sao. Thích ý tưởng của người khác thì
thả 👍 thay vì đăng bài mới."

## 6. Kiểm duyệt

- **Trên Discord:** AutoMod chặn spam, tin nhắc tên hàng loạt, tin lừa đảo và từ thô tục, rồi báo vào `#admin-log`. Moderator xử lý theo thứ
  tự: nhắc nhở, timeout, kick, ban. Mỗi lần timeout trở lên ghi một dòng ở `#mod-chat` (ai, vì sao).
- **Trong game:** khi có báo cáo mới, `#admin-log` hiện một dòng nhắc (số lượng và lý do, không có tên). Nội dung
  báo cáo xem bằng `deploy/ctl.sh mod reports`; các lệnh khóa chat, khóa tài khoản ở
  [DEPLOYMENT.md](DEPLOYMENT.md) mục 3. Người bị khóa hỏi ở Discord thì trả lời riêng, không tranh luận ở kênh chung.
- **Moderator mới:** bật xác thực hai lớp trước khi nhận role; bật "Yêu cầu 2FA cho thao tác kiểm duyệt" trong Cài đặt
  máy chủ → Thiết lập an toàn khi server có Moderator đầu tiên.
- **Khi bị raid:** bật Tạm dừng lời mời (Cài đặt máy chủ → Lời mời), xử lý xong mới mở lại.

## 7. Sự kiện và giải đấu

Tạo sự kiện bằng tính năng Sự kiện của Discord (người chơi bấm "Quan tâm" để được nhắc), không dùng kênh chữ riêng.
Mẫu thông báo giải, đăng ở `#tournaments` và nhắc role Tournament Ping:

```text
🎱 Giải bida UITERS tuần này
Thời gian: thứ Bảy, 20:00. Gặp nhau ở kênh thoại Tournament trước 5 phút.
Thể thức: loại trực tiếp, mỗi trận một ván. Tối đa 8 người, ai đăng ký trước được trước.
Đăng ký: trả lời tin này bằng tên trong game của bạn.
Kết quả: người thắng chụp màn hình kết quả và đăng vào đây.
```

Sau giải, đăng bảng kết quả ở `#tournaments` và một ảnh ở `#screenshots`.

## 8. Việc làm tay trên Discord

Những việc không có API hoặc là quyết định của chủ server. Làm một lần, theo thứ tự:

1. Tạo lại `tools/discord/.env` từ `.env.example` (không có file này thì deploy không đăng patch note).
2. Cài đặt máy chủ → Tích hợp: xác nhận app **UITERS SIMULATOR** còn trong server (huy hiệu Linked Roles cần nó).
3. Cài đặt máy chủ → Lời mời: link trong game phải "không bao giờ hết hạn, không giới hạn lượt"; xóa link thừa.
4. Dọn kênh trùng vai: gộp `find-friends` vào `looking-for-game`; bỏ kênh chữ `events` (dùng Sự kiện và
   `tournaments`); `leaderboard` tắt quyền Gửi tin nhắn của `@everyone`.
5. `#changelog` → Chỉnh sửa kênh → Quyền: thêm Đậu Đậu, bật **Quản lý tin nhắn** (để tự Publish patch note).
6. Forum `bao-loi`, `gop-y`: thêm tag trạng thái, phản ứng mặc định 👍, hướng dẫn đăng bài và bài mẫu ghim (mục 5).
7. Onboarding: kiểm tra kênh mặc định còn đúng sau khi đổi tên và gộp kênh.
8. Duyệt ngày giờ các sự kiện mẫu, rồi chạy `setup.mjs --apply-events`.
9. Trước khi mời rộng: mời 1–2 Moderator (mục 6) và đăng sẵn vài bài ở `introductions`, `screenshots`,
   `looking-for-game` để người mới không vào một server trống.

## 9. Mở cửa theo đợt

| Đợt | Mời ai | Điều kiện để sang đợt sau |
|---|---|---|
| 1 | Bạn bè và Beta Tester (khoảng 10–20 người) | Mục 8 xong; một đêm playtest đã chạy; không còn lỗi chặn người mới vào game |
| 2 | Một vài lớp và nhóm bạn ở UIT | Có ít nhất 1 Moderator ngoài chủ dự án; bài ở `bao-loi` được trả lời trong một ngày |
| 3 | Câu lạc bộ, fanpage, toàn trường | Một giải đấu đã tổ chức trọn vẹn; patch note ra đều |

Mỗi đợt mời bằng cùng link trong game, kèm một tin ở `#announcements` chào người mới.

**Ngưỡng để thêm công cụ.** Khoảng 100 người hoạt động mỗi tuần: cân nhắc một bot ghi nhật ký kiểm duyệt (hiện chỉ
dùng Đậu Đậu). Từ 500 thành viên: Discord mở Server Insights, dùng nó để xem kênh nào thật sự có người đọc trước khi
thêm hay bỏ kênh.
