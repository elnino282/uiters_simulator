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
| | `minigames` | Mọi người: mọi minigame dùng chung kênh này. Bảy kênh riêng (`pool`, `ping-pong`, `badminton`, `basketball`, `football`, `piano`, `classroom`) đang ẩn, chỉ Founder và Đậu Đậu thấy |
| | `leaderboard` | Đậu Đậu, tự động mỗi thứ Hai (đã khóa) |
| | `tournaments` | Đăng ký và kết quả giải |
| 🛠 HỖ TRỢ | `bao-loi`, `gop-y` (forum) | Mọi người, mỗi lỗi hoặc ý tưởng một bài |
| | `help` | Hỏi đáp nhanh: đăng nhập, cách chơi, liên kết Discord |
| | `lien-he` | Mọi người mở chủ đề riêng tư; chỉ người mở, người được nhắc tên và đội quản trị đọc được |
| | `playtest` | Beta Tester |
| 🔒 QUẢN TRỊ | `admin-log`, `mod-chat`, `deploy-log` | Đội quản trị |

Năm kênh của THÔNG TIN và `leaderboard` đã khóa: `@everyone` đọc và thả cảm xúc được, nhưng không gửi tin và không tạo
hay viết trong thread. THÔNG TIN chỉ có Đậu Đậu, Developer và Founder đăng; `leaderboard` chỉ có Đậu Đậu và Founder.
Kiểm tra: chạy `node tools/discord/setup.mjs` (chỉ đọc), không có dòng `PROPOSE` nào về quyền của các kênh này.

## 3. Nhịp vận hành

Chỉ gồm những việc một người giữ được đều. Hứa ít mà làm đủ tốt hơn hứa nhiều rồi bỏ.

| Khi nào | Việc |
|---|---|
| Mỗi ngày | Xem `#admin-log`: có báo cáo chưa xử lý thì đọc ở trang quản trị (hoặc `deploy/ctl.sh mod reports`). Trả lời bài mới ở `bao-loi`, `gop-y` và `#help`, đổi tag trạng thái (mục 5) |
| Mỗi bản phát hành | Viết patch note, deploy xong thì xem tin ở `#changelog` đã được Publish (mục 4) |
| Mỗi tháng một lần | Một buổi chơi chung có giờ hẹn (mục 7) |

Tự động, không cần làm gì: bảng xếp hạng tuần ở `#leaderboard` (thứ Hai, 08:00), lời nhắc ở `#admin-log` khi có báo cáo
mới và mỗi ngày một lần khi còn báo cáo chưa xử lý.

Chỉ chuyển buổi chơi chung sang hằng tuần khi người chơi tự quay lại: hai buổi liên tiếp đều có người ngoài đội tham gia.
`tools/discord/config.json` có ba sự kiện mẫu: Đêm khai trương (một lần), giải bida thứ Bảy và đêm playtest thứ Sáu (hằng
tuần). Sự kiện chỉ được tạo trên Discord sau khi chủ dự án duyệt ngày giờ (`"approved": true`, rồi
`setup.mjs --apply-events`); hai sự kiện hằng tuần để nguyên chưa duyệt cho tới lúc đó.

## 4. Patch note

- Viết 3–6 gạch đầu dòng tiếng Việt cho người chơi: có gì mới, sửa gì họ từng gặp. Không ghi tiêu đề PR, số PR, mã
  quyết định hay mã commit.
- Deploy kèm file ghi chú: `UITERS_PATCH_NOTES=notes.md deploy/deploy.sh`. Không có file thì không có tin nào được đăng.
  Ghi chú được kiểm tra trước khi dựng bản; có lỗi thì deploy dừng lại, sửa rồi chạy lại.
- Bản thứ hai trong cùng một ngày: thêm `UITERS_PATCH_NOTES_NO_PING=1` để đăng mà không nhắc role.
- Nếu cuối deploy có dòng `patch note result UNKNOWN`: xem `#changelog` trước, chỉ gửi lại khi tin chưa có
  ([tools/discord/README.md](../tools/discord/README.md), mục Patch notes).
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

