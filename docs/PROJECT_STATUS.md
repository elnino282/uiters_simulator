# Trạng thái dự án

Chỉ ghi trạng thái hiện tại; lịch sử thay đổi nằm trong mô tả PR và git log.

## Định hướng

- **Game chỉ chơi online.** Chapter 1 (chơi một mình) và ý tưởng chia chương đã bỏ. Người chơi đăng nhập bằng tài
  khoản Google, gặp nhau trong phòng, chat và chơi minigame (piano, bóng rổ, bóng đá, cầu lông, bóng bàn, bida, lớp học).
- Thiết kế: [GDD.md](GDD.md). Quyết định kiến trúc: [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md) (chỉ làm mục
  `Accepted`). Kiến trúc của code hiện có: [ARCHITECTURE.md](ARCHITECTURE.md).

## Trạng thái theo mảng

**Online (phòng, chat, bạn bè).** Server Godot headless, client nối qua WebSocket. Trên Web, chạm ở màn logo để vào game,
khẩu hiệu phát trọn ở lần mở đầu tiên. Màn đăng nhập nói rõ game là gì (ba ảnh cắt từ game: chơi bóng, đánh đàn, gặp bạn). Tài khoản mới tạo nhân vật xong thì vào thẳng Phòng UIT chung. Các lần
đăng nhập khác, màn phòng hỏi tên
hiển thị (server từ chối tên có từ cấm, giả "Hệ thống", trộn chữ Latin với chữ Kirin hay Hy Lạp giống Latin, hoặc trùng tên người trong phòng riêng) và phòng: phòng chung UIT, phòng riêng theo mã 6 ký tự, hoặc phòng mới (tối đa 20 người; phòng chung
đầy, hoặc đã có người trùng tên, thì tự sang "Phòng UIT chung 2", 3…). Người cùng phòng
thấy nhau đi trên campus với tên trên đầu và chat (T hoặc Enter; 120 ký tự, gửi liền được 3 tin rồi trung bình 1
tin/giây, lọc từ không lách được bằng ký tự ẩn, dấu tổ hợp, chữ Kirin hay dấu chấm chen giữa, có bong bóng). Khung chat mở cuộn được 80 tin; khi đóng thì đếm tin chưa đọc (trên cảm ứng số
này nằm ở nút Chat). Người nói ở tòa khác được ghi kèm nơi ("Lan · Tòa A"); kết nối lại vào đúng phòng cũ thì giữ
lịch sử chat. Cài đặt có cỡ chữ (Thường/Lớn, cho chat, thẻ nhiệm vụ, hội thoại và kết quả) và nút tắt bong bóng hoặc dòng vào/rời phòng.
Người mới vào phòng đứng lệch ra quanh điểm xuất hiện thay vì chồng lên nhau. Mỗi người có tối đa hai bong bóng (tin
cũ chữ nhạt màu, đẩy lên trên), thời gian hiện theo độ dài tin; bong bóng của những người đứng gần được nâng lên để không đè
nhau (người ở gần và tin mới được giữ chỗ trước, không đè nút [E] và dấu chỉ đường), quá chật thì thu thành "…".
Chỗ đông, bảng tên chỉ hiện tên mình, bạn bè, người đang nói và 6 người gần nhất; tên khác hiện khi trỏ hoặc chạm vào.
Khung chat có ngăn emoji (font Twemoji có màu, cắt gọn) chèn vào tin đang soạn và ngăn Nói nhanh gửi ngay một trong bốn câu
"Chào!", "Tới ngay", "Chờ chút", "Hay quá!" tới nơi đang chọn (HUD không còn thanh riêng cho bốn câu này). Bấm Tab trong ô nhập (hoặc bấm tiền tố "Phòng UIT:"), gõ tên bạn rồi Tab lần nữa để nhắn riêng; Tab trong cuộc riêng trở về phòng. Vỗ tay sau
bài đàn hiện icon trên đầu (hình `ui_clap_v01` chờ chủ dự án duyệt); Cài đặt có Giảm biểu cảm và Chỉ từ bạn bè. Bảng xếp hạng Ném bóng và Piano hiện "Còn N điểm để vượt <bạn>". Lời
mời đấu bóng rổ là thẻ có nút Đồng ý, vào thẳng phòng chờ (PD-083). Client và server kiểm phiên bản giao thức trước
khi trao đổi (giao thức 34); bản cũ được báo tải lại trang (PD-082).
An toàn (PD-084, PD-099): bấm vào một người trong phòng để Ẩn tin (ẩn chat phòng của họ trên máy mình, tới khi rời phòng),
Chặn (hủy kết bạn; hai bên không thấy chat, vỗ tay hay lời mời của nhau, lời rủ đang chờ và chỉ đường dở dang mất ngay; bỏ
chặn ở tab Bạn bè) hoặc Báo cáo (Quấy rối, Thô tục, Spam; server lưu kèm 50 tin gần nhất của
phòng, nguyên văn trước khi lọc từ cấm; báo cáo cùng một người trong 10 phút gộp một dòng, mỗi người tối đa 10 báo cáo chưa xử lý).
Tab Bạn bè có Báo cáo cho bạn bè và người đã chặn: báo cáo kèm 30 tin nhắn riêng gần nhất giữa hai người (server chỉ giữ
trong bộ nhớ, một giờ sau tin cuối; PD-110). Báo cáo đã xử lý tự xóa sau 180 ngày. Chủ dự án xem báo cáo và khóa chat, khóa tài khoản (người đang online bị ngắt trong vòng 60 giây; người bị khóa thấy màn riêng có thời điểm mở lại, lý do và email hỗ trợ) hoặc xóa điểm xếp hạng trên trang quản trị hoặc bằng `deploy/ctl.sh mod`.
Rủ gặp (PD-085, PD-098): trên thẻ người chơi (hoặc nút Rủ chơi của một người bạn cùng phòng trong tab Bạn bè) chọn "Chỗ
mình", Bóng rổ, Bóng đá, Cầu lông, Piano hoặc Lớp học. Lời rủ chờ 2 phút, giữ trong phiên: người được rủ đang đi lại thì
thấy thẻ mời 15 giây, sau đó (hoặc khi đang bận) nó nằm ở "Lời mời đang chờ" trong tab Bạn bè, kèm chấm đỏ; nhiều lời rủ
không đè nhau. Cả hai phía thấy kết quả: đã gửi, đang tới, chưa rảnh, hết hạn, rời phòng. Đồng ý thì mũi tên dẫn tới chỗ
hẹn qua cửa và cầu thang, thẻ nhỏ ghi nơi đến và có Hủy chỉ đường; tới nơi thì gợi ý việc cùng làm (nghe bạn đàn, hoặc
Vào trận ở sân bóng rổ). Thẻ người chơi ghi điểm chung (Cùng ngành, Cùng khóa).
Nhắn riêng (PD-086, PD-097): bấm Nhắn riêng ở tab Bạn bè hoặc trên thẻ của một người bạn (bấm tên trong khung chat để mở
thẻ); bạn ở phòng nào cũng nhận được. Mỗi cuộc trò chuyện có tin, số chưa đọc và bản nháp riêng, giữ trong phiên chơi;
tin phòng và tin riêng nằm chung một log (tin riêng ghi "(Riêng)"), tiền tố đầu dòng nhập ghi rõ đang gửi cho ai. Khung thu gọn không bao giờ hiện nội dung tin riêng. Tin chưa được máy chủ
xác nhận nằm lại với nút Gửi lại. Tab Bạn bè có chấm đỏ khi có lời mời chờ, và Xóa bạn hỏi lại một lần.
Có 66 chỗ trên 33 ghế ngoài sân và 130 chỗ trong Tòa A, B, C (PD-087). Nhấn E hoặc chạm **Ngồi**, di chuyển để đứng dậy.
Máy chủ giữ mỗi chỗ cho một người trong cùng phòng và cùng tầng. Người ngồi cạnh nhau thấy bong bóng trò chuyện lâu gấp đôi.
Esc mở menu 6 tab (Thẻ SV, Tủ đồ, Bản đồ, Bạn bè, Sổ tay, Cài đặt; I mở thẳng Tủ đồ; khi menu mở, phím 1–6 đổi tab), không dừng game; cài đặt được lưu ngay khi đổi. "Hiện ping và FPS" (mặc định tắt) hiện một dòng nhỏ ở giữa mép dưới.
Trong trận đối kháng (bóng rổ, bóng đá, cầu lông, bida, bóng bàn), Cài đặt ở bảng tạm dừng mở trang Cài đặt phủ lên trận
(không có Đổi phòng, Đăng xuất, Xóa tài khoản; phím 1–6 không đổi tab); Esc hoặc Đóng thì về bảng tạm dừng.
Sổ tay hiện năm học, ĐRL (cả ĐRL hôm nay) và, khi xong nhiệm vụ, thử thách hôm nay (8 trò thay phiên, mỗi dòng có **Tới đó**). Bạn bè: tối đa 50, 10 lời mời
chờ mỗi chiều, thấy online/offline và phòng, rủ gặp. Cài đặt có Đổi phòng: mở màn Chọn phòng ngay trong game (Quay lại
để ở lại phòng cũ); vào phòng khác thì rời phòng cũ, phòng riêng không còn ai thì đóng ngay. Server khởi động lại thì các phòng riêng đang mở vẫn còn, chờ người quay lại 10 phút.
Mất kết nối khi đang ở trong phòng thì game tự nối lại, tự đăng nhập (bằng phiên, nên vẫn được sau khi token Google hết
hạn) và tự vào lại phòng (thử trong khoảng 2 phút, đếm ngược tới lần thử kế; hết lượt thì Thử lại vẫn về đúng chỗ); đang ở trong tòa thì vẫn ở đúng tầng, đúng chỗ đang đứng (đổi phòng cũng vậy); mỗi bước nối lại không có trả lời sau 15 giây thì thử lại; không được thì mở màn kết nối (Thử lại, hoặc Xem thử trường
ngoại tuyến). Trên Web, tab bị ẩn quá 60 giây thì tự ngắt kết nối (đang chờ bạn ở phòng 1v1 thì giữ tới 10 phút, tên tab báo khi bạn vào); mở lại tab thì game nối lại như trên. Mất kết nối giữa một lượt minigame thì lượt tạm dừng; nối lại trong 60 giây thì chơi tiếp và điểm vẫn được lưu. Rớt mạng ngắn giữa trận cầu lông online hay giữa buổi học thì máy chủ giữ ghế 30 giây; trong trận bóng rổ, bóng đá, cầu lông, bóng bàn, 5 giây không gửi phím nào đã tính là rớt mạng; người vừa rớt ở phòng chung UIT2… vào lại đúng phòng đó trong 30 giây nếu còn chỗ. Máy chủ gửi gói giữ kết nối mỗi 5 giây; quá 15 giây không nhận được gói nào thì game coi là mất kết nối và nối lại như trên. Một tài khoản chỉ ở một nơi: đăng nhập ở tab hay máy khác thì phiên mới thay phiên cũ (trận, ghế, phòng được giữ như khi rớt mạng rồi trả cho phiên mới); nơi cũ hiện "Tài khoản vừa vào ở nơi khác" và không tự nối lại, chỉ Thử lại mới giành lại. Vị trí người chơi chỉ được gửi khi đổi (và một lần mỗi giây khi đứng yên), nên người đứng yên gần như không tốn băng thông. Màn đăng nhập, tạo nhân vật và chọn phòng không chờ mãi: máy chủ không trả lời sau 15 giây thì nút bấm lại
được và có dòng "Máy chủ chưa trả lời. Thử lại?"; lúc đăng nhập bằng phiên đã lưu thì màn kết nối hiện "Đang đăng nhập…".
Màn đăng nhập và chọn phòng có nút Cài đặt (mở trang Cài đặt phía trên, không có Đăng xuất, Đổi phòng, Xóa tài khoản;
đóng là về đúng màn đó). Chi tiết:
[NETWORK_DEV.md](NETWORK_DEV.md).

