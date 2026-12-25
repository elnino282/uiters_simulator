# Uiters Online – Bản nháp tổng hợp (GDD online)

> Thiết kế game online, tổng hợp từ brainstorm 13–15/11/2026 và các quyết định sau đó. Mục **[MỞ]** là phần còn thảo luận. Game chỉ online (không còn chế độ chơi một mình). Trạng thái và lộ trình: [PROJECT_STATUS.md](PROJECT_STATUS.md).

## 1. Tầm nhìn
- Game **online** mô phỏng khuôn viên UIT cho **sinh viên UIT thật**: đi khám phá trường, gặp bạn bè, chơi minigame.
- Cảm hứng: **Gather Town** (khuôn viên thật làm nơi tụ họp) + **Play Together** (hub xã hội + minigame + phần thưởng).
- Trụ cột trải nghiệm: (A) tụ họp, gặp gỡ · (B) minigame thi đua.
- **Piano và bóng rổ chỉ là 2 minigame đầu tiên**; game sẽ có thêm minigame khác ở các địa điểm khác trong trường.
- Mục tiêu nộp: **cuộc thi**, tiêu chí **ý tưởng + đồ họa**. Không đặt hạn ngày cho dự án.
- Nền tảng: **Web** trên máy tính và điện thoại, cùng **APK Android** (xem 2b).

