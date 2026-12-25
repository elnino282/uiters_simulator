# Số liệu và sức khỏe máy chủ

Số liệu trên trang quản trị lấy từ đâu, tính thế nào và giữ bao lâu (PD-128, PD-122). Trang nằm ở `game/web/admin`,
cách chạy thử ở [NETWORK_DEV.md](NETWORK_DEV.md) mục 13, cách vận hành ở [DEPLOYMENT.md](DEPLOYMENT.md) mục 11.

## 1. Nguyên tắc

- **Múi giờ báo cáo là giờ Việt Nam (UTC+7).** Ngày được lưu bằng số ngày `DailyRules.day_of(unix)`; ngày bắt đầu lúc 0 giờ.
- **Hôm nay chưa hết nên không vào trung bình hay so sánh.** 7, 28 và 90 ngày đều kết thúc ở hôm qua, so với khoảng dài bằng thế ngay trước đó.
- **Dưới 20 người thì ghi số đếm, không ghi phần trăm hay trung vị** (`FEW` trong `lib.js`), kể cả khi mẫu số là số lượt hay số trận: điều kiện là số người đứng sau.
- **Không đọc được thì nói là không đọc được**, không hiện số 0.
- Server chỉ trả số đếm đã gộp; trang tự chia tỷ lệ. Không câu trả lời nào có mã số đo ẩn danh hay mã phòng.
- Số đo ẩn danh và tài khoản là hai nguồn tách rời. Không ghép chúng với nhau: ngày vắng người, so độ dài các lượt vào vẫn có thể đoán ra ai là ai.
- Game không gửi thêm gì để có các số này: chỉ dùng dữ liệu server đã thấy.

## 2. Nguồn dữ liệu

| Nguồn | Nội dung | Ghi khi nào | Giữ bao lâu |
|---|---|---|---|
| Bảng `player_days` | Mỗi tài khoản mỗi ngày: số lần vào, số phút online | Cộng dồn mỗi 5 phút (`ServerActivity`) | 210 ngày, xóa theo tài khoản |
| Bảng `players`, `scores`, `matches`, `match_players`, `friendships`, `drl_events`, `reports`, `blocks` | Tài khoản, lượt chơi đã lưu, trận online, kết bạn, ĐRL, báo cáo, chặn | Khi việc đó xảy ra | Như trong [privacy.html](../game/web/privacy.html) |
| `measure/<ngày>.jsonl` | Một dòng ẩn danh cho mỗi kết nối (PD-122) | Khi kết nối đóng | 90 ngày |
| `health/<ngày>.jsonl` | Một dòng mỗi 5 phút về máy chủ, thêm dòng cảnh báo, khởi động và dừng | Mỗi 5 phút (`ServerHealth`) | 30 ngày |
| `health/errors.json` | Lỗi của máy chủ, gộp theo nội dung (tối đa 60 nhóm) | Khi có lỗi mới, mỗi 5 phút | 30 ngày từ lần cuối |

Hai thư mục `measure/` và `health/` nằm cạnh cơ sở dữ liệu và không vào bản sao lưu. Một tệp trong đó dừng ở 8 MB; mỗi ngày trang chỉ đọc tối đa 20.000 dòng `measure`.

## 3. Danh mục sự kiện

Không có luồng sự kiện riêng. Mỗi việc được ghi một lần, ở nơi server quyết định nó.

| Sự kiện | Ghi vào | Khóa chống trùng |
|---|---|---|
| Tạo tài khoản | `players.created_at` | Mã Google là duy nhất |
| Online trong ngày | `player_days` | (tài khoản, ngày) |
| Lượt chơi một mình, lượt Ghế nóng | `scores` | Mỗi lượt lưu một lần (PD-124) |
| Trận online | `matches`, `match_players` | Một giao dịch cho cả trận |
| Nhận ĐRL | `drl_events` | (tài khoản, nguồn, mã) |
| Kết bạn, chặn, báo cáo | `friendships`, `blocks`, `reports` | (cặp tài khoản); báo cáo gộp |
| Các mốc của một lượt vào | `measure` | Mỗi kết nối một dòng |
| Bắt đầu và xong một lượt | `measure` (`started`, `finished`) | Đếm trong dòng của kết nối |

