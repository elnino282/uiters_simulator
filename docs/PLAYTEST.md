# Playtest: cân bằng máy và ngưỡng thử thách

Tài liệu này dùng cho buổi chơi thử mà audit ngày 24/11/2026 (mục 14) yêu cầu trước khi chỉnh độ khó của máy.
Tới 24/11 database dev chưa có lượt chơi nào được lưu, nên **chưa có số liệu nào**; mọi chỉ số của máy vẫn như cũ.

## Mục tiêu

1. Biết máy ở ba mức Dễ / Vừa / Khó của **Bóng rổ đối kháng** và **Bóng đá** thắng người mới bao nhiêu phần trăm.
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

## Trình tự cho mỗi người (khoảng 25 phút)

| Bước | Việc | Ghi lại |
|---|---|---|
| 1 | Tự vào game, làm "Trở thành Uiter". Không giải thích gì | Chỗ nào dừng lại quá 10 giây, hỏi gì |
| 2 | Ném bóng: 3 lượt Arcade | Lượt đầu có hiểu "Kéo lên phía rổ · thả để ném" không |
| 3 | Bóng rổ đối kháng, đấu máy: mức **Vừa** 3 trận. Thua cả 3 thì thêm **Dễ** 3 trận; thắng cả 3 thì thêm **Khó** 3 trận | Có xem "Học chơi" không; câu than phiền đầu tiên |
| 4 | Bóng đá, đấu máy: làm như bước 3 | Như trên |
| 5 | Piano: một bài, mức tự chọn | Có nhận ra phím nào ứng với cột nào không |
| 6 | Hỏi: "Mai bạn có mở lại game không? Vì sao?" và "Thẻ Thử thách hôm nay có làm bạn muốn chơi thêm không?" | Nguyên văn câu trả lời |

Không gợi ý trong lúc người chơi đang chơi. Người chơi bỏ giữa trận thì trận đó không được lưu: ghi tay lại.

## Lấy số liệu

```bash
python tools/playtest_report.py --db "<thư mục dữ liệu Godot>/University Pixel Life/playtest.db"
```

Thư mục dữ liệu Godot: macOS `~/Library/Application Support/Godot/app_userdata/`, Windows
`%APPDATA%\Godot\app_userdata\`. Thêm `--since 2026-12-01` để chỉ lấy từ một ngày. Lệnh chỉ đọc, chạy được khi server
đang mở.

Báo cáo còn có bảng Ném bóng, Piano và **Lớp học** (từ C7: số buổi, số người, tỉ lệ đúng trung bình, tỉ lệ buổi đạt theo môn).

Bảng "Đấu với máy" có một dòng cho mỗi trò và mỗi mức:

| Cột | Nghĩa |
|---|---|
| Tỉ lệ thắng | Số trận người chơi thắng trên tổng số trận ở mức đó |
| Khoảng đề xuất | Dễ 60–85%, Vừa 40–60%, Khó 15–40%. Đây là **đề xuất**, chủ dự án chốt |
| Nhận xét | "chưa đủ dữ liệu" khi dưới 5 người hoặc dưới 15 trận; "máy quá mạnh" / "máy quá yếu" khi ngoài khoảng |

## Sau buổi thử

- Mức nào "máy quá mạnh" hoặc "máy quá yếu": chỉnh file tham số của mức đó
  (`game/data/minigames/basketball/ai_{easy,normal,hard}.tres`, `game/data/minigames/head_football/ai_*.tres`), mỗi lần
  một tham số, rồi thử lại với ít nhất 3 người.
- Thử thách ngày: thử thách nào dưới một nửa số người làm được trong 3 lượt thì hạ ngưỡng trong
  `game/data/daily/daily_challenges.tres`.
- Dán bảng của `playtest_report.py` và các ghi chép vào một mục mới có ngày ở cuối tài liệu này.

## Số liệu đã có trước playtest (không phải người thật)

Từ audit 24/11, người chơi điều khiển bằng script đơn giản, chỉ để biết nên nhìn vào đâu:

- Bóng rổ đối kháng, mức Vừa: máy ném 10/10, thắng 27–9.
- Bóng đá, mức Vừa: 14–6 trong 60 giây.
- Ném bóng: 19 quả được tính, 0 quả vào, với các cú vuốt thẳng lên.

Các số này là **giả thuyết**, không dùng để chỉnh độ khó.
