# Bóng rổ (Ném bóng và Đối kháng) – University Pixel Life

> Tài liệu mô tả **bản đang chạy**. Thiết kế đổi thì sửa tại chỗ; lịch sử (bản top-down G8/G9, các vòng chỉnh G8T) nằm
> trong git, bản cuối trước khi dọn: [BASKETBALL.md @ 50a2307](https://github.com/elnino282/uiters_simulator/blob/50a2307/docs/BASKETBALL.md).
> Quyết định: PD-044…046 (mode `MINIGAME`, module, action `bb_*`), PD-055 (netcode, Elo), PD-059 (nhìn ngang 1v1),
> PD-060 (âm thanh, kiểu cầu thủ…; S1 đã làm), PD-061…065 (lối chơi G8T, Học chơi), PD-068 (cảm ứng).
> Số liệu nằm trong `game/data/minigames/basketball/*.tres`; mặc định ở `MatchParams` (`core/match_params.gd`).

## Mục lục
- [1. Tổng quan](#1-tổng-quan)
- [2. Ném bóng](#2-ném-bóng)
- [3. Nguồn tham khảo và giới hạn](#3-nguồn-tham-khảo-và-giới-hạn)
- [4. Đối kháng](#4-đối-kháng)
- [5. Figma](#5-figma)
- [6. Chưa làm: kiểu cầu thủ, Đang nóng, vật phẩm](#6-chưa-làm-kiểu-cầu-thủ-đang-nóng-vật-phẩm)
- [7. Còn mở](#7-còn-mở)

## 1. Tổng quan
- **Vị trí:** 2 sân bóng rổ phía sau Tòa C và 1 sân dài đối diện sân cầu lông, cạnh Nhà ăn (ID sân ở
  [CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md)). Mỗi sân có một biển
  **Sân bóng rổ** ở góc phía lối đi; tới biển, bấm **E** ("Chơi bóng rổ") → màn "Chọn trò ở sân" (`CourtMenu`) với hai thẻ **Ném bóng** (Arcade, Cú ném hôm nay, Luyện tập) và **Đối kháng**. Thẻ Đối kháng hiện Elo của người chơi.
- **Kiến trúc:** module `game/scripts/minigames/basketball/` (PD-045): lõi `core/` không có node, chạy headless, tất
  định; `ai/`, `input/`, `net/`, `view/`; nối vào shell qua `BasketballWiring` và `VersusWiring`. Trong trận, mode là
  `MINIGAME` (PD-044); phím là action `bb_*` chỉ chạy trong mode này (PD-046). Không có autoload.
- Trận chạy trong `HUD/MinigameHost`, không thêm node vào scene campus.
- **ĐRL:** mỗi lượt Ném bóng Arcade hoặc trận đã lưu lên server +2, +1 khi kỷ lục cá nhân hoặc thắng; trận online có
  bạn (trong danh sách bạn bè) cùng chơi +20%; chung trần minigame 20 ĐRL/ngày ([PROGRESSION.md](PROGRESSION.md) §2.2).
  Thử thách ngày: 3 của Ném bóng, 2 của đấu máy; đối kháng online chưa có thử thách. Giáng sinh: Ném bóng ×1,5 ĐRL.

## 2. Ném bóng
- **Arcade:** 60 giây, đồng hồ chạy từ cú ném đầu; bóng đã rời tay trước mốc `0:00` vẫn bay hết quỹ đạo và được tính là
  cú ném **Sát giờ!**. Hết giờ thì còi kêu và đoạn kết chung ([UI_STYLE.md](art/UI_STYLE.md) mục 6, "Đoạn kết trận") hiện chữ
  **HẾT GIỜ!** (hơn kỷ lục thì có nhạc và pháo giấy như trận thắng) rồi mới tới màn kết quả. **Luyện tập:** không giờ, tự chọn 1 trong 6 vị trí (←/→). Từ quả vào rổ đầu tiên của buổi tập, nút **Thử
  Arcade 60 giây** hiện ngay dưới nút tạm dừng (góc phải trên, không che rổ hay bóng; cao 44 px khi chơi cảm ứng) và ở
  đó tới khi bấm hoặc rời buổi tập; bấm là vào ngay một lượt Arcade. Arcade không bao giờ hiện nút này. Bàn phím và tay
  cầm tới nút bằng ↑ hoặc Tab (có viền và ▸), Enter để vào, ↓ hoặc Tab để thôi; nút không bao giờ tự lấy focus và không
  nhận focus khi đang ngắm. Esc → **Chơi Arcade** trong menu tạm dừng vẫn dùng được.
- **6 vị trí đối xứng:** bắt đầu ở chính giữa 2 điểm → hai cánh 2 điểm → đỉnh 3 điểm → hai góc 3 điểm. Trong Arcade,
  camera chỉ lướt sang vị trí kế sau mỗi cú **vào rổ** (ném trượt giữ nguyên chỗ để chỉnh tay ngay).
- **Góc nhìn ngôi thứ nhất** kiểu Basketball FRVR (không thấy nhân vật): bóng ở giữa đáy màn hình, nhấn rồi vuốt lên
  phía rổ và thả (độ dài là lực, góc lệch là hướng). Đường chấm quỹ đạo hiện 62% chặng bay trong Arcade, 100% trong
  Luyện tập; vòng lực quanh bóng báo cam đỏ khi kéo quá mạnh (kéo hết cỡ là trượt ở mọi vị trí). Chuột phải hoặc Esc để hủy; trên cảm ứng, kéo ngón về lại chỗ vừa chạm
  (trong 24 px) rồi thả. Sân vẽ bằng code theo ảnh sân sau Tòa C.
- **Cú ngắm bị hủy** (không ném, không tốn lượt, không chạy giờ) khi đổi góc, khi hệ thống hủy ngón đang ngắm (cuộc gọi,
  cử chỉ mép màn hình; hủy ngón khác thì vẫn ngắm), và khi chuyển cửa sổ hoặc tab. Chuyển cửa sổ hoặc tab còn mở màn tạm
  dừng: bóng đang bay thì dừng lại, quay về mới bay tiếp và chỉ tính một lần.
- **Gợi ý cạnh bóng:** quả đầu mỗi lượt hiện bàn tay vuốt và chữ **Vuốt về phía rổ**, chạm là ẩn; chỉ chạm mà không vuốt
  thì hiện lại khoảng 3 giây.
- **Nhấn sớm:** nhấn khi quả trước chưa xong thì chưa ngắm; giữ tay tới lúc có bóng mới là ngắm luôn từ chỗ đã nhấn, thả
  trước lúc đó thì không ném gì.
- **Vuốt dễ:** vuốt lệch hướng rổ dưới 5° vẫn ném thẳng (quá 5° thì góc tính từ mép vùng này, không bị giật). Giữ yên
  ngón tay rồi thả thì cú ném lấy vị trí 0,08 s trước khi nhấc tay, bỏ cú giật lúc nhấc; vuốt nhanh (đi hơn 12 px trong
  0,08 s cuối) thì lấy đúng chỗ thả.
- **Báo trúng:** trong lúc kéo, một vòng nhỏ ở độ cao vành chỉ chỗ bóng sẽ rơi tới. Khi cú ném chắc chắn vào, vòng này và
  vòng lực chuyển xanh, hiện ✓ **Đủ lực**, vành rổ sáng nhẹ và có tiếng `ding`. Luyện tập luôn có; Arcade chỉ 3 cú khởi
  động đầu lượt, sau đó người chơi tự ước lực (vạch mức lực cú trước vẫn còn).
- **Rổ di động (chỉ Arcade):** rổ đứng yên 20 giây đầu. Từ giây 20 rổ trượt ngang 18 px mỗi bên, chu kỳ 5 giây (chữ
  **Rổ di động! +1**); từ giây 40 là 26 px, chu kỳ 4 giây (**Nhanh hơn!**), kèm tiếng còi. Mỗi quả vào khi rổ đang di
  động được thêm 1 điểm. Bóng bay mất hơn một giây nên phải ném đón đầu, hoặc chờ rổ đổi chiều. Vị trí rổ chỉ phụ thuộc
  đồng hồ lượt (`ShootoutParams.hoop_x`), nên ai chơi cũng gặp như nhau và server tính lại được.
- **Chỉ dẫn sau cú trượt:** chữ dưới rổ nói cần sửa gì theo chỗ đã nhắm: **Mạnh quá**, **Nhẹ quá**, **Lệch trái**,
  **Lệch phải** (theo trục lệch nhiều hơn), hoặc **Suýt vào!** khi đã nhắm trong vành mà bóng bật ra, kèm tiếng "ồ" nhỏ
  của khán giả (cả khi bóng chạm vành rồi bật ra) để không nhìn cũng biết là trượt. Vòng lực giữ một
  vạch ở mức lực cú vừa ném (tới khi đổi vị trí) để chỉnh tương đối. Trượt cùng một kiểu hai lần liền ở cùng vị trí thì
  thay chữ đó bằng cách sửa, hiện cạnh bóng tới cú ném kế: **Kéo ngắn hơn / dài hơn vạch vừa rồi**, **Vuốt sang trái / phải
  một chút**. Suýt vào! không tính vì đã ngắm đúng.
- **Bóng đã ném:** khi biết kết quả, bóng cũ còn rơi tiếp 0,7 giây rồi mới biến mất, trong lúc bóng mới đã sẵn trên tay.
- **Hiệu ứng vào rổ:** bóng chậm lại 0,15 s khi lọt lưới (đồng hồ vẫn chạy; không chậm khi rổ đang di động), "+N" bay vào ô điểm và ô điểm nảy lên;
  điện thoại rung nhẹ khi thả bóng và khi vào rổ (mạnh hơn khi Hoàn hảo; chỉ khi chơi cảm ứng, tắt được ở Cài đặt →
  Minigame → **Rung điện thoại**). Chuỗi từ 3 thì bóng bốc
  lửa. HUD: điểm và đồng hồ nằm trên tấm nền mực, chữ Be Vietnam Pro Bold có viền.
- **Cảm giác ném & âm thanh:** `BallSim` tự tích phân bước cố định (không `RigidBody2D`), `ShotSolver` giải cú ném với
  hỗ trợ ngắm mượt quanh rổ, vòng cung bổng, vành cuốn bóng rơi nhẹ khi chạm mép trong. Bảng rổ là khối đặc ở mọi mặt và
  mép nên bóng không xuyên qua; chỉ ô vuông vẽ trên bảng hỗ trợ pha **Đập bảng!**.
  Lưới hãm bóng để bóng rơi thẳng xuống (các tham số này chỉ bật trong `shootout.tres`; Đối kháng dùng
  `versus_ball.tres` với hỗ trợ = 0).
  Tiếng lưới/chuông tăng dần cao độ theo chuỗi ghi điểm; chuỗi 3, 5 và 10 hiện **Nóng tay!** kèm pháo giấy và
  tiếng reo. Vào rổ thì lưới và tiếng lưới trước, chữ khen và "+N" sau 0,12 giây, **Nóng tay!** và tiếng reo sau 0,25
  giây. Bắt đầu ngắm là chữ khen ẩn đi, lửa nằm dưới vòng lực, nên không gì che đường ngắm; tắt tiếng vẫn đọc được.
- **Giảm chuyển động** (Cài đặt → Minigame → **Giảm chuyển động (mọi môn)**, mặc định tắt): không rung màn, không
  pháo giấy, không quay chậm, lửa đứng yên; chữ và điểm vẫn hiện.
- **Tính điểm** (`ShootoutRules`): vào rổ được 2, hoặc 3 khi ở ngoài vạch; cộng thưởng xếp loại **Hoàn hảo** +2 (không
  chạm vành hay bảng, lọt trong 35 % bán kính vành quanh tâm) hoặc **Bóng sạch** +1 (không chạm vành hay bảng);
  **Đập bảng** và **Chạm vành** không có thưởng. Rổ đang di động: +1. Chuỗi: từ quả vào thứ 2 liên tiếp cộng thêm (chuỗi − 1). Trượt thì mất chuỗi.
- **Điểm trên server** (G6b): online, một lượt Arcade được mở trên server khi đứng ở sân, kết quả được kiểm rồi lưu
  (`basketball_shootout`). **Server tự tính điểm** (SEC-H2, `ShootoutRules.replay`): client ghi mỗi cú ném gồm thời điểm
  trên đồng hồ lượt, vị trí, lực và góc lệch (sau các chỉnh "vuốt dễ"); server ném lại từng cú bằng cùng lõi mô phỏng,
  tự xếp loại (Hoàn hảo, Bóng sạch, Đập bảng, Chạm vành, trượt), cộng điểm 2/3, thưởng xếp loại, thưởng rổ di động và thưởng chuỗi, rồi lưu
  điểm của mình (kèm băng đô và ĐRL theo điểm đó), không lấy con số client báo. Lượt bị từ chối khi không có cú ném nào,
  quá 51 cú (hai cú cách nhau ít nhất `min_throw_gap`, 1,19 s với `shootout.tres`), cú ném đến sớm hơn lúc bóng trước
  rơi xong + 0,2 s chờ bóng mới (+ lúc camera lướt sang vị trí mới), cú ném sau `0:00`, lực/góc/vị trí ngoài giới hạn,
  hoặc nhảy cóc vị trí. Lõi mô phỏng chạy bước cố định 60 Hz và chấm cú ném đúng ở bước bóng vào/trượt, nên không phụ
  thuộc tốc độ khung hình; thời gian chờ bóng mới tính từ lúc bóng trước xong, nên máy chậm (12 hình/giây) cũng không bị từ
  chối lượt. Nếu số của client khác số của server (hiếm: phép tính số thực ở trình duyệt và server lệch
  bit cuối làm một quả chạm vành đổi kết quả), server vẫn lưu số của mình, màn kết quả hiện điểm đã lưu và server ghi log.
  Menu sân hiện kỷ lục, người dẫn đầu tuần và số người "Đang xem"; màn kết quả có BXH
  **Tuần này / Mọi lúc**. 20 quả vào trong một lượt mở khóa **băng đô**. Phản hồi của lượt trước đến muộn không đổi màn
  kết quả của lượt sau. Offline không lưu gì. Chờ server quá 6 giây thì dòng "Đang lưu…" đổi thành "Chưa xác nhận lưu";
  trả lời đến muộn vẫn được tính.
- **Tiến bộ trên màn kết quả** (chỉ online, sau khi server lưu lượt): cạnh "Vào rổ" hiện **"Lượt trước 5/12"** (số quả
  vào / số cú ném của lượt Arcade đã lưu ngay trước đó; lượt đầu tiên không hiện). Nếu hôm nay có thử thách ngày của
  Ném bóng (kể cả thử thách Giáng sinh), dưới thanh Băng đô có một dòng tiến độ sau lượt này, ví dụ **"Thử thách: 4/5
  quả"**, hoặc **"Xong thử thách · 5/5 quả"** (chữ xanh) khi chính lượt này hoàn thành nó; thử thách đã xong từ trước
  thì không hiện. Offline không có hai dòng này.
- **Cú ném hôm nay** (`DailyShot`): mỗi ngày một đề **10 quả**, giống nhau cho mọi người (tính từ số ngày theo giờ Việt
  Nam, không cần server), mỗi vị trí ném đúng một quả, vào hay trượt đều sang quả kế, không có đồng hồ. Mỗi ngày một nét
  riêng, lần lượt: **Gió nhẹ sang trái**, **Toàn ném xa**, **Gió nhẹ sang phải**, **Hai bên cánh** (tên hiện dưới ô "vào/đã ném").
  Rổ đứng yên cả đề; báo trúng chỉ ở 3 quả đầu, như Arcade. Ngày có gió, đường chấm, vòng đích và dấu ✓ Đủ lực đã tính cả gió. Ném lại không giới hạn, lấy lượt tốt nhất; đề hôm qua vẫn chơi được.
  Màn kết quả có 10 dấu vào/trượt và nút **Chép kết quả** (dòng chữ kèm link game). Chỉ lưu lượt tốt nhất **trên máy
  này**: không gửi server, không BXH, không ĐRL, không tính vào thử thách ngày, không chuỗi ngày.
- **Góc cần tập:** sau một lượt Arcade (cả online lẫn offline), dưới thẻ kết quả hiện góc kém nhất của lượt đó, ví dụ
  **"Góc phải 3 điểm: vào 1/4"**, kèm nút **Tập góc này** mở Luyện tập ngay tại góc ấy. Chỉ tính góc đã ném từ 3 cú và vào
  không quá một nửa; không có góc nào như vậy thì ẩn. Chơi lại vẫn là nút chính. Số liệu này chỉ ở máy người chơi,
  không gửi lên server.

## 3. Nguồn tham khảo và giới hạn
- Đối kháng học **lối chơi của thể loại** từ *Basketball Stars* / *Basketball Legends 2019* (MadPuffers): nhìn ngang,
  1v1, trận ngắn, một phím Hành động theo ngữ cảnh, giả ném, chặn, cướp, úp rổ, Siêu ném. Bản re-host trên GitHub không
  có giấy phép, nên **không dùng code, hằng số, art, âm thanh, tên đội, tên kỹ năng hay chữ bình luận** của game đó.
  Mọi số liệu là của mình, chỉnh theo sân 600 px.
- Số khởi đầu của luật lấy từ **Hoop Rivals** (bản web của chủ dự án), không dùng phong cách vector neon của nó.
- **Không làm:** 2v2, chuyền và alley-oop, hai người cùng máy, giải đấu, lưới vật lý.

## 4. Đối kháng
Kiểu đấu: **Đấu NPC 1v1** (offline, 3 mức Dễ / Vừa / Khó) và **Đấu tại sân** hoặc **Chơi với bạn bè** khi online.
Luồng: màn vào trận (chọn mức, nhớ mức lần trước; **Chơi ngay**, chơi với người, Học chơi, Thử 30 giây) → trận, hoặc Phòng
chờ khi chơi với người → Kết quả. Trận đầu có từng câu nhắc ngắn dưới chân cầu thủ (thay chỗ dải phím; không làm theo thì câu tự mất sau 8 giây). Có thêm **Học chơi** (mục 4.5).

### 4.1 Luật trận
- 1v1 nhìn ngang, mỗi người tấn công rổ của đối thủ; Đỏ (ghế 0) tấn công rổ phải. Sàn từ x 20 tới 620, vành ở x 58 và
  582. Camera đứng yên, thấy cả sân.
- Trận **60 giây** (`match_seconds`). Hết giờ, ai nhiều điểm hơn thắng; hòa thì **hiệp phụ 15 giây**, tối đa 3 hiệp phụ;
  hết 3 hiệp phụ vẫn hòa thì tính hòa. Như nhau ở offline và online.
- **2 điểm** trong vạch, **3 điểm** khi cách vành từ 190 px trở lên (theo chiều ngang, tính ở chỗ đứng lúc ném). Úp
  rổ 2 điểm. Siêu ném tính theo vạch như ném thường.
- **Tung bóng** ở giữa sân đầu trận và đầu mỗi hiệp phụ (bóng lên cao 90, tốc 330; hai người đứng cách giữa 30 px).
- **Sau khi ghi điểm:** bên bị ghi điểm giao bóng cách mép sân của mình 40 px; người kia đứng ở giữa sân. Mỗi lần giao
  bóng có 60 tick đứng yên trước khi bóng sống.
- **Năng lượng** 0–100, đầu trận 35: +3,5 mỗi giây khi bóng sống; ném +8, cướp +15, chặn +18, ghi điểm +18; chặn úp rổ
  +30, cướp trên không +25, đâm đổ +20, bắt bài +10. Đầy thì dùng được Siêu ném (mục 4.3), dùng xong về 0.
- Không phạm lỗi, không luật 24 giây, không ném phạt. Bóng rơi tự do thì ai chạm trước người đó
  cầm; hai người chạm cùng lúc (chênh dưới 0,5 px) thì hai đội luân phiên được bóng.
- **Cú cuối:** đồng hồ về 0:00 mà cú ném hoặc cú úp đã bắt đầu thì trận chờ nó xong; bảng tỉ số ghi "Cú cuối".
- **Bóng bật ra:** cú ném đã chạm vành hoặc bảng thì tranh được ngay và không tính là chặn. Chỉ khi bóng đang rơi trong
  lòng vành thì chưa ai được chạm.
- Trận với NPC không tính Elo. Đấu tại sân giữa hai người thật tính Elo (mục 4.6). Rời trận tính thua.
- Online, trận với NPC được lưu là `versus_npc`. Màn kết quả nói trận đó mang về gì (kỷ lục, thử thách, ĐRL và mốc gần
  nhất); chưa lưu được thì nói lý do kèm Thử lại (quá 6 giây không có trả lời: "Chưa xác nhận lưu", trả lời đến muộn vẫn
  được tính); offline thì "Ngoại tuyến · kết quả không lưu".
- Đòn của hai người trong cùng một tick được xét sau khi cả hai đã di chuyển, nên ghế 0 và ghế 1 như nhau.

### 4.2 Điều khiển
**PC** (không thêm phím vật lý; PD-046, PD-059, PD-061):

| Phím | Có bóng | Không bóng |
|---|---|---|
| A/D, ←/→ | Chạy (dẫn bóng, chậm hơn); trên không vẫn lái được | Chạy; vẫn nhìn người cầm bóng |
| W, ↑, Space, L | Nhảy; tiếp đất **vẫn giữ bóng** | Nhảy; tay chặn có hiệu lực suốt cú nhảy |
| **J** | Dưới đất: **giữ để ném** (thanh lực). Trên không: sát rổ là **úp rổ**, xa rổ **giữ để ném trên không** | Dưới đất: **cướp**. Trên không: **cướp trên không** |
| K | — | Cướp (phím phụ, cả trên không) |
| **S, ↓** | **Giả ném** (giữ) | **Thế thủ** (giữ) |
| Shift, hoặc **chạm đúp** A/D | Lướt (tốn stamina) | Lướt |
| I | **Siêu ném** khi đầy năng lượng; W rồi I là siêu úp hoặc siêu ném trên không | — |
| Esc | Tạm dừng (trận online vẫn chạy) | |

- **Rời cửa sổ hoặc đổi tab:** đấu máy và Học chơi tự tạm dừng. Trận online vẫn chạy: mọi phím coi như được thả, cú ném
  đang giữ thì hạ bóng xuống chứ không ném. Phím còn giữ phải bấm lại.
- Giữ phím nhảy thì nhảy lại ngay khi hết khựng tiếp đất. Luôn nhìn về mục tiêu; hướng nhìn chỉ xoay khi mục tiêu cách
  hơn 4 px.
- **Bộ đệm phím** 6 tick: J, W, I, K, Shift bấm lúc đang bận (tiếp đất, lunge, giả ném, choáng) vẫn được làm khi rảnh.

**Cảm ứng** (`VersusTouchHud`, PD-068): bên trái mũi tên lên để **Nhảy**, phía trên hai mũi tên di chuyển. Bên phải có
nút tròn lớn **Ném / Cướp**, đổi theo quyền giữ bóng. **Lướt** nằm chếch bên trái nút lớn. **Siêu** xám khi chưa đầy
năng lượng và sáng vàng khi đã sẵn sàng. **Thủ** đổi thành **Giả ném** khi cầm bóng. Tạm dừng ở góc trái trên. Nút chỉ hiện khi máy dùng cảm ứng
(`TouchSettings`), và ẩn khi tạm dừng hoặc hết trận. Khi máy đang làm mẫu trong Học chơi, các nút chơi ẩn còn nút
Tạm dừng vẫn hiện. Màn **Cách chơi** (cả trước
trận lẫn mở từ màn tạm dừng) chỉ hiện điều khiển của máy đang dùng, không có tab: máy tính thấy bảng phím, màn cảm
ứng thấy sơ đồ nút; trang chỉ nói nút nào làm gì, không có dòng mẹo, và khung giấy cao vừa nội dung. Bóng đá và cầu lông
dùng chung trang này.

### 4.3 Động tác và hệ khắc chế
**Chạy, nhảy, lướt**
- Chạy 152 px/s, dẫn bóng 136. Cú nhảy kéo dài khoảng 1 giây (62 tick), lái được trên không; tiếp đất khựng 6 tick
  (chạy được, không ra đòn). Hai người chênh độ cao từ 60 px thì đi qua nhau.
- **Lướt:** 9 tick ở 373 px/s, đi xuyên đối thủ, hồi chiêu 12 tick. Mỗi lần tốn 35/100 **stamina**; stamina hồi 70/giây
  sau 30 tick không lướt (khoảng 1,4 giây là đầy), không nạp lại khi giao bóng. Lướt được 2 lần liền, lần 3 bị từ chối.
  Vạch stamina 28×2 px dưới thẻ tên, màu đội; xám khi không đủ để lướt, nháy đỏ khi bị từ chối.

**Ném bằng thanh lực** (`ShotModel`)
- **Dưới đất:** giữ J thì bật nhảy nhỏ và con trỏ thanh lực chạy; tick ngọt là 20. Thả trong **vùng xanh** là cú ném
  chất lượng tối đa (**HOÀN HẢO!**); ngoài vùng xanh chất lượng giảm về 0 trong 12 tick. Giữ tới 40 tick thì tự ném kém.
- **Vùng xanh** ±4 tick khi cách vành ≤ 110 px, hẹp dần tới 35 % (±1,4 tick) ở 300 px; đối thủ đứng trong 60 px làm hẹp
  thêm, xuống tới 40 %. Người kèm đứng sau lưng tính như xa gấp đôi; người đang choáng, đang dính giả ném hoặc chênh cả
  thân người về độ cao thì không gây áp lực. Vùng xanh trên màn hình và kết quả cú ném dùng chung cách tính này.
- **Trên không:** W rồi giữ J (ngoài vùng úp rổ): thanh lực là chính cú nhảy (62 tick), tick ngọt là đỉnh nhảy (31);
  vùng xanh tính như ném dưới đất (`air_green_scale` 1,0). Vẫn lái được; nhả J để ném, chạm đất thì tự ném kém.
- Chất lượng quyết định điểm rơi lệch tâm vành (1 px khi tối đa, 60 px khi bằng 0, cộng thêm khi xa hơn 120 px). Vào
  hay trượt vẫn do vật lý `BallSim` (bóng bán kính 9, vẽ phóng ×1,5). Cách vành hơn 180 px thì đường bóng cao dần
  (`arc_per_px` 0,18) để bóng rơi xuống lòng vành; bảng rổ nảy mạnh (`board_restitution` 0,8) để cú ném quá tay không tự
  rơi vào. Tỉ lệ vào đo được khi không ai kèm (200 cú mỗi cự ly): HOÀN HẢO! 100 % tới 440 px, 93 % ở 480 px, 73 % ở
  520 px; lệch 4 tick 47–100 %; ném bừa (chất lượng 0) không quá 24 % ở mọi cự ly.

**Úp rổ**
- Bấm J trên không khi cách vành ≤ 70 px và chân cao ≥ 35: lướt 16 tick tới vành rồi úp; vào 90 %, hụt thì bóng dội ra
  sân ("HỤT!"). Ưu tiên hơn ném trên không.
- **Chặn úp rổ:** tay người nhảy chạm bóng trong 8 tick cuối của cú lướt thì bóng bị đập về điểm cách vành 80 px phía
  trong sân; người úp không chạm bóng 36 tick. Ngoài 8 tick đó thì không gì chặn được.

**Chặn**
- Suốt cú nhảy không bóng, hai tay là đoạn thẳng từ đỉnh thân (60) tới 120 px trên chân, bán kính 16. Chỉ chặn bóng đi
  tới từ phía trước (chưa vượt qua người chặn).
- **Chống goaltending:** tay trong 24 px quanh vành và cao ≥ 130 thì không có tác dụng (trừ chặn úp rổ).
- Bóng bị chặn bật lên rồi **rơi về phía người chặn**; người bị chặn không chạm bóng 36 tick. Bóng bị chặn rơi qua vành
  mà người chặn tấn công thì người chặn được 2 điểm ("CHẶN GHI ĐIỂM!").
- Siêu ném không bị chặn, cả lúc lấy đà lẫn lúc bóng bay.

**Cướp**
- Lunge 16 tick, trượt tới 4 tick đầu, chạm ở tick 8: trúng mọi đối thủ **đứng dưới đất** trong 44 px phía trước. Trúng
  người cầm bóng thì **người cướp cầm bóng ngay**; nạn nhân choáng 30 tick. Trúng người không bóng thì
  người đó chỉ khựng 12 tick. Người đang trên không, đang Siêu ném hay đang
  úp rổ thì miễn.
- **Cướp hụt bị hớ** 18 tick (có sao choáng, chữ "CƯỚP HỤT!"). Hai cú cướp cách nhau ít nhất 26 tick tính từ lúc bắt
  đầu, nên không thể khóa cứng đối thủ; AI còn chờ lâu hơn (mục 4.4).
- **Cướp trên không:** nhảy không bóng rồi bấm J/K, mỗi cú nhảy một lần; lấy bóng của đối thủ đang trên không trong
  tầm 30 px từ ngực tới tay.

**Giả ném, thế thủ**
- **Giả ném** (S/↓ khi có bóng): giữ bao lâu cũng được, nhả ra thì khựng 6 tick. **Bắt bài:** đối thủ nhảy trong 70 px
  khi mình đang giả ném thì tiếp đất khựng thêm 14 tick.
- **Thế thủ** (S/↓ khi không bóng): bóng bay vào thân thì dội ngược (0,6 tốc độ) thành bóng tự do. Người cầm bóng
  **lướt đâm vào thế thủ** thì ngã, choáng 40 tick, mất bóng cho người thế thủ ("ĐÂM ĐỔ!"); lướt không bóng thì dừng lại.

**Siêu ném**
- **I dưới đất** khi đầy năng lượng: lấy đà 20 tick trên sàn (bị cướp được trong lúc này), rồi ném không sai số: vào từ mọi chỗ trên
  sân.
- **W rồi I:** treo người 12 tick (báo trước; đối thủ cướp trên không được), rồi sát rổ là **siêu úp** (không chặn được,
  không hụt), xa rổ là siêu ném từ trên không.

**Bảng khắc chế** (mỗi lựa chọn có cách bắt bài và cái giá khi bắt bài sai):

| Đòn | Bị bắt bài bởi | Rủi ro của người bắt bài |
|---|---|---|
| Ném dưới đất | Nhảy chặn; cướp trước khi bật lên | Nhảy sớm dính giả ném; cướp hụt bị hớ |
| Ném trên không | Nhảy + cướp trên không; nhảy chặn | Sai lúc thì khựng khi tiếp đất |
| Úp rổ | Chặn úp rổ (8 tick cuối) | Hụt thì người úp ghi điểm |
| Lướt có bóng | Thế thủ | Thế thủ đứng yên, dễ bị ném qua đầu |
| Đứng dẫn bóng | Cướp | Cướp hụt bị hớ 18 tick |
| Giả ném | — (là đòn bắt bài người nhảy) | Giả ném lâu dễ bị cướp |
| Siêu ném dưới đất | Cướp trong 20 tick lấy đà | — |
| Siêu úp / siêu ném trên không | Cướp trên không trong 12 tick treo người | Cướp trên không sai lúc thì khựng khi tiếp đất |

### 4.4 AI
`BasketballAI` giống nhau ở mọi mức; mức chỉ đổi số trong `ai_easy/normal/hard.tres` (`AIParams`).
- **Thấy và nghĩ:** thấy vị trí trễ `reaction_ticks`, nghĩ lại mỗi `think_ticks`.
- **Tấn công:** giữ J tới tick ngọt + `release_bias` ± `timing_spread`; nhảy sớm `dunk_takeoff` để bay vào vùng úp rổ rồi
  bấm J; giả ném bằng S, lướt (chỉ khi đủ stamina, giữ lại `dash_reserve` lần), nhảy qua người kèm rồi ném trên không,
  lùi lại; nhảy khỏi đòn cướp (`evade_rate`); đầy năng lượng thì Siêu ném, siêu úp hoặc siêu ném trên không.
- **Phòng thủ:** kèm phía trong (`guard_distance`); cướp bằng J, chờ `steal_wait_ticks` giữa hai lần; nhảy theo người ném
  trong `contest_range`, kể cả cú ném trên không; cướp trên không theo `air_steal_rate`; đọc trước cú úp rổ và nhảy chặn
  theo `dunk_read_rate`; cắn
  giả ném (`fake_bite_rate`, tối đa 3 lần mỗi lượt); thế thủ khi bị lướt tới; không lướt vào người đang thế thủ.

| Thông số | Dễ | Vừa | Khó |
|---|---|---|---|
| `reaction_ticks` / `think_ticks` | 24 / 12 (400 ms) | 15 / 8 (250 ms) | 9 / 5 (150 ms) |
| `speed` | 0,82 | 0,93 | 1,0 |
| `release_bias` / `timing_spread` (tick) | 2 / 6 | 0,5 / 3 | 0 / 1,2 |
| `steal_wait_ticks` | 200 | 120 | 78 |
| `fake_bite_rate` | 0,8 | 0,5 | 0,2 |
| `air_steal_rate` | 0,2 | 0,5 | 0,8 |
| `dunk_read_rate` | 0 | 0,35 | 0,6 |
| `dash_reserve` | 1 | 1 | 2 |

**Đo gần nhất** (6 trận AI đấu AI mỗi mức, 18/11, sau hệ khắc chế):

| Mức | Cú ném | Bàn | Chặn | Chặn úp | Cướp | Hớ | Cướp trên không | Bắt bài | Siêu ném |
|---|---|---|---|---|---|---|---|---|---|
| Dễ | 62 | 47 | 1 | 1 | 21 | 19 | 3 | 0 | 24 |
| Vừa | 91 | 91 | 5 | 0 | 41 | 34 | 18 | 4 | 45 |
| Khó | 97 | 107 | 5 | 0 | 61 | 31 | 35 | 1 | 50 |

### 4.5 Học chơi
Dạy bằng cách tự làm (PD-065): mỗi bài một động tác, một câu hướng dẫn kèm phím; **XEM MẪU** (máy điều khiển cầu thủ
của người chơi bằng `TutorBot` ngay trên `MatchSim`, không dùng file video, nên luôn khớp luật) rồi **ĐẾN LƯỢT BẠN**.

| Chương | Bài | Đối thủ (`TutorBot`) |
|---|---|---|
| 1 Cơ bản | Chạy và lướt · Ném bằng thanh lực · Ném 3 điểm · Ném trên không · Úp rổ | đứng yên |
| 2 Phòng thủ | Cướp bóng · Chặn ném · Thế thủ | dẫn bóng rồi lên rổ · ném một cú · đi tới rồi lướt qua |
| 3 Khắc chế & Siêu | Chặn úp rổ · Cướp trên không · Giả ném bắt bài · Siêu ném | lao vào úp · nhảy giữ bóng · đứng chắn và nhảy theo · đứng yên |

- Chữ, mục tiêu và mẹo ở `data/minigames/basketball/tutorial_course.tres`. Đạt mục tiêu: dấu tích, lời khen, sang bài
  sau. Trượt (đối thủ ghi điểm, ghi bàn sai yêu cầu, mất bóng, bóng rơi tự do, hết giờ bài): "Thử lại!" và dàn lại; sau 3
  lần trượt thì hiện mẹo.
- Esc: Tiếp tục · Xem mẫu lại · Bỏ qua bài · Chọn chương · Thoát. Enter bỏ qua phần mẫu. Hết chương: Chương tiếp · Vào
  trận · Chọn chương.
- Vào từ thẻ Học chơi ở Kiểu đấu và nút ở Cách chơi. Lần đầu mở Kiểu đấu có thẻ hỏi "Lần đầu chơi Đối kháng?" (một lần).
  **Thử 30 giây** (trên thẻ đó và ở thẻ Học chơi): ghi một bàn, thế thủ một lần, rồi **Đấu ngay** vào trận mức Dễ.
  Câu đã hỏi và chương đã xong lưu trên máy (`LocalSettings` mục `basketball`).
- Kỹ thuật: `TutorialLesson`, `TutorialCourse`, `TutorialRules` (chấm, thuần), `TutorBot`; `MatchSim.stage_drill()` chỉ
  dùng offline. `tutorial_test` kiểm rằng phần mẫu của từng bài tự vượt qua bài đó, nên đổi luật mà bài hỏng thì test báo.

### 4.6 Online 1v1

- **Chơi với bạn bè** mở trang tạo phòng riêng, nhập mã, giao hữu tại sân và xem bảng Elo (PD-115).
  Trận giao hữu cần hai người, không tính Elo, không có khán giả. Chủ trận có thể mời bạn xuyên phòng.
  Cả hai chọn Đấu lại trong 60 giây để chơi tiếp. **Đấu tại sân** giữ các quy tắc bên dưới.
- **Server quyết định** (PD-055): `ServerMatches` giữ một `ServerMatch` cho mỗi sân của mỗi phòng mạng, tick 60 Hz từ
  `NetServer`. `ServerMatch` (không node, không socket) có phòng chờ rồi chạy `MatchSim`; snapshot 20 Hz (mỗi 3 tick).
- **Dây:** `NetMatch` là node con "Match" của mỗi `NetRoom`: RPC phòng chờ, xem, mời, `Intent` (có số thứ tự, gửi kèm 2
  cái trước đó nên mất gói không mất phím), snapshot, sự kiện, kết quả.
- **Client** (`MatchClient`): dự đoán cú chạy, cú nhảy và thanh lực của mình (`MatchSim.predict`); người kia và bóng vẽ
  chậm 6 tick (100 ms), nội suy giữa hai snapshot; bóng luôn theo server. Cướp, chặn và điểm hiện khi server báo; tiếng
  và chữ của sự kiện chờ tới đúng tick đang vẽ. Hết trận, pha cuối hiện thêm 1,5 giây rồi mới tới Kết quả.
- **Mạng khựng:** phím dồn lại được server rút dần (bỏ bớt Intent trùng, không bỏ lần bấm nào), nên độ trễ về lại như cũ.
- **Bù trễ:** cướp và chặn xét theo vị trí người chơi đã thấy, lùi tối đa 9 tick (150 ms, `lag_comp_ticks`).
- **Phòng chờ** (`VersusLobby`, Figma 62:58): Đội Đỏ / Đội Xanh lá, Đổi đội, Sẵn sàng; người vào đầu là chủ trận và bấm
  Bắt đầu khi mọi người sẵn sàng. Ghế trống do máy chơi, trận đó **không tính Elo**. Bạn vừa rời
  phòng chờ mà chủ trận bấm Bắt đầu thì có thẻ hỏi "Đấu máy · Không tính Elo" hay "Chờ bạn". Mời người trong phòng. Phải đứng ở
  sân mới mở được phòng chờ, trừ người được mời.
- **Lời mời (PD-083):** người được mời đang đi dạo thấy thẻ "… mời bạn đấu 1v1 ở sân bóng rổ" với **Đồng ý** / **Bỏ
  qua** ở bên phải, dưới đồng hồ (tự ẩn sau 15 giây); Đồng ý là vào thẳng phòng chờ đó dù đang ở đâu trong phòng. Người đang bận (menu, hội
  thoại, minigame) chỉ nhận dòng thông báo. Lời mời có hiệu lực 10 phút cho đúng phòng chờ đó. Khách không có màn Kiểu
  đấu: Quay lại là rời hẳn.
- **Đấu lại:** vào thẳng phòng chờ của sân, ai vào trước chờ người kia; trận chỉ bắt đầu khi cả hai Sẵn sàng. Người xem thì
  về Kiểu đấu.
- **Người xem:** sân đang có trận thì người khác chỉ vào xem; người xem nhận snapshot và không gửi gì.
- **Rớt mạng** (kể cả khi máy không gửi phím quá 5 giây, như đứt sóng hay ẩn tab): ghế giữ theo tài khoản; máy chơi thay; vào lại trong 30 giây thì nhận lại ghế. Quá hạn hoặc bấm Rời trận
  là rời trận: tính thua và trận kết thúc ngay. **Cả hai cùng rớt:** ai quay lại thì chơi tiếp, và thắng khi hết hạn của
  người kia; không ai quay lại, hoặc hết giờ trận khi cả hai đang vắng, thì hủy trận, không tính Elo. Bấm Rời trận lúc
  mất mạng thì vào lại phòng là rời trận. Quay lại quá muộn thì thấy thẻ "Trận đã kết thúc" và nút Về sân.
- **Elo** (`EloRules`): K = 32, khởi đầu 1200; người rời trận nhận điểm của bên thua. Gặp lại cùng đối thủ trong trận
  tính Elo trong 24 giờ thì K giảm một nửa cho mỗi trận đã gặp (32, 16, 8, …), để hai tài khoản không đấu đi đấu lại để
  đẩy Elo. Trận có máy không đổi Elo nhưng vẫn
  lưu lịch sử. Lưu ở `ratings`, `matches`, `match_players` (schema 4) trong một transaction. Màn kết quả hiện Elo
  trước/sau và BXH Elo. Bảng thống kê do server đếm (`MatchStats`), nên hai bên giống nhau kể cả khi có người vừa mất
  mạng giữa trận. Lưu lỗi thì không ai đổi Elo, không có ĐRL, và màn kết quả ghi rõ là chưa lưu.
- **Ngoại hình:** server gửi `avatar_json` của từng ghế trong `started`, nên mỗi người mặc look của mình; máy (và server
  cũ không gửi look) dùng look cố định theo ghế và tên (`VersusArt.look_of` / `look_for`).
- **Chat** trong trận là chat phòng (PD-054). Chip ở góc phải trên ghi độ trễ thật ("Trễ N ms"), "Mạng nghẽn" khi quá
  0,5 giây không nhận được gì, hoặc "Đang xem" với người xem.
- **Chơi thử độ trễ:** chạy client với `-- --net-lag-ms 200` (bản phát hành bỏ qua). Cách chạy server dev:
  [NETWORK_DEV.md](NETWORK_DEV.md).
- **Test:** `elo_test`, `versus_netcode_test` (đường truyền giả lập 100/200 ms, 10 % mất gói), `versus_online_test`.

### 4.7 Màn đấu, HUD và âm thanh
- **Chiếu lên màn:** điểm `(x, z)` của trận vẽ ở `(x, floor_y − z)`, `floor_y` = 316 lấy từ `side_court_v02.json`.
  `side_view_test` kiểm vành, vạch 3 điểm và hai đầu sân của `match.tres` khớp với art.
- **Thứ tự vẽ** (`versus.tscn`): nền và nửa sau hai rổ (`SideCourt` BACK) → bóng đổ (`SideShadows`) → cầu thủ
  (`AthleteView`, xếp theo x) → bóng (`VersusBall`) → nửa trước vành và lưới (`SideCourt` FRONT) → hiệu ứng (`SideFx`)
  → HUD (`VersusHud`).
- **Cầu thủ:** ghép thân → áo → tóc (và mũ, kính trên điểm neo `head`); quay trái thì lật sprite. Màu da và tóc đổi bằng
  shader của paperdoll. Look của người chơi đi vào qua `VersusWiring.player_look` → `VersusScreen.my_look`, không tra
  cứu toàn cục. Tư thế → khung hình theo bảng `pose_anims` trong `versus_feel.tres`; ném, cướp, úp rổ chạy theo
  `action_tick` của sim, nhảy theo `vz`.
- **Cảm giác** (chỉ phần nhìn, `VersusFeel`): rung màn khi úp rổ và chặn; hitstop 4–5 tick khi chặn và khi siêu ném rời
  tay; pha khắc chế khựng 6 tick và rung 2,5 px; khung hình đứng 6 tick khi úp vào; lưới rung, bụi, vệt lửa, chấm quỹ
  đạo. Sim vẫn giống từng byte dù view rung hay hitstop. Cài đặt **giảm chuyển động** (chung với các trò thể thao khác) tắt rung,
  hitstop, slow-motion và nhấp nháy; chữ nổi vẫn hiện.
- **HUD** (Figma 112:173): bảng tỉ số gỗ giữa trên (chip đội có mặt cầu thủ, điểm, đồng hồ "0:42" trên "Hiệp 1" /
  "Hiệp phụ" / "Cú cuối"); hai ô Siêu ném hai bên, ô của người chơi khi đầy ghi "SIÊU NÉM sẵn sàng · I"; thanh lực 28×5 trên thẻ tên;
  dải phím ở y 336–360, "Esc Tạm dừng" góc phải dưới. Đếm 3-2-1 trong lần giao bóng đầu, rồi "Bắt đầu!"; "Hiệp phụ!";
  "Hết giờ!". Bảng tỉ số cao 40 px (Figma 36) để vừa hai dòng chữ Uiters Pixel 16 px.
- **Hết trận:** đoạn kết chung ([UI_STYLE.md](art/UI_STYLE.md) mục 6, "Đoạn kết trận") dưới chữ "Hết giờ!", "Sát nút!" khi hơn 1 điểm hoặc
  có hiệp phụ; trận hòa sau 3 hiệp phụ hiện "HÒA" cho cả người chơi lẫn người xem (không hiện "Sát nút!"); người xem trận có đội thắng thấy "HẾT TRẬN".
- **Chữ nổi:** CHẶN!, CƯỚP!, ÚP RỔ!, SIÊU NÉM!, +2 / +3, HOÀN HẢO!, SÁT GIỜ!, HỤT!, CHẶN GHI ĐIỂM!, CHẶN ÚP RỔ!,
  CƯỚP TRÊN KHÔNG!, ĐÂM ĐỔ!, BẮT BÀI!, SIÊU ÚP!; màu nhạt hơn cho đòn hỏng: CƯỚP HỤT!, BỊ BẮT BÀI!. HOÀN HẢO! chỉ hiện cho cú ném của người chơi (người xem thấy cả hai bên).
- **Âm thanh** (S1, PD-060; `VersusAudio`, `versus_sounds.tres`, 18 âm tự tổng hợp bằng `tools/audio/make_bb_sfx.py`):
  đập bóng, lưới, vành, bảng rổ, úp rổ, chặn, cướp, lướt, Siêu ném; một tiếng chuông khi con trỏ vào vùng xanh; còi,
  3-2-1, còi hết giờ; khán giả (nền, "ồ", reo; to lên khi còn ≤ 10 giây hoặc cách biệt ≤ 1 điểm); nhạc nền chiptune. Sim
  chỉ phát thêm event `rim`, `board`, `bounce`; "hoàn hảo" lấy từ event `shot` chất lượng 100, "sát giờ" từ lúc ghi điểm
  khi đồng hồ về 0. Phát qua bus SFX/Music.
- **Slow-motion** (chỉ offline): cú ném đang bay khi đồng hồ còn ≤ 90 tick và bên ném hòa hoặc kém tối đa bằng số điểm
  của cú ném: màn đấu bước sim 1 lần mỗi 3 khung hình. Phím bấm giữa hai bước vẫn được tính.
- **Menu** (theo Figma v2, hai màn Kiểu đấu và Độ khó đã gộp thành một): Vào trận, Cách chơi, Tạm dừng, Kết quả (Bạn và đối thủ cạnh nhau, có Úp rổ và Siêu ném);
  nền là sân v02 dưới lớp mực 45 % (55 % ở Kết quả và Tạm dừng).

### 4.8 Kiến trúc và art
- **Lõi** (`core/`, tất định): `MatchParams`, `AthleteState`, `MatchRules`, `MatchSim`, `CourtFrame`, `ShotModel`,
  `BallSim`, `ShotSolver`. `MatchSim.step(intents)` chạy một tick 60 Hz; cùng seed và cùng `Intent` cho ra cùng trận từng
  byte; `snapshot()`/`restore()`, `history_at`, `predict`, `step_movement`, `hand_of`, `ball_world` là bề mặt tầng mạng dùng.
  Bóng luôn bay trong hệ tọa độ của một rổ (`CourtFrame`).
- **Input:** `Intent` (hướng và nút theo mức); `LocalInput` (action `bb_*`, chỉ trục ngang), `AIInput`, `TutorBot`.
- **Art v02** (vẽ bằng code theo khung xương từ bộ phận pixel vẽ tay, chỉnh trong Pixelorama; chủ dự án duyệt 17/11):
  nguồn ở `game/art_source/bb_side_v02/`, bản dùng ở `game/assets/minigames/basketball/side_v02/`; `VersusArt` đọc
  `side_court_v02.json` và `athlete_v02_frames.json`. Khung cầu thủ 64×96 (người cao khoảng 88 px, nhìn 3/4), bảng màu
  `upl_core_v1` / `upl_avatar_v1`, viền `#222034`. Sàn y ≈ 316; tâm vành x 58 / 582, cao 150 px trên sàn, rộng 30 px;
  vạch 3 điểm 190 px; bóng 16 px. Động tác: đứng 4, chạy 6, dẫn bóng 6, nhảy 4, ném 4, giả ném 3, úp rổ 4, cướp 3,
  chặn 3, lướt 3, siêu ném 4, choáng 2, ăn mừng 4 khung.
- **Test:** `match_rules_test`, `match_sim_test`, `basketball_ai_test`, `versus_menus_test`, `versus_test`,
  `side_view_test`, `versus_audio_test`, `tutorial_test`, cùng các test online ở mục 4.6.

## 5. Figma
File `x5P1rmDvcDGn8Jp3A7Yxiz`, section "Đối kháng bóng rổ (11–19)". Frame đang dùng:

| Màn | Node |
|---|---|
| 11 Chọn trò ở sân | 61:49 |
| Ném bóng | 17:38, 59:146, frame 07b |
| Menu Đối kháng v2 (Kiểu đấu, Độ khó nay gộp một màn, Cách chơi, Kết quả) | 109:152, 109:287, 109:522, 109:642 |
| 14 Phòng chờ 1v1 | 62:58 |
| 16 HUD màn đấu (bản cuối) | 112:173 |
| 17 HUD cảm ứng | 112:294 (và 63:201) |

Màu đội: Đỏ = `nhấn/phím E` (#c46c56), Xanh lá = `trạng thái/xong` (#527a49). Không dùng xanh dương. Chưa có frame cho
bảng bài học, màn chọn chương và thẻ hỏi lần đầu của Học chơi (dùng bộ UI gỗ có sẵn).

## 6. Chưa làm: kiểu cầu thủ, Đang nóng, vật phẩm
PD-060 đã duyệt (Accepted, Cổng S0, 17/11) nhưng mới làm **S1** (âm thanh và cảm giác, mục 4.7). **S2–S4 chưa làm:**
**kiểu cầu thủ** chọn trước trận (`Archetype` Resource; Xạ thủ, Phi công, Bức tường, Tia chớp và kiểu mặc định Cân bằng
giữ đúng thông số hiện tại; Siêu ném thành kỹ năng theo kiểu: Ném chuẩn, Úp rổ bay, Khoá chặt, Bứt tốc), **Đang nóng**
từ lần ghi điểm liên tiếp thứ 3 (đối thủ chặn hoặc cướp được thì "dập lửa"), và **vật phẩm trên sân** (Cà phê sữa đá,
Vở ghi chép, Sạc dự phòng; nhặt bằng cách chạy qua, không thêm phím; bật/tắt bằng `powerups_enabled`), rồi cân bằng
(mỗi cặp kiểu thắng 40–60 %) và chọn kiểu trong phòng chờ online. Kiểu, chuỗi, buff và vật phẩm phải nằm trong snapshot
và đi qua `sim.rng`. Số khởi đầu và luật chi tiết: PD-060 và bản cũ của tài liệu này (link ở đầu).

## 7. Còn mở
- **Cân bằng:** Siêu ném nhiều (khoảng 8 lần mỗi trận ở mức Vừa và Khó) vì thưởng năng lượng lớn; AI Khó gần như luôn thả
  trúng vùng xanh; AI ít ném trên không (`jump_rate` thấp); AI
  không bao giờ đâm vào thế thủ (đúng thiết kế). Mọi số nằm trong `match.tres` và `ai_*.tres`.
- **Art:** thế thủ dùng tạm khung 0 của `block`; khựng tiếp đất dùng khung tiếp đất của `jump`. Bóng vẽ phóng ×1,5
  không phải bội số nguyên; muốn sắc nét cần sprite 24 px (cần chủ dự án yêu cầu art).
- **Figma:** frame Cách chơi và dải phím chưa cập nhật theo phím G8T.
- Vạch sân và cột rổ trên bản đồ campus: đợt art sau, cần yêu cầu riêng.