**Trang quản trị (PD-125).** Trang web riêng cho chủ dự án (`game/web/admin`), API nằm trong server game: tổng quan (việc cần xử lý, người chơi
mỗi ngày, số người ở từng bước nhiệm vụ đầu), báo cáo gộp theo người, người chơi (khóa chat, khóa tài khoản ngắt ngay và đóng luôn báo cáo,
đăng xuất, đặt lại tên, xóa điểm), câu hỏi Ghế nóng (nháp, xem câu cũ và mới, xuất bản có hiệu lực từ lượt kế tiếp, quay lại bản cũ),
thử thách ngày (bật tắt, mục tiêu, điểm thưởng, áp dụng từ 0 giờ hôm sau), nhật ký 180 ngày. Đang bật trên site thật: Cloudflare chỉ cho thiết bị có chứng chỉ, rồi mới tới đăng nhập Google theo danh sách.

**Số liệu và sức khỏe máy chủ (PD-128).** Trang quản trị có thêm năm trang số liệu (tăng trưởng, giữ chân, hành trình người mới, trò chơi, cộng đồng) với khoảng ngày
tùy chọn, so với kỳ trước, bảng số và tệp CSV, và trang Sức khỏe (online lúc này, nhịp server, rớt mạng, bộ nhớ, lỗi, cảnh báo gửi vào `#admin-log`). Server ghi mỗi tài khoản online ngày
nào, bao nhiêu phút. Công thức và cách ghi: [ANALYTICS.md](ANALYTICS.md). Chưa deploy.

**App Android.** Khẩu hiệu phát mỗi khi khởi động app từ đầu. App Android thuần dùng `MobilePlatform` (PD-009). Nút và cử chỉ Back đi
đúng từng màn mà không thoát nhầm, giao diện chừa lề khoét màn hình và bàn phím ảo, vùng chạm tối thiểu 44×44 trên các
màn và menu minigame, ô nhập chờ người chơi chạm mới mở bàn phím, khóa ngang và giữ sáng màn hình khi chơi. Preset
`"Android"` và `"Android Hosted"` (đăng nhập Google qua Credential Manager, phiên mã hóa bằng Android Keystore, PD-100)
nằm trong `game/export_presets.cfg`; cách dựng ở [DEPLOYMENT.md](DEPLOYMENT.md) mục 8, chi tiết kỹ thuật ở
[ARCHITECTURE.md](ARCHITECTURE.md). Đã chơi thử APK debug trên điện thoại Android thật, cả ngoại tuyến lẫn nối server
phát triển: onboarding, chat, bạn bè, cài đặt, bida, bóng đá, bóng rổ, piano và Lớp học. Bản Hosted debug và release đã
đăng nhập Google trên máy ảo với server thật (Gmail ngoài UIT: tạo nhân vật, mở lại tự vào, đăng xuất, hủy, đăng nhập lại).
App không lên Google Play; bản phát hành là APK cài thẳng, tải ở
[GitHub Releases](https://github.com/elnino282/uiters_simulator/releases/latest) (cách phát hành: [DEPLOYMENT.md](DEPLOYMENT.md)
mục 8). Mỗi lần server đổi phiên bản giao thức phải phát hành APK mới; app cũ báo "Game vừa có bản mới" và nút
**Tải bản mới** mở tệp APK mới nhất. Chưa xác nhận: đồng bộ tiếng và nốt piano bằng tai, bản
Hosted release và tài khoản UIT trên máy thật, trận 1v1 online hai máy thật.

**Tài khoản và lưu trữ.** Bản Web nhận mọi tài khoản Google (server kiểm token, PD-100); người ngoài UIT có MSSV ngẫu nhiên
`YY99xxxx`, và MSSV chỉ chủ thẻ thấy. Cài đặt có Quyền riêng tư (`privacy.html`), Ghi công (`credits.html`) và Xóa tài khoản. Bản desktop dùng `--dev-login`
với server phát triển. Tài khoản lưu trong SQLite (`godot-sqlite`), schema 13 (`AccountStore.SCHEMA_VERSION`): ngoại
hình, tiến độ nhiệm vụ, nơi đã đến, điểm, Elo, bạn bè, ĐRL, phiên đăng nhập, thư giai điệu, liên kết Discord, huy hiệu Discord, nhật ký quản trị, bộ câu hỏi và thử thách đã xuất bản, ngày online.
Cài đặt → Liên kết cho liên kết một tài khoản Discord (PD-105): server giữ secret, tự nhận callback của Discord
ở cổng 9081 sau Caddy, chỉ lưu mã, tên và thời điểm, Ngắt kết nối hoặc xóa tài khoản là xóa. Liên kết mặc định ẩn;
công tắc "Bạn bè thấy" Bật/Tắt ở Thẻ SV cho **bạn bè** thấy `@tên` trên thẻ khi bấm vào nhân vật (có nút Chép),
người lạ không bao giờ thấy. Huy hiệu Discord (PD-107, giao thức 22): đi kèm liên kết, một lần đồng ý, không có nút Bật/Tắt (ai liên kết từ trước thì ngắt rồi kết nối lại), để Discord nhận năm học,
tốt nghiệp, ĐRL, Elo cao nhất và ngày bắt đầu chơi (Linked Roles), server giữ refresh token đã mã hóa và cập nhật khi
giá trị đổi; Ngắt kết nối hay xóa tài khoản là xóa và thu hồi. Khóa `DISCORD_TOKEN_KEY` đã đặt trên VPS, nhưng trên server Discord thật chưa ai nhận được vai trò (việc 9 bên dưới). Nút "Discord" (logo kèm chữ) ở hàng nút màn hình chính, nút Tham gia ở Cài đặt và Mở
Discord ở tab Bạn bè đều mở link cộng đồng, không liên kết tài khoản. Đã bật trên bản public. Tên Google hiện họ trước. Bản Web nhớ
đăng nhập 30 ngày, tự gia hạn khi chơi (PD-088): chạm màn logo là vào thẳng phòng gần nhất (phòng đó đã đóng thì mở màn Chọn phòng kèm lý do). Đăng xuất (ở Cài đặt, hỏi lại
một lần, hoặc ở màn Chọn phòng) xóa phiên ở cả trình duyệt lẫn server rồi về màn tiêu đề. Ngoài phiên này và cài đặt,
máy người chơi không lưu gì.
Người có thẻ sinh viên tới gần cổng là tự quẹt thẻ, bảo vệ chào tên; mỗi ngày một lần có thẻ "Chơi tiếp" dẫn về trò chơi lần trước.

