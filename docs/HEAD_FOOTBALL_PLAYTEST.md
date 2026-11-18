# UIT Head Football · thử đối chứng hai người

Mở `game/scenes/minigames/head_football/prototype.tscn` trong Godot 4.7.2 và nhấn F6. Hoặc chạy từ thư mục gốc:

```sh
godot --path game res://scenes/minigames/head_football/prototype.tscn
```

Để thử trên Web, tạo thư mục đích rồi xuất bằng preset **Head Football Playtest**. Preset này khởi động thẳng ở sân thử và chạy cục bộ, dùng bàn phím chung. Preset **Web** của University Pixel Life vẫn khởi động ở màn hình tiêu đề.

```sh
mkdir -p builds/head_football
godot --headless --path game --export-release "Head Football Playtest" ../builds/head_football/index.html
python3 -m http.server 8822 --bind 127.0.0.1 --directory builds/head_football
```

Mở [sân thử trên máy](http://127.0.0.1:8822/).

| Người chơi | Trái / phải | Nhảy | Sút | Super khi bật |
|---|---|---|---|---|
| P1, áo xanh | A / D | W | S | G |
| P2, sân phải | ← / → | ↑ | ↓ | L |

## Chơi thử

1. Chọn **Trận 60 giây** hoặc một tình huống dựng sẵn. **Đổi phía tình huống** phản chiếu vị trí và vận tốc ban đầu của cả hai người và quả bóng.
2. Chọn A, B hoặc C. Ở A, cú sút có hai góc cố định: bóng dưới gối đi căng, bóng trên gối đi lốp. Ở B, góc đi theo đường từ chân tới bóng: chạm càng cao thì càng bổng. Cũng có thể đón bằng trán lúc bật nhảy. C dùng cùng vật lý với B và thêm phản hồi hình/tiếng. Thử C với Super tắt trước.
3. Bấm **Vào trận**. Tiến vào tầm sút để thấy mũi tên sát bóng và đoạn quỹ đạo ngắn trước khi bấm S hoặc ↓. P1 có dấu tròn xanh và P2 có dấu vuông vàng. Vạch ngang báo chạm cỏ, hình thoi báo chạm xà hoặc biên. Cầu thủ chọn phía có bóng khi bấm sút. Bóng ngay dưới người đi về hướng tấn công. Trong bài **Cứu bóng sát xà**, thử đứng im một lượt rồi nhảy khi bóng đến gần để so sánh. Bóng phải qua vạch toàn bộ. Tỷ số ngang nhau khi hết giờ là hòa. Trong trận, Esc mở tạm dừng. **Chơi lại từ đầu** đặt lại cả điểm, giờ và tình huống. Sau bàn thắng sân tự giao bóng lại, ở C có thể bỏ qua ăn mừng.
4. Riêng ở C, bật Super trong cấu hình, thử sút trượt rồi thử lại từ đầu để tập đỡ. Mỗi bên có một lượt kể cả khi hụt. **Giảm chuyển động** tắt rung, khựng hình, vệt va chạm và rung lưới.
5. Trên laptop, thử đồng thời chạy, nhảy và sút ở cả hai ghế để phát hiện tổ hợp phím bị bàn phím bỏ sót. Ghi mẫu máy, hệ điều hành và trình duyệt.

## Lặp lại các kiểu sút

- Ở **Sút bóng lăn**, đứng đợi bóng tới. Lùi một bước khi đường ngắm xuất hiện rồi bấm sút để thử chọn phía theo quả bóng. So vị trí dấu chạm cỏ với lần bóng chạm cỏ sau khi sút.
- Ở **Đón bóng bổng**, thử đứng chờ bóng rơi, rồi làm lại và nhảy để bắt bóng dưới chân khi còn trên không. Quan sát dấu hướng đi lên hoặc chúc xuống.
- Ở **Cứu bóng sát xà**, thử cản bằng đầu rồi sút về hai phía. Bật **Đổi phía tình huống** để lặp lại từng bài với P2. Khi cả hai đứng gần bóng, mỗi màu thể hiện một cú sút giả định riêng.

## Vô-lê và lốp bóng

- Bấm sút khi bóng ở trong vùng quanh hông, bán kính 54 px. Vùng này với tới bóng ở ngang đầu. Bóng có tâm cao hơn đỉnh đầu không sút được và thành đánh đầu. Bóng ở sau lưng không sút được.
- B và C: hướng sút là đường từ một điểm ngay dưới mặt cỏ, sát gót, tới bóng, cộng thêm một độ nâng. Vì vậy bóng nằm trên cỏ luôn bay chếch lên. Bóng sát mũi chân (dưới 15 px) hất khoảng 54° qua đầu đối thủ đứng cách từ 130 px trở lên. Bóng cách 25 px đi khoảng 47°, cách 36 px khoảng 41°, ở mép vùng sút khoảng 36°. Bóng ngang gối đi khoảng 60°, bóng ngang đầu đi lốp tối đa 68°. Khi đang ở trên không, bóng thấp hơn chân thì bị sút chúc xuống, tối đa 30°.
- A: bóng có tâm cao hơn 24 px trên chân, hoặc bóng trên cỏ cách mũi chân không quá 18 px, đi lốp 55°. Các trường hợp còn lại đi căng 19°.
- Bóng dưới đất: muốn đưa bóng qua người đang đứng chặn, hãy bước sát bóng rồi sút. Đứng lùi lại thì cú sút thấp và căng hơn, hợp để sút vào khung từ xa. Mũi tên dự báo cho thấy trước góc bay.
- Cú sút căng nhanh hơn cú lốp. Chân vẽ trong lúc sút hướng về phía bóng, nên cú vô-lê nhìn ra là chân giơ cao.
- Ở **Đón bóng bổng**, đứng lệch nửa bước để bóng rơi cạnh đầu chứ không trúng đỉnh đầu, rồi bấm sút khi mũi tên hiện ra. Cú lốp qua được đầu đối thủ đứng cách khoảng 80 px trở lên. Ở B và C, nhịp lấy đà dài ba tick, nên bấm sớm hơn A một chút. Thử thêm với bóng vừa nảy lên từ cỏ.

## Phiếu cho buổi thử 6 cặp

Dùng một trong sáu thứ tự ABC, ACB, BAC, BCA, CAB, CBA cho mỗi cặp. Đổi ghế sau mỗi trận. Cho cả hai người làm từng bài sút bóng lăn, đón bóng bổng, cứu bóng sát xà ở cả hai phía, giữ cùng thiết lập giữa các bản. Cuối lượt, cho họ tự chọn đấu lại hoặc dừng.

| Cặp / bản / phía | Sút đúng ý trong 30 giây (từng người) | Đón đúng điểm rơi / số lần thử | Bàn khó giải thích | Lần mất dấu bóng | Tự chọn đấu lại |
|---|---|---|---|---|---|
| | | | | | |

Hỏi sau mỗi pha khó hiểu: “Bạn muốn bóng đi đâu?” và “Bạn thấy bóng chạm vào đâu?”. So B với C khi Super tắt, rồi so C bật/tắt Super ở cùng tình huống. Ghi riêng người chơi có nhận ra động tác lấy đà và có đỡ được hay không.

Ngưỡng thử tiếp: 9/12 người sút có chủ đích trong 30 giây, B giúp lặp lại đường bóng tốt hơn A, C giữ được khả năng theo bóng của B, và 4/6 cặp tự chọn đấu lại bản ứng viên. Chọn bản đưa vào campus sau buổi thử. AI, đối kháng qua mạng và giải đấu là các bước tiếp theo theo kết quả.

## Nguồn và phạm vi art

Luật và mã mô phỏng được viết trong dự án. Vùng sút rộng quanh chân, giới hạn ở đỉnh đầu, và hướng sút theo đường từ chân tới bóng có độ nâng được chọn sau khi xem cấu hình của [Puppet Soccer 2026](https://www.crazygames.com/game/puppet-soccer-2026-football); thông số đã quy đổi theo kích thước sân này. Các tình huống giữ phím, phản chiếu lực và bóng mắc xà được chọn sau khi đọc [BroHeadFootball](https://github.com/kwjay/BroHeadFootball/tree/5d861f528f4028259a64565374e7cb83ed2bb29a). Việc báo phản lưới ở kết quả lấy cảm hứng từ buổi chơi [Football Heads 2023–24](https://dvadi.com/en/game/football-heads-2023-24-european-champions-league). Sân thử dùng sprite chibi, nền campus, font và SFX hiện có của University Pixel Life. Hai diện mạo cố định giúp so sánh các lượt.