## 4. Từ điển dữ liệu

**`player_days`** (schema 13): `player_id`, `day`, `visits`, `minutes`, `last_at` (Unix, tròn phút). Khóa chính là (`player_id`, `day`).
Chỉ lưu phút tròn để khó so với độ dài tính bằng giây của số đo ẩn danh hơn. Khi nâng từ schema 12, các ngày cũ được suy ra từ ngày tạo tài khoản,
lượt chơi, trận và ĐRL, với `visits` và `minutes` bằng 0. `meta.activity_since` là ngày đầu tiên server tự ghi trọn (sau khi nâng cấp là ngày hôm sau); trang không so sánh số
người online qua mốc đó và ghi chú bên trên biểu đồ.

**`measure`**: xem `ServerMeasure`. `p` là mã người chỉ sống một ngày, không bao giờ ra khỏi server.

**`health`**, mỗi dòng 5 phút:

| Khóa | Nghĩa |
|---|---|
| `at`, `minutes` | Lúc ghi (Unix), dòng gộp mấy phút |
| `online`, `matches`, `lessons` | Nhiều nhất trong khoảng đó |
| `online_sum` | Tổng số người online của từng phút; chia cho `minutes` ra trung bình |
| `opened`, `logins`, `refused` | Số kết nối mở, lần đăng nhập được, số kết nối có đăng nhập bị từ chối |
| `back` | Tài khoản vào lại trong 150 giây sau khi kết nối đứt mà không phải do người chơi hay trình duyệt đóng; mỗi tài khoản tối đa một lần trong 10 phút. Chuyển sang máy hoặc tab khác cũng bị tính |
| `late`, `gap`, `work` | Số nhịp trễ hơn 50 ms, nhịp chậm nhất (ms), thời gian xử lý vật lý dài nhất (ms) |
| `errors` | Số lỗi của máy chủ, không gồm lỗi do gói tin client gửi (vẫn có trong danh sách lỗi) |
| `mem`, `disk` | MB bộ nhớ tiến trình (chỉ trên Linux), MB ổ đĩa còn trống |
| `ping`, `fps` | Trung vị của người đang online, chỉ khi có ít nhất 5 người |
| `alert`, `on`, `value` | Cảnh báo bắt đầu hoặc kết thúc |
| `posted` | Đã gửi cảnh báo này vào Discord |
| `start`, `planned`, `stop` | Khởi động (có theo kế hoạch hay không), dừng đúng cách |

## 5. Công thức

| Chỉ số | Cách tính |
|---|---|
| Người chơi mỗi ngày (DAU) | Số tài khoản có dòng trong `player_days` của ngày đó; thẻ hiện trung bình các ngày đã hết |
| WAU, MAU | Số tài khoản khác nhau online trong 7 hoặc 30 ngày tính đến ngày đó |
| Độ gắn bó | DAU trung bình chia MAU của ngày cuối đã hết |
| Người mới, người quay lại | Người mới: tạo tài khoản trong ngày. Người quay lại: DAU trừ người mới |
| Dn (D1, D7, D30) | Trong các tài khoản tạo ở những ngày đã chọn và đã qua hết ngày thứ n, phần online **đúng** ngày thứ n |
| Lần vào | Một quãng online; đứt rồi vào lại trong 30 phút vẫn là một lần. Qua 0 giờ thì tính cho ngày đầu |
| Thời gian chơi | Phút online, chia cho người hoặc cho lần vào. Quãng qua 0 giờ được tách cho hai ngày |
| Chơi xong | Lượt xong chia lượt bắt đầu, theo số đo ẩn danh |
| Trận online | Trận có ít nhất hai người thật, tính một lần |
| Có người bỏ | Trận có người rời trước khi kết thúc, chia tổng số trận |
| Ngày bất thường | Lệch khỏi trung vị 28 ngày trước quá max(5, 3 × 1,4826 × MAD); cần ít nhất 14 ngày trước đó. Với số người online chỉ tính ngày server tự ghi, nên có sau khi đã ghi 14 ngày |
| Rớt mạng rồi vào lại | `back` chia `logins` |