## 2. Các quyết định (nháp)
| # | Hạng mục | Quyết định |
|---|---|---|
| 1 | Chế độ chơi | **Chơi trực tuyến để lưu tiến trình.** Chương 1 chơi một mình, chế độ chương, save cục bộ: **bỏ** (15/11). Nhiệm vụ duy nhất là chuỗi ngắn "Trở thành Uiter" (2a). Ngoại lệ chạy trên máy: Ném bóng và Đấu NPC (điểm vẫn gửi server). Khi không nối được server, màn kết nối có "Xem thử trường" để đi dạo campus và luyện Ghế nóng ngoại tuyến, không lưu gì |
| 2 | Phòng | Phòng công khai "UIT" + **phòng riêng bằng mã** cho nhóm bạn, tối đa ~20 người/phòng. Phòng UIT đầy thì người kế tiếp tự vào "Phòng UIT chung 2", 3… (tối đa 10 phòng chung; phòng tràn trống thì đóng); mở rộng ~50 sau. Màn chọn phòng có thêm danh sách **phòng bạn bè đang mở** |
| 3 | Đăng nhập | **Mọi tài khoản Google** (08/12/2026, PD-100; trước đó chỉ `@gm.uit.edu.vn`); server kiểm ID token. Người ngoài UIT được cấp MSSV ngẫu nhiên và chọn ngành như mọi người ([PROGRESSION.md](PROGRESSION.md) §2.8). Tài khoản lưu SQLite trên server, xóa được trong Cài đặt; bản desktop chỉ vào được bằng `--dev-login` khi phát triển |
| 4 | Chế độ khách | **Hoãn – chưa làm ở bản đầu** (15/11). Ý tưởng giữ lại cho sau: dành cho test / giám khảo, điểm **không** lên BXH, thẻ "Khách tham quan", vẫn làm nhiệm vụ đầu |
| 5 | Vào game | Đăng nhập → tạo avatar (**mặc định không có đồ UIT**) → chọn phòng → xuất hiện **ngoài cổng**. **Lần đầu:** trình **giấy báo nhập học** để vào, xem cổng A mở ra (2a), rồi làm nhiệm vụ "Trở thành Uiter" (2a). **Từ lần sau:** tới gần cổng là **thẻ SV** tự quẹt, cổng mở, bảo vệ chào tên → đi bộ vào; thẻ "Chơi tiếp" mỗi ngày một lần dẫn về trò chơi lần trước |
| 6 | Khám phá | Hội thoại với NPC chạy trên máy người chơi. Năm bảng tin trong trường (**E**, "Đọc bảng tin") cùng mở một trang tin thật: người dẫn đầu tuần của Ném bóng và Ghế nóng, hạng của bạn, nét riêng của Cú ném hôm nay, sự kiện đang diễn ra. Tuần chưa có kỷ lục thì ghi đúng như vậy. Bấm **E** hoặc chạm **Ngồi** ở ghế ngoài sân, sảnh hay bàn tự học. Khi chơi trực tuyến, máy chủ xác nhận chỗ trống trong phòng và trên tầng hiện tại. Di chuyển để đứng dậy. |
| 7 | Chat | Gõ tay + emote; bong bóng trên đầu + khung chat; lọc từ, giới hạn độ dài/tần suất; người chơi tự ẩn tin, chặn, báo cáo; nhắn riêng cho bạn bè (PD-086); chủ dự án khóa chat/khóa tài khoản bằng lệnh trên server (PD-084). **Làm quen:** đứng cách người khác trong vòng 3 ô, khi không có NPC, cửa hay bàn chơi nào trong tầm, gợi ý [E] là "Chào <tên>"; bấm một lần thì nhân vật quay về phía người đó và nói "Chào!". Người kia đọc "<tên> chào bạn", gợi ý của họ thành "Chào lại"; cả hai đã chào thì thẻ ghi "Đã gặp hôm nay". Mỗi người chào một người khác một lần mỗi ngày, không điểm, không chuỗi ngày; người đã ẩn tin hoặc có chặn thì không được mời chào. Thẻ thu nhỏ của người khác có Chào, Rủ chơi, Kết bạn (hoặc Nhắn riêng); Ẩn tin, Chặn, Báo cáo nằm sau nút "···" |
| 8 | Minigame: piano | **Piano nhịp điệu 4 phím** (`D F J K`), kiểu osu. Đàn đặt **ở tầng trệt tòa A, góc hộp gỗ phòng A116 và A118, cạnh sảnh chính** (vị trí thật, chủ dự án chỉ ngày 2026-11-17; vị trí trong tầng theo video đi bộ, PD-092). Nhạc **cổ điển phạm vi công cộng**: Ode an die Freude, Canon in D, Für Elise, cùng bài "Khát Vọng 20" của UIT ([PIANO.md](PIANO.md)); thêm bài sau |
| 9 | Minigame: bóng rổ | Ở **2 sân bóng rổ phía sau Tòa C** (chủ dự án xác nhận 15/11) và **sân đối diện sân cầu lông** (09/12). Hai chế độ: **Ném bóng** – **vuốt về phía rổ rồi thả để ném** (nhấn vào bóng, kéo về phía rổ, thả; kéo càng xa lực càng mạnh; câu hướng dẫn: menu sân ghi "Kéo lên phía rổ · thả để ném", trong lượt ghi "Vuốt về phía rổ"; quỹ đạo dự đoán nửa đầu; lượt 60 giây, từ giây 20 rổ trượt ngang và mỗi quả vào thêm 1 điểm). **Đối kháng** – xem 2c |
| 10 | Bảng xếp hạng | **Chung toàn server, lưu lâu dài**, **riêng cho từng minigame** (Đối kháng dùng **Elo**). **Chỉ xuất hiện ở minigame**: ô kỷ lục trong màn chơi, bảng ở menu minigame và màn kết quả; bảng đặt trong thế giới cạnh chỗ chơi là dự kiến, chưa làm. **Không** đặt ở màn chọn phòng, **không** có tab Xếp hạng trong menu |
| 11 | Xem người khác chơi | Người đứng gần thấy/nghe người đang chơi (server phát sự kiện phím / cú ném) |
| 12 | UI | **v2: bố cục kiểu Stardew + tông màu sổ tay gỗ cũ** (`ui-style-decisions.md`), **khung gỗ pixel nhiều lớp**, font **Uiters Pixel** (font tự làm) cho chữ hiển thị, **Be Vietnam Pro** cho chữ thân và chữ UI (PD-072; xem 6a). Tông gỗ cam kiểu Stardew và bộ Handjet/VT323 đã thử và **bỏ** |
| 13 | HUD trên phải | Cụm đồng hồ **giờ thật VN** (thứ, ngày, giờ, buổi + icon); ánh sáng map đổi theo buổi thật chưa làm (Cài đặt để khóa, "Sắp có"); dưới là **% khám phá trường**; trong nhà thêm dòng tên tòa và tầng ("Tòa C tầng 2"). Chưa có tiền tệ |
| 14 | Menu | **Một bảng có tab** (Esc; phím I mở thẳng Tủ đồ, M mở thẳng Bản đồ; khi menu mở, phím 1–6 nhảy thẳng tới tab): **Thẻ SV · Tủ đồ · Bản đồ · Bạn bè · Sổ tay · Cài đặt**. Không có tab Xếp hạng |
| 15 | Chân dung | Người chơi: **tự động**, cắt từ paperdoll đang mặc (thẻ SV phóng ×3). NPC: chân dung 48×48 vẽ riêng, có biểu cảm, hiện trong hộp thoại |
| 16 | Emoji, Nói nhanh, Biểu cảm | Ba hành động tách nhau: emoji chèn vào tin đang soạn (bộ nhỏ, font Twemoji có màu); Nói nhanh gửi ngay một trong bốn câu "Chào!", "Tới ngay", "Chờ chút", "Hay quá!" (từ ngăn Nói nhanh của khung chat, tới nơi gửi đã chọn; HUD không có thanh riêng); biểu cảm duy nhất là vỗ tay sau bài đàn (icon trên đầu, không âm thanh, không điểm, tắt được) (chủ dự án, 07/12; [art/UI_STYLE.md](art/UI_STYLE.md) "HUD trong phòng") |
| 17 | Kết quả minigame | Mỗi minigame có màn kết quả: điểm/hạng, thống kê, kỷ lục mới, tiến độ mở khóa phụ kiện, nút Chơi lại / Rời; bên phải là BXH của minigame đó (tab Tuần này / Mọi lúc, dòng của mình được tô sáng) |
| 18 | Nhiệm vụ đầu | **"Trở thành Uiter"** – người mới vào trường nhận đồ UIT ở **tòa A**, nhân vật thay đổi ngay khi nhận; nhận thẻ SV là **đeo luôn dây thẻ** (xem 2a) |
| 19 | Bóng rổ đối kháng | Duyệt 15/11, chi tiết ở [BASKETBALL.md](BASKETBALL.md) (xem 2c) |
| 20 | Kiến trúc mới | **PD-044, PD-045, PD-046 duyệt** (15/11). PD-047 (mạng) và PD-048 (dữ liệu tài khoản) viết ở bước G0, duyệt 15/11. Số trong handoff là PD-038…042, nay là PD-044…048 |
| 21 | Lớp học | [UITERS BILLIONAIRE](CLASSROOM.md) ở CLC Tòa C. Thầy Đông dẫn 15 câu, hai mốc an toàn và ba quyền trợ giúp. Cả lớp có thể bình chọn hoặc gợi ý riêng. |
| 22 | Minigame: bida | **Chốt 9/12, đã có code**: 8 bi nhìn từ trên xuống ở bốn bàn Tòa A tầng 2; đấu máy ba mức, luyện tập một mình và 1v1 giao hữu hoặc xếp hạng (giữ chỗ khi rớt mạng, đấu lại, mời xuyên phòng khi giao hữu); luật WPA rút gọn (không gọi lỗ, lỗi thì đối thủ đặt bi cái tự do, 30 giây mỗi cú khi online); giữ 640×360; art chính thức vẽ bằng script (chưa làm, bàn và bi đang vẽ bằng code). PD-102, PD-103. Chi tiết ở [POOL.md](POOL.md) |
| 23 | Bóng bàn | Bốn bàn ở Tòa A tầng 2, đấu máy ba mức hoặc 1v1 tại bàn, xếp hạng và giao hữu xuyên phòng. Điều khiển vợt bằng chuột hoặc ngón tay. Xem [PINGPONG.md](PINGPONG.md) (PD-104, PD-114). |