**AutoMod đang chạy trên server.** Cả sáu quy tắc đều báo vào `#admin-log`; không quy tắc nào tự timeout hay ban:

| Quy tắc | Bắt gì | Chặn tin |
|---|---|---|
| UITERS · Spam | Tin Discord cho là spam | Có |
| UITERS · Lừa đảo | Nitro và quà tặng giả, tên miền giả Discord và Steam | Có |
| Chặn các từ thường bị gắn cờ | Danh sách từ có sẵn của Discord (tiếng Anh) | Có |
| Chặn các từ trong Tên Hồ Sơ Thành Viên | Tên giả đội quản trị, vài từ tục, chỉ khi khớp nguyên từ ("Đèn Lồng" không bị chặn) | Người đó không chat được tới khi đổi tên |
| UITERS · Mention spam | Tin nhắc hơn 6 người hoặc role, và raid nhắc tên | Có |
| UITERS · Tiếng Việt | Từ tục nặng, "việc nhẹ lương cao", cờ bạc, link mời server khác | Chưa, chỉ báo (mục 8, việc 4) |

Quản trị viên luôn được miễn, nên muốn thử thì dùng tài khoản thường.

**Đường vào.** Mức xác minh Trung bình; thành viên thường không tạo được link mời và không dùng được app ngoài; `#general`
và `#looking-for-game` có chế độ chậm 5 giây. Link mời chính thức là <https://discord.gg/MAzgd4v8MP>, vào `#welcome`. Giữ
link cũ `Ub6SKEUkWq` vì bản game đã cài còn dùng.

**Ai làm gì trên Discord.**

| Việc | Moderator | Chủ dự án |
|---|---|---|
| Nhắc nhở, xóa tin, đóng và khóa thread hoặc bài forum, timeout | Có | Có |
| Kick, ban | Không: timeout trước, rồi báo chủ dự án ở `#mod-chat` | Có |
| Tạm dừng lời mời khi bị raid (Cài đặt máy chủ → Lời mời) | Không: báo chủ dự án ngay | Có |
| Báo cáo trong game, khóa chat, khóa tài khoản game | Không (cần quyền vào trang quản trị) | Có |

Mỗi lần timeout trở lên ghi một dòng ở `#mod-chat` (ai, vì sao). Moderator mới bật xác thực hai lớp trước khi nhận role;
server đã bắt buộc 2FA cho thao tác kiểm duyệt.

**Báo cáo trong game.** `#admin-log` chỉ hiện số lượng và lý do, không có tên. Nội dung xem
và xử lý ở mục Báo cáo của trang quản trị ([DEPLOYMENT.md](DEPLOYMENT.md) mục 11); khi trang chưa bật thì dùng `deploy/ctl.sh mod reports` và
`mod done <số báo cáo>` (mục 3). Mọi lần khóa ghi lại trong Nhật ký, kèm lý do nếu làm trên trang.
Khi khóa tài khoản, chọn **Lý do người chơi thấy**: màn khóa trong game hiện lý do đó, thời điểm mở lại, mã tài khoản và email
hỗ trợ; ghi chú nội bộ thì không. Thư hỏi về khóa có kèm mã tài khoản để tra ở mục Người chơi.
Người bị khóa hỏi ở Discord thì mời họ mở chủ đề riêng tư ở `#lien-he`, không tranh luận ở kênh chung.

**Gỡ bảng xếp hạng theo yêu cầu.** Bài ở `#leaderboard` không tự đổi khi người chơi đổi tên hoặc xóa tài khoản. Khi có
người yêu cầu (qua email ở trang Quyền riêng tư), hoặc sau khi đặt lại một cái tên xấu: mở
`#leaderboard`, xóa bằng tay mọi bài còn tên đó. Server không đăng lại tuần đã đăng; bài tuần sau lấy tên mới.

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

## 8. Việc còn mở trên Discord

Làm theo thứ tự này. Xong việc nào thì xóa việc đó khỏi danh sách; trước mỗi đợt mời (mục 9), chạy lại
`node tools/discord/setup.mjs` (chỉ đọc) và xem các dòng `PROPOSE` và `WARNING` (có `WARNING` là tool chưa đọc được hết).