**Campus và nội thất.** Campus pixel art ngoài trời (scene sinh bằng builder), shell `game.tscn` nạp level qua
`LevelHost`/`LevelFacade` (PD-018), campus được giữ trong cây khi vào nội thất (PD-049). Nhiệm vụ đầu "Trở thành
Uiter": cổng A → bảo vệ → sảnh Tòa A (sau bảo vệ, mũi tên dẫn qua các điểm đặt tay: vào cổng, theo đường nội bộ tới chân lối đi chéo, giữa công viên, bậc thềm Tòa A; An đưa thẻ SV, Huy đưa áo polo UIT và mũ, mỗi người hai câu, đồ hiện trong hộp Nhận vật phẩm có nút Mặc ngay; đóng hộp thì Huy rủ "Chơi bida", "Chơi bóng bàn", "Ném bóng" hoặc "Để sau": chọn trò nào thì người chơi tới ngay chỗ đó và mở trò đó, "Để sau" thì Huy chỉ sang cây đàn; chơi xong một ván bất kỳ hoặc tới cây đàn là xong, có băng "TRỞ THÀNH UITER" với thẻ sinh viên lật ra và một dòng báo cả phòng; chưa có thẻ SV thì tòa khác, tầng trên Tòa A, minigame và Đi nhanh khóa, có thẻ nhắc chỉ về quầy; xong nhiệm vụ thì mũi tên dẫn tới chỗ chơi gần nhất chưa ghé). Bản đồ có mục Đi nhanh tới cả bảy chỗ chơi (ba sân ngoài trời mở sau khi đi bộ tới một lần): bấm là tới ngay; online mục này chỉ hiện sau khi nhận áo polo ở quầy (cùng lúc Huy rủ chơi) hoặc khi xong nhiệm vụ, chơi thử offline thì luôn có; online không đi nhanh được trong cùng một tầng nhà (server sẽ thấy như trượt dài), hàng đó ghi "Đang ở đây". Tòa A tầng 1 dựng lại theo video đi bộ của chủ dự án (PD-092): vào bằng bậc đá ở quảng trường là sảnh piano, rẽ phải là hành lang A.113, A.111, thang 1, A.109, hành lang khoa học ốp gỗ có poster, hành lang sau có chữ UIT, sảnh vườn, hộp gỗ A116/A118 có cây đàn ở góc, tủ thư, hành lang xanh, hành lang tây có phòng 123, sảnh kính màu có bàn dài, sảnh chính có quầy lễ tân (An, Huy và bàn phát thẻ đứng cạnh quầy); sảnh chính là cửa sau ra campus phía sau Tòa A. Thang 1 và thang 3 lên tầng 2 (bấm E là đi, không hỏi lại), thang 2 vẽ đóng. Tòa A tầng 2 dựng theo video của chủ dự án (PD-093): lên thang 3 là chiếu nghỉ có ban công, sảnh trò chơi cao hai tầng có 4 bàn bida, 3 bàn bi lắc, xe đạp tập, tường panel cam xanh và thang đỏ lên gác lửng (gác lửng vẽ, mờ đi khi đi bên dưới, chưa lên được); đi dưới gác lửng sang sảnh học tập phía nam và thang 1, vòng qua sảnh học tập phía đông, sảnh cột, đoạn tối có văn phòng vách kính, sảnh sáng có hàng ghế, khu 4 bàn bóng bàn và hành lang tây. Bấm E ở bàn bida thì mở minigame bida (mục Bida); ở bàn bóng bàn thì mở bóng bàn, ở bàn bi lắc thì báo minigame đang làm; thang lên tầng 3 đóng. Art tầng 2 đang chờ duyệt (`review`); chỗ khớp và chưa biết ghi ở mục Tòa A floor 2. Dùng chung (PD-050), camera theo người chơi; art vẽ bằng code, chủ dự án đã duyệt; chỗ khớp và chưa biết ghi trong [CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md), mục Tòa A floor 1. Tòa C có bốn lối ra vào (PD-090). Cửa chính ở mép dưới sảnh tầng 1 nhìn lên cổng torii. Cổng torii thông ra phía sân bóng đá, cửa thang C ra phía quán cafe và cửa thang B ra phía Tòa E. Sảnh tầng 1: hàng cột mở có cổng torii, dây cờ, hai hàng cột đá, các dãy bàn dài, thang A ngắn có
tay vịn ngay bên trái cửa chính, hai hành lang quanh sân trong trồng cây và bờ cây cắt vuông, hồ cá và hòn non bộ ở khoảng đất giữa hai hành lang cánh bên trái torii, tháp thang B (đầu phải) và tháp thang C (đầu trái) vẽ gọn, có tay vịn và biển tên thang; cửa CLC ở sảnh vào lớp học. Tầng 2, 3 (PD-090) là hành lang rộng như tầng 1 quanh giếng trời, sảnh đối xứng hai bên giếng trời, nhìn xuống sân trong và hồ cá; số phòng cả ba tầng xếp theo bản đồ myuit.vercel.app, có cửa WC và Kho; thang A (mép nam sảnh), thang B và thang C (hai đầu hành lang) nối ba tầng, bấm E ở thanh xanh có mũi tên để lên hoặc xuống. Khu thể thao: 2 sân bóng rổ sau Tòa C và sân thứ ba đối diện sân cầu lông, sân bóng đá giữa Tòa C và Tòa D, 2 sân
cầu lông phía tây (mỗi bãi một sân); mỗi sân có biển tên ở mép sân, bấm E tại biển để chơi. Bản đồ (M) đánh dấu chỗ chơi; HUD có
giờ Việt Nam, buổi và % khám phá (10 nơi); trong nhà, dưới giờ có thêm dòng tên tòa và tầng (vd. "Tòa C tầng 2", lấy
từ `display_name` của level) để hẹn bạn đúng tầng. Tòa nhà mở ô cắt khi che người chơi (PD-073). Sân cờ có cột cờ, chữ UIT và biển chào v02.

Các bãi cỏ bốn phía có hàng cây viền cách nhau khoảng 64 px; người chơi đi qua bãi cỏ được, chỉ gốc cây, đồ vật và mép bản đồ chặn lại. Cây bên trong mọc thành cụm so le.
Hai hàng cây dọc lối vào Tòa A thẳng hàng, chừa khoảng trống quanh ghế. Toàn bộ đường nhựa, bó vỉa 3/4 và vỉa hè ngoài campus
đã dựng lại bằng hình học CAD sạch (Phase 2B.3A tuyến Nhà Ăn → Tòa B và Phase 2B.3B toàn bộ 4 sector còn lại) trên nền tile
`uit_asphalt_v03.png` / `uit_paver_v03.png` (ẩn lớp đường/vỉa hè v02 cũ, giữ nguyên `Lawn` và ranh campus). Vỉa hè nối tới lối phía bắc Tòa A và qua nhánh vào cửa phía tây. Đường nhựa nối qua cổng B, thanh chắn vẫn hoạt động như cũ. Hai sân bóng rổ sau Tòa C có mặt sân xanh và khu ném phạt màu đất nung. Xem [hướng dẫn chơi thử](LANDSCAPE_PLAYTEST.md).

Lần đầu qua cổng A có cảnh ngắn khoảng 6 giây: cổng mở, máy quay lướt lên Sân cờ, tên trường và nhạc vào cùng lúc, bấm là bỏ qua; các lần
sau cổng chỉ mở nhanh. Bình, bảo vệ Tòa B và Thầy Đông nói một câu ngắn mỗi lần, chọn theo điều kiện có thật và không lặp sớm; trí nhớ
nằm trên máy, theo tài khoản ([GDD.md](GDD.md) 2g).