### 2a. Nhiệm vụ "Trở thành Uiter" (15/11)
- **Mục đích:** hướng dẫn ngầm (di chuyển, nhấn E, mở bản đồ, biết các tòa) + **tiến bộ nhìn thấy được** trên nhân vật + giống trải nghiệm tân SV thật.
- **Chuỗi:** ngoài cổng, trình **giấy báo nhập học** → vào **tòa A** nhận **thẻ SV kèm dây đeo thẻ** (đeo lên người ngay) → nhận **áo polo UIT** → mở khóa **mũ tân sinh viên** (An và Huy nói liền một mạch, không phải bấm từng người) → Huy rủ chơi trò đầu tiên: **"Chơi bida"**, **"Chơi bóng bàn"** hoặc **"Ném bóng"** đưa người chơi tới ngay chỗ chơi và mở trò đó, **"Để sau"** thì Huy chỉ sang **cây đàn ở sảnh** → chơi xong một ván bất kỳ hoặc tới cây đàn là xong nhiệm vụ → băng "TRỞ THÀNH UITER", thẻ sinh viên lật ra kèm pháo giấy và cả phòng thấy "… vừa trở thành Uiter" → mũi tên dẫn tới chỗ chơi gần nhất chưa ghé, tự do khám phá. Từ lúc vào game tới ván đầu tiên khoảng 2 phút.
- **Cổng A mở ra (lần đầu qua cổng):** bảo vệ cho vào thì cánh cổng xếp trượt mở trong 0,8 giây, máy quay lướt lên phía Sân cờ trong 3 giây, tên "Trường Đại học Công nghệ Thông tin" hiện ra và nhạc sân trường vào đúng lúc đó, rồi máy quay về nhân vật. Cả cảnh khoảng 6 giây; trong lúc đó chưa đi lại được, từ 0,3 giây trở đi bấm phím, chuột hoặc chạm bất kỳ là bỏ qua. Mỗi tài khoản xem một lần, gắn với bước qua cổng của nhiệm vụ này; các lần sau cánh cổng chỉ mở nhanh (0,25 giây). Bật **Giảm chuyển động** thì máy quay đứng yên, tên trường hiện 3 giây rồi tắt. Người khác trong phòng không bị ảnh hưởng.
- **Chưa có thẻ SV:** trong bước nhận thẻ, các tòa khác, các tầng trên của Tòa A, minigame và Đi nhanh đều khóa; bấm vào thì hiện thẻ nhắc "Nhận thẻ sinh viên tại quầy lễ tân Tòa A để mở khu này" (một nút Đóng), người chơi vẫn đi lại được và mũi tên vẫn chỉ quầy.
- **Địa điểm:** nhận thẻ và áo ở **địa điểm thật trong tòa A**. Đàn piano ở ngay trong sảnh tòa A (bên phải) → nhận thẻ xong là gặp minigame đầu tiên, nối tự nhiên sang phần chơi chính.
- **Dấu hiệu nhận biết:** **dây đeo thẻ** – thẻ SV và dây là một vật phẩm, ai đã nhận thẻ thì **luôn đeo dây** (nhìn thấy trên sprite, không phụ thuộc áo đang mặc) → nhìn là biết ai đã là Uiter / ai còn là người mới vừa qua cổng.
- Sau khi qua bảo vệ, người chơi có thể đi quanh sân, vào tầng 1 Tòa A và quay ra sân. Cửa vào các khu khác và lối mở minigame hiện lời nhắc nhận thẻ trước. Mũi tên nhiệm vụ dẫn tới quầy của An. Khi An trao thẻ, các khu và minigame mở ngay.
- **Áo UIT vào Tủ đồ**, người chơi **tự chọn có mặc hay không** (không ép đồng phục → giữ ý nghĩa tùy biến).
- **Balo UIT:** không nằm trong chuỗi này; là phần thưởng ĐRL của Năm 1 ([PROGRESSION.md](PROGRESSION.md)).
- Thẻ SV: tên + ngành nhập ở màn tạo nhân vật, nhưng **vật phẩm thẻ** chỉ được trao trong nhiệm vụ; từ đó mới dùng thẻ ở cổng.
- **Nội thất tòa A** (sảnh + chỗ nhận đồ): đồng ý làm, là tòa đầu tiên người chơi bước vào.
- Code: viết lại nội dung `quest_orientation_day`, dùng lại `QuestTracker`, `GateCheckpoint`, `InventorySystem`, `GuidanceWiring`; NPC An/Huy đổi vai thành cán bộ quầy tòa A. Tiến độ nhiệm vụ lưu theo tài khoản trên server.
- [MỞ] Pin phòng / quầy cụ thể trong tòa A. Từ PD-092 (6/12) bàn phát thẻ của An và Huy đặt **cạnh quầy lễ tân ở sảnh chính tầng 1** theo lựa chọn của chủ dự án; quầy thật phát thẻ vẫn chưa xác minh ([CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md), mục Tòa A floor 1).
- Máy chủ lưu tiến độ và vật phẩm. Tủ đồ mở bằng phím I (tab "Tủ đồ") để đổi áo, quần, đội hoặc bỏ mũ. Mũ tân sinh viên là mũ lưỡi trai xanh UIT.
- Người mới: góc dưới bên phải ghi "WASD / mũi tên: Di chuyển" tới khi nhân vật đi được 32 px trong phiên; thông báo "Nhận: …" chờ thoại đóng rồi mới hiện. Trong hộp **Nhận vật phẩm**, bấm **Nhận** để cất áo và mũ vào Tủ đồ, giữ nguyên trang phục đang mặc. Bấm **Mặc ngay** để mặc áo polo UIT và đội mũ tân sinh viên. Nếu có nhiều áo trong cùng hộp, nhân vật mặc chiếc đầu tiên.
- (Sau, khi làm chế độ khách) khách làm cùng chuỗi, nhận **thẻ "Khách tham quan"** + dây đeo khác màu – đề xuất, chưa chốt.

### 2b. Laptop + điện thoại chơi chung
- Đã có: chung server, chung tài khoản Google → nhân vật, đồ, điểm đi theo người; người laptop và điện thoại gặp nhau trong cùng phòng. Điện thoại chơi bằng trình duyệt hoặc **APK Android** ([DEPLOYMENT.md](DEPLOYMENT.md) mục 8), có cần gạt ảo, nút chạm và giao diện cảm ứng riêng (PD-068).
- Còn mở: BXH công bằng giữa bàn phím và cảm ứng (tách bảng hoặc gắn icon 💻/📱). App iPhone để cuối.

### Sân 5 giao hữu 2v2