1. **Thử huy hiệu Discord bằng một tài khoản thật.** App UITERS SIMULATOR đã ở trong server với quyền 0, sáu vai trò đã có
   điều kiện ([tools/discord/README.md](../tools/discord/README.md), mục Huy hiệu Discord). Đừng xóa app này khỏi server:
   lần trước app không còn trong server thì sáu vai trò cũng không có điều kiện.
   *Kiểm tra:* liên kết Discord trong game (Cài đặt → Liên kết), rồi trên Discord bấm tên server → Vai trò được liên kết, và nhận đúng một vai trò năm học.
2. **Buổi chơi chung đầu tiên.** Đăng sẵn 2–3 bài thật ở `#introductions`, `#screenshots` và `#looking-for-game`. Chọn
   ngày giờ và người dẫn, duyệt riêng Đêm khai trương (mục 3), báo ở `#announcements`.
   *Kiểm tra:* tab Sự kiện có đúng ngày giờ và người ngoài đội bấm "Quan tâm".
3. **`#admin-log` báo mọi tin nhắn.** Lời nhắc báo cáo không nhắc tên ai, nên chủ dự án đặt thông báo của kênh này thành
   "Tất cả tin nhắn", cả trên điện thoại.
   *Kiểm tra:* gửi một báo cáo thử trong game: điện thoại nhận thông báo, tin hiện trong khoảng một phút.
4. **Cho quy tắc "UITERS · Tiếng Việt" chặn tin** (từ 29/12/2026). Xem các cảnh báo của tuần đầu ở `#admin-log`, bỏ những từ
   bắt nhầm, rồi bật "Chặn tin nhắn" trong AutoMod và xóa `"block": false` của `am_vietnamese` trong
   `tools/discord/config.json`.
   *Kiểm tra:* tài khoản phụ (không có role quản trị) gửi thử một cụm: tin bị chặn và `#admin-log` có cảnh báo.
5. **Thử bằng một tài khoản phụ.** Vào bằng link mời mới: thấy lời chào ở `#welcome` và Hướng dẫn máy chủ, thấy `#minigames` và
   `#leaderboard`, không thấy bảy kênh minigame, không có nút mời. Mở một chủ đề ở `#lien-he`; một tài khoản thứ hai không
   thấy chủ đề đó.
6. **Moderator thứ hai.** Ngoài hai Founder (hai người đồng sáng lập, chủ dự án xác nhận ngày 22/12/2026) chưa có ai kiểm
   duyệt. Thêm cho role Moderator quyền Ghim tin nhắn và Bỏ qua chế độ chậm: Discord đã tách hai quyền này khỏi Quản lý tin
   nhắn. Đặt màu và "Hiển thị riêng" cho các role quản trị để người chơi biết tìm ai. Chính sách ở mục 6.
   *Kiểm tra:* người đó xóa được một tin, timeout được tài khoản phụ, ghim được tin và biết việc nào phải báo chủ dự án.
7. **Quyền của Đậu Đậu và webhook thừa.** Bot chỉ cần quyền quản lý máy chủ, kênh, role và webhook khi chạy `setup.mjs`
   (kể cả khi chỉ đọc): tắt bốn quyền đó giữa các lần chạy, giữ Quản lý tin nhắn ở `#changelog`. Xóa hai webhook không
   dùng: "UITERS Patch Notes" ở `#changelog` và "UITERS Deploy Log" ở `#deploy-log`.
   *Kiểm tra:* Tích hợp → Webhook còn đúng ba cái tên Đậu Đậu (`#changelog`, `#leaderboard`, `#admin-log`); patch note kế
   tiếp vẫn tự Publish.
8. **Bài mẫu ở `bao-loi`.** Đăng và ghim bài mẫu của mục 5.

**Mở lại một kênh minigame** khi chủ đề đó chiếm chỗ của `#minigames` nhiều ngày liền: bỏ chặn Xem kênh của `@everyone` ở kênh
đó, thêm kênh vào kênh mặc định của Hướng dẫn làm quen, rồi bỏ `private` và `overwrites` của nó trong
`tools/discord/config.json`.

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
