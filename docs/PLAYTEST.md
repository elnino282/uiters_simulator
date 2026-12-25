# Playtest: cân bằng máy và ngưỡng thử thách

Tài liệu này dùng cho buổi chơi thử 5 người, làm trước khi chỉnh độ khó của máy và ngưỡng thử thách ngày. Chưa có số
liệu nào từ người chơi mới, nên mọi chỉ số của máy vẫn như cũ. Năm người đủ để **thấy chỗ vướng**, không đủ để nói **tỉ lệ**:
báo cáo chỉ in phần trăm khi một mục có từ 20 người trở lên (gộp nhiều buổi, hoặc dữ liệu thật).

## Mục tiêu

1. Biết máy ở ba mức Dễ / Vừa / Khó của **Bóng rổ đối kháng** và **Bóng đá** thắng người mới bao nhiêu phần trăm
   (báo cáo cũng tính **Cầu lông** nếu người chơi có đấu).
2. Biết người mới đọc câu hướng dẫn nào mà vẫn không hiểu cách chơi.
3. Chốt ngưỡng của các thử thách ngày (GDD mục 2d): hiện là số tạm.

## Cần có

- Ít nhất **5 người chưa từng chơi game này**. Mỗi người một tài khoản riêng (tên khác nhau với `--dev-login`).
- Một server dev dùng database riêng cho buổi thử, để số liệu không lẫn với lúc phát triển:

```bash
godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080 --dev-login --db user://playtest.db
```

- Mỗi người chơi **phải vào một phòng** (online): chơi ở chế độ "Xem thử trường" thì không có gì được lưu.
- Nếu được, quay màn hình và ghi âm lời người chơi nói.

## Trình tự cho mỗi người (khoảng 30 phút)

| Bước | Việc | Ghi lại |
|---|---|---|
| 1 | Tự vào game, làm "Trở thành Uiter". Không giải thích gì | Chỗ nào dừng lại quá 10 giây, hỏi gì |
| 2 | Ném bóng: 3 lượt Arcade | Lượt đầu có hiểu "Vuốt về phía rổ" không; sau 3 cú khởi động có tự ước được lực không; tới giây 20 có nhận ra rổ di động và ném đón đầu không; số quả vào mỗi lượt |
| 3 | Bóng rổ đối kháng, đấu máy: mức **Vừa** 3 trận. Thua cả 3 thì thêm **Dễ** 3 trận; thắng cả 3 thì thêm **Khó** 3 trận | Có xem "Học chơi" không; câu than phiền đầu tiên |
| 4 | Bóng đá, chọn **Chơi đối kháng** rồi làm như bước 3 (người mới tự chọn Thử một cú sút hay Đá ngay) | Như trên. Mỗi lần hụt, ghi thuộc loại nào: **không kịp chạm bóng** hay **chạm được nhưng không hiểu vì sao bóng bổng** |
| 5 | Piano: một bài, mức tự chọn | Có nhận ra phím nào ứng với cột nào không |
| 6 | Ghế nóng ở CLC Tòa C, cả nhóm cùng ngồi | Có tự chọn, chốt, xếp hàng và gửi gợi ý được không? |
| 7 | Hỏi: "Mai bạn có mở lại game không? Vì sao?" và "Thẻ Thử thách hôm nay có làm bạn muốn chơi thêm không?" | Nguyên văn câu trả lời |

Không gợi ý trong lúc người chơi đang chơi. Người chơi bỏ giữa trận thì trận đó không được lưu: ghi tay lại.

### Riêng bóng đá: 3–5 người mới, đổi thứ tự A/B