Nhấn E ở sân bóng đá, chọn **Chơi đối kháng** cho Bóng đá đối kháng 1v1 hoặc **Chơi sân 5** cho đá đội.
[Sân 5](HEAD_FOOTBALL.md#sân-5-giao-hữu-2v2) cho phép đá một mình hoặc cùng một bạn trong phòng
đấu với máy ở ba mức Dễ, Vừa, Khó. Bốn người cùng phòng có thể chia hai đội đá 2v2.
Mỗi bên có năm cầu thủ phối hợp chuyền, đổi người và dứt điểm.
Đây là chế độ giao hữu riêng, không tính điểm xếp hạng.

### Đấu online 1v1 (PD-115)

Bóng bàn, bida, cầu lông, bóng rổ và [bóng đá](HEAD_FOOTBALL.md) đều có giao hữu và xếp hạng. Tạo trận riêng tại sân hoặc bàn để gửi mã,
liên kết Web hoặc lời mời cho bạn ở phòng campus khác. Khách vẫn ở phòng của mình. Giao hữu không đổi Elo.
Phòng giữ 10 phút kể cả khi một người sang tab khác hay rớt mạng; trong lúc chờ có thể chơi với máy.
Để tính Elo, cả hai chọn **Xếp hạng** tại cùng sân hoặc bàn trong cùng phòng. Riêng bóng rổ giữ cách đấu
tại sân và lời mời nội bộ như mục 2c. Mỗi môn có bảng Elo riêng, cùng cách tính ở [BASKETBALL.md](BASKETBALL.md) mục 4.6.

### 2c. Bóng rổ đối kháng (duyệt 15/11; làm lại nhìn ngang 17/11, PD-059)
- Chế độ: **Đấu NPC 1v1** (Dễ, Vừa, Khó; chạy trên máy) và **Đấu tại sân** hoặc **Giao hữu** khi online. Bỏ 2v2 và chuyền.
- **Nhìn ngang**, cả sân trong một màn, camera đứng yên, hai rổ ở hai mép.
- Luật:
  - Trận **60 giây**; hòa thì **hiệp phụ 15 giây**, lặp lại tới khi có người dẫn.
  - **2 / 3 điểm**, úp rổ 2 điểm. Không phạm lỗi, không kỹ năng ngành.
- **Năng lượng / Siêu ném:** năng lượng lên theo thời gian và theo pha hay (ném, cướp, chặn, ghi điểm). Đầy thì bấm I để Siêu ném (không sai số, không bị chặn, bóng có vệt lửa); ném xong năng lượng về 0.
- Ném: giữ rồi thả J theo thanh lực trên đầu. Chế độ Ném bóng vẫn kéo chuột. Hai chế độ dùng chung lõi `BallSim` / `ShotSolver`.
- Phím PC: A/D chạy, W (↑, Space, L) nhảy và chặn, J ném (chạm nhanh là giả ném), K cướp, Shift lướt, I siêu ném. Cầm bóng nhảy sát rổ đối phương là úp rổ. Là action riêng `bb_*`, chỉ chạy trong mode `MINIGAME` (PD-046).
- Nhân vật mặc look của người chơi (da, tóc), áo theo đội Đỏ / Xanh lá. Chi tiết: [BASKETBALL.md](BASKETBALL.md) mục 4.
- Sân: 3 sân (2 sân sau Tòa C, 1 sân đối diện sân cầu lông). Ném bóng mỗi rổ 1 người; Đối kháng chiếm cả sân, mỗi sân 1 trận một lúc trong mỗi phòng.
- BXH: **Elo** (Đấu NPC không đổi Elo). Không đặt NPC luyện tập ở sân. Điều khiển cảm ứng có trên Web di động và bản Android (PD-068).

### 2d. Thử thách ngày (24/11, PD-070)
- **Mỗi ngày 3 thử thách**, giống nhau cho mọi người chơi, đổi lúc 00:00 giờ Việt Nam. Ba thử thách thuộc ba trò khác nhau, lấy từ một danh sách (`data/daily/daily_challenges.tres`, hiện có 17 thử thách của 8 trò: Ném bóng, Piano, Lớp học và đấu máy ở bóng rổ, bóng đá, bida, bóng bàn, cầu lông). Các trò thay phiên: cứ 3 ngày thì đủ 8 trò (khi có sự kiện, thử thách sự kiện chiếm chỗ thứ ba). Đối kháng online chưa có thử thách.
- Ví dụ: "Ném bóng: vào 5 quả trong một lượt", "Piano: đạt 70% chính xác ở một bài", "Bóng đá: ghi 3 bàn trong một trận với máy".
- **Tiến độ do server tính** từ các lượt chơi đã lưu trong ngày; chỉ tính khi đang online trong một phòng.
- **Hiển thị:** sau khi xong "Trở thành Uiter", thẻ nhiệm vụ ở góc trên trái thành thẻ "Thử thách hôm nay" (Tab mở/gập), mỗi dòng có tiến độ. Trong Sổ tay, thử thách chưa xong có nút **Tới đó** đưa tới đúng trò (khi đã mở Đi nhanh).
- **Phần thưởng:** xong cả 3 thì có danh hiệu **"Chăm chỉ"** trên bảng tên, mọi người trong phòng đều thấy. Đã có thì giữ luôn, không cần làm lại thử thách của các ngày sau (PD-081). Ai đang là "Thủ khoa Ghế nóng" của Lớp học (đứng đầu bảng kỷ lục tuần trước, CLASSROOM.md mục 2) thì bảng tên hiện danh hiệu đó thay cho "Chăm chỉ".
- Ghế nóng có hai mục tiêu ngày là trả lời đúng ít nhất 3 hoặc 5 câu trong một lượt.
- **ĐRL:** mỗi thử thách +5, đủ 3 thêm +5; thẻ điểm danh 5 dấu và mũ Noel của thử thách Giáng sinh là phần thưởng riêng ([PROGRESSION.md](PROGRESSION.md)). Không có chuỗi ngày (luật "Phần thưởng biết chờ", §2f). Các ngưỡng (5 quả, 70%, 3 bàn…) là tạm, chốt sau playtest ([PLAYTEST.md](PLAYTEST.md)).

### 2e. Cầu lông (PD-074; trên campus từ 27/11)
- **Đấu máy 1v1**, nhìn ngang, ba mức Dễ / Vừa / Khó. Luật arcade có biên sân: chạm 11, cách 2, trần 15; ai thắng điểm thì giao cầu.
- **Một nút đánh.** Cú đánh do vị trí của cầu quanh ngực lúc chạm quyết định (clear, drive, smash khi nhảy, đỡ nâng, cứu cầu); giữ hướng về lưới là bỏ nhỏ, giữ hướng ra sau là phông cầu cao. Cầu chạm người là mất điểm. Chạm đúng mặt vợt là **Perfect**; chạm sớm dễ ra ngoài, chạm muộn dễ rúc lưới.
- **Lưới và giao cầu theo luật thật (26/11):** lưới chỉ có mắt lưới ở nửa trên, cầu chui gầm lưới là lỗi; người giao đứng yên trong ô giao cầu, người nhận đứng sau vạch giao cầu ngắn, quả giao rơi trước vạch là lỗi.
- **Thể lực và trượt cứu cầu (27/11):** vung hụt, smash và trượt tốn thể lực; hết hơi thì đánh yếu và không trượt được. Cầu thấp ngoài tầm chỉ cứu được bằng **Shift** (trượt), không còn tự cứu. Bấm đánh liên tục sẽ thua người đánh đúng nhịp.
- **Khắc chế:** đối thủ đứng sâu thì bỏ nhỏ, lên lưới thì đánh sâu ra sau, cầu cao ngắn thì smash, đỡ smash phải chạm Perfect, đối thủ vừa trượt thì đánh vào khoảng trống.
- **Trên campus (27/11):** hai bãi sân cầu lông ở phía tây (chủ dự án chỉ vị trí, chưa khảo sát), bấm E để vào: chọn mức → trận → kết quả; người mới có Tập trả cầu (hai quả, không tính điểm). Kết quả lưu lên server khi online (`badminton_npc`), không tính Elo; sao và rally dài nhất lưu trên máy. Art và tiếng cầu lông ở mức bản nháp, chờ duyệt. Chi tiết và số liệu: [BADMINTON.md](BADMINTON.md).
- **Online 1v1 (PD-101, PD-115)** có giao hữu và xếp hạng. Máy chủ giữ ghế 30 giây khi mất mạng. Rời trận là thua. Trận lưu thành công có ĐRL.
- **Còn mở:** khảo sát vị trí và số sân, duyệt và chỉnh tay art, Học chơi từng bài; với online còn thiếu xem trận.

### 2f. ĐRL & năm học (G12, PD-075…077; chi tiết [PROGRESSION.md](PROGRESSION.md))
- **Điểm rèn luyện (ĐRL)** là tiền tệ duy nhất: chỉ tăng, server tính. Nguồn: nhiệm vụ đầu, tem địa điểm, lượt minigame (trần 20/ngày), thử thách ngày, buổi Lớp học (2 buổi/ngày), điểm danh ở cổng, quay lại sau ≥ 3 ngày; chơi cùng bạn +20%.
- **Phần thưởng biết chờ** (luật cho mọi phần thưởng, cả cái thêm sau này):
  - Không chuỗi ngày: nghỉ một ngày hay một tháng cũng không bị phạt. Điểm danh cộng dồn 5 dấu, không gắn với tuần.
  - Không đếm ngược phần thưởng trên bất kỳ màn nào.
  - Không mất thứ đã có: ĐRL, dấu điểm danh, danh hiệu "Chăm chỉ" và vật phẩm chỉ tăng. (Danh hiệu "Thủ khoa" theo bảng tuần là ngoại lệ: nó nói ai đang đứng đầu.)
  - Đồ theo mùa quay lại mỗi năm và ghi rõ tháng quay lại.
- **Nói rõ nguồn:** mọi thông báo ĐRL kèm lý do; ô "Hôm nay" trên Thẻ SV mở bảng cách nhận ĐRL. Mục tiêu ngày là 40, phần vượt vẫn tính.
- **Năm học:** mỗi năm 200 ĐRL (Năm 2 = 200 … Tốt nghiệp = 800). Huy hiệu số năm trước tên trên bảng tên; tốt nghiệp thì có pháo giấy và thông báo toàn server.
- **Phần thưởng chỉ để trang trí** theo mốc (áo CLB, áo Đoàn, Mùa hè xanh, thẻ thực tập, áo cử nhân…) và danh hiệu ("Qua môn", "Sinh viên 5 tốt", "Đạt chuẩn đầu ra ngoại ngữ"). Không ảnh hưởng BXH, Elo hay minigame nào.
- **Thẻ SV giống thẻ thật** (MSSV từ email `@gm.uit.edu.vn`, hoặc ngẫu nhiên cho người ngoài UIT; Khoá từ MSSV) và **Tủ đồ** 10 mục (Mũ, Áo, Quần, Balo, Cầm tay, Thẻ, Danh hiệu, Kính, Tóc, Màu tóc).
- **Sự kiện theo mùa** bằng dữ liệu; Giáng sinh 15–31/12 mỗi năm, từ 2026.

### 2g. NPC nhớ bạn là ai (PX-32)
- **Ai:** Bình (sinh viên **năm hai**, trước căng tin), bảo vệ Tòa B và Thầy Đông. Mỗi lần nói chuyện là **một câu ngắn**; riêng lần đầu gặp, Bình chào, cho hỏi lại một câu rồi trả lời. Bảo vệ cổng, An và Huy vẫn nói theo nhiệm vụ đầu (2a).
- **Câu chọn theo điều kiện có thật:** buổi trong ngày (cùng đồng hồ HUD), năm học, trận gần nhất nếu là hôm nay hoặc hôm qua (thắng, thắng sát nút, thua; môn nào; tên đối thủ máy), sự kiện đang chạy, từ 7 ngày chưa nói chuyện, lần đầu gặp, đã có thẻ SV hay chưa. Ví dụ: "Nghe nói hôm qua bạn thắng Gia Huy sát nút hả?".
- **Không biết thì không nói:** ngoại tuyến hoặc máy chủ chưa gửi năm học, sự kiện thì các câu đó không xuất hiện. Mỗi NPC có ít nhất 4 câu lúc nào cũng đúng.
- **Không lặp:** câu đã nghe chỉ trở lại khi đã nghe hết các câu đang hợp. Cùng một câu về đối thủ khác hoặc môn khác tính là câu mới.
- **Trí nhớ nằm trên máy**, tách theo tài khoản, không gửi máy chủ; đổi máy thì NPC coi như mới gặp. Trận với bạn bè không lưu tên bạn.
- Lời thoại do người viết, không dùng AI (PD-012 hoãn). NPC đứng yên (PD-010 hoãn). Không nhắc chuỗi ngày, không trách người chơi vắng mặt.

## 3. Kỹ thuật
- **Server:** Godot headless, `WebSocketMultiplayerPeer` (web không dùng ENet/UDP). Bắt buộc **WSS (TLS)**. (PD-047)
- **Phòng:** nhiều phòng trong **1 tiến trình server**; mỗi phòng là một node con, lọc đồng bộ bằng visibility của `MultiplayerSynchronizer`.
- **Đồng bộ:** `MultiplayerSpawner` / `MultiplayerSynchronizer` cho người chơi; minigame chỉ gửi điểm / sự kiện, server xác nhận. Riêng **trận đối kháng online** chạy `MatchSim` trên server (60 Hz, snapshot 20 Hz).
- **Database:** **SQLite** trên server (plugin `godot-sqlite`), nằm trong Docker volume, sao lưu hằng ngày. Chỉ server được ghi. Client không giữ save tiến độ. (PD-048)
  - Lưu tài khoản, điểm (cột `game` tách BXH theo từng minigame), tiến độ nhiệm vụ, vật phẩm, **Elo đối kháng**, bạn bè,
    ĐRL, năm học và phiên đăng nhập. Bảng và schema hiện tại: [ARCHITECTURE.md](ARCHITECTURE.md).
  - Nâng lên Postgres khi cần.
- **Deploy:** VPS + Docker Compose + Caddy, ra internet qua Cloudflare Tunnel tại `uiters.vinci-048.tech` ([DEPLOYMENT.md](DEPLOYMENT.md)).
- **Kiến trúc client:** shell `game.tscn` giữ `GameplayRoot`, HUD và `LevelHost` (PD-018); campus và nội thất Tòa A, B, C là level. Không thêm autoload. Hệ thống tương tác, thoại, nhiệm vụ, `ModeController` dùng lại từ code cũ. Mỗi minigame là một module riêng (scene + script + dữ liệu) để dễ thêm minigame mới.

## 4. Piano – beatmap tự sinh
- Tool Python ngoài game: **MIDI → JSON beatmap** (`mido`): gán nốt vào 4 làn đi theo giai điệu, lọc mật độ + gộp hợp âm → Dễ / Thường / Khó.
- Godot **tự phát tiếng piano từ sample theo chart** → âm và nốt luôn khớp, không cần file nhạc.
- Bắt buộc có **màn hiệu chỉnh độ trễ (offset)**; tính nhịp theo thời gian phát nhạc, không theo `delta`.
- Nhạc: cổ điển phạm vi công cộng (ví dụ Mutopia Project) và bài của UIT được phép dùng; ghi lại giấy phép từng bài. Danh sách bài: [PIANO.md](PIANO.md).

## 5. Avatar & phong cách nhân vật
- **Tham chiếu phong cách:** Stardew Valley – pixel 2D retro 16-bit, nhân vật cao 32 px, tỷ lệ stylized đầu tương đối lớn (~1/3), top-down 3/4, màu tươi ấm, đổ bóng theo cụm pixel, ít frame. Portrait (nếu có) 64×64. Chỉ học nguyên tắc, không chép tài nguyên của Stardew.
- **Kích thước:** ô sprite 24×32 (paperdoll v04, PD-078). Thân nhân vật vẫn rộng khoảng 16 px; phần đệm hai bên là
  chỗ cho tay vung, balo và đồ cầm. Hitbox vật lý là dải 12×8 ở chân (từ −1 tới +7 dưới gốc), ô map 16×16.
- **Hướng:** vẽ 4 hướng (xuống, lên, ngang; lật ngang), di chuyển 8 hướng.
- **Nhảy khi khám phá.** Nhấn **Space** hoặc chạm **↑** để nhảy tại chỗ hay vừa đi vừa nhảy. Giữ để nhảy tiếp khi
  chạm đất. Trong lúc nhảy vẫn đổi hướng và chạy nhanh được. Nhảy không vượt qua vật cản. Chỉ máy mình hiện nhịp nhảy.
- **Chạy nhanh.** Giữ **Shift** hoặc giữ nút bàn tay khi kéo cần gạt. Chạm nhanh nút bàn tay vẫn tương tác.
  Chạy nhanh hơn đi bộ 40% và dùng hết thể lực sau 4 giây. Đi bộ hoặc đứng yên để hồi. Nếu cạn sức, phải hồi đầy
  trong 4 giây mới chạy tiếp được. Giữ nguyên nút thì nhân vật tự chạy lại. Qua cửa và đổi tầng vẫn dùng chung thể lực.
- **Hoạt ảnh:** đứng 2 khung và 1 khung chớp mắt, đi 6 khung, ngồi, giơ tay và nâng vật phẩm mỗi thứ 1 khung. Sheet v04: 12×4 ô 24×32 (PD-078). Minigame đối kháng dùng athlete nhìn ngang riêng (64×96, mặc look của người chơi).
- **Paperdoll:** thân → quần → áo → **dây đeo thẻ** → tóc → phụ kiện; đổi màu bằng shader palette swap.
- **Áo đồng phục UIT:** polo trắng, cổ và viền tay áo xanh dương, logo UIT ở ngực trái (ở 16px thể hiện bằng 1 chấm xanh). **Không chọn được lúc tạo nhân vật** – nhận qua nhiệm vụ đầu, nằm trong Tủ đồ.
- **Dây đeo thẻ:** lớp riêng vài pixel (dây quanh cổ + thẻ SV nhỏ trước ngực), vẽ đủ 4 hướng và mọi khung hoạt ảnh, phải nổi trên mọi màu áo; **luôn hiện từ khi nhận thẻ SV** (thẻ và dây là một vật phẩm).
- **Mức 2 (làm trước):**
  - 3 màu da · 6 kiểu tóc × 6 màu · 3 kiểu áo khi tạo nhân vật (thun, sơ mi, hoodie) + polo UIT nhận qua nhiệm vụ · 2 kiểu quần
  - Huy hiệu ngành trên áo và thẻ (12 ngành)
  - Dây đeo thẻ (nhận cùng thẻ SV)
  - 3 phụ kiện mở khóa: tai nghe (piano hạng A+), băng đô (20 quả bóng rổ), mũ tân sinh viên (hoàn thành nhiệm vụ "Trở thành Uiter")
- **Mức 3 (sau):** cửa hàng, thú cưng. Balo UIT, mũ bảo hiểm, áo khoa đã chuyển lên **đồ Năm 1** và đồ theo mùa thuộc G12 ([PROGRESSION.md](PROGRESSION.md) §2.3, §2.7).
- **Slot trang phục (G12d, PD-076):** Mũ (gộp mũ tân SV, băng đô, tai nghe và đồ mới) · Áo (áo cử nhân là đồ cả bộ) · Quần · Balo · Cầm tay · Thẻ (thẻ SV hoặc thẻ thực tập) · Danh hiệu. Tủ đồ đổi thêm được Kính, Tóc và Màu tóc (PD-078); màu da giữ như lúc tạo nhân vật.
- **Art G12 (28/11):** balo UIT (navy, viền đỏ/vàng), mũ bảo hiểm UIT và các món theo mốc vẽ bằng code, trạng thái review.
- **Quy trình art:** Claude thiết kế (theo ảnh/mô tả) bằng script sinh sprite → PNG mỗi lớp → người dùng mở Pixelorama duyệt / chỉnh.
- **Trạng thái:** bộ đang dùng là `char_paperdoll_v04` (PD-078), vẽ bằng code (`game/art_source/char_paperdoll_v04/make_paperdoll_v04.py`); chủ dự án chọn hướng vẽ này trong ba bản mẫu và đã duyệt cả bộ. Sinh viên châu Á, tóc đen là chính, cao khoảng 2,5 đầu, ramp 4 sắc, sáng từ trên bên trái; bước đi có chạm đất, dồn trọng lượng và đổi chân. Quy tắc vẽ: [art/STYLE_GUIDE.md](art/STYLE_GUIDE.md#paperdoll-char_paperdoll_v04). Màn Tạo nhân vật (Figma 56:85) và Tủ đồ lưu `avatar_json` trên server.

## 6. Luồng màn hình
Figma: https://www.figma.com/design/x5P1rmDvcDGn8Jp3A7Yxiz – khung "Uiters Online – UI v2" (bản cũ đã xóa), 10 màn 1280×720, tất cả dùng khung gỗ pixel. Node ID của từng màn: [art/UI_STYLE.md](art/UI_STYLE.md) mục 13.

1. **Vào game:** logo "UITERS", nền cổng UIT + mây; bảng gỗ: đăng nhập Google (**chưa có nút khách** – chế độ khách hoãn); góc dưới: phiên bản, Cài đặt.
2. **Tạo nhân vật** (đã duyệt: khá ổn): Xem trước (sprite, xoay, Ngẫu nhiên) · Tùy biến (kiểu tóc, màu tóc, màu da, áo, quần, phụ kiện khóa) · Thẻ SV (chân dung tự động, tên hiển thị, ngành, Tiếp tục). Polo UIT không nằm trong lựa chọn áo (nhận qua nhiệm vụ).
3. **Chọn phòng:** 3 thẻ – Phòng UIT chung (sĩ số, ai đang ở đây) · Nhập mã 6 ký tự · Tạo phòng riêng (Riêng tư/Công khai); dưới là **phòng bạn bè đang mở** (tên phòng, ai trong đó, sĩ số, Vào). Không có BXH.
4. **HUD:** trên trái = phòng + mã + Chép link; trên phải = đồng hồ giờ thật + buổi + % khám phá; dưới trái = chat (có ngăn Nói nhanh với 4 câu có sẵn); dưới phải = M Bản đồ, Esc Menu; tên trên đầu (đứng sát nhau thì tên người ở xa hơn lên một dòng), bong bóng chat; gợi ý [E] Chơi đàn piano, hoặc [E] Chào <tên> khi chỉ có người khác ở gần. Bảng BXH piano đặt trong thế giới cạnh đàn: dự kiến (hiện BXH nằm trong menu đàn và màn kết quả).
5. **Piano:** trái = bài, độ khó, tiến độ, độ trễ; giữa = khung đàn 4 làn, vạch đỏ, làn đang bấm sáng, PERFECT, phím; phải = điểm, combo, Perfect/Good/Miss, người đang xem; Esc tạm dừng.
6. **Kết quả piano:** "Hoàn thành!" (lượt dưới 30% chính xác: "Thêm một lượt nữa nhé!", không lưu, không kỷ lục); hạng chữ (A), điểm, Kỷ lục mới, độ chính xác, combo dài nhất, Perfect/Good/Miss, phụ kiện vừa mở khóa; Chơi lại / Chọn bài khác / Rời đàn; phải = BXH bài đó.
7. **Bóng rổ:** nhìn từ sau lưng về phía rổ; bóng trong tay, vòng lực quanh bóng ("Lực 78%"), đường kéo nét đứt tới con trỏ, quỹ đạo dự đoán (nửa đầu); trái = thời gian, vào rổ, liên tiếp, điểm; phải = kỷ lục; dưới = hướng dẫn kéo-thả.
8. **Kết quả bóng rổ:** "Hết giờ!"; số quả vào/ném, điểm, tỉ lệ, chuỗi dài nhất, thưởng liên tiếp, bóng sạch; tiến độ mở khóa Băng đô; Chơi lại / Rời sân; phải = BXH bóng rổ.
9. **Bản đồ (M):** tab Bản đồ của menu; bản đồ trường (tòa, cổng, điểm minigame, vị trí mình + bạn bè) – bố cục minh họa, khi làm thật dùng bản đồ UIT; phải = % khám phá tổng và từng khu, bạn bè đang ở đâu, Đặt điểm hẹn.
10. **Cài đặt:** âm thanh (nhạc nền, hiệu ứng, đàn piano), hiển thị (toàn màn hình, ánh sáng theo giờ thật đang khóa "Sắp có", cỡ chữ), điều khiển (xem phím), minigame (độ trễ + Hiệu chỉnh, giảm chuyển động cho mọi môn, rung điện thoại khi chơi cảm ứng), tài khoản (Đổi phòng, đăng xuất hỏi lại một lần); đổi là lưu ngay, Khôi phục mặc định.

### 6b. Đối kháng bóng rổ (màn 11–19, 15/11)
Section "Đối kháng bóng rổ (11–19)" cùng file, flow prototype "Đối kháng bóng rổ": 11 Chọn trò ở sân · 12 Chọn kiểu đấu · 13 Chọn độ khó (trong game đã gộp với 12) · 14 Phòng chờ trận · 15 Cách chơi (PC hoặc Android, theo máy đang dùng) · 16 HUD PC · 17 HUD Android · 18 Tạm dừng · 19 Kết quả + Elo. Chi tiết ở [BASKETBALL.md](BASKETBALL.md); node ID ở [art/UI_STYLE.md](art/UI_STYLE.md) mục 13.

### 6c. Android cảm ứng (màn A00–A42, 25/11)
Section "Android – cảm ứng (A00–A42)" cùng file, flow prototype "Android – cảm ứng" (bắt đầu ở A01). Khung điện thoại 20:9 ngang 1600×720 (game 1280×720 ở giữa + viền đen), component `Touch/Nút`, `Touch/Cần gạt`, `Android/Viền 20:9`. Danh sách màn và node ID ở [art/UI_STYLE.md](art/UI_STYLE.md) mục 13.

### 6a. UI v2 (15/11)
- **Phân tích tham khảo:** interfaceingame.com/games/stardew-valley – khung 9-slice pixel, font bitmap có bóng 1px, icon thay chữ, HUD tối giản, hội thoại có chân dung, menu tab overlay. Chỉ học nguyên tắc.
- **Font: Uiters Pixel** (Regular + Bold, tự làm bằng `make_font.py`; 241 glyph, đủ 134 chữ có dấu tiếng Việt; ô 16px, chữ hoa 8px, rộng chủ yếu 5px). Bản sao cục bộ, không commit: `ref/uiters_online_handoff/fonts/`.
  - Trong game: BMFont đã có trong repo từ G2b (`game/assets/ui/font/uiters_pixel_*.fnt`, manifest `ui_font_uiters_pixel`); màn Chọn phòng dùng trước, nay dùng cho chữ hiển thị; chữ thân và chữ UI là Be Vietnam Pro (PD-072; số đo trong `docs/art/UI_STYLE.md`). Dùng **BMFont** (`.fnt` + `.png`) cho khớp pixel; TTF nếu cần (Antialiasing = None, Hinting = None, Subpixel = Disabled). Chỉ dùng cỡ 16 hoặc bội số; khoảng cách dòng 18px.
  - Trong Figma (lớp 1280×720 = ×2): cần **cài TTF lên máy** để Figma thấy font. Ánh xạ text style dự kiến:

| Text style | Uiters Pixel | Cỡ |
|---|---|---|
| Logo | Bold | 128 (×8) |
| Tiêu đề lớn (tên địa điểm, điểm số, PERFECT) | Bold | 64 (×4) |
| Tiêu đề bảng | Bold | 32 (×2) |
| Menu & nút | Bold | 32 |
| Hội thoại & thông báo | Regular | 32, dòng 36 |
| Văn bản dài | Regular | 32, dòng 36 |

  - **Trạng thái:** Figma đang tạm dùng Handjet/VT323 trong text style; **đổi sang Uiters Pixel ngay khi font được cài** (đổi text style là toàn bộ màn đổi theo, gồm cả màn 11–19).
- **Khung gỗ pixel trong Figma** (auto-layout lồng nhau, co giãn được): viền mực 2px → vát sáng trên–trái (`#dfbf8a`) → vát tối dưới–phải (`#674c3b`) → dải gỗ 4px (`#c49a6c`) có 4 đinh góc → viền trong mực 2px → nền giấy (`#eee5cf`). Nút, phím, ô, thanh: góc vuông, viền mực 2px.
- **Bộ khung 9-slice cho Godot** (`ui_kit_wood_v1.png` + `.json` cho `NinePatchRect`, script `make_ui_kit.py`; bản sao cục bộ, không commit: `ref/uiters_online_handoff/ui_kit/`).
- **Bảng màu (tông sổ tay gỗ cũ):** mực `#222034`; gỗ `#dfbf8a` / `#c49a6c` / `#987051` / `#674c3b`; giấy `#eee5cf`; nút thường `#dfbf8a`, hover `#e5ac69`, nhấn `#c49a6c`; phím/nút đóng `#c46c56` + bóng `#914b4b`; tiến độ `#a4bb72` / `#527a49`; chữ `#3f3f55`, chữ phụ `#987051`.

## 7. Thứ tự làm
Lộ trình và trạng thái từng bước: [PROJECT_STATUS.md](PROJECT_STATUS.md), mục Lộ trình. Chế độ khách để sau cùng.

## 8. Còn mở [MỞ]
- Cài font Uiters Pixel lên máy → đổi 6 text style trong Figma + cập nhật khung "Kiểu chữ".
- Ý tưởng minigame tiếp theo và địa điểm của chúng. Đã chốt chỗ: **bida, bi lắc, bóng bàn ở Tòa A tầng 2** (sảnh trò chơi và khu bóng bàn, bàn đã đặt sẵn, PD-093). Bida và bóng bàn đã chơi được (dòng 22, 23). Bi lắc chưa có luật chơi.
- Bida (dòng 22): khung Figma và màu nỉ, art chính thức chưa quyết ([POOL.md](POOL.md) mục 13).
- Nhiệm vụ đầu: pin chỗ nhận đồ trong tòa A (xem 2a).
- Chụp ảnh / album: có giữ cho tab Sổ tay không (code còn, tắt khỏi luồng).
- Chế độ khách: hoãn; khi làm lại cần chốt thẻ + dây của khách.
- Icon pixel cho tab menu, nút HUD.
- Đối kháng: giới hạn thời gian dự phòng cho trận online.
- Nhịp ĐRL: hiện chơi đủ trần thì Năm 2 sớm nhất ngày 3, tốt nghiệp sau khoảng 12–13 ngày ([PROGRESSION.md](PROGRESSION.md) §2.2). Có tăng số để lên Năm 2 ngay ngày đầu không, và có đo nhịp này trong buổi playtest không?
- Thử thách ngày: có thêm loại "đi" (ghé một nơi, nói chuyện với NPC) và "cùng nhau" (chào, chơi với người khác), đổi được một thử thách mỗi ngày (cần server lưu thêm trạng thái theo ngày), và thử thách cho đối kháng bóng rổ online (`basketball_versus`) không? (23/12: chưa cần làm.) Hiện pool chỉ kéo người chơi đi chơi một mình hoặc đấu máy.
- Cú ném hôm nay ([BASKETBALL.md](BASKETBALL.md) mục 2): có đưa lên bảng xếp hạng ngày không (cần ID điểm mới trên server)? (23/12: chưa cần làm.)
- Bảng tin: có thêm bài piano được đàn nhiều nhất, ai vừa tốt nghiệp, so với tuần trước, và mục "Không nêu tên tôi trên bảng tin" không (cần server thêm dữ liệu)? (23/12: chưa cần làm.)
- Rủ cả phòng khi chờ đối thủ: có cho gửi thẻ mời tới người chưa phải bạn bè không (cần mục tắt và giới hạn số lần)? (23/12: chưa cần làm.)
- Bí mật UIT (+10 ĐRL): có làm không; nếu có, đặt điểm ẩn nào.
- G12 ([PROGRESSION.md](PROGRESSION.md) §6): số liệu ĐRL chốt sau playtest; ngày sự kiện Giáng sinh (mặc định 15–31/12/2026); ảnh thật cho áo khoa và khung chân dung; để sau: Xu, căng tin, lưu bộ đồ phối sẵn, thử thách tuần cả phòng, giờ vàng, rủ bạn, thời tiết.
