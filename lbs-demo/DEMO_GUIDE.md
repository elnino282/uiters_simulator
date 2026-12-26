# Kịch bản seminar 6 phút 20 giây

## Chuẩn bị trước khi chiếu

- Chạy `npx expo start` từ thư mục `lbs-demo` và mở project bằng Expo Go SDK 58. Bật dịch vụ vị trí nếu định trình diễn phép đo thật.
- Mở sẵn [locationService.ts](src/services/locationService.ts), [geoUtils.ts](src/utils/geoUtils.ts) và [App.tsx](App.tsx) trong trình soạn thảo. Phóng to chữ trên máy chiếu.
- Nếu cần biểu diễn hộp thoại quyền, dùng lần mở đầu tiên hoặc kiểm tra trạng thái quyền của Expo Go trong Cài đặt trước giờ trình bày. Mô phỏng A/B luôn có thể dùng sau khi đóng hộp thoại hệ thống.
- Để ẩn biểu tượng bánh răng khi trình chiếu, mở **Developer menu** của Expo Go và tắt **Tools button**. [Hướng dẫn của Expo](https://docs.expo.dev/tutorial/create-your-first-app/)

## Trình bày

| Thời gian | Thao tác và đoạn cần chỉ | Lời dẫn và kết quả mong đợi |
| --- | --- | --- |
| **0:00–0:35** | Mở ứng dụng. Chỉ tên ứng dụng, nhãn **Vị trí mô phỏng** và sơ đồ. | “Với tọa độ hiện tại và một bán kính do người dùng chọn, điểm nào gần tôi nhất?” Ba điểm giả lập giúp cả lớp có cùng kết quả. |
| **0:35–1:20** | Nhấn **Lấy vị trí hiện tại**. Nếu hộp thoại xuất hiện, chọn cho phép khi đang dùng ứng dụng. | Chỉ trạng thái đang lấy vị trí rồi chỉ nhãn **Vị trí thật**, Latitude, Longitude, Accuracy và Timestamp nếu có phép đo từ thiết bị thật. Nếu đang xa vùng mẫu, cuộn đến kết quả 0 điểm. Nếu có lỗi hoặc vị trí về chậm, chỉ thông báo hoặc trạng thái đang chờ rồi chuyển sang bước A. |
| **1:20–1:55** | Nhấn **Mô phỏng A**. Cuộn đến **Bán kính tìm kiếm** và chọn **500 m** nếu cần. | A là `10.870000, 106.800000`. Sơ đồ có hai điểm xanh lá. Thư viện **111 m** đứng đầu với nhãn **Gần nhất**, sau đó là Căn tin **334 m**. Nhà sách nằm ngoài vòng. |
| **1:55–2:25** | Cuộn lên, nhấn **Mô phỏng B**, giữ **500 m**, rồi cuộn xuống danh sách. | B dịch về phía Bắc tới `10.877000`. Nhà sách **111 m** đứng đầu và Căn tin **445 m** đứng thứ hai. Thư viện đổi sang màu xám. |
| **2:25–3:10** | Nhấn lại **Mô phỏng A**. Tại **Bán kính tìm kiếm**, lần lượt chọn **100 m**, **300 m** và **1.000 m**. | 100 m cho **0 điểm** vì Thư viện cách khoảng 111 m. 300 m cho **1 điểm**. 1.000 m cho **3 điểm**, lần lượt khoảng 111 m, 334 m và 667 m. Chỉ vào vòng tìm kiếm và các chấm đổi màu sau mỗi lần nhấn. |
| **3:10–3:50** | Cuộn cuối màn hình, mở **Hệ thống xử lý như thế nào?**. Có thể chỉ thêm lệnh `findNearbyPlaces(location, MOCK_PLACES, radiusMeters)` trong **App.tsx**. | **INPUT** gồm tọa độ, ba điểm, bán kính. **PROCESSING** thu nhận vị trí, tính khoảng cách, lọc và sắp xếp. **OUTPUT** là danh sách, khoảng cách và điểm gần nhất. Tọa độ hoặc bán kính đổi thì React render lại và tính đầu ra mới. |
| **3:50–4:45** | Mở **locationService.ts**, tìm `getCurrentDeviceLocation()`. Chỉ ba lệnh Expo và `Promise.race`. | `requestForegroundPermissionsAsync()` xin quyền khi app đang mở. `hasServicesEnabledAsync()` kiểm tra công tắc định vị. `getCurrentPositionAsync()` yêu cầu một phép đo với `Accuracy.High`. Accuracy là bán kính bất định theo mét, timestamp là thời điểm ghi nhận. Demo giới hạn chờ phép đo 15 giây. Quay lại A/B sẽ bỏ qua kết quả đến muộn. |
| **4:45–5:30** | Mở **geoUtils.ts**, chỉ các bước trong `haversineDistance()` và chuỗi `map().filter().sort()` của `findNearbyPlaces()`. | Đổi độ sang radian, tính góc ở tâm, chặn sai số số thực rồi nhân 6.371.000 m. Khoảng cách là chiều dài cung trên bề mặt Trái Đất. `map` tính cho từng điểm, `filter` giữ điểm cách ≤ bán kính, `sort` đưa điểm gần nhất lên đầu. Làm tròn vào lúc hiển thị. |
| **5:30–6:00** | Mở mục **Tích hợp vào project khác** trong **README.md**. Chỉ lệnh `npx expo install expo-location expo-device` và ba file cần sao chép. | Gắn `getCurrentDeviceLocation()` vào nút của ứng dụng. Truyền tọa độ hợp lệ, dữ liệu `Place[]` và bán kính vào `findNearbyPlaces()`. Có thể học và chạy riêng thuật toán TypeScript từ `geoUtils.ts`. |
| **6:00–6:20** | Quay lại app, chọn **A · 500 m** và chỉ nhãn **Gần nhất**. | Tóm tắt quy trình LBS gồm xin quyền, thu tọa độ, tính khoảng cách và lọc theo bán kính. Chuyển nguồn hoặc đổi bán kính là hai thao tác đủ để quan sát mối liên hệ giữa đầu vào và kết quả. |

Nếu quyền bị từ chối hoặc dịch vụ định vị tắt, đọc thông báo trên màn hình rồi nhấn **Mô phỏng A** để tiếp tục đúng mốc. Nếu dùng trình giả lập để thu tọa độ ở bước đầu, chỉ nhãn **Vị trí mô phỏng · Thiết bị** và giải thích nguồn tọa độ.