## 6. Dữ liệu trùng, trễ và thiếu

- **Mất kết nối, tải lại trang, đăng nhập ở máy khác:** khoảng nghỉ dưới 30 phút không thành lần vào mới, kể cả khi server vừa khởi động lại.
- **Server dừng đột ngột:** mất tối đa 5 phút online chưa ghi và các dòng `measure` của kết nối đang mở. Trước một bản cập nhật có thông báo, phần online được ghi ngay.
- **Cơ sở dữ liệu bận:** phần chưa ghi được giữ lại và ghi ở lần sau, một lần.
- **Lượt chơi lưu muộn sau khi mất mạng:** nằm ở ngày server nhận. Câu trả lời của trang được giữ 2 phút rồi tính lại, nên số của hôm qua vẫn đúng lên.
- **Xóa tài khoản:** các ngày, lượt chơi và ĐRL của tài khoản đó mất theo, nên số cũ có thể giảm nhẹ.

## 7. Cảnh báo

`HealthRules` xem mỗi phút một lần. Cảnh báo hiện trên trang và gửi vào `#admin-log` (`DISCORD_MOD_WEBHOOK_URL`), tối đa một lần mỗi giờ cho
mỗi loại, kể cả khi server sập rồi chạy lại nhiều lần, và chỉ có số của cả máy chủ. Cảnh báo bắt đầu lại trong giờ đó được gửi khi hết giờ, nếu vẫn còn. Cảnh báo hết sau 10 phút bình thường.

| Cảnh báo | Khi |
|---|---|
| Máy chủ bị khựng | Từ 30 nhịp trễ hơn 50 ms mỗi phút, 3 phút liền |
| Nhiều người rớt mạng | Trong 10 phút có từ 5 người vào lại, và bằng ít nhất một phần năm số người online |
| Đăng nhập bị từ chối nhiều | Trong 10 phút có từ 10 kết nối, và nhiều hơn số lần vào được |
| Máy chủ báo lỗi | Từ 5 lỗi trong 10 phút |
| Bộ nhớ, ổ đĩa sắp đầy | Từ 600 MB trong 5 phút; còn dưới 1 GB |
| Cơ sở dữ liệu không trả lời | 3 phút liền |
| Khởi động lại ngoài kế hoạch | Server khởi động mà không do cập nhật, quay lại bản cũ hay phục hồi dữ liệu |

**Chưa thấy được:** server sập hẳn thì không tự báo được, chỉ báo khi chạy lại. Bản phát hành của Godot không báo lỗi lúc chạy của GDScript.
Lỗi và phiên bản ở máy người chơi không được thu thập, theo quyết định của chủ dự án.

## 8. Hiệu năng

- Mỗi khung hình chỉ chạy một truy vấn, mỗi lúc chỉ tính một trang; tệp được đọc ở luồng khác, mỗi lần một ngày để không đầy bộ nhớ; câu trả lời giữ 2 phút.
- Ba chỉ mục phục vụ khoảng ngày: `scores_by_time`, `matches_by_end`, `drl_by_time`.
- Đo trên máy Mac M5 Pro với dữ liệu giả, 90 ngày và 90 ngày trước đó: truy vấn chậm nhất 20 ms với 2.000 tài khoản, 77 ms với 8.000. VPS chậm hơn và chưa được đo.
- Trang chỉ hỏi lại phần "Ngay lúc này" mỗi 20 giây khi đang mở, lấy từ bộ nhớ, và việc đó không kéo dài phiên đăng nhập.