Số đo máy đấu máy **không** dùng để chốt Dễ / Vừa / Khó. Ở bước 4, thêm một lượt so sánh trên sân thử
([cách mở](HEAD_FOOTBALL.md#sân-thử-đối-chứng-hai-người)), bản **C**, **P2: máy Dễ**:

- **A:** để nguyên. **B:** bật **Móc bóng bật biên: như cũ**.
- Người thứ 1, 3, 5 chơi A trước rồi B; người thứ 2, 4 chơi B trước rồi A. Mỗi bản 2 trận. Không nói hai bản khác gì.

| Hỏi hoặc quan sát | Ghi lại |
|---|---|
| Tự chạm được bóng không? | Giây thứ mấy của trận đầu thì chạm bóng lần đầu |
| Hiểu vì sao thủng lưới không? | Sau mỗi bàn thua hỏi "vì sao?"; ghi bàn nào nói sai hoặc không biết, nhất là phản lưới |
| Có muốn đấu lại không? | Tự bấm **Đấu lại**, hay chỉ chơi tiếp khi được nhờ |
| Thấy bản nào dễ hiểu hơn? | Nguyên văn, kèm bản nào chơi trước |

Chỉ chỉnh cách máy áp sát hoặc cách giao bóng khi từ hai người trở lên cùng vướng một chỗ. Với móc bóng: giữ số mới
(`bicycle_wall_rebound`) nếu không ai thấy cú móc yếu đi vô lý; ngược lại đặt bằng `rebound` để trở về như cũ.

### Riêng Lớp học

Dùng ba tài khoản mới trong cùng phòng. Cho hai người kết bạn, người còn lại làm khán giả.
Mở server thử nghiệm với `--class-demo` để đi lại cùng một đề. Khởi động lại không có cờ này khi đo thưởng.

- [ ] P0. Vào CLC từ Tòa C, đối thoại với Thầy Đông. Kiểm tra tên NPC, bong bóng, tên MC, biểu cảm và lời chúc mừng.
- [ ] P1. Ngồi ghế bằng E. Thử tranh ghế, cùng đăng ký, bỏ hàng và bỏ lỡ thời hạn 10 giây. Chỉ một người được chốt.
- [ ] P2. Chơi 15 câu, đổi lựa chọn trước khi chốt. Thử chạm hai lần, hết giờ, dừng tự nguyện, sai ở câu 5, 6, 10, 11 và 15.
- [ ] P3. Dùng 50:50 rồi hỏi lớp. Kiểm tra hai ô bị loại, mỗi người một phiếu, tổng 100%, khán giả không thấy gợi ý riêng.
- [ ] P4. Hỏi bạn, thử trả lời, từ chối, chặn và rời lớp. Thử lại khi không có bạn. Mỗi quyền chỉ dùng một lần.
- [ ] P5. Vào Xem thử trường khi ngoại tuyến. Chơi với NPC, kiểm tra không có điểm mới khi nối lại. Rà câu trùng, sai và dài.
- [ ] P6. So HUD ở 1280×720, màn hẹp và điện thoại. Thử bàn phím, chạm, bảng chiếu, tiếng chốt, giảm chuyển động và chiến thắng.
- [ ] P7. Ngắt mạng giữa lượt rồi vào lại trước và sau 30 giây. Đổi tab. Kiểm tra đồng hồ, quyền điều khiển và không nhận thưởng hai lần.
- [ ] P8. So kỷ lục tuần, mọi thời gian, điểm môn cũ, thử thách và ĐRL sau ba lượt có thưởng tiềm năng. Bản demo không được ghi điểm.
- [ ] P9. Thử 20 người trên Web và Desktop, ghi FPS, trễ khi bình chọn, lỗi âm thanh và thời gian chờ. Ghi số người tự chơi được không cần hướng dẫn.

### Đấu kiến thức trong lớp

- [ ] Dùng 4 tài khoản vào cùng phòng, đến CLC Tòa C, ngồi 4 ghế và chọn **Đấu kiến thức**. Khi chỉ có một người,
  nút **Bắt đầu** bị khóa. Khi đủ 4 người, thử vào bằng tài khoản thứ 5. Chỉ trưởng nhóm được bắt đầu.
- [ ] Thử **Xin dừng**, chọn **Quay lại**, rồi xin dừng lần nữa và xác nhận. Người rút vẫn ngồi trong lớp.
  Ba người còn lại tiếp tục cùng câu. Thử A–D, 1–4 và chạm. Một người bấm sai rồi bấm lại, hai người khác
  chọn đúng. Chỉ người đúng đầu tiên được 1 điểm. Thử F, P, H để kiểm tra không có trợ giúp.
- [ ] Để thử hòa với ba người, dùng đề cố định `--class-demo`. Cho hai người lần lượt trả lời đúng 12 câu đầu,
  người thứ ba trả lời đúng 3 câu cuối. Ở tỉ số 6–6–3, kiểm tra người thứ ba chỉ xem. Cho cả hai người dẫn đầu
  bỏ qua 2 câu phụ rồi một người trả lời đúng câu phụ thứ 3. Cả ba máy phải thấy cùng người thắng với 7 điểm.
- [ ] Thử lại, lần này để cả 3 câu phụ hết giờ. Kiểm tra kết quả ghi bốc thăm, người thắng thuộc nhóm 6 điểm
  và không ai được cộng điểm. Thử **Về sảnh lớp** rồi chơi Ghế nóng, kiểm tra kỷ lục không đổi vì trận vừa rồi.
- [ ] Thử rút khi chỉ còn hai người tranh thắng. Người còn lại thắng. Thử mất mạng rồi kết nối lại trong 30 giây
  sau khi đã gửi đáp án sai. Kiểm tra đúng điểm, đồng hồ và không được gửi lại đáp án ở câu đó.

## Lấy số liệu

```bash
python tools/playtest_report.py --db "<thư mục dữ liệu Godot>/University Pixel Life/playtest.db"
```

Thư mục dữ liệu Godot: macOS `~/Library/Application Support/Godot/app_userdata/`, Windows
`%APPDATA%\Godot\app_userdata\`. Thêm `--since 2026-12-01` để chỉ lấy từ một ngày. Lệnh chỉ đọc, chạy được khi server
đang mở. `--min-players 5` hạ ngưỡng in tỉ lệ (chỉ để xem thử, đừng dùng để chốt); `--measure <thư mục>` chỉ chỗ số đo ẩn
danh nếu không nằm ở thư mục `measure` cạnh database.

Bảng Lớp học tách riêng từng môn cũ và `hotseat_v1`. Với Ghế nóng, Đúng TB tính trên 15 câu và Đạt mục tiêu tính theo lượt đúng từ 3 câu.

Phần **Phễu người chơi** tính từ các bảng server đã có (không ghi thêm gì). Với `--since`, phễu chỉ tính các
tài khoản tạo từ ngày đó.

| Mục | Nghĩa |
|---|---|
| Bảng các bước | Số tài khoản đã tạo nhân vật, xong "Trở thành Uiter", có ít nhất một lượt chơi được lưu, chơi từ 3 trò trở lên, hoạt động từ 2 ngày trở lên |
| Thời gian tới lượt chơi đầu | Trung vị số phút từ lúc tạo tài khoản tới lúc lượt đầu tiên được lưu (tính cả thời lượng của lượt đó) |
| Quay lại | Tài khoản có hoạt động vào hôm sau, và trong 7 ngày sau ngày tạo. Chỉ tính tài khoản mà khoảng thời gian đó đã trôi qua hết |
| Theo trò, Theo ngày | Số lượt và số người mỗi trò; tài khoản mới, người hoạt động và số lượt mỗi ngày |
| Người với người | Số trận online, số trận tính Elo, số trận có người bỏ, số cặp bạn bè |

Một ngày được tính là **hoạt động** khi tài khoản lưu một lượt chơi, đấu một trận online hoặc nhận ĐRL trong ngày đó
(quẹt thẻ ở cổng cũng tính). Người chỉ vào phòng đi dạo và chat thì không để lại dấu, nên không được tính. "Xong nhiệm
vụ đầu" đọc từ sổ ĐRL, nên chỉ tính khi người chơi xong nhiệm vụ lúc đang ở trong phòng.

Phần **Đo ẩn danh** (PD-122) đọc các dòng server ghi mỗi khi một lượt vào kết thúc: tới màn đăng nhập, vào trường, từng
bước của nhiệm vụ đầu mất bao lâu và dừng ở đâu, lượt chơi bắt đầu và chơi xong, link mời, thời gian tải, FPS, ping. Không có tên, tài
khoản hay địa chỉ; mã của một người chỉ sống trong một ngày, nên người chơi hai ngày đếm là hai. Người rời đi khi trang còn đang
tải thì không được đếm.

Bảng "Đấu với máy" có một dòng cho mỗi trò và mỗi mức:

| Cột | Nghĩa |
|---|---|
| Tỉ lệ thắng | Số trận người chơi thắng trên tổng số trận ở mức đó |
| Khoảng đề xuất | Dễ 60–85%, Vừa 40–60%, Khó 15–40%. Đây là **đề xuất**, chủ dự án chốt |
| Nhận xét | "chưa đủ dữ liệu" khi dưới 20 người hoặc dưới 60 trận; "máy quá mạnh" / "máy quá yếu" khi ngoài khoảng |

## Người mới và người quay lại (P0 của audit trải nghiệm)

Làm bằng một tài khoản mới, online, trên máy tính rồi lặp lại trên điện thoại.

1. Tạo nhân vật rồi vào trường. Thẻ nhiệm vụ mở tới khi đi được vài bước, rồi thu thành một dòng ghi đúng bước đang làm.
2. Trình giấy báo, theo mũi tên tới Tòa A, nói chuyện với An. An và Huy nói liền một mạch; chọn **Mặc ngay**, rồi chọn một trò.
3. Trận đầu có câu nhắc ngắn dưới chân cầu thủ, làm theo hoặc sau 8 giây thì câu đó mất. Chơi xong: màn kết quả ghi trận mang về gì, nhiệm vụ hoàn thành, và khi
   về lại trường thì thẻ sinh viên lật ra dưới băng "TRỞ THÀNH UITER". Cửa sổ khác trong phòng thấy "… vừa trở thành Uiter".
4. Mở lại trò đó: mức vừa chơi được chọn sẵn, một lần bấm là vào trận.
5. Tắt mạng ngay trước khi hết trận, rồi bật lại: màn kết quả nói chưa lưu được kèm **Thử lại**, và bấm nhiều lần chỉ lưu một lần.
6. Hôm sau (hoặc đổi ngày của server thử) vào lại: có thẻ "Chơi tiếp"; tới gần cổng thì cổng tự mở và bảo vệ chào tên.

## Sau buổi thử

- Mức nào "máy quá mạnh" hoặc "máy quá yếu": chỉnh file tham số của mức đó
  (`game/data/minigames/basketball/ai_{easy,normal,hard}.tres`, `game/data/minigames/head_football/ai_*.tres`,
  `game/data/minigames/badminton/ai_*.tres`), mỗi lần
  một tham số, rồi thử lại với ít nhất 3 người.
- Thử thách ngày: thử thách nào dưới một nửa số người làm được trong 3 lượt thì hạ ngưỡng trong
  `game/data/daily/daily_challenges.tres`.
- Dán bảng của `playtest_report.py` và các ghi chép vào mô tả PR chỉnh số liệu (kết quả không lưu trong docs).

## Số liệu đã có trước playtest (không phải người thật)

Từ audit 24/11, người chơi điều khiển bằng script đơn giản, chỉ để biết nên nhìn vào đâu:

- Bóng rổ đối kháng, mức Vừa: máy ném 10/10, thắng 27–9.
- Bóng đá, mức Vừa (đo lại 22/12): người mới giả lập thắng 13, hòa 7, thua 28 trong 48 trận ([cách đo](HEAD_FOOTBALL.md#chống-bấm-loạn-luật-bc)).
- Ném bóng: 19 quả được tính, 0 quả vào, với các cú vuốt thẳng lên.

Các số này là **giả thuyết**, không dùng để chỉnh độ khó.

## Chơi thử nhảy và chạy nhanh

1. Ra chỗ trống ngoài sân. Bấm **Space** một lần, rồi giữ. Nhân vật nhảy một lần rồi nhảy liên tiếp khi giữ.
   Bóng nằm ở chân, khung nhìn không nảy. Vừa nhảy vừa đi chéo vào tường để kiểm tra vẫn bị chặn.
2. Giữ **Shift** và một hướng đi. Bấm **Space** rồi đổi hướng giữa cú nhảy. Chạy khoảng 4 giây cho cạn sức,
   giữ nguyên để thấy nhân vật đi bộ, thanh cam hồi đầy rồi tự chạy tiếp. Thả **Shift** để đi bộ, chờ thanh ẩn.
3. Bật Cảm ứng trong Cài đặt. Kéo cần gạt, giữ nút bàn tay và chạm **↑** bằng ngón thứ ba. Thử giữ **↑**.
   Chạy ngang cửa rồi thả nút bàn tay, cửa phải vẫn đóng. Quay lại, chạm nhanh để vào. Thử lại trong nhà.
4. Mở menu giữa lúc chạy, thả tay rồi đóng menu. Nhân vật đứng yên. Thử gõ dấu cách trong chat và dùng phím
   nhảy của minigame, sau đó quay lại sân. Nhân vật không tự chạy hay nhảy.
5. Nếu có hai máy cùng phòng, cho một người vừa chạy vừa nhảy. Máy kia thấy người đó chạy theo mặt đất.

## Chơi thử vào minigame từ các phía

1. Đến Tòa A tầng 2. Đứng sát cạnh trên, dưới, trái và phải của bàn bóng bàn. Mỗi lần thấy **Chơi bóng bàn**, bấm **E**
   hoặc chạm nút bàn tay để mở đúng bàn, rồi thoát. Thử lại với bàn bida, lưu ý dải sàn hẹp sát tường.
2. Lùi vài bước cho tới khi lời nhắc biến mất. Bấm **E** để kiểm tra bàn chỉ mở khi đứng gần.
3. Ở tầng 1, thử đứng trước và hai bên piano. Ngoài sân, thử tiếp cận biển bóng rổ, bóng đá và cầu lông từ các phía
   đi được. Trong lớp CLC, thử tới ghế từ lối đi trước và sau.

## Chơi thử cửa Tòa C phía Tòa E

1. Đi sát tường Tòa C ở đoạn sân lát đá giữa Tòa C và Tòa E. Khi thấy **Vào Tòa C**, nhấn **E** hoặc chạm **Vào**.
2. Nhân vật đứng ở tầng 1 giữa cửa và thang B. Đi lên thấy **Lên tầng 2**, đi xuống thấy **Ra ngoài**.
3. Kiểm tra nút Tương tác, Nhảy và Chat (khi ở trong phòng) đã dịch sang trái, để lộ cửa và nhân vật. Đi về phía
   hành lang để kiểm tra các nút trở về góc phải. Thử lại với thanh phím tắt khi tắt điều khiển cảm ứng.
4. Quay về cửa, chạm **Ra** hoặc nhấn **E**. Nhân vật trở lại sân phía Tòa E và có thể đi tiếp.
5. Tìm cột đèn cạnh góc tường chéo gần các ô xanh. Từ phía bãi cỏ, đi sát tường rồi nhảy ở cạnh cột đèn.
   Tường không che đầu hay thân nhân vật. Đi vòng lên sân lát đá, đứng sát mặt kia để kiểm tra tường che đúng
   phần chân. Thử đi thẳng vào tường từ cả hai bên để kiểm tra va chạm.

## Chơi thử lối vào Tòa A và chỗ ngồi

Ở cửa chính Tòa A, đi từ sân lát gạch lên cho đến khi nhân vật chạm mặt tiền. Kiểm tra nhân vật hiện rõ khi đứng
và khi nhảy sát cửa, lời nhắc **Vào tòa A** nằm phía trên. Bấm **E** hoặc chạm lời nhắc để vào sảnh.

1. Từ đường phía nam, đi theo lối chéo lên Tòa A rồi quay lại. Quan sát ở cả hai chiều xem có tán cây nào che
   ghế, biển hay nhân vật. Thử hai đầu của năm ghế trước sảnh và ba ghế dọc lối đi.
2. Nhấn **E** hoặc chạm **Ngồi**. Khi ngồi, lời nhắc biến mất. Dùng phím hoặc cần điều khiển để đứng dậy.
   Thử ghế bành ở Tòa A tầng 1, bàn tự học tầng 2 và bàn ở Tòa B tầng 1. Ghế đàn vẫn dành cho piano.
3. Ở Tòa C, thử ghế sát mép sân trong và bàn ở các tầng. Nhân vật phải đứng dậy phía hành lang, đi tiếp được.
   Vào CLC để kiểm tra ghế lớp vẫn dùng luật của buổi học.
4. Dùng hai tài khoản cùng phòng chọn một chỗ cùng lúc. Một người ngồi, người kia thấy thông báo và có thể
   ngồi bên cạnh. Trò chuyện rồi thử Đi nhanh, đổi tầng và kết nối lại. Chỗ cũ phải trống.
5. Ngồi đúng một vị trí ở hai tầng khác nhau của Tòa C (tầng 2 và 3). Cả hai đều ngồi được. Khi gặp lại trên
   cùng tầng, kiểm tra tư thế, tên và thời gian hiện bong bóng trò chuyện.

## Chơi thử đi giữa các tòa nhà

1. Đi sát mặt trước Tòa A từ đầu này sang đầu kia, đứng ngay cửa chính. Không chỗ nào tường che nhân vật hay mở ô cắt.
   Vòng ra sau tòa thì ô cắt hiện quanh nhân vật.
2. Đi thẳng qua các bãi cỏ. Chỉ gốc cây và đồ vật cản lại; đi tới mép bản đồ thì dừng.
3. Giữ phím đi (WASD hoặc mũi tên) rồi bấm **E** ở cửa Tòa A, Tòa C và thang bộ. Lần nào cũng có màn chuyển cảnh đóng rồi
   mở từng nấc, và nhân vật đi tiếp ngay khi màn mở, không phải bấm lại.
4. Ra cửa sau Tòa C: nhân vật đứng khuất sau tòa thì ô cắt có sẵn, không nháy.

## Chơi thử sân khấu Tòa B

Vào campus, mở bản đồ bằng **M** để tìm Tòa B. Theo lối lát đá dọc hông đông tòa nhà để vào thẳng vòng đi bộ
quanh sân khấu. Khi đi vào vùng bị khối Tòa B che, mái nhà chỉ mở một ô sáng viền dither nhỏ quanh nhân vật giống các tòa nhà khác.

- Từ lối vào, đi qua hàng ghế tới vòng lát xám quanh sân khấu. Lên xuống sân khấu qua bậc cong phía nam, cạnh đầu hàng cây.
- Từ vòng đi bộ, thử lên dải bậc cong ở giữa. Nhìn các đường bậc chạy liền từ đầu này sang đầu kia. Từ chiếu nghỉ tầng 1, đi dọc phía tây tới sảnh.
- Đến gần một ghế đá ở hàng bán nguyệt, bấm **E** để ngồi, rồi bấm phím di chuyển để đứng dậy.

## Chơi thử nội thất Tòa B (Tầng G và Tầng 1)

So với ảnh trong `game/references/uit_toa_b_g_video_v01/` (ảnh tĩnh từ hai video đi bộ của chủ dự án) và danh sách
trong [CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md) (mục Tòa B interior floors).

- Từ cổng A đi lên cửa kính lồi phía đường của Tòa B (cạnh đèn đường và bảng thông báo): khi bước tới sẽ thấy nút **[E] Vào Tòa B**.
- Bấm phím **E** hoặc **click trực tiếp vào nút `[E] Vào Tòa B`**: màn chập chuyển cảnh chạy và đưa nhân vật đứng ở đầu **dốc đá phía đông** của **Tầng G**, giữa hai bồn cây, trước sảnh Thang máy 1.
- Đi thẳng lên qua **khu để ô tô** (nền bê tông xám, vạch vàng, cột xanh ngọc): không đi xuyên được xe, cột, bàn bảo vệ; xe phải vừa tỉ lệ với nhân vật.
- Lên tới **lối đi sơn vàng** chạy dọc tường xanh nhạt: đi hết từ đầu đông sang đầu tây. Tường phải gãy nhẹ thành 5 mặt, lồi về phía người xem ở giữa, và nhân vật không kẹt ở chỗ gãy. So thứ tự: vách cửa sổ, thang bộ 1, tủ chữa cháy, sảnh thang máy 1 (2 thang inox, màn hình), cửa kính, WC nam, cây nước, thang bộ 2, sảnh thang máy 2, biển cấm xe máy, thùng rác cá heo, WC nữ, rồi phần chưa quay video (thang bộ 3, sảnh thang máy 3, WC nữ 2, thang bộ 4).
- Nói chuyện với **Bảo vệ Tòa B** ở bàn gỗ cạnh cột (đối diện WC nam) hoặc bấm **E** tại tủ chữa cháy, WC, màn hình camera để xem thoại mô tả.
- Bấm **E** tại một **thang máy** hoặc **thang bộ**: không có hộp thoại hỏi lại, màn chuyển cảnh chạy ngay sang **Tầng 1**.
- Lên bằng thang bộ 4, nhìn lên dãy cửa kính. Đi từ phải sang trái theo video `tang 1 toa b.mp4`, từ B1.02
  đến B1.22 rồi quay lại. So ba khoảng nắng, biển phòng, bàn trực, bàn tự học, máy nước và cửa sổ hai đầu.
  Thử ép sát tường và bàn, đi chéo qua chỗ gãy. Không được xuyên vật cản, kẹt hoặc khuất người.
- Đến bảng cạnh B1.16, bấm **E** xem sơ đồ. Thử lần lượt bốn thang bộ và ba sảnh thang máy. Khi lên,
  nhân vật đứng quay về cửa lớp, thang bên trái tầng G nằm bên phải tầng 1. Đi xuống bằng đúng thang vừa lên
  phải về đúng chỗ cũ ở tầng G. Thử lên thang 1 rồi chạm xuống thang 3, kiểm tra số thang khi quay lại gần chân thang ở G.
- Hai dãy bậc có dây chắn không đi qua được. Đi xuống bậc giữa đối diện bàn gỗ, bấm **O** hoặc chạm
  **[O] Ra sân khấu mini** để ra sân trong cạnh sân khấu.
- Từ **Tầng G** (quay xuống qua thang/thang máy đối ứng) kiểm tra **2 lối ra**: mép nam chỉ đi qua được ở hai dốc đá, phần còn lại bị bồn cây chặn. Xuống **dốc phía tây** (trước sảnh Thang máy 3) để ra vỉa hè mặt tây Tòa B ngay ngã ba đường nhựa, rồi bấm **E** hoặc click **`[E] Vào Tòa B`** ngay tại đó để vào lại đúng dốc phía tây; xuống **dốc phía đông** để quay lại cửa kính mặt đường.
- Chơi online 2 người cùng bản mới. Gặp nhau ở G rồi lên tầng 1 từ hai thang khác nhau. Kiểm tra vị trí và chat, sau đó một người về G phải biến mất khỏi tầng 1.

## Chơi thử nội thất Tòa A

- Tài khoản mới, bấm E ở bảo vệ rồi đọc hết thoại: cánh cổng trượt mở, máy quay lướt lên Sân cờ, tên trường hiện và nhạc
  vào cùng lúc, máy quay về nhân vật, thẻ nhiệm vụ "Vào tòa A nhận thẻ sinh viên" hiện. Máy quay không được rung hay nhòe pixel.
  Làm lại với tài khoản mới khác và bấm phím, chuột hoặc chạm giữa chừng: về ngay nhân vật, đi được liền, cú bấm không
  làm gì khác. Vào lại bằng tài khoản cũ: qua cổng chỉ thấy cánh cổng mở nhanh. Bật **Giảm chuyển động** trước khi qua
  cổng lần đầu: máy quay đứng yên, tên trường hiện 3 giây. Hai người cùng phòng: người kia vẫn chơi bình thường. Ngắt mạng
  giữa cảnh: thẻ mất kết nối hiện ra, nối lại thì đi được và máy quay ở nhân vật.
- Sau khi qua bảo vệ, đi lệch sang hai bên quảng trường và bậc thềm. Mũi tên phải dẫn tiếp tới cửa,
  rồi chuyển sang An khi vào sảnh. Đứng sát cửa từ phía trước, kiểm tra Tòa A vẫn rõ khi chân còn trên sân.

So với ảnh trong `game/references/uit_toa_a_video_v01/` (ảnh tĩnh từ hai video đi bộ của chủ dự án) và bảng trong
[CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md), mục Tòa A floor 1.

- Từ quảng trường đi vào cửa Tòa A (**Vào tòa A**): nhân vật đứng trên bậc đá xám nẹp vàng đen, nhìn lên sảnh piano.
  Thanh % khám phá tính "Tòa A" ngay lúc vào.
- Rẽ phải: hiên có cột xanh, rồi hành lang có phòng **A.113**, **A.111** (cửa xếp gỗ), **thang 1** có tủ chữa cháy,
  rồi **A.109**. Bấm **E** ở biển phòng và tủ chữa cháy để đọc thoại; thang 1 và thang 3 lên thẳng tầng 2, thang 2
  chỉ đường tới thang 1 gần A.111 và thang 3 gần phòng 123.
- Đi lên hành lang khoa học (tường gỗ, poster), sang hành lang sau (chữ UIT, WC, khung lục giác, thang 2), qua sảnh vườn,
  xuống lối cạnh tủ thư tới cây đàn ở góc hộp gỗ A118/A116.
- Đi về phía tây: hành lang tây có phòng 123 và thang 3, sảnh kính màu có bàn dài, góc WC, sảnh chính có quầy lễ tân.
  An và Huy đứng cạnh quầy; làm tiếp nhiệm vụ đầu (thẻ, áo polo, rồi tới cây đàn) nếu tài khoản còn nhiệm vụ.
- Tài khoản mới, tới cây đàn là xong nhiệm vụ: 5 giây đầu ở cây đàn không có hộp thoại nào, bấm **E** mở piano được
  ngay. Đóng piano: không có lời mời nào hiện thêm; ra campus thì mũi tên chỉ chỗ chơi gần nhất chưa ghé. Thẻ
  "Hoàn thành" và thẻ "Thử thách hôm nay" vẫn hiện.
- Tài khoản mới, bấm giờ từ lúc vào game: An và Huy mỗi người nói hai câu; đóng hộp Nhận vật phẩm thì Huy rủ
  **Chơi bida**, **Chơi bóng bàn** hoặc **Để sau**. Chọn **Chơi bida**: tới ngay bàn bida số 1 ở tầng 2 và mở menu bida
  (ván đầu bắt đầu trong khoảng 2 phút từ lúc vào game). Làm lại với tài khoản khác và chọn **Chơi bóng bàn**: tới bàn
  bóng bàn số 1, đấu với máy. Chọn **Để sau**: Huy chỉ sang cây đàn, nhiệm vụ đi tiếp như cũ.
- Tài khoản mới, qua cổng nhưng chưa nhận thẻ: thử vào Tòa B, lên tầng 2 Tòa A, bấm một minigame trên campus và Đi
  nhanh. Không đi được, thẻ nhắc "Nhận thẻ sinh viên tại quầy lễ tân Tòa A để mở khu này" hiện dưới thẻ nhiệm vụ, vẫn đi
  lại được, mũi tên vẫn chỉ quầy; **Đóng** tắt thẻ. Nhận thẻ từ An xong thì các chỗ đó mở ngay.
- **Đi nhanh** (Esc → Bản đồ, cột bên phải): bấm Bida, Bóng bàn, Piano, Lớp học thì tới ngay chỗ đó. Bóng rổ, Bóng đá, Cầu lông
  ghi "Đi bộ tới để mở" cho tới khi đi bộ tới biển của sân một lần, sau đó bấm là đứng ngay cạnh sân, kể cả khi đang ở ngoài sân trường. Online với
  tài khoản mới, mục Đi nhanh chưa hiện khi mới qua cổng và lúc nhận thẻ; nhận áo polo xong mới hiện. Đi nhanh tới
  Piano khi nhiệm vụ đang ở bước cây đàn: nhiệm vụ xong ngay, không bị quay lại bước cây đàn. Online, đứng ở
  tầng 2 thì hàng Bida và Bóng bàn ghi "Đang ở đây" và bấm không đi; người khác cùng phòng thấy mình đổi tầng hoặc hiện ra ở sân, không
  thấy trượt dài trên bản đồ.
- Thử va chạm: không đi xuyên tường, quầy, bàn, cột, đàn; ghế đàn đi qua được. Không có chỗ bị kẹt.
- Ra bằng **cửa sảnh chính** (mép dưới, dưới quầy lễ tân): ra campus ở sân lát đá phía sau Tòa A. Bấm **Vào tòa A**
  ở đó để vào lại sảnh chính. Ra bằng **bậc đá** để về quảng trường.
- Hai người cùng phòng: một người vào bằng cửa sau, người kia thấy đúng chỗ ở sảnh chính (cần server mới).

## Chơi thử Tòa A tầng 2

So với ảnh trong `game/references/uit_toa_a_f2_video_v01/` (ảnh tĩnh từ video đi bộ tầng 2 của chủ dự án) và bảng trong
[CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md), mục Tòa A floor 2.

- Ở tầng 1, tới **thang 3** (hành lang tây) hoặc **thang 1** (hành lang đông), bấm **E**: không có hộp thoại hỏi lại,
  màn chuyển cảnh chạy ngay và nhân vật đứng ở đầu đúng
  cầu thang đó trên tầng 2. Thang 2 vẫn chỉ đường tới thang 1 gần A.111 và thang 3 gần phòng 123.
- Từ thang 3: nhìn thấy vách kính màu, cửa WC (bấm **E** đọc biển), ban công có lan can đen và chậu cây ở mép dưới.
- Sảnh trò chơi: 4 bàn bida dọc cửa sổ, 3 bàn bi lắc và xe đạp tập trước tường panel cam xanh. Bấm **E** ở bàn bida:
  mở minigame bida (mục Chơi thử bida); ở bàn bi lắc: báo minigame đang làm. Không đi xuyên bàn.
- Thang đỏ lên gác lửng: không leo được, bấm **E** ở chân thang báo gác lửng chưa mở. Đi vào dưới gác lửng: tấm gác mờ đi
  để thấy nhân vật, đi ra thì hiện lại.
- Đi tiếp sang sảnh học tập phía nam, tới thang 1 (tủ chữa cháy, bấm **E**), rồi vòng lên sảnh học tập phía đông, sảnh
  cột, đoạn tối có văn phòng vách kính, sảnh sáng có hàng ghế, khu bóng bàn (bấm **E** ở bàn: mở minigame bóng bàn, mục Chơi thử bóng bàn), hành lang tây, về sảnh trò
  chơi. Không có chỗ bị kẹt; thang lên tầng 3 cạnh thang 1 và thang 3 báo chưa mở.
- Xuống bằng thang 3 hoặc thang 1 (bấm E là xuống, không hỏi lại), về đúng chân thang ở tầng 1.
- Hai người cùng phòng (cần server mới): người ở tầng 1 và người ở tầng 2 không thấy nhau; hai người cùng ở tầng 2 thấy
  nhau.
- Trên điện thoại: đi vài vòng tầng 2, để ý FPS (thêm một ảnh nền lớn 1600×704).

## Chơi thử NPC nhớ bạn

- Vào phòng, nói chuyện với **Bình** trước căng tin 5 lần liên tiếp: ít nhất 4 câu khác nhau, câu nào cũng đúng với bạn
  lúc đó (năm học, buổi trong ngày). Lần đầu Bình tự giới thiệu là sinh viên năm hai và có hai câu để hỏi lại.
- Thắng hoặc thua một trận với máy rồi quay lại gặp Bình: Bình nhắc đúng môn và đúng kết quả. Hôm sau câu đó nói "hôm qua".
- Làm tương tự với **bảo vệ Tòa B** và **Thầy Đông**. Đăng xuất rồi vào bằng tài khoản khác trên cùng máy: không NPC nào
  nhắc trận của tài khoản trước.
- Tắt server, chọn Xem thử trường: không câu nào nhắc năm học hay Giáng sinh.

## Nghe thử ba minigame

Thử trên Chrome máy tính với tai nghe và trên loa điện thoại. Đặt Hiệu ứng ở 80%, chơi liên tục 10 phút.
Ghi lại lúc phải đổi âm lượng, tiếng chói hoặc tiếng bị che.

- Bida ở Tòa A tầng 2. So sánh cú nhẹ, cú phá mạnh và bi từ từ rơi vào lỗ. Bi vào chỉ phát tiếng rơi.
  Nếu phạm lỗi làm thua ngay thì chỉ nghe tiếng kết quả.
- Bóng bàn ở cùng tầng. Nghe rõ vợt và bàn khi đánh nhanh, sau khi ghi điểm mới có một nốt nhỏ.
- Lớp học CLC ở Tòa C. Thử phím số rồi chạm ô. Mỗi lần chọn chỉ nghe một tiếng gõ. Phân biệt đúng và sai
  khi không nhìn màn hình. Nghe nhạc campus tắt khi lên ghế và trở lại ở sảnh chờ, nhạc nền đổi ở câu 6, 11, 15 và
  cao dần từng câu, tiếng chốt, 50:50, nền chờ khi Hỏi lớp, qua mốc an toàn, kết lượt và vỗ tay; không có hai
  đoạn nhạc ngắn chồng nhau.
- Khi thắng, thử bấm bỏ qua. Nhạc thắng phải dừng và nhạc nền trở lại ngay. Thử đổi thanh Nhạc nền khi
  đang thắng, kiểm tra mức vừa chọn được giữ lại. Kéo Hiệu ứng về 0 và kiểm tra các tiếng trên đều tắt.
- Cho ba người nghe hai bản theo thứ tự xen kẽ. Ghi riêng bản được chọn, độ dễ chịu, cảm giác chân thực
  và khả năng phân biệt sự kiện. Mục tiêu ít nhất hai người chọn bản mới.

## Kiểm tra nút tạm dừng trên điện thoại

Bật cảm ứng và mở lần lượt bóng đá đối kháng, Sân 5, bóng rổ đối kháng, ném bóng, cầu lông, bóng bàn,
bi-a và piano. Kiểm tra nút **II** ở góc trên bên phải. Trên máy có tai thỏ, thử cả hai chiều ngang.
Nút phải nằm trong vùng chạm được, không che điểm, tên người chơi hay các nút điều khiển khác.
Chạm để mở bảng tạm dừng rồi tiếp tục chơi. Nếu có sơ đồ điều khiển, so vị trí **II** với trong trận.

## Chơi thử Sân 5 đấu máy

1. Tới sân bóng đá, nhấn E hoặc chạm nút tương tác. Kiểm tra có hai thẻ **Chơi đối kháng** và **Chơi sân 5**.
   Chạm hình hai cầu thủ, chọn Khó, nhấn Esc. Chọn **Chơi sân 5**, chọn Vừa rồi **Quay lại**.
   Mở lại từng thẻ và kiểm tra mức đã chọn. Từ màn hai thẻ, nhấn Esc để về campus.
   Hai nút đấu máy phải nằm cạnh nhau. Khi ngoại tuyến, **1 người đấu máy** vẫn sáng,
   **2 người đấu máy** và **Đấu tại chỗ · 2v2** bị khóa. Mở **Tạo phòng, mã, link** và kiểm tra
   nút tạo phòng và vào phòng đều bị khóa rồi quay lại.
   Mở **Cách chơi** trên web với bàn phím rồi thử với cảm ứng. So bảng phím và sơ đồ với các nút trong trận.
2. Trong **Chơi sân 5**, thử lần lượt Dễ, Vừa, Khó. Vào trận một người, kiểm tra tên mức ở bảng tỉ số.
   Thả phím hướng và nhấn J để chuyền. Khi đồng đội nhận bóng, tam giác vàng phải chuyển sang người nhận.
   Dùng K để sút. Nhấn Esc, mở **Cách chơi** rồi quay lại, đồng hồ phải dừng. Mở và đóng **Cài đặt**,
   chọn **Tiếp tục** và kiểm tra đồng hồ chạy lại. Mở bảng lần nữa, chọn **Rời trận** và kiểm tra mức vừa chọn.
3. Dùng hai tài khoản trên hai máy cùng phiên bản với máy chủ. Cả hai vào cùng phòng, đến sân.
   A chọn Khó rồi **2 người đấu máy**. B chọn Dễ rồi **2 người đấu máy**. Cả hai phải thấy
   tên mình ở Đỏ, đội Trắng do máy điều khiển và tiêu đề ghi máy Khó.
4. A chọn **Sẵn sàng**, kiểm tra trận vẫn chờ B. B chọn **Sẵn sàng**. A chuyền cho B, B dùng nút
   cảm ứng chuyền lại. A và B so đồng hồ, tỉ số và kết quả. Kiểm tra kết quả không vào lịch sử 1v1.
5. Lặp lại với A chọn Dễ và Vừa. Quan sát tốc độ áp sát, vị trí sút của đội Trắng và thử mở lại
   2v2 khi hết trận. Trên điện thoại, kiểm tra cả hai màn chọn trận đều chạm được và chữ nằm gọn.

## Học chơi và tạo phòng Sân 5

1. Chọn Khó rồi **Học chơi**. Dẫn bóng bằng WASD, thả hướng và nhấn J, đợi đồng đội nhận bóng.
   Nhấn L khi đối phương cầm bóng, nhấn K để ghi bàn. Thử bấm K sớm, bài tập phải chờ đúng thao tác.
2. Chọn **Tập lại** trên điện thoại. Dùng cần gạt rồi chạm **Chuyền**, **Đổi**, **Sút** theo từng bước.
   Thử mở hướng dẫn từ bảng tạm dừng rồi tiếp tục. Hoàn thành và chọn **Đấu máy · Khó** để vào trận mới.
3. A, B, C, D dùng bốn tài khoản trong ít nhất hai phòng campus. A tới sân, chọn **Tạo phòng, mã, link**
   rồi **Tạo phòng**. Kiểm tra mã 6 ký tự, đồng hồ, danh sách bạn và nút **Làm mới**. Đổi mã, thử mã cũ.
4. A chọn **Chơi với máy trong lúc chờ**. B nhập mã mới, C dán link trận trên điện thoại, D mở link
   từ trình duyệt. A phải trở lại phòng chờ. Kiểm tra hai đội và số người 4/4. D rời rồi vào lại.
5. D bấm **Chờ mình chút**, kiểm tra A chưa thể bắt đầu. D bấm **Sẵn sàng**, A bấm **Bắt đầu**.
   Kiểm tra bốn máy cùng vào sân và sau trận mọi người vẫn ở phòng campus ban đầu.

## Chơi thử Sân 5 giao hữu 2v2

Dùng bốn tài khoản có thẻ sinh viên, ít nhất một máy tính và một điện thoại. Cả máy chủ và các máy chơi
đều cần bản có [Sân 5](HEAD_FOOTBALL.md#sân-5-giao-hữu-2v2).

1. Cùng vào một phòng, đến sân bóng đá. A, B, C, D lần lượt chọn **Chơi sân 5** rồi **Đấu tại chỗ · 2v2**.
   A và B thấy mình ở đội Đỏ, C và D ở đội Trắng. Ba người sẵn sàng vẫn phải chờ người thứ tư.
2. D quay lại rồi vào lại. Cả bốn kiểm tra đội, bấm **Sẵn sàng**. Kiểm tra có mười cầu thủ,
   hai thủ môn khác màu áo, đủ tên trong phòng chờ và mỗi người thấy một tam giác vàng riêng.
   Khi giao bóng và khi lùi về, Trung Kiên nhìn sang phải, Lê Giang Patrik nhìn sang trái.
3. A thả phím hướng và nhấn J. B chạy xuống nhận bóng rồi chạm Chuyền để trả lại.
   A hướng về hậu vệ rồi chuyền, kiểm tra A chuyển sang hậu vệ, B vẫn giữ cầu thủ cũ.
4. C đổi người, áp sát và cướp bóng. Lần lượt sút thẳng vào từng thủ môn rồi chạy theo, nhấn J liên tục.
   Kiểm tra thủ môn đưa tay bắt, ôm bóng trước ngực và đứng vững. Trên điện thoại, nút cướp hiện **Chờ**.
   Thủ môn tự ném bóng lên sau một nhịp. Thử chạy ra cánh nhận bóng và kiểm tra các nút hoạt động lại.
   Sút chéo góc qua thủ môn, so tỉ số ở bốn máy và kiểm tra đội thủng lưới được giao bóng.
5. D mở bảng tạm dừng rồi vào **Cách chơi**. Đồng hồ vẫn chạy. Ngắt mạng D vài giây, kiểm tra đồng hồ đứng lại,
   nối lại đúng tài khoản và kiểm tra đội, tỉ số và thời gian. Đá hết trận và so kết quả cả bốn máy.
6. Về sân và mở trận mới. A chủ động rời trận, ba máy kia phải thấy lý do kết thúc.
   Kiểm tra có thể mở **Đấu tại chỗ** 1v1 ngay sau đó.

## Chơi thử giao hữu và xếp hạng của năm môn

Dùng hai tài khoản đã có thẻ sinh viên, một máy tính và một điện thoại cùng máy chủ giao thức 33.
Thử từng môn với hai người ở khác phòng campus, sau đó quay về cùng phòng.

1. Đến sân hoặc bàn. Bóng bàn chọn **Bạn bè 1v1**. Bida và cầu lông chọn **Mã, link, xếp hạng**.
   Bóng đá chọn **Chơi đối kháng** rồi **Mã, link, xếp hạng**.
   Bóng rổ chọn **Đối kháng → Chơi với bạn bè**.
2. Chọn **Tạo phòng**. Thử lần lượt nhập mã từ Bạn bè, mở liên kết khi chưa đăng nhập và nhận thẻ mời.
   Kiểm tra tên môn, tên chủ trận và dòng **Không Elo**. Đổi mã và thử lại mã cũ. Không đổi phòng hoặc vị trí.
3. Khách vào là đã sẵn sàng, chủ phòng bấm **Bắt đầu**. Thử **Chờ mình chút** ở máy khách: chủ phòng phải chờ. So sánh điểm, lượt chơi và kết quả lưu. Cùng chọn
   **Đấu lại** trong 60 giây. Kiểm tra đổi người phá bida và đổi người giao bóng bàn. Giao hữu không đổi Elo.
4. Ngắt mạng ở một máy rồi nối lại đúng tài khoản trong 45 giây với bida, 30 giây với môn khác. Phải nhận lại
   đúng ghế. Bóng rổ có máy chơi thay, bida cho bi lăn hết cú, bóng bàn chơi nốt quả đang đánh rồi dừng chờ, cầu lông và bóng đá dừng chờ.
5. Vào cùng phòng và cùng sân hoặc bàn. Cả hai chọn **Xếp hạng**, riêng bóng rổ chọn **Đấu tại sân**.
   Hai tài khoản mới có 1.200 Elo sẽ thành 1.216 và 1.184 sau trận có thắng thua. Kiểm tra hạng ở **BXH Elo** và xác nhận
   các môn khác giữ nguyên điểm. Đấu lại để kiểm tra mức thay đổi giảm. Thử thêm một trận có người rời sớm.
6. Riêng [bóng đá](HEAD_FOOTBALL.md), thử cả **Đấu tại chỗ**. Kiểm tra phòng chờ hiện hai ghế, **Bắt đầu** bị khóa
   cho tới khi cả hai **Sẵn sàng**. Thử chơi với máy rồi quay lại khi còn ghế trống. Trong trận, kiểm tra **BẠN** ở đúng
   hai phía, dùng Siêu sút trên
   điện thoại rồi nối lại. Đồng hồ phải đợi 2 giây, lượt Siêu sút đã dùng vẫn hết. Thử một trận xếp hạng hòa
   giữa hai tài khoản bằng điểm. Cả hai phải thấy **Hòa!** và giữ nguyên Elo.
7. Trên điện thoại, kiểm tra nhập mã, chép liên kết, cuộn danh sách bạn, nút Quay lại, bảng điểm và vùng khuyết.
   Ghi rõ môn, thiết bị, mạng và thao tác nếu hai máy thấy kết quả khác nhau hoặc nút bị che.

## Chơi thử bóng bàn

Lên Tòa A tầng 2, tới khu bóng bàn ở góc tây bắc, bấm **E** hoặc chạm nút tương tác ở một bàn → Đấu máy 1v1 →
chọn mức → Đã hiểu, vào trận.

- Vợt đi theo chuột (trên điện thoại: nằm phía trên ngón tay), không có nút bấm. Giao bóng bằng cách quẹt vợt qua quả
  bóng đang chờ.
- Vung thẳng lên: bóng đi thẳng dọc bàn, kể cả khi vợt ở sát biên. Vung từ phải sang trái: bóng sang trái; từ trái
  sang phải: sang phải. Vung nhanh thì bóng mạnh và thấp; giữ vợt yên thì chặn bóng.
- Đưa vợt sát lưới và vẩy trước khi bóng nảy: bóng đi qua vợt, không tính là đánh. Đợi bóng nảy rồi mới đánh trúng.
- Bóng rơi trúng mép bàn thì dội ra ngoài và tính là một lần nảy. Bóng hỏng rơi ra sàn hoặc dội tường, không xuyên bàn,
  không dừng giữa không trung.
- Trong loạt đánh chỉ nghe tiếng vợt chạm bóng và tiếng bóng nảy bàn. Tấm điểm nhỏ ở trên có mặt hai bên, tỉ số và
  chấm vàng cạnh bên đang giao; không có dòng hướng dẫn nào dưới tấm điểm.
- Esc hoặc nút Dừng: tạm dừng; Rời trận về lại tầng 2, không tính kết quả.
  - Trên điện thoại, chạm mép dưới nút II ở góc phải, mở Cách chơi rồi quay lại bảng tạm dừng. Mở Cài đặt, đổi
    chế độ Cảm ứng và đóng trang. Tiếp tục trận, kéo vợt rồi chuyển ứng dụng hoặc tab và quay lại. Chạm Tiếp tục và
    kéo vợt bằng một lượt chạm mới.
- Hết trận (11 điểm, hơn 2): màn kết quả có điểm và bốn dòng thống kê. Ngoại tuyến ghi "kết quả không lưu"; online ghi
  trận mang về gì (thử thách, ĐRL) sau khi server trả lời. Đấu lại mở trận mới cùng mức; Rời bàn về lại tầng 2.
- Màn kết quả đấu máy của năm môn (bóng rổ, bóng đá, cầu lông, bida, bóng bàn): dưới bảng có một câu khen đúng với số
  trong bảng; thua thì thêm một gợi ý. Thắng ở Dễ thì nút giữa là "Lên mức Vừa", thua ở Vừa là "Thử mức Dễ"; bấm một
  lần là vào trận. Thua ở Dễ thì nút giữa là bài tập của môn đó.
- Tập 5 quả (bóng bàn): máy mới thì dòng dưới màn vào trận nhắc tới bài này. Làm theo từng câu bằng chuột rồi bằng ngón tay;
  quả đánh khác cách được giao lại một lần. Enter bỏ qua. 3 cú mẫu (bida): vào Luyện tập lần đầu là có, cú thứ ba kéo mạnh thì bi
  cái rơi theo.
- Ba sao: màn vào trận ghi ba điều kiện của mức đang chọn, sao đã có thì có dấu tick. Thắng thì màn kết quả ghi còn thiếu
  sao nào. Sổ tay ghi số sao từng môn. Đăng nhập cùng tài khoản ở máy khác: số sao giống hệt.

### Bóng bàn với bạn bè

Trước khi thử mã, cho hai người cùng phòng campus đến đúng bàn và chọn **Đấu tại chỗ**. Người vào trước thấy một
ghế trống và nút **Bắt đầu** bị khóa. Khi cả hai bấm **Sẵn sàng**, chủ trận có thể bắt đầu trận giao hữu.

1. Đăng nhập hai tài khoản trên hai cửa sổ cùng phiên bản. Thử một lượt cùng phòng, một lượt khác phòng campus.
   Ghi nhớ vị trí mỗi bên. Tài khoản A bấm **E → Mã, link, xếp hạng → Tạo phòng → Chép mã** ở bàn.
2. B chọn **Menu → Bạn bè → Nhập mã trận**. Thử một mã sai, mã cũ sau khi A đổi mã, rồi mã đúng.
   Thử thêm một lần nhập từ bàn. Chỉ một khách vào được. A bấm **Mời ra**, kiểm tra mã cũ hết hiệu lực.
3. Khi hai tài khoản là bạn, A bấm **Mời** cạnh tên B. B để thẻ thu lại sau 15 giây rồi mở Bạn bè để đồng ý trong
   2 phút. Thử lại bằng cách bấm thẳng trên thẻ. Kiểm tra mã hết hiệu lực sau 10 phút nếu chưa bắt đầu.
   - A tạo phòng rồi sang tab khác hơn một phút. B vào bằng link: tên tab của A phải gọi "● … đang chờ bạn", màn của B ghi A đang
     vắng và có **Chơi với máy trong lúc chờ**. A quay lại thì ván với máy của B kết thúc và cả hai còn nguyên ghế.
   - A thử **Hủy mời**. Thẻ và hàng chờ bên B phải biến mất. Mời lại, B bấm **Bỏ qua**, A thấy thông báo
     từ chối. Cho B chơi bida rồi bấm **Làm mới** trên máy A. B hiện **Đang bận** và không thể bấm mời.
   - Trên hai thiết bị thật, A bấm **Chép link** rồi gửi cho B. Mở link ở trình duyệt
     chưa đăng nhập. Đăng nhập và vào phòng campus khác A. B phải vào thẳng ghế
     trống. Thử lại với link cũ sau khi A đổi mã: B ở màn nhập mã, có lý do và mã đã điền sẵn.
4. A bấm **Bắt đầu**. Kiểm tra 3 giây đếm ngược, vợt của mình ở gần, quẹt phải
   thì bóng sang phải ở cả hai máy. Đối chiếu tỉ số, lượt giao và mỗi lần nghe tiếng bóng. Mở Esc khi tới lượt
   giao, đồng hồ vẫn chạy. Chờ 15 giây để mất điểm và bỏ tiếp lần giao của mình để thử xử thua.
5. Cùng bấm **Đấu lại**, kiểm tra đổi người giao. Ngắt kết nối B giữa một loạt rồi nối lại đúng tài khoản
   trước 30 giây. Quả bóng đang bay vẫn chơi nốt và tính điểm, tới lần giao kế tiếp trận đứng yên cho tới khi đếm ngược xong; màn của A
   không mở lại từ đầu. Thử quá hạn, rớt mạng nhiều lần tới quá 60 giây và rời chủ động ở trận khác.
   Xem thống kê, xác nhận lưu, ĐRL và vị trí hai bên sau khi rời bàn. Xem [luật](PINGPONG.md).
6. Lặp lại bằng chuột trên máy tính và cảm ứng trên điện thoại, một máy dùng Wi-Fi và một máy dùng mạng di động.
   Ghi lại độ trễ hiển thị mỗi bên khi giao, khi đỡ bóng nhanh và lúc đổi mạng. Kiểm tra cảnh báo mạng, bóng
   có giật sau cú đánh không và âm thanh có lặp khi nối lại không.

## Chơi thử bida

Luật và điều khiển: [POOL.md](POOL.md). Chưa ai chơi bằng tay; ghi lại mọi chỗ thấy lạ.

**Luyện tập (không cần server).** Bấm **E** ở bàn → thẻ Luyện tập → Chọn: vào thẳng bàn, một mình. Đánh vài cú: không
đổi lượt, không báo lỗi; đánh bi cái vào lỗ thì được kéo bi trắng đặt lại ở bất kỳ đâu; bấm **Xếp lại bàn** khi bi đã
dừng thì 15 bi về tam giác; lúc bi đang lăn nút tắt và dòng dưới bàn ghi "Chờ bi dừng để xếp lại". Dừng → Rời bàn về lại tầng 2, không có màn kết quả.

**Đấu máy (không cần server).** Lên Tòa A tầng 2, tới một bàn bida, bấm **E** → Đấu máy 1v1 → chọn mức → Đã hiểu, vào trận.

- Chỉ dùng chuột (hoặc ngón tay): đặt bi cái sau vạch đầu bàn (kéo bi trắng), ngắm (bấm hoặc kéo trên bàn, lăn chuột
  để ngắm tinh), kéo thanh lực bên trái xuống rồi thả. Bấm thử A, D, W, S, J, K, L, Space: không có gì xảy ra. Cú phá mạnh: bi tản ra, không bi nào chồng lên
  nhau hay lọt ra ngoài băng, màn rung nhẹ, nghe tiếng gậy, tiếng bi và tiếng băng.
- Trong Chrome máy tính, giữ cố định âm lượng hệ thống rồi so cùng kiểu cú đánh giữa bản cũ và mới với **Hiệu ứng**
  ở 30%, 80%, 100%. Thử lần lượt loa laptop và tai nghe, cả luyện tập, đấu máy và online. Đánh chạm rất nhẹ, lực vừa,
  sát băng nhiều lần, rơi lỗ và phá hết lực. Chú ý tiếng bi cái đầu tiên và tiếng rơi lỗ giữa nhiều tiếng chạm.
- Khi nghe, cú phá mạnh có tiếng nổ của chùm bi rồi nhiều tiếng bi nối nhau, không phải một tiếng tách;
  đánh nhẹ thì tiếng nhỏ và trầm hơn đánh mạnh; cùng một kiểu va chạm nghe không y hệt nhau; bi chạm ở đầu trái bàn
  nghe lệch trái, đầu phải lệch phải; bi đang lăn có tiếng rì trầm, nhỏ, đều (không nấc, không rè), tắt khi bi dừng;
  bi rơi lỗ luôn nghe rõ kể cả giữa cú phá; khi bi đứng yên bàn im hẳn, không ù, không xì; cú phá hết lực không vỡ
  tiếng, không lụp bụp; bi chạm bi và bi chạm băng ở lực vừa trở lên lần nào cũng kêu, cùng lực thì to gần như nhau.
  Kéo thanh Hiệu ứng trong Cài đặt thì mọi tiếng trên đổi theo. Nghe trên bản Web (Chrome máy tính), không chỉ trong
  Godot: hai bên phát âm theo hai cách khác nhau.
- Xoáy: kéo chấm đỏ trên bi trắng ở góc phải. Đánh dưới tâm vào một bi thẳng hàng: bi cái lùi lại; trên tâm: đi tiếp;
  giữa: dừng. Xoáy ngang: bi cái bật khỏi băng lệch về phía xoáy.
- Đường ngắm: vòng bi ma ở chỗ chạm, vạch hướng bi mục tiêu và vạch hướng bi cái; ngắm vào bi của đối thủ (sau khi đã
  chia nhóm) thì hiện dấu cấm.
- Luật: bi đầu tiên vào lỗ sau cú phá quyết định trơn hay sọc (chữ lớn trên bàn); đánh trượt hết mọi bi là lỗi và máy
  được đặt bi cái; đưa bi 8 vào lỗ khi nhóm chưa hết là thua; hết nhóm rồi đưa bi 8 vào là thắng.
- Máy: Dễ hay đánh lệch; Khó ít khi trượt cú thẳng và dùng xoáy. Máy "nghĩ" một hai giây rồi mới đánh, màn không khựng.
- Hình: gậy đi tiếp qua chỗ bi rồi rút ra, bi nhanh có vệt mờ phía sau, bi vào lỗ có quầng sáng; bật "Giảm chuyển động
  (mọi môn)" thì chỉ còn quầng sáng. Phá thật nhẹ để không bi nào chạm băng: phải là lỗi.
- Kết quả: điểm là số bi của mỗi bên, có dòng lý do kết thúc; Đấu lại xếp bàn mới; Rời bàn về lại tầng 2.

**Online 1v1 (cần server mới, hai cửa sổ).** Làm theo [NETWORK_DEV.md](NETWORK_DEV.md) mục 5c: phòng chờ, cú đánh khớp ở
hai cửa sổ, đồng hồ 30 giây, đóng một cửa sổ giữa cú đánh rồi mở lại trong 45 giây, Rời trận, Đấu lại đổi người phá.

**Đo bản Web (máy bàn đã đạt, điện thoại chưa đo).** Feature tag `pool_playtest` đổi scene chính sang scene chơi thử
(`scenes/minigames/pool/prototype.tscn`; chưa có preset export riêng): trong Godot mở Project → Export → Web, thêm
`pool_playtest` vào Custom Features, xuất ra một thư mục riêng (ví dụ `builds/pool/`) rồi bỏ thay đổi của
`export_presets.cfg`. Mở bản đó trên Chrome máy bàn và trên một điện thoại Android tầm trung, bật "Đo thời gian tick",
phá mạnh năm lần và đọc dòng đo (trung bình và xấu nhất).
Ngưỡng: chậm nhất ≤ 6 ms trên máy bàn, ≤ 10 ms trên điện thoại ([POOL.md](POOL.md) mục 9). Trên điện thoại thử thêm:
kéo ngắm, kéo thanh lực, kéo chấm xoáy, hai nút mũi tên chỉnh ngắm, nút II; các nút không bị tai thỏ che.
Scene chơi thử trên máy: mở scene đó trong Godot rồi bấm F6.

## Kiểm tra trên điện thoại thật

**APK Android:** buộc dừng UITERS rồi mở lại hai lần. Kiểm tra nền trắng từ màn khởi động đến đoạn khẩu hiệu.
Logo nguyên hình, chữ và giọng đọc xuất hiện cùng lúc khi cảnh mở đầu hiện. Bấm giờ từ lúc mở app đến nút **Bắt đầu**. Đợi nghe trọn
câu “Chọn UIT, chọn để dẫn đầu”, rồi chạm **Bắt đầu** để kiểm tra vào game.
Về màn hình chính của điện thoại rồi quay lại UITERS. Khẩu hiệu chỉ phát khi app khởi động từ đầu.
Sau khi bấm **Bắt đầu**, kiểm tra màn **Đang kết nối…** chuyển thẳng sang đăng nhập. Thử lại khi tắt mạng để kiểm tra
màn báo lỗi và nút **Xem thử trường (không lưu)**. Cần gạt chỉ hiện khi bắt đầu khám phá.
Với một bản APK cũ hơn server: màn báo **Game vừa có bản mới**, nút **Tải bản mới** mở trình duyệt tải tệp
`uiters-simulator.apk`; cài đè lên rồi mở lại app thì vào được màn đăng nhập.

Giao diện cảm ứng (PD-068) đã có test tự động, nhưng các mục dưới đây **chưa ai thử trên điện thoại thật**. Chuyển từ
[ANDROID_UI_PLAYTEST.md @ 50a2307](https://github.com/elnino282/uiters_simulator/blob/50a2307/docs/ANDROID_UI_PLAYTEST.md)
(bản đó có thêm cách thử bằng chuột trên PC).

**Cách chạy:** xuất bản Web (preset "Web", ví dụ vào `builds/web/`), rồi phục vụ thư mục đó cho điện thoại:
- **Cùng Wi-Fi:** `python -m http.server 8060 --directory builds/web` trên máy tính, rồi trên điện thoại mở
  `http://<IP máy tính>:8060/` (offline) hoặc `http://<IP máy tính>:8060/?server=ws://<IP máy tính>:9080` (server dev).
  Địa chỉ `http://` trong LAN không có HTTPS nên trình duyệt chặn Google Sign-In: chạy server với `--dev-login`.
- **Như thật (HTTPS/WSS, đăng nhập Google):** mở tunnel cho server và cho bản Web theo [NETWORK_DEV.md](NETWORK_DEV.md)
  mục 3, rồi mở `https://<tunnel web>/?server=wss://<tunnel server>`.

Chạy cả danh sách trên ba máy: một điện thoại Android (Chrome), một iPhone (Safari) và một iPad hoặc máy tính bảng.
Ghi lại mẫu máy, hệ điều hành và trình duyệt cho từng lượt; mục nào chỉ dành cho một loại máy thì có ghi trong ngoặc.

- [ ] **Toàn màn hình (Android):** mở trang, chờ tải xong rồi chạm màn logo: trang vào toàn màn hình, thanh địa chỉ và
  thanh điều hướng biến mất, màn hình khóa ngang. Nút **Đăng nhập bằng Google** vẫn hiện và bấm được. Sau khi đăng nhập
  xong (cửa sổ Google đóng lại), chạm vào game một lần thì trang vào lại toàn màn hình. Vuốt hoặc nhấn Back để thoát
  toàn màn hình: các lần chạm sau không tự vào lại.
- [ ] **Toàn màn hình trong Cài đặt:** mở Cài đặt: hàng **Toàn màn hình** đang ở **Bật** khi trang đang toàn màn hình.
  Chọn **Tắt**: trang thoát toàn màn hình; tải lại trang rồi chạm màn logo: không tự vào toàn màn hình nữa. Chọn
  **Bật**: vào lại, và lần mở sau lại tự vào. Trên iPhone không có hàng này.
- [ ] **Esc khi toàn màn hình (máy tính, Chrome hoặc Edge):** bật **Toàn màn hình** trong Cài đặt, nhấn Esc nhanh trên
  campus: Menu mở, trang vẫn toàn màn hình; Esc lần nữa: Menu đóng. Giữ Esc khoảng hai giây: trang thoát toàn màn hình.
  Firefox và Safari vẫn thoát ngay khi nhấn Esc.
- [ ] **Nút Back của trình duyệt (Android, khi không toàn màn hình):** đang đi trên campus, nhấn Back: Menu mở; Back
  lần nữa: Menu đóng. Mở Cài đặt, bản đồ, thẻ người chơi, thanh nhập chat, tạm dừng minigame rồi nhấn Back: thứ đang mở
  đóng lại, không rời trang. Ở màn đăng nhập, Back đưa về màn tiêu đề; ở màn tiêu đề, Back lần nữa mới rời trang.
- [ ] **iPad:** mở trang lần đầu: cần gạt và nút cảm ứng hiện ngay, không cần chạm trước.
- [ ] **Máy khóa xoay (Android):** bật khóa xoay của máy, cầm dọc rồi mở trang: lớp "Xoay ngang điện thoại" có nút
  **Chơi toàn màn hình**; bấm thì trang tự xoay ngang và chơi được.
- [ ] **iPhone và iPad:** cầm dọc: lớp "Xoay ngang điện thoại" không có nút, có dòng nhắc tắt khóa xoay. Xoay ngang rồi
  chơi: trang không cuộn, không nảy khi kéo, không bị kéo xuống để tải lại.
- [ ] **Màn hình dài (điện thoại, ngang):** vào game: campus phủ kín màn hình, không còn dải đen hai bên; cần gạt sát
  mép trái, nút Tương tác và Menu sát mép phải, đồng hồ ở góc phải trên; không nút nào nằm dưới tai thỏ hay góc bo.
  Mở Menu, Tủ đồ, Chọn phòng: khung nằm giữa, phần còn lại của màn hình tối đi, tab Bản đồ vẽ đúng trong khung.
  Vào một minigame (bóng rổ, bida): sân nằm giữa, hai bên là ảnh nền tối, chạm vào hai bên không làm gì.
- [ ] **Máy tính bảng (ngang, gần 4:3):** như trên, khung nhìn cao hơn thay vì rộng hơn; minigame và Menu nằm giữa
  theo chiều dọc.
- [ ] **Cử chỉ của trình duyệt:** giữ ngón trên cần gạt và trên một nút trong 2 giây: không hiện menu, không bôi đen,
  không chớp xám. Chạm đúp và chụm hai ngón trên game: không phóng to. Trên trang quyền riêng tư và ghi công vẫn phóng
  to được.
- [ ] **Giữ sáng màn hình:** vào campus rồi để yên lâu hơn thời gian tự tắt màn hình của máy: màn hình vẫn sáng. Chuyển
  sang ứng dụng khác rồi quay lại, để yên lần nữa: vẫn sáng.
- [ ] **Thêm vào màn hình chính (cần HTTPS):** Android: menu Chrome → **Thêm vào màn hình chính** (hoặc **Cài đặt ứng
  dụng**); iPhone: Chia sẻ → **Thêm vào MH chính**. Biểu tượng là huy hiệu UIT trên nền trắng, tên **UITERS**. Mở từ
  biểu tượng: không có thanh địa chỉ, màn hình ngang. **Đăng nhập bằng Google ở chế độ này phải thử riêng trên iPhone**
  (cửa sổ Google có thể không trả kết quả về); ghi lại kết quả trước khi giới thiệu cách cài này cho người chơi.
- [ ] **Tự bật trên điện thoại:** để Cảm ứng là `Tự động` (hoặc chạm màn hình lần đầu) thì cần gạt và các nút tự hiện; trên
  PC không chạm thì vẫn ẩn.
- [ ] **Đa chạm:** vừa kéo cần gạt vừa chạm nút tương tác hoặc **Menu**. Khi vào phòng, cần gạt và các nút giữ vị trí,
  tin chat thu gọn nằm trên cần gạt.
- [ ] **Bố cục đi bộ:** núm cần gạt trượt theo ngón tay, nút bàn tay sáng khi tới điểm tương tác và Menu nằm sát bên
  phải đồng hồ. Kiểm tra Chat không chạm vào nút bàn tay khi đổi chiều xoay ngang.
- [ ] **Tương tác và hội thoại:** tới gần NPC, cửa, biển hiệu thì nút góc phải dưới nổi bật. Chạm nút để mở thoại, vào Tòa A, mở biển
  hiệu. Chạm vào khung thoại để hiện hết chữ, qua trang, qua câu; chạm chọn đáp án được. Đang xem biển hiệu, chạm màn hình
  để đóng.
- [ ] **Biển sân thể thao:** đi dọc mép sân bóng rổ, bóng đá và cầu lông. Khi còn cách biển vài bước, kiểm tra chỉ có bảng tên
  sân. Tới chân biển, nút **Chơi…** hiện và mở đúng minigame khi chạm. Dùng lượt chơi đã nhận thẻ sinh viên.
  Đi vòng ra sau bảng và kiểm tra bảng che cả nhân vật lẫn quần áo ở phần bị khuất. Đi ra phía trước để kiểm tra lớp vẽ đổi lại.
- [ ] **Đối kháng bóng rổ:** ngón trái giữ hướng, ngón phải giữ và thả **Ném**, rồi thử **Lướt** khi giữ hướng. Thử **Nhảy**
  bằng mũi tên lên rồi **Ném**. Mất bóng thì nút lớn chuyển thành **Cướp**. Giữ **Giả ném** khi có bóng và **Thủ** khi phòng thủ.
  Kiểm tra **Siêu** màu xám trước khi đầy và sáng vàng khi đủ năng lượng. Kiểm tra
  mọi nút đều nằm ngoài vùng tai thỏ ở hai chiều xoay ngang.
- [ ] **Nhận thẻ trước khi tham quan:** dùng tài khoản mới hoặc chơi offline. Khi bảo vệ mở cổng, đi qua và kiểm tra chấm
  tương tác ở cổng đã ẩn. Lại gần bảo vệ, chạm **Nói chuyện** để nghe lời chào. Thử vào Tòa B hoặc Tòa C, rồi thử mở
  minigame. Hộp nhắc hiện dưới nhiệm vụ và vẫn kéo được cần gạt. Chạm **Đóng**, theo mũi tên tới tầng 1 Tòa A. Thử
  lên tầng 2 trước khi gặp An, rồi nhận thẻ và thử lại. Cửa và minigame phải mở ngay sau khi nhận thẻ. Khi đi vòng
  hai bên bậc thềm Tòa A, kiểm tra chỉ đường bám theo cửa khi đã tới gần.
- [ ] **Bản đồ và Menu:** mở bản đồ bằng tab **Bản đồ** trong Menu, rồi thử nút đóng và chuyển tab. **Menu** mở đủ 6 tab (Thẻ SV, Tủ đồ, Bản
  đồ, Bạn bè, Sổ tay, Cài đặt). Trong lúc mở Menu, thoại hoặc bản đồ, cần gạt và nút cảm ứng tự ẩn, không kẹt hướng đi.
- [ ] **Thẻ bạn bè và Cài đặt:** chạm mép dưới **Nhắn riêng**, rồi mở lại thẻ, chạm **···** và thử **Ẩn tin**. Vuốt từ một nút để
  cuộn thẻ. Trong **Cài đặt**, kéo thanh âm lượng và vuốt để tới **Quyền riêng tư**.
- [ ] **Bàn phím ảo:** chạm vào ô nhập tên, mã phòng, ô Chat thì bàn phím điện thoại bật lên
  (`html/experimental_virtual_keyboard` đã bật trong `game/export_presets.cfg`).
- [ ] **Cất bàn phím ảo (Android và iPhone):** thanh nhập nằm trên bàn phím; cất bàn phím (Back, **Xong**) thì thanh nhập tự
  đóng và trang trở về đúng chỗ, không bị lệch lên trên hay chừa dải đen.
- [ ] **Thanh địa chỉ còn hiện (iPhone, hoặc Android khi tắt toàn màn hình):** xoay ngang: thanh địa chỉ không che nút
  nào; khi thanh ẩn hiện lúc chạm, game co giãn theo mà không lệch nút.
- [ ] **Cú ném hôm nay:** ở sân bóng rổ bấm **Cú ném hôm nay**, ném đủ 10 quả, bấm **Chép kết quả** rồi dán vào một ô chat
  (điện thoại: bảng chia sẻ mở ra). Hai máy cùng ngày phải ra cùng nét riêng và cùng các vị trí. Ngày có gió: gió có dễ hiểu không?
- [ ] **Hủy cú ném (Ném bóng):** đang kéo ngắm, đưa ngón về lại quả bóng rồi thả: không ném. Đang ngắm mà có thông báo
  kéo xuống hoặc chuyển ứng dụng: cú ngắm bị hủy, quay lại không tự ném.
- [ ] **Rổ di động (Ném bóng):** chơi một lượt Arcade tới hết giờ: chữ "Rổ di động! +1" và "Nhanh hơn!" đọc được, rổ trượt
  mượt, điểm trên màn kết quả sau khi lưu bằng điểm lúc hết giờ.
- [ ] **Nút giữ rồi thả:** trong Đối kháng bóng rổ, giữ **Ném** rồi chuyển sang ứng dụng khác: quay lại không có cú ném
  nào tự bay, không nút nào còn sáng.
- [ ] **Chia sẻ link trận:** ở phòng chờ một trận 1v1, chạm **Chép link**: bảng chia sẻ của máy mở ra (máy không có thì
  link được chép và có thông báo). Gửi link sang máy kia và mở: vào đúng phòng chờ.
- [ ] **Minigame:** nút cảm ứng của Đối kháng bóng rổ (`VersusTouchHud`), bóng đá (`FootballTouchHud`) và 4 làn của Piano
  (`PianoTouchHud`, kể cả hợp âm nhiều ngón) bấm kịp và không kẹt.
- [ ] **Hướng dẫn:** mở **Học chơi** ở bóng rổ và bóng đá, **Chọn bài** và **Đàn tự do** ở piano. Làm theo chỉ dẫn
  chạm trên màn hình, rồi mở **Cách chơi** trong bảng tạm dừng của bóng bàn. Trong lúc bài học bóng rổ và bóng đá tự
  chạy mẫu, nút tạm dừng vẫn hiện và bấm được.
- [ ] **Bóng đá:** lần đầu tới sân, chọn **Chơi đối kháng** rồi **Thử một cú sút**. thẻ ghi "Sút" (không ghi phím J), sút vào rồi **Vào trận 60
  giây**. Trong trận, giữ → và Nhảy rồi chạm Sút nhiều lần thật nhanh: cú nào cũng ăn. Đang giữ nút thì chuyển sang ứng
  dụng khác: trận tự tạm dừng, quay lại không có nút nào kẹt.
- [ ] **Piano (Tòa A), bằng bàn phím trên Web và trên điện thoại:** chơi trọn "Ode an die Freude" mức Dễ, lần đầu chạy
  Hiệu chỉnh độ trễ.
  - Tiếng đàn và bè đệm nghe rõ, đều; nốt chạm vạch đỏ đúng lúc nghe tiếng (không lệch nhịp rõ).
  - Tạm dừng rồi Tiếp tục: đếm 3 nhịp, bài chạy lại khớp. Chuyển sang tab khác hoặc ứng dụng khác giữa bài: bài tự tạm
    dừng, quay lại không có làn nào sáng kẹt.
  - Chơi lại (ở tạm dừng và ở kết quả) bắt đầu lại từ đầu, không chồng hai lớp tiếng.
  - Rời đàn ở tạm dừng và ở kết quả: hết tiếng ngay. Người thứ hai đứng nghe trong sảnh rồi đi ra campus: hết tiếng
    ngay, quay vào thì nghe lại.

### Đo hiệu năng trên điện thoại

Chưa có số đo nào trên máy thật. Đo trên bản Web phát hành (không phải bản debug), mạng Wi-Fi, mỗi máy một lượt sau khi
xóa dữ liệu trang (lần tải đầu) và một lượt mở lại (đã có cache). Xem FPS bằng Chrome remote debugging (Android) hoặc
Safari Web Inspector (iPhone, iPad).

| Số đo | Android | iPhone | iPad |
|---|---|---|---|
| Từ lúc mở link tới màn logo, lần tải đầu (giây) | | | |
| Từ lúc mở link tới màn logo, đã có cache (giây) | | | |
| Từ lúc chạm **Bắt đầu** tới lúc đi được trên campus (giây) | | | |
| FPS khi đi qua cổng A | | | |
| FPS ở nhà xe lớn | | | |
| FPS ở Tòa A tầng 2 | | | |
| FPS trong một trận bida và một trận bóng bàn | | | |
| Bộ nhớ của tab sau 15 phút chơi (MB) | | | |

- [ ] **Lần đầu tới gần một tòa nhà:** đi tới sát từng tòa một lần: có khựng hình thấy được không (ảnh tòa nhà được đọc
  ở lần chạm đầu), tòa nào và khoảng bao lâu.
- [ ] **Âm thanh sau khi rời trang:** đang có nhạc nền, chuyển sang ứng dụng khác 10 giây rồi quay lại; nhận một cuộc
  gọi rồi cúp máy: nhạc và hiệu ứng có trở lại không, có cần chạm màn hình không.

## Kiểm tra gõ tiếng Việt trong ô chat

Bản Web của Godot nhận chữ qua phím bấm, qua bộ gõ (IME: một ô ẩn nghe sự kiện `composition`) và qua sự kiện dán. Công
cụ tự động chỉ gửi được phím bấm, nên các mục dưới đây phải thử bằng tay trên máy thật. Mở bản Web với server dev
(cách chạy ở mục trên), vào phòng, mở ô chat và gõ câu mẫu **"Chào bạn, đi ăn trưa ở căn tin không?"**. Đạt khi câu
hiện đúng dấu trong ô, trong khung chat và trong bong bóng. Ghi lại máy, hệ điều hành, trình duyệt và bộ gõ.

- [ ] **macOS:** bộ gõ Tiếng Việt có sẵn (Telex) trên Chrome và Safari.
- [ ] **Windows:** Unikey hoặc EVKey, kiểu Telex, bảng mã Unicode **dựng sẵn**, rồi bảng mã Unicode **tổ hợp**.
- [ ] **Android:** Gboard (tiếng Việt) và Laban Key trên Chrome, kể cả chọn từ gợi ý trên thanh bàn phím.
- [ ] **iPhone:** bàn phím tiếng Việt của iOS trên Safari, kể cả chọn từ gợi ý.
- [ ] **Dán:** chép câu mẫu từ nơi khác rồi dán vào ô chat (Ctrl+V, ⌘V, hoặc giữ ngón tay rồi Dán trên điện thoại).
- [ ] **Emoji:** gõ ❤️ 👍🏽 👩‍🎓 🇻🇳 từ bàn phím điện thoại: hiện đúng màu trong ô, log và bong bóng (👍🏽 hiện không màu da, emoji lạ
      hiện ô vuông trơn); Backspace xóa trọn từng cái.
- [ ] **Enter khi đang ghép chữ:** gõ "Chào bạn" bằng Telex rồi Enter ngay sau chữ cuối: tin gửi đi đủ chữ, đúng dấu, một
      lần; ô trống, không sót chữ.
- [ ] **Xóa:** gõ nửa từ có dấu ("việ") rồi Backspace từng ký tự: mỗi lần xóa một chữ, không lặp chữ.
- [ ] **Đóng khi đang ghép:** gõ nửa từ rồi Esc (hoặc chạm ra ngoài); mở lại: bản nháp còn đúng chữ đã gõ, đúng kênh.
- [ ] **Đổi kênh khi đang ghép:** gõ nửa từ ở kênh phòng rồi Tab, chọn một người bạn, Tab: ô của bạn trống, quay lại kênh phòng thì chữ
      còn đó.
- [ ] **Điện thoại:** khi bàn phím bật, vẫn thấy hàng nơi gửi, ô nhập và nút Gửi.
- [ ] **Sau khi gõ:** đóng ô chat rồi đi bằng WASD hoặc cần gạt: nhân vật không tự đi, không kẹt hướng.

## Kiểm tra liên kết Discord

Chạy server theo [NETWORK_DEV.md](NETWORK_DEV.md) mục 12 (hoặc trên bản public sau khi bật). Đạt khi mọi ô dưới đây
đúng như mô tả; ghi lại máy, trình duyệt và tài khoản Discord đã dùng.

- [ ] **Liên kết:** Cài đặt → Liên kết → **Kết nối** → trang Discord hiện đúng tài khoản Discord đang đăng nhập →
      **Ủy quyền**: tab hiện "Đã liên kết Discord" kèm tên; trong game hàng Discord hiện `@tên`, có đúng một thông báo.
      Trang **Tiếp tục** ghi rõ Discord sẽ nhận dữ liệu nào; liên kết xong thì có luôn Huy hiệu Discord.
- [ ] **Tải lại:** đóng và mở lại game: vẫn đã liên kết, không hiện thông báo lần nữa.
- [ ] **Hủy trên Discord:** bấm Hủy ở trang Discord: tab báo chưa đồng ý, game hiện lý do và nút Thử lại.
- [ ] **Hủy trong game:** Kết nối rồi bấm **Hủy** trong game, sau đó Ủy quyền trên Discord: không liên kết.
- [ ] **Chặn pop-up:** khi trình duyệt chặn cửa sổ mới, **Mở lại trang Discord** mở được trang.
- [ ] **Ngắt kết nối:** bấm hai lần: "Chưa kết nối" và một thông báo.
- [ ] **Tham gia (Cộng đồng):** mở link mời cộng đồng, không đổi trạng thái liên kết. Nút **Discord** ở hàng nút
      màn hình chính và nút **Mở Discord** ở tab Bạn bè cũng mở đúng link đó.
- [ ] **Bạn bè thấy:** Thẻ SV → Discord → Bạn bè thấy → **Bật**; một người bạn bấm vào nhân vật của bạn thấy `@tên` và
      nút Chép (dán ra được đúng tên); người chưa là bạn không thấy; bấm **Tắt** thì bạn bè cũng không thấy nữa. Chưa
      liên kết thì dòng Discord có nút **Liên kết**, mở Cài đặt › Liên kết.
- [ ] **Huy hiệu Discord (PD-107):** màn Liên kết không có hàng riêng cho huy hiệu; trên Discord, hồ sơ
      của bạn có mục UITERS SIMULATOR với năm học, và bấm tên server → Linked Roles thì nhận được vai trò. **Ngắt kết nối**:
      mục UITERS trên Discord mất các giá trị. Tài khoản liên kết từ trước: ngắt rồi kết nối lại thì có.
- [ ] **Điện thoại:** vuốt trang Liên kết để tới nút Tham gia nếu nội dung dài, nút Quay lại vẫn ở cuối khung. Thử
      chạm sát mép hai nút Bật/Tắt trên Thẻ SV và thử Chép trên thẻ bạn bè. Quay lại tab game sau khi Ủy quyền thì
      hàng đã cập nhật.

Ma trận trình duyệt (đánh dấu khi đạt mục Liên kết và Tải lại):

| Trình duyệt | macOS | Windows | Android | iPhone |
|---|---|---|---|---|
| Chrome | [ ] | [ ] | [ ] | — |
| Safari | [ ] | — | — | [ ] |
| Firefox | [ ] | [ ] | — | — |
| Edge | — | [ ] | — | — |

## Hai người: chào nhau và thẻ người chơi

Hai tài khoản chưa là bạn, cùng Phòng UIT (cần server mới).

1. A đi tới cách B khoảng 2 ô, xa NPC và cửa: gợi ý là **[E] Chào <tên B>**. Bấm E: A quay về phía B, trên đầu A có "Chào!".
   B đọc "<tên A> chào bạn" và gợi ý của B thành **[E] Chào lại**.
2. B bấm E. Mở thẻ của nhau: dưới hình thẻ sinh viên có "Đã gặp hôm nay". Không ai còn được mời chào người kia tới hết ngày.
3. Cả hai đứng cạnh một NPC, một cửa hoặc một bàn chơi: gợi ý luôn là của NPC, cửa hoặc bàn chơi.
4. Mở thẻ của B rồi nhấn Esc: chỉ thẻ đóng. Nhấn Esc lần nữa mới mở Menu.
   Đứng cạnh nhau 3 giây khi chưa từng mở thẻ ai: góc phải trên có "Bấm vào <tên B> để xem thẻ", chỉ một lần trên máy đó. Tắt
   ở **Cài đặt › Gợi ý** thì không hiện.
5. A mở thẻ của B, chạm **···** rồi **Ẩn tin**: gợi ý chào B mất. **Hiện tin** đưa nó về. **Chặn**: không bên nào còn được mời
   chào bên kia.
6. Rủ thêm người, đứng sáu người sát nhau: đọc được đủ sáu tên, không tên nào đè tên nào.

## Demo hai người: hẹn nhau nghe đàn

Một màn demo có điểm đến, dài **60–90 giây**: A nhắn riêng B → rủ tới sảnh Tòa A → B đi theo mũi tên → A đàn một bài → B vỗ
tay. Chạy **3 lượt**, mỗi lượt một cặp khác nhau hoặc đổi vai. Test tự động `social_privacy_test` đã chạy chuỗi này với server
thật; buổi này tìm chỗ **người thật** bị vướng.

### Chuẩn bị

- Hai máy (ít nhất một lượt có một điện thoại), hai tài khoản **đã là bạn** và đã xong "Trở thành Uiter", cùng ở Phòng UIT.
- Cả hai **đã qua cổng A**, đứng ngay trong cổng. Cổng đóng lại mỗi lần vào game (bấm E ở bảo vệ để mở), mà mũi tên chỉ đường không nhắc
  việc đó: đứng ngoài cổng thì lượt thử đo cái cổng chứ không đo lời rủ.
- A đã hiệu chỉnh độ trễ Piano. Bài để đàn: **Khát Vọng 20**, mức Dễ (khoảng 31 giây). Phải đàn **hết bài** thì B mới có
  nút Vỗ tay.
- Một người quan sát cầm đồng hồ và phiếu. Nếu được, quay cả hai màn hình.

### Chỉ nói đúng một câu cho mỗi người

- **A:** "Nhắn riêng B rủ đi nghe đàn, rồi mời B tới piano ở Tòa A và đàn Khát Vọng 20 cho B nghe."
- **B:** "A sẽ rủ bạn đi nghe đàn. Đi theo lời rủ, nghe xong thì vỗ tay."

Sau câu đó **không nhắc thao tác**. Ai đứng yên quá 20 giây hoặc hỏi "bấm đâu?" thì ghi vào phiếu, vẫn không chỉ. Quá 3 phút
thì dừng lượt.

### Bấm giờ

Bắt đầu khi A mở ô chat hoặc menu, kết thúc khi A thấy B vỗ tay.

| Mốc | Đạt khi | Lượt 1 | Lượt 2 | Lượt 3 |
|---|---|---|---|---|
| 1. B đọc tin riêng | B mở khung chat, thấy "(Riêng) A: …" | giây | giây | giây |
| 2. B nhận lời | B bấm Đồng ý | giây | giây | giây |
| 3. B tới nơi | Thẻ "Đã tới · Nghe A đàn nhé" | giây | giây | giây |
| 4. A bắt đầu đàn | Nốt đầu tiên | giây | giây | giây |
| 5. B vỗ tay | A thấy hai bàn tay trên đầu B | giây | giây | giây |

### Phiếu ghi chỗ vướng

Mỗi ô ghi **ai** (A hoặc B), **lúc nào** và **họ đã làm gì**; không vướng thì gạch ngang.

| Chỗ vướng | Lượt 1 | Lượt 2 | Lượt 3 |
|---|---|---|---|
| **Nhầm kênh:** tin riêng gửi ra phòng, hoặc ngược lại | | | |
| **Không thấy tin riêng:** B không biết có tin | | | |
| **Không tìm được lời mời:** B không thấy thẻ, hoặc để thẻ thu vào rồi không mở lại được | | | |
| **Đến sai chỗ:** B đi nhầm tòa, dừng ở cửa, không thấy mũi tên | | | |
| **Không tìm được nút:** rủ gặp, đàn, vỗ tay (ghi nút nào) | | | |
| **Khác** | | | |

### Sau ba lượt

- Đạt: cả ba lượt xong trong 90 giây, không ai phải hỏi.
- Chỉ sửa chỗ vướng **xuất hiện từ hai lượt trở lên**; chỗ chỉ gặp một lần thì ghi lại, chưa sửa. Góp ý "thích" hay "không
  thích" không tính là chỗ vướng.
- Gửi phiếu vào mô tả của PR sửa.


## Nghe thử âm thanh campus

1. Trên Web, mở game ở tab mới. Trước khi nhấn phải im lặng. Nhấn một lần ở logo, chờ đến campus.
   Đặt Nhạc nền 60%, Hiệu ứng 80%, Piano 80%. Thử cả tai nghe và loa điện thoại.
2. Đứng ở Cổng A 2 phút. Sau 10 giây thử ngân lại câu nhạc. Nghe xem khi bài nghỉ có còn tiếng sân trường
   và khi nhạc trở lại có tiếng bật hay mất tiếng đột ngột không.
3. Đi tới sân bóng rổ, quay đầu ngay rồi quay lại đứng hẳn trong sân. Nghe bước chân lúc đi, dừng và ngồi.
   Mở menu sân, chơi Ném bóng, tạm dừng, rồi thử đối kháng. Trống chỉ theo lượt ném, trong trận chỉ nghe một bài.
4. Vào Tòa A, kiểm tra mỗi cửa chỉ kêu một lần. Chơi đàn, nghe người khác đàn và đợi họ dừng.
   Qua Tòa B, căng tin rồi nhà xe. Nhà xe chỉ có tiếng môi trường. Thử nhận thưởng và mở hội thoại.
5. Sau ít nhất 10 phút, ghi thiết bị, nơi nghe lặp hoặc chói, tín hiệu bị lấn và thời điểm cần giảm âm lượng.
   So sánh hai đoạn A/B ở cùng âm lượng, ghi bản muốn nghe tiếp và lý do trước khi xem tên bản.