**Tòa B.** Sân khấu mini trước Tòa B theo mặt bằng mô hình campus: vòng đi bộ, dải bậc cong nối vào chân tòa nhà,
9 ghế đá ngồi được. Khi đi sau khối Tòa B, game mở ô sáng nhỏ viền dither quanh nhân vật (PD-073). Hai cửa vào tầng G
(cửa chính mặt đường, cửa phụ vỉa hè phía tây) dùng phím E và đã mở lại. Tầng G dựng lại theo hai video đi bộ của chủ
dự án (9/12): tầng trệt trống để ô tô, lõi tòa nhà cong vẽ thành 5 mặt phẳng, lối đi sơn vàng chạy dọc lõi, 3 sảnh
thang máy (mỗi sảnh 2 thang inox), 4 thang bộ bậc đá đen, 3 WC, tủ chữa cháy, bàn bảo vệ có màn hình camera đứng giữa
sàn, cột xanh ngọc, 10 ô tô đúng tỉ lệ người, mép nam mở có bồn cây và hai dốc đá ra campus. Phần phía tây WC nữ
video chưa quay, giữ theo phương án đã duyệt 6/12 (chi tiết và thứ tự trong
[CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md), mục Tòa B interior floors). Bên trong vẫn giữ màn chuyển cảnh; thang bộ và
thang máy đổi tầng ngay khi bấm E, không hỏi lại (PD-091). Tầng 1 nhìn từ sân khấu vào dãy cửa kính,
đi từ B1.02 bên phải tới B1.22 bên trái qua bảng sơ đồ và dãy bàn tự học. Chỉ bậc giữa trong ba lối hướng ra sân
cho phép ra sân khấu mini bằng O. Chưa vào được phòng học. Art hai tầng chờ
[chơi thử và duyệt](PLAYTEST.md#chơi-thử-nội-thất-tòa-b-tầng-g-và-tầng-1).

**Nhà xe.** Khu gửi xe máy dựng theo video đi bộ của chủ dự án (3/12): từ ngã ba cạnh Tòa B đi về tây qua trạm 1
(mái tôn vắt qua đường, bàn gác, trụ quét thẻ sáng đèn, biển cam "KHU VỰC KHÔNG ĐẬU XE" đọc được bằng E), gờ giảm tốc, cua đổ dốc có
lan can đỏ-trắng, trụ quét thẻ đã tắt ở trạm 2, rồi làn phía tây dưới lưới che đen với mái tôn kèo vàng, các hàng xe, bờ ta-luy và tường
trắng cao, chốt bảo vệ có dù, tới nhà xe lớn có cây xuyên mái và dãy mái liền dọc đường nam trên nền bê tông thẳng, xe đứng trong ô vạch vàng.
Bãi tam giác có bốn hàng xe trên nền nhựa, bãi phía nam có thêm một hàng sát đường. Trụ thẻ chỉ hiển thị trạng thái. Phía giáp đường có rào đỏ-trắng, hai lối vào có máy tính tiền gửi xe (đầu bắc nhà xe lớn, đầu đông dãy mái).
Mái mờ khi người chơi đứng dưới, xe và cột có va chạm, lối đi giữa các hàng xe. "Nhà xe" là điểm khám phá thứ 10.
Xe, mái và đồ vật theo tỉ lệ nhân vật (người chơi 29 px ≈ 1,7 m): xe dài 32 px, 5 kiểu xe số và tay ga phổ biến theo ảnh
chủ dự án gửi (không logo), mỗi kiểu 3 màu và 4 góc nhìn; mép mái 48 px, lưới 60 px; 287 xe. Bàn bảo vệ cao 1 m,
tủ 1,2 m, quạt đứng 1,25 m, dù 2,4 m, biển cấm đậu tới 2,1 m, máy tính tiền 1,5 m, rào khoảng
1 m, tường trắng khoảng 6 m (102 px, cao hơn lưới).
Art vẽ bằng code, chủ dự án đã duyệt; cách xếp xe, số mái và bố cục nhà xe lớn là lựa chọn game
([CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md), mục Motorbike parking). Kiểm tra bằng `parking_area_test`.

**Âm thanh campus.** Bộ “Morning at UIT” chờ nghe duyệt gồm 5 bản nhạc 96 BPM, một lớp trống cho lượt Ném bóng,
6 bản môi trường và 3 tiếng bước chân. Sân trường, Tòa A, Tòa B–E, căng tin và sân bóng rổ có nhạc riêng.
Nhà xe chỉ có tiếng môi trường. Môi trường chuyển ngay, nhạc chờ ở vùng mới 1,25 giây rồi chuyển ở ô nhịp kế
trong 2,5 giây. Sau một hoặc hai vòng nhạc nghỉ 20–40 giây; ngoài trời tiếng môi trường nhỏ hơn nhạc 6 dB, trong nhà 8 dB. Nhạc nhường cho piano và trận có nhạc riêng, giảm khi
hội thoại, nhận thưởng và chơi minigame. Trên Web lần bấm ở logo mở âm thanh. Cách thử ở [PLAYTEST.md](PLAYTEST.md#nghe-thử-âm-thanh-campus).

**Nhân vật.** Khi khám phá ngoài sân và trong nhà, có thể vừa chạy nhanh vừa nhảy. **Space** hoặc **↑** trên màn hình
để nhảy, giữ **Shift** hoặc nút bàn tay để chạy nhanh. Thanh thể lực hiện dưới chân. Người cùng phòng thấy tốc độ
di chuyển, chỉ máy mình thấy nhảy ([GDD](GDD.md) mục 5). Paperdoll `char_paperdoll_v04` (ô 24×32, 3 màu da, 6 kiểu tóc × 6 màu, kính, đi 6 khung, ngồi, giơ tay,
nâng vật phẩm; hướng vẽ do chủ dự án chọn, cả bộ đã duyệt). Tủ đồ đổi được tóc, màu tóc và kính; vật phẩm lấy từ `ItemCatalog`. Trong minigame
dùng athlete nhìn ngang 64×96 mặc đúng look người chơi (kính và mũ theo `head`). Bảo vệ, An và thầy Đông đã vẽ lại,
có chân dung 48×48 trong hộp thoại. Các màn quanh minigame (S1–S8: tạo nhân vật, tủ đồ, phòng chờ, kết quả, HUD cầu
lông, ghế nóng lớp học, Ném bóng, piano) hiện look của người chơi.

**Bóng rổ.** Ném bóng ở 3 sân (2 sân sau Tòa C, 1 sân đối diện sân cầu lông): Arcade 60 giây, Cú ném hôm nay (đề 10 quả chung cho mọi người, chỉ lưu trên máy) và Luyện tập, góc nhìn thứ nhất, vuốt để ném (vuốt gần thẳng
tự nắn thẳng, vòng đích ở rổ khi khởi động, chữ chỉ dẫn sau cú trượt, "+N" bay vào ô điểm); trong Arcade từ giây 20 rổ trượt
ngang và mỗi quả vào thêm 1 điểm, báo xanh chỉ ở 3 cú khởi động và Luyện tập; online điểm được
server kiểm và lưu, có kỷ lục và bảng xếp hạng (Tuần này / Mọi lúc), băng đô khi ghi 20 quả; màn kết quả so với
lượt trước ("Lượt trước 5/12"), hiện tiến độ thử thách ngày của Ném bóng và góc cần tập (**Tập góc này**). Đối kháng nhìn ngang 1v1
(PD-059, PD-061…065): đấu máy 3 mức (lưu `versus_npc`) và đấu online do server chạy, có Elo, người xem, chip độ trễ
thật và Đấu lại vào thẳng phòng chờ; Học chơi 3 chương, 12 bài, và Thử 30 giây cho người mới. Âm thanh (S1) xong; S2–S4
(kiểu cầu thủ, Đang nóng, vật phẩm, cân bằng) chưa làm. Trong đối kháng, cú ném đúng nhịp từ xa tới được rổ, ném bừa vào nhiều nhất khoảng 24 %
ở mọi khoảng cách; câu nhắc trận đầu nằm dưới chân cầu thủ. Máy giữ nguyên độ khó, nên người canh nhịp chuẩn thắng máy dễ hơn trước.
Chi tiết: [BASKETBALL.md](BASKETBALL.md).

Kết quả đấu máy của cả năm môn có một câu khen, một gợi ý khi không thắng và nút đổi mức ngay tại chỗ.
Bóng bàn có Tập 5 quả (dưới 40 giây), bida có 3 cú mẫu trong Luyện tập; đều bỏ qua được bằng Enter.
Mỗi mức có ba sao (thắng, một điều kiện kỹ năng, một pha đẹp); điều kiện ghi sẵn ở màn vào trận, sao hiện ở đó, ở màn kết quả và trong Sổ tay.
Trong phòng, sao tính từ các trận server đã lưu nên đổi máy vẫn còn.

**Bóng đá.** Nhấn E ở sân bóng đá để chọn **Chơi đối kháng** hoặc **Chơi sân 5**. Mỗi thẻ mở màn chọn trận riêng. Head Football có trận 1v1 với máy (Dễ / Vừa / Khó, 60 giây, một Siêu sút, có hòa), dùng khung UI
đối kháng của bóng rổ, có thống kê (gồm "Phản lưới"), Thử một cú sút cho người mới (kèm 2 bài tập thêm), Học chơi 2 chương 8 bài; lượt đấu máy lưu `football_npc`.
Bấm loạn phím bị chậm lại (hồi sau cú sút, nhảy mệt), bóng giằng co tự được gỡ. Online 1v1 có phòng chờ hai ghế khi
giao hữu tại sân, mời bạn xuyên phòng,
xếp hạng, đấu lại và giữ chỗ khi mất mạng. Máy chủ lưu trận `football` và tính Elo riêng, kể cả khi hòa.
Sân 5 có đấu máy Dễ, Vừa, Khó cho một người ngoại tuyến hoặc hai người cùng phòng, cùng đội. Hàng **Chơi với người**
có 2v2 tại chỗ và phòng trận 2v2 xuyên phòng campus qua mã, link hoặc lời mời. **Cách chơi** hiện phím hoặc thao tác cảm ứng.
**Học chơi** có bốn bước thực hành trên sân, dùng được cả khi ngoại tuyến.
Thủ môn tự bắt và ném bóng lên, đối thủ không thể cướp bóng trên tay thủ môn.
Sân 5 không tính Elo hay ĐRL. Các mức máy còn cần thử với người thật.
PD-066 `Accepted` (scene thử A/B/C còn giữ). Chi tiết: [HEAD_FOOTBALL.md](HEAD_FOOTBALL.md).

**Cầu lông.** Hai khu sân trên campus (PD-074 a, b `Accepted`): menu đối kháng dùng chung, trận 1v1 với máy 3 mức, chạm
11 cách 2 trần 15, một nút đánh, thể lực và trượt cứu cầu (Shift); online lưu `badminton_npc`, có `BadmintonTouchHud` cho điện thoại. **Đấu online** (PD-101, PD-115): hai người gặp nhau ở phòng chờ, server chạy trận, rời trận là thua, rớt mạng thì server giữ ghế 30 giây (trận đứng yên, vào lại thì đếm 2 giây rồi chơi tiếp, quá hạn hoặc quá 60 giây cả trận thì thua), server bù chênh lệch độ trễ tối đa 100 ms, trận lưu là `badminton` và cộng ĐRL. Chưa có xem trận. Có Tập trả cầu cho người mới (không tính điểm), game nói lý do mỗi cú hụt. Scene chơi thử riêng
vẫn còn. Chưa có: Học chơi từng bài, art chính thức (art hiện là bản nháp),
khảo sát vị trí sân thật. Vật lý cầu dùng lực cản bình phương, cầu chạm người là lỗi. Mới thử bằng máy (kể cả hai bản game thật qua server cục bộ); chưa ai chơi luật mới hay trận online bằng tay. Chi tiết: [BADMINTON.md](BADMINTON.md).

**Bida.** UIT 8-Ball Pool ở bốn bàn Tòa A tầng 2 (PD-102, PD-103): bấm E ở bàn → Kiểu đấu → đấu máy ba mức,
**luyện tập một mình** (không lượt, không lỗi, không lưu gì) hoặc **online 1v1**. Lõi vật lý tự viết (trượt, lăn, xoáy trên, dưới, ngang), luật WPA rút gọn, đường ngắm, thanh
lực, bảng xoáy, chỉ chơi bằng chuột hoặc cảm ứng (không phím nào ngoài Esc; có `PoolHud` chừa lề khoét màn hình và nút Back lúc hết trận), âm thanh phát theo va chạm (tiếng bàn là bản thu CC0). Đấu máy khi online lưu `pool_npc`. Online: server chạy
trận, 30 giây mỗi cú, mạng khựng thì bi vẫn lăn đều (client tự chạy trọn cú từ ảnh chụp đầu tiên, server vẫn là bên xét), rớt mạng thì ghế được giữ 45 giây (tổng 90 giây mỗi trận) và vào lại nhận nguyên bàn, Rời trận là thua, đấu lại đổi người
phá, trận lưu là `pool` và cộng ĐRL. Bản phối mới tăng độ rõ của gậy và bi theo lực, giảm tiếng phụ khi phá,
còn cần nghe thử trên loa và tai nghe. Bản Web đạt ngưỡng hiệu năng trên máy bàn. Chưa có: khung Figma và art chính thức (bàn, bi, HUD đang vẽ bằng code), đo bản Web trên điện thoại,
xem trận. Đã chơi thử ngoại tuyến trên điện thoại Android thật (`uiters_debug.apk`), gồm cả chế độ luyện tập mới, nút `Xếp lại bàn` 44 px và thanh HUD `24 px`; trận 1v1 online đã chạy trọn ván bằng hai cửa sổ thật trên một máy (trễ 200 ms, tắt hẳn một cửa sổ rồi vào lại); còn thiếu chơi thử online trên hai máy thật. Chi tiết: [POOL.md](POOL.md).

**Bóng bàn.** Bốn bàn 3D ở Tòa A tầng 2 có đấu máy ba mức (`pingpong_npc`) và online 1v1 (`pingpong`).
Có thể bấm E từ các phía có lối đi quanh bàn, tương tự bàn bida.
Hàng Chơi với người dùng bố cục của bida. **Đấu tại chỗ** mở phòng chờ hai ghế và **Mã, link, xếp hạng** mở trang
tạo phòng, nhập mã và Elo.
Máy chủ tính điểm, giữ ghế 30 giây mỗi lần rớt mạng (tối đa 60 giây cả trận) và đổi người giao khi đấu lại. Chi tiết ở [PINGPONG.md](PINGPONG.md).

**Đấu online 1v1 (PD-115).** Cả năm môn có mã trận riêng, liên kết Web, mời bạn xuyên phòng, đấu lại và bảng Elo
riêng. Trận riêng là giao hữu: mã, link và bạn bè để mời nằm chung một màn, link đưa thẳng vào ghế, khách vào là sẵn
sàng và chủ phòng chỉ bấm Bắt đầu. Phòng và ghế giữ 10 phút kể cả khi một người sang tab khác hay rớt mạng; người kia chơi với máy
trong lúc chờ. Phòng campus riêng cũng có link `#room=` và giữ 10 phút khi trống vì rớt mạng. Xếp hạng yêu cầu cùng sân hoặc bàn trong cùng phòng, bóng rổ giữ cách tính Elo và
mời tại sân. Còn [chơi thử](PLAYTEST.md) trên hai thiết bị thật.

**Bảng tin.** Năm bảng tin trong trường đọc được: dẫn đầu tuần của Ném bóng và Ghế nóng, hạng của bạn, Cú ném hôm nay, sự kiện đang diễn ra
(tên người dẫn đầu là tên trên bảng xếp hạng). Trong lúc chờ đối thủ ở phòng 1v1 thì chơi với máy được, có người vào thì trận máy dừng, không tính thua.

**Gợi ý đúng lúc.** Xem thẻ người đứng cạnh, Đi nhanh khi đi bộ lâu, chat khi có người vào phòng: mỗi câu hiện một lần trên một máy,
cách nhau ít nhất 60 giây, đã tự làm rồi thì không hiện; tắt ở Cài đặt › Gợi ý.

**Làm quen.** Đứng gần người khác thì có gợi ý [E] "Chào <tên>", mỗi cặp một lần mỗi ngày, server nhớ trong bộ nhớ. Thẻ
thu nhỏ có Chào, Rủ chơi, Kết bạn; Ẩn tin, Chặn, Báo cáo nằm sau "···". Sáu người đứng sát nhau vẫn đọc đủ tên. Chưa thử với
người thật và điện thoại (PLAYTEST "Hai người: chào nhau và thẻ người chơi").

**Vào trận và kết quả.** Năm môn đấu máy dùng chung một màn vào trận: mức chơi lần trước chọn sẵn, một lần bấm là vào; trận đầu có từng
câu nhắc ngắn thay cho trang hướng dẫn. Mọi màn kết quả có chung một dải nói ván đó mang về gì (kỷ lục, thử thách, ĐRL và mốc
gần nhất); chưa lưu được thì nói lý do kèm Thử lại, server chỉ lưu một lần. Chưa ai chơi thử bằng tay với người mới.

**Đo ẩn danh (PD-122).** Server ghi một dòng cho mỗi lượt vào (thời gian tới từng bước, lượt chơi, thời gian tải, FPS, ping), không
tên, không tài khoản, mã người chỉ sống một ngày, tự xóa sau 90 ngày; trang quản trị và `tools/playtest_report.py` đọc, chỉ tính tỉ lệ từ 20
người. Luôn bật, không có nút trong game; trang Quyền riêng tư trên web ghi rõ. Đang chạy trên server thật.

**Phản hồi chung của minigame.** Bảy màn minigame kết thúc trận cùng một kiểu trong 1,7 giây (khựng hình, chữ, nhạc, màn kết quả trượt lên), bấm
là bỏ qua, thắng thua sát nút có thêm "Sát nút!". Điện thoại rung khi hết trận, tắt được trong Cài đặt. Bóng đá có tiếng sút, nảy, xà và lưới
riêng, chờ chủ dự án nghe. Bida, bóng bàn và Lớp học dùng chung `GameFeel` bốn mức (nhỏ, vừa, lớn, thua): khựng
hình ngắn (tối đa 9 khung hình, không dừng trận hay kết nối), rung theo trauma, "+N", tia và pháo giấy, bida chỉ nghe bi rơi khi ghi điểm,
bóng bàn và Lớp học có nốt cao dần theo chuỗi, băng thắng bấm để bỏ qua kèm nhạc thắng và hạ nhạc nền; "Giảm chuyển động (mọi môn)" tắt rung
và khựng. Số liệu chỉnh ở `game_feel.tres`; chưa ai chơi thử bằng tay hay đo khung hình trên bản Web.

**Piano.** Trong Tòa A: 4 phím D F J K ở mọi độ khó, 30 bài có quyền rõ ràng, ghi trong `MUSIC_CREDITS.md` (thêm hoặc gỡ bằng `tools/piano_song.py`; bài chưa xác minh quyền bị chặn ở CI và khi build; chỉ Ode an die Freude luôn giữ), 3 độ khó, tiếng đàn tổng hợp, hiệu chỉnh độ trễ, điểm và bảng
xếp hạng theo bài (lượt dưới 30% chính xác không tính), người đứng gần nghe được tiếng và vỗ tay khi xong bài. Bấm trúng thì phím lún và có hạt màu,
hụt thì báo "Sớm" hoặc "Muộn"; hết bài nhân vật đứng dậy cúi chào rồi điểm mới đếm lên, bấm là bỏ qua. Màn Chọn bài hai cột cho thư viện nhiều bài: tìm không dấu, yêu thích, sắp xếp, nghe thử; chưa thử trên điện thoại thật. Menu có Chơi, Đàn tự do và Chơi cùng bạn (hai người thay
phiên từng câu của bài có câu nhạc, không tính điểm). Hộp thư giai điệu: ghi 8 giây trong Đàn tự do, gửi cho bạn bè nghe và đáp lại. Có bàn phím chạm 4 phím. Đàn tự do: 5 phím ngũ cung trên vòng đệm, không
tính điểm. Sau lượt thi có Tập câu: nghe
mẫu rồi tập lại câu hụt nhiều nhất. Ode chỉnh tay theo 4 câu ; chưa ai nghe thử ba mức, chưa ai chơi tay bản 4 phím. Nốt Khát Vọng 20 do máy tách từ bản thu, chủ dự án nghe nhận ra bài; chưa ai chơi thử ba mức. 26 bài của bộ sưu tập chưa ai nghe bằng tai. Chi tiết: [PIANO.md](PIANO.md).

**Lớp học.** [UITERS BILLIONAIRE](CLASSROOM.md) ở CLC Tòa C với Thầy Đông. Máy chủ điều phối hàng chờ,
15 câu, bình chọn, gợi ý bạn bè và kỷ lục cá nhân. Luyện tập ngoại tuyến có bộ đề riêng. Sảnh có thẻ Cách chơi,
kết quả báo kỷ lục mới, Xem lại ghi từng câu đã chọn gì; các màn này chưa ai chơi thử với người thật. Thầy Đông vẽ theo ảnh thật
(thầy đã đồng ý) và làm MC trên màn chơi. Điểm môn cũ còn trong cơ sở dữ liệu nhưng không hiển thị. Lượt chơi có
nhạc riêng tự tổng hợp (bốn nền theo thang điểm, nền trợ giúp và chín đoạn nhạc ngắn, PD-112), chờ nghe duyệt.
**Đấu kiến thức** cho 2–4 người cùng phòng thi 15 câu, có câu phụ và bốc thăm nếu vẫn hòa. Chưa thử trên nhiều thiết bị thật.

**Tiến trình (G12).** Sổ ĐRL (nhận từ minigame, trận online, buổi học, thử thách hằng ngày, nhiệm vụ, điểm danh cổng,
có trần theo ngày), con đường cột mốc theo năm học, huy hiệu năm trước tên, vật phẩm và danh hiệu do server cấp, tốt
nghiệp. Thẻ SV dùng chung (MSSV, Khoá), thẻ điểm danh 5 dấu không hết hạn. Mỗi lần nhận ĐRL đều nói từ đâu, ô
"Hôm nay" mở bảng mọi cách nhận, mục tiêu ngày là 40.  Tủ đồ có sân khấu nhân vật và mười mục có tên
(Mũ, Áo, Quần, Balo, Cầm tay, Thẻ, Danh hiệu, Kính, Tóc, Màu tóc). Sự kiện Giáng sinh 15–31/12, lặp lại mỗi năm (`--event-now` để thử). Chi tiết:
[PROGRESSION.md](PROGRESSION.md).

**Cảm ứng.** PD-068: `TouchSettings` trong Cài đặt, `CampusTouchHud`, `VersusTouchHud`, `FootballTouchHud`,
`BadmintonTouchHud`, `PianoTouchHud`, `PoolHud`, `TouchComposeBar` cho ô nhập (kèm bỏ auto-focus khi bật cảm ứng trên `LoginScreen`, `FriendsPage`, `CharacterScreen`, `RoomScreen`), `TouchHitButton` (mở rộng vùng nhận chạm thực tế `>= 44×44` trong khi giữ nút nhỏ gọn ở `ChatPanel`, `WardrobeScreen`), `InteractionPrompt` giữ chiều cao 19 px với vùng chạm 44×44, `ChatPanel` chừa 4 cạnh safe-area + bàn phím ảo + co vừa khung màn hình dọc và `%FinderScroll` kẹp chiều cao trên bàn phím, `ShootoutScreen`/`ShootoutHud`/`ShootoutPause`/`ShootoutResult` hỗ trợ chạm trực tiếp & nút góc ném/tạm dừng/Tập góc này 44 px, `BadmintonDrillScreen`, `VersusTutorial` (Thử 30 giây, dùng `touch_instruction`, nhãn nút chạm và mẹo chạm), `ClassroomScreen` (gợi ý chạm hiệp 1 và nút `Xem lại` đặt tách dưới bảng xếp hạng) chuẩn hóa nút 44 px, lớp phủ "Xoay ngang điện thoại" trên Web dọc. Trang Web trên điện thoại (`web/shell.html`): lần chạm đầu ở màn logo đưa cả trang vào toàn màn hình và khóa ngang (Android; iPhone không cho trang web làm việc này), giữ màn hình sáng, chặn cuộn trang, kéo để tải lại, menu giữ ngón và phóng to trên vùng game; lớp "Xoay ngang" có nút **Chơi toàn màn hình** cho máy khóa xoay; có `manifest.webmanifest` để thêm game vào màn hình chính (không service worker, vẫn cần mạng); hàng **Toàn màn hình** trong Cài đặt điều khiển toàn màn hình của trang và nhớ lựa chọn; nút Back của trình duyệt đóng thứ đang mở như Back của app Android, ở màn tiêu đề thì Back kế tiếp mới rời trang; iPad được nhận là máy cảm ứng. Phần này chưa thử trên điện thoại thật ([PLAYTEST.md](PLAYTEST.md)). Đã chuyển Figma A00–A42,
trừ A01 và A03 (thiếu art) và A41 (hiệp 3 đã bỏ). Phạm vi đã kiểm thử trên điện thoại thật và các mục còn mở nằm ở phần App Android.
Trên máy tính và điện thoại, game phóng theo bội số nguyên. Khi đi ngoài khuôn viên, khung nhìn mở rộng và HUD bám theo mép. Trong nhà, menu và minigame giữ khung 640×360 ở giữa (PD-069). Chưa thử thay đổi này trên điện thoại thật.

**CI/CD.** `game/tests/suites.txt` liệt kê mọi check Godot; `tools/run_godot_suites.py` chạy chúng ở máy và trên CI.
CI chạy trên GitHub Actions (`ci.yml`, đã thay CircleCI): job `lint` chạy trước, rồi `python-tests`, `godot-tests` chia 4
nhóm và `web-export` (dựng bản phát hành giữ 3 ngày) chạy song song; job `ci` tổng hợp và là check bắt buộc để merge vào
`main`; PR chỉ sửa tài liệu bỏ qua phần Godot. `deploy/deploy.sh` chỉ deploy commit có check `ci` xanh (hoặc đã qua
`tools/ci_local.sh`). `tools/ci_local.sh` chạy các check đó trên Mac của owner; `ci.yml` cũng chạy tay được (job tổng hợp khi đó tên `ci (manual)`, không tính là đạt). `build.yml` dựng bản phát hành khi có tag `v*` (giữ artifact 3 ngày, không deploy).

**Tải bản Web.** Lần tải đầu là 14,8 MB (brotli), có ngưỡng chặn trong `deploy/web_size.py`; trang tải hiện đúng phần trăm và số MB.
Mạng đứt giữa chừng thì trang tự tải tiếp (5 lần) rồi mới báo lỗi. Trình duyệt tắt phần đồ họa hoặc game sập thì hiện thẻ "Game gặp sự cố" có nút Tải lại.
Trang đặt khung game theo điểm ảnh thật của máy, nên điện thoại có tỉ lệ lẻ (2,625; 2,75) được phóng 3 lần thay vì 2.
Nhạc, âm nền và tiếng bước chân trong trường (7,4 MB) tải sau, lúc game đã mở, nên vài giây đầu có thể im tiếng (PD-121). Mục tiêu
12 MB chưa đạt: còn nhạc màn mở đầu và âm thanh minigame có thể tách tiếp.

**Deploy.** VPS chạy Docker Compose (Caddy, server xuất headless, sao lưu, rollback), public tại
`uiters.vinci-048.tech` qua Cloudflare Tunnel. Kết nối lúc chơi có thêm địa chỉ thứ hai `play.vinci-048.tech` (PD-126) để tránh
tuyến Viettel hay mất gói: game thử cả hai lúc mở và dùng địa chỉ vào trước. Khi tải game lỗi, màn “Chưa thể vào trường” tự kiểm tra và tải lại
trang khi bản Web sẵn sàng, giữ nguyên liên kết mời vào trận.
Để hiện màn này cả khi VPS hoặc tunnel sập, cần bật riêng Cloudflare Worker (PD-117, chưa triển khai trên trang công khai).
`deploy/deploy.sh` chỉ deploy commit đã vào `main` và CI xanh (khẩn cấp: `--skip-ci "<lý do>"`, được ghi lại), dựng trên
máy Mac, tải lên, kích hoạt và tự rollback khi Docker Compose lỗi hoặc health check hỏng; `deploy/ctl.sh rollback` cũng tự
quay lại bản đang chạy nếu bản cũ hỏng. Trước khi đổi bản, người đang chơi được báo trước 60 giây, không mở trận hay tiết học mới
và trận đang chơi được chờ xong (tối đa 5 phút); tên file Web theo phiên bản nên tải lại trang một lần là có bản mới. Máy Mac của chủ dự án tự chép bản sao lưu từ VPS lúc 12:00 mỗi ngày (`deploy/pull_backups.sh --install`, đã cài); chưa có cảnh báo tự động khi sao lưu hỏng hay khi máy chủ sập (phần máy chủ: PD-119, chờ duyệt). Mỗi deploy cập
nhật site public. Bản đang chạy: xem bằng `deploy/ctl.sh status`.
Chi tiết: [DEPLOYMENT.md](DEPLOYMENT.md).

## Lộ trình

| Bước | Nội dung | Trạng thái |
|---|---|---|
| G0 | Tài liệu online, ghi quyết định, ID sân bóng rổ | Xong (PR #57) |
| G0b | Gỡ code Chapter 1 | Xong (PR #58) |
| G1 | Spike mạng: server headless, hai client thấy nhau | Xong (PR #59) |
| G2a | Shell `game.tscn` với `LevelHost`, `LevelFacade` (PD-018) | Xong (PR #60) |
| G2b | Phòng (UIT + mã 6 ký tự, tối đa 20) và màn phòng | Xong (PR #61) |
| G2f | Font Uiters Pixel thay VT323 | Xong (PR #62) |
| G2c | Tên trên đầu, chat, bong bóng, HUD | Xong (PR #63) |
| G3 | Đăng nhập Google UIT, SQLite `players`, màn đăng nhập | Xong (PR #64) |
| G4 | Tạo nhân vật paperdoll, đồng bộ ngoại hình | Xong (PR #65) |
| G5a | Nhiệm vụ đầu, nội thất Tòa A, cửa và cache level (PD-049) | Xong (PR #66) |
| G5b | Tủ đồ "Thẻ SV & Tủ đồ", mũ tân sinh viên | Xong (PR #67) |
| G6a | Chế độ MINIGAME, Ném bóng ở 2 sân sau Tòa C | Xong (PR #68) |
| G6b | Điểm trên server, kỷ lục, bảng xếp hạng, băng đô | Xong (PR #69) |
| G7 | Piano ở Tòa A dùng chung (PD-050), `ScoreGame` (PD-056) | Xong (PR #70) |
| G8 | Đối kháng offline với máy | Xong (PR #71) |
| G9 | Đối kháng online, Elo, schema 4 | Xong (PR #72) |
| G10 | Menu Esc 5 tab (PD-057), đồng hồ HUD, bạn bè (PD-058) | Xong (PR #73) |
| G8R | Đối kháng làm lại nhìn ngang 1v1 (PD-059) | Xong (PR #74) |
| G8S | Âm thanh, kiểu cầu thủ, Đang nóng, vật phẩm (PD-060) | S1 xong (PR #75); S2–S4 chưa làm |
| G8T…T-5 | Lối chơi theo thể loại, thanh lực, khắc chế, Học chơi (PD-061…065) | Xong (PR #75) |
| HF | [UIT Head Football](HEAD_FOOTBALL.md) trên campus (PD-066, PD-115) | Đã có 1v1, Sân 5 đấu máy một hoặc hai người và 2v2. Còn thử trên thiết bị thật và phát hành cùng máy chủ. |
| BD | UIT Badminton trên campus (PD-074) | Đã merge (PR #100, #101); còn thiếu như mục Cầu lông |
| NX | Nhà xe theo video của chủ dự án, điểm khám phá thứ 10 | Đã dựng, art đã duyệt; còn đo FPS ở nhà xe lớn trên điện thoại |
| TC | Nội thất Tòa C 3 tầng theo video (PD-090), prototype Figma "Tòa C – Nội thất" | T1, T2, T3 xong, nối bằng thang A, B, C; bốn lối ra vào (cửa chính, torii, phía quán cafe và phía Tòa E); art đã duyệt |
| TB | Sân khấu mini và nội thất Tòa B (PD-091) theo video đi bộ | Đã dựng tầng G và tầng 1, art chờ duyệt |
| TA | Tòa A tầng 1 theo video (PD-092), cửa sau ra campus; tầng 2 theo video (PD-093), chỗ đặt bida, bi lắc, bóng bàn | Tầng 1 xong, art đã duyệt; tầng 2 đã dựng, art chờ duyệt; bida xem dòng PL, bóng bàn xem [PINGPONG.md](PINGPONG.md); bi lắc chưa làm; tầng 3 chờ dữ liệu |
| PL | UIT 8-Ball Pool ở bốn bàn bida Tòa A tầng 2 (PD-102, PD-103), [POOL.md](POOL.md) | Xong và đã deploy: đấu máy, luyện tập, online 1v1 có giữ chỗ và đấu lại, âm thanh theo va chạm; bản Web máy bàn đạt ngưỡng; còn khung Figma, art chính thức, đo trên điện thoại, chơi thử bằng tay |
| PP | [Bóng bàn](PINGPONG.md) ở Tòa A tầng 2 | Đã có đấu máy và 1v1 xuyên phòng. Còn thử Web hai máy, đo trên điện thoại, duyệt giao diện và phát hành cùng server. |
| P0–P9 | UITERS BILLIONAIRE (PD-111) | Đã tích hợp. Còn duyệt nội dung, cân bằng và thử nhiều thiết bị với người thật. |
| Touch | Giao diện cảm ứng Web mobile (PD-068), Figma A00–A42 | Xong (PR #98), trừ A01, A03, A41; trang Web cho điện thoại (toàn màn hình, Back, bàn phím ảo, khung nhìn mở rộng) xong, còn chơi thử trên máy thật |
| G11 | Phát hành: server container, bản Web, Android | Web public xong; APK debug đã test ngoại tuyến + `--dev-login` (chat, bạn bè, minigame, Lớp học) trên điện thoại Android 16 thật; đăng nhập Google Android chạy trên máy ảo, cả bản Hosted release (đã có khóa phát hành và OAuth client Android cho cả khóa debug lẫn khóa phát hành); còn thử bản Hosted release trên máy thật |
| G12 | ĐRL, năm học, thẻ SV, tủ đồ, Giáng sinh (PD-075…077) | Xong (PR #103) |
| DL | Liên kết Discord (PD-105): đợt 1 server, database, Cài đặt; đợt 2 nút Discord ở màn hình chính, Bạn bè thấy Bật/Tắt ở Thẻ SV, tên Discord trên thẻ của bạn bè, Mở Discord ở tab Bạn bè | Đã deploy và bật; còn chơi thử |
| DB | Huy hiệu Discord (PD-107): Linked Roles theo năm học, tốt nghiệp, ĐRL, Elo; bảng `discord_role_sync` (schema 10), giao thức 22, `tools/discord/role_metadata.mjs` | Phần game đã deploy và bật; trên server Discord thật đã nối lại app và đặt điều kiện cho 6 vai trò, chưa thử bằng tài khoản thật (việc 9) |

**Pixel Perfect khuôn viên — tạm dừng sau 2B.** Giữ bố cục hiện tại, ghi nhận các điểm cần sửa theo tọa độ
trên bản đồ khi chơi. Khi có thêm tư liệu, đối chiếu lại tỷ lệ các khu đất trống và khoảng cách giữa các khu,
nhất là gần sân bóng đá và cổng sau. Các bước đề xuất khi tiếp tục:

- **2C** Đồng bộ cây, cau, bụi và thảm cỏ trước, sau đó rà bồn cây và các khoảng trống. Giữ lối đi và ranh va chạm.
- **2D** Rà ghế đá, đèn, biển, thùng rác và hàng rào, giữ đúng vị trí tương tác.
- **2E** Đồng bộ bảng màu, ánh sáng và bóng đổ.
- **2F** Đi thử toàn tuyến, kiểm tra va chạm, độ đều điểm ảnh và rung camera. So sánh tốc độ khung hình,
  thời gian mỗi khung, tải GPU và bộ nhớ trên máy tính, Web và điện thoại trong phạm vi đo được.

**Việc để sau — bỏ viền đen trên Web máy tính.** Mở rộng nền quanh menu và trong nhà. Với mini-game PvP,
chỉ vẽ thêm cảnh trang trí ngoài sân, giữ nguyên tầm nhìn và vùng điều khiển của hai người chơi. Giữ cách hiển thị
hiện tại trên di động. Kiểm tra ở cửa sổ 1920×950 và 1366×650, bảo đảm hình ảnh vẫn phóng theo bội số nguyên,
lọc điểm ảnh gần nhất và căn theo lưới pixel. Ở 1920×950, vùng thi đấu 1280×720 phải giữ nguyên từng pixel.

## Mốc kiểm thử

Một lệnh cho mọi loại test: `python tools/test.py` (chạy phần mà nhánh thay đổi; `all` là toàn bộ, `doctor` cho biết máy
còn thiếu gì). Các lớp, báo cáo và luật nằm ở [TESTING_STRATEGY.md](TESTING_STRATEGY.md).

`game/tests/suites.txt` có 216 check Godot (155.643 phép kiểm trong 207 suite). Lần chạy đủ gần nhất ở máy (macOS, Godot
4.7.2, gồm check bản xuất Web) đạt cả 215 check lúc đó (chưa có `locked_screen_test`); các check Python và test công cụ Discord đạt. Ngoài ra có lớp `net` (server và
người chơi là các tiến trình riêng: rớt mạng, `kill -9`, dữ liệu xấu), lớp `e2e` (bản Web thật trong Chromium) và phần chạy
hằng đêm (fuzz với seed mới, chạy dài, tìm test chập chờn, cài bug giả để thử bộ test). CI chạy cả danh sách trên mỗi PR.

## Lỗi đã biết

- **Lỗi có test canh giữ** (mã `TB-…`): danh sách, bằng chứng và gợi ý sửa ở [`tests/known_bugs.json`](../tests/known_bugs.json);
  mỗi báo cáo test liệt kê lỗi nào còn. Nặng nhất là TB-01: khi database không ghi được, một lần đăng nhập có thể nhận
  tài khoản của người khác.
- Trận bóng rổ online mà cả hai người đứng yên hòa 0–0 thì vào hiệp phụ mãi và giữ sân; giới hạn thời gian là câu hỏi
  mở trong [GDD.md](GDD.md) §8.
- `python tools/art/render_phase03_art.py --check` render lại và ghi đè file đã xuất (tileset `.tres`, palette,
  `docs/art/manifests/*`, `docs/art/ASSET_MANIFEST.json`) trước khi so. Đừng chạy khi cây làm việc còn thay đổi chưa commit.
- Godot vẫn thoát 0 sau lỗi script trong hàm `await` (xem `TESTING_STRATEGY.md`); `SceneTreeTest` và
  `run_godot_suites.py` đều bắt lỗi này, script không dùng `SceneTreeTest` mà chạy tay thì không.
- Khi có server phát triển nghe ở cổng 9080, `ui_screens_test` có thể hỏng chập chờn ("rpc node checksum failed").
- Trên site public, kết nối WebSocket có lúc bị đóng giữa chừng khi người chơi đang đi lại; server, Caddy và
  cloudflared không ghi lý do (nghi phía Cloudflare hoặc mạng). Game tự nối lại và vào lại phòng.
- Tòa nhà sắp xếp theo điểm chân trước nhất, nên người chơi sát tường trong hốc có thể bị tường che đỉnh đầu (Tòa A
  không còn lỗi này, PD-118).
- Rìa tây có hai cột đèn (`Lamp_street_lamp_12/13`) và một dải vỉa hè rộng khoảng 20 px nằm sau ranh bản đồ (`Boundary/Blocker`), người chơi không bước lên được; hệ đường/vỉa hè hiển thị chính đã chuyển sang `CampusRoadRemasterGround` v03 sạch (cần đồng bộ lại `Ground v02` nếu dùng làm nguồn xuất về sau).
- `main.tscn` ẩn ba placeholder layout sinh ra và tắt hai collision hàng rào theo tên; ID dữ liệu mới sẽ làm chúng hiện
  lại (`readable_sign_test.gd` và `gate_frontage_test.gd` kiểm việc này).
- Phím debug của campus (`CampusDebugKeys`) vẫn là physical keycode; chuyển sang action InputMap là việc dọn dẹp tùy
  chọn, chỉ làm khi được yêu cầu.
- Chữ gợi ý (placeholder) của mọi ô nhập `LineEdit` dùng `#987051` trên nền giấy, tương phản 3,51:1, dưới mức 4,5:1 của
  [UI_STYLE.md](art/UI_STYLE.md) mục 8; chưa test nào đo màu này. Sửa ở `font_placeholder_color` trong `ui_theme.tres`.
- RPC `_discord_roles` (nút Bật/Tắt huy hiệu của app cũ) đã quá hạn gỡ: PD-107 hẹn gỡ ở lần tăng `NetProtocol.VERSION` kế
  tiếp, nay giao thức là 34 mà RPC vẫn còn. App cần nó chỉ nói tới giao thức 29 nên không vào được nữa, chỉ còn test gọi.
  Gỡ RPC làm đổi fingerprint nên phải tăng `VERSION` cùng lúc.
- Các frame Figma 56:42, 57:76, 57:115, 57:145, 57:184 không còn khớp với code.

- Server khởi động lại thì quên chỗ đứng của người chơi (chỉ giữ trong bộ nhớ); người đang ở trong tòa hay giữa trường
  có thể thấy mình ở chỗ khác sau khi nối lại.
- Sau khi server khởi động lại, hai người cùng nối lại ở sân bóng rổ có lúc chưa thấy nhau trong vài giây dù phòng báo đủ người.
- Ở cỡ phóng từ 2 lần, khung hình đầu tiên khi trường hiện lại (đóng minigame, ra khỏi tòa) là một màu xám.

## Rủi ro

| Rủi ro | Giảm thiểu |
|---|---|
| Chưa thử đăng nhập bằng một Gmail ngoài danh sách test của Google | Chủ dự án đặt Audience là External, điền Branding rồi thử ([NETWORK_DEV.md](NETWORK_DEV.md)) |
| Ai cũng tạo được nhiều tài khoản Google nên khóa tài khoản dễ bị lách | Chặn và báo cáo trong game; theo dõi mục Báo cáo của trang quản trị hoặc `deploy/ctl.sh mod reports` |
| Độ trễ và băng thông với 20 người một phòng trên Web chưa đo | Đo trong một buổi chơi thử trên site public |
| `godot-sqlite` là plugin GDExtension (v4.9, binary trong repo, khoảng 13 MB) | Đã chạy trên Godot 4.7.2 (macOS, test headless, thư viện Linux trên CI); không đưa vào bản Web |
| `NetServer` dài khoảng 1.200 dòng (phần quản lý trận đã tách sang `ServerMatchHub`; giới hạn và vị trí giữ lại khi rớt mạng thêm vào đợt sửa bảo mật) | Tách phần join hoặc từng nhóm handler ra helper trước khi thêm tính năng server |
| Ba registry trận online (`ServerMatches`, `ServerBadmintonMatches`, `ServerPoolMatches`) cùng một khuôn | Gộp lớp cơ sở chung trong một PR riêng (PD-103) |
| Kết quả bida giữa trình duyệt (WASM) và server Linux chưa được so; client luôn theo snapshot của server nên lệch chỉ là bi giật nhẹ | Đã có cách đo (hash 100 cú phá, log số lần sửa mỗi cú; [NETWORK_DEV.md](NETWORK_DEV.md) mục 5c): còn lấy hash trên Linux và Web để so |
| `GameShell` đã tách `OnlineScreensWiring`, `WardrobeWiring`, `ShellHudWiring` và `MinigamesWiring` | Tiếp tục tách phần vòng đời phòng / đổi level nếu shell phình thêm khi bổ sung tính năng |
| `GameplayRoot` dài khoảng 350 dòng (giới hạn PD-002 khoảng 150) | Tách phần gắn level ra `*_wiring.gd` trước khi thêm nữa |
| Server chỉ kiểm sự kiện nhiệm vụ xảy ra gần mục tiêu (`ServerProgress.SPOTS`), không kiểm được cuộc trò chuyện có thật | Chấp nhận cho nhiệm vụ đầu. Điểm minigame vẫn do client báo; server chỉ kiểm giới hạn (PD-047): Ném bóng do server tự tính lại từ từng cú ném (PD-108; bot ngắm chuẩn đúng nhịp vẫn có thể); piano theo các nốt client đã gửi qua relay, đúng nhịp đồng hồ server |
| Hiệu năng Web trên máy yếu và điện thoại: khởi động chặn luồng chính hai đoạn, dài nhất khoảng 1,4 s trên máy bàn, đoạn sau khi màn logo đã hiện; khoảng 10.000 node campus | Đã làm (PERF-06): index SQLite theo người chơi, cache dài cho file phát hành, Paperdoll không ghi lại frame khi đứng yên, bản đồ M dựng sẵn (gói client bỏ JSON 4,7 MB), campus ẩn dưới màn đăng nhập. Mặt đất campus gộp còn 34 đa giác, trường hiện lại không phải vẽ lại từ đầu, mỗi khung hình bớt một lần hỏi card đồ họa. Các hướng còn lại chờ chủ dự án chọn (mục 12 bên dưới) |
| Vị trí đặt trên bản đồ bị hiểu là thông tin thật về campus | Cờ provisional trong dữ liệu và `CAMPUS_REFERENCE.md` |

## Việc chờ chủ dự án

1. PD-023 (sinh NPC theo roster) vẫn `Proposed`. PD-089 (`Proposed`): ghi nhận `GameShell` và `GameplayRoot` cùng là
   gốc nối hệ thống (sửa PD-002 cho khớp code); chờ duyệt. Bida (PD-102, PD-103, [POOL.md](POOL.md) mục 10): chơi thử
   theo [PLAYTEST.md](PLAYTEST.md), duyệt khung
   Figma và màu nỉ, yêu cầu art chính thức, đo bản Web trên điện thoại.
2. Các câu hỏi [MỞ] trong [GDD.md](GDD.md) §8, gồm các câu mới về tiến trình: nhịp ĐRL (hiện Năm 2 sớm nhất ngày 3),
   thử thách ngày loại "đi" và "cùng nhau", đối kháng online, Bí mật UIT.
3. Nội thất: chơi thử và duyệt art Tòa A tầng 2 và Tòa B tầng G, tầng 1 ([PLAYTEST.md](PLAYTEST.md), mục Chơi thử Tòa A tầng 2 và Chơi thử nội thất Tòa B); Tòa B tầng G còn thiếu video phần phía tây (từ WC nữ tới thang bộ 4); Tòa A tầng 3 cần video đi bộ hoặc ảnh khảo sát. Số phòng Tòa C
   lấy theo myuit (bản đồ bên thứ ba), chưa đối chiếu tại trường.
4. Ghế nóng. Duyệt ngân hàng câu hỏi và chơi thử theo [PLAYTEST.md](PLAYTEST.md).
5. Buổi chơi thử 5 người ([PLAYTEST.md](PLAYTEST.md)); độ khó máy giữ nguyên tới lúc đó.
6. Nghe thử trong game: tiếng đàn tổng hợp, giọng và nhạc ở màn mở đầu; duyệt logo pixel (trạng thái `review`).
   Nghe và duyệt “Morning at UIT” trên tai nghe và loa điện thoại theo PLAYTEST.md.
7. G12: duyệt Figma 27–29 và art vẽ bằng code (trạng thái `review`).
   Nhà xe: đo FPS ở nhà xe lớn trên điện thoại ([LANDSCAPE_PLAYTEST.md](LANDSCAPE_PLAYTEST.md), mục Motorbike parking).
8. Việc còn lại của G11 và sau đó: Google Console (External, Branding), thử bản Android Hosted release trên máy thật ([DEPLOYMENT.md](DEPLOYMENT.md) mục 8), chọn người xử lý báo cáo; bảng xếp hạng đặt trong thế giới cạnh sân và cạnh
    đàn; gắn `versus_dust_v01.png` (bụi lướt) và `versus_hoop_front_v01.png` (nửa trước vành rổ); bạn bè: tìm ngoài phòng, vào phòng của bạn, chân dung
    trong danh sách; chưa thử: mạng chậm thật, 20 người một phòng, luồng vào lại trận ở mức shell.
9. Liên kết Discord (PD-105): chơi thử theo [PLAYTEST.md](PLAYTEST.md) mục "Kiểm tra liên kết Discord".
   Server Discord ([tools/discord/README.md](../tools/discord/README.md)) đang chạy: kênh, vai trò, onboarding 2 câu,
   Hướng dẫn máy chủ, Rules Screening, forum `bao-loi` và `gop-y`, `#lien-he` cho chuyện riêng; bảy kênh minigame đang ẩn, gom
   về `#minigames`; các kênh THÔNG TIN và `#leaderboard` đã khóa gửi tin. Link mời mới vào `#welcome` có trong bản game kế tiếp.
   Server game tự đăng bảng xếp hạng tuần (thứ Hai 08:00), báo khi có báo cáo mới và nhắc mỗi ngày khi còn báo cáo chưa xử
   lý, qua hai webhook đang bật (PD-116, [DEPLOYMENT.md](DEPLOYMENT.md) mục 10). Patch note nhắc role Game Updates và tự
   Publish, được kiểm tra trước khi dựng bản (cần `tools/discord/.env` trên máy deploy).
   **Huy hiệu Discord (PD-107) đã nối lại trên server thật** (22/12/2026): app UITERS SIMULATOR ở trong server, 6 vai trò
   có điều kiện. Chưa thử bằng tài khoản thật.
   Mọi việc còn lại trên Discord, theo thứ tự và kèm cách kiểm tra: [COMMUNITY.md](COMMUNITY.md) mục 8. Dùng chân dung
   Đậu Đậu làm avatar bot là bạn duyệt nó cho việc này. Chờ duyệt: kiểm tra máy chủ từ bên ngoài (PD-119, `Proposed`).
10. Thử gõ tiếng Việt, dán và emoji trong ô chat trên máy thật theo [PLAYTEST.md](PLAYTEST.md) mục "Kiểm tra gõ
    tiếng Việt trong ô chat".
11. Chạy 3 lượt demo hai người theo [PLAYTEST.md](PLAYTEST.md) mục "Demo hai người: hẹn nhau nghe đàn" và gửi lại phiếu ghi.
12. Hiệu năng (kiểm toán Phase 1), chưa làm: chia nhỏ tiếp bước nạp game sau màn logo (nên đo trên điện thoại thật
    trước); SQLite chế độ WAL + `synchronous=NORMAL` (chỉ khi tick server giật lúc ghi; mất tối đa vài giao dịch cuối
    nếu VPS mất điện; cần kiểm `backup.sh` với file `-wal`); giới hạn độ nét canvas trên điện thoại DPR 3 xuống 2; gộp
    sheet Paperdoll (khi buổi chơi thử đông người cho thấy FPS tụt).
13. Bản Web trên điện thoại: chạy mục "Kiểm tra trên điện thoại thật" của [PLAYTEST.md](PLAYTEST.md) trên Android
    (Chrome), iPhone (Safari) và iPad, kèm bảng "Đo hiệu năng trên điện thoại". Cần kết quả riêng cho ba việc: đăng nhập
    Google khi mở game từ màn hình chính của iPhone, lề tai thỏ trên iPhone, và gõ tiếng Việt với bàn phím ảo.
14. Trang quản trị (PD-125): gia hạn chứng chỉ thiết bị trước ngày 24/12/2027 ([DEPLOYMENT.md](DEPLOYMENT.md) mục 11).
15. Số liệu và cảnh báo (PD-128): sau khi deploy, xem lại ngưỡng cảnh báo sau một tuần chạy thật và đo thời gian truy vấn trên VPS. Server sập hẳn thì
    không tự báo được: cần một nơi bên ngoài gọi `/healthz/game` (chủ dự án chọn dịch vụ).
