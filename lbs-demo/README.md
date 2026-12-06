# Nearby Places Finder – LBS Demo

Ứng dụng một màn hình dùng trong seminar **Location-based Services for Mobile Devices**. Người học chọn tọa độ thiết bị hoặc tọa độ mô phỏng A/B, đổi bán kính, rồi quan sát vòng tìm kiếm và thứ tự địa điểm thay đổi. Ba địa điểm trong ứng dụng là dữ liệu giả lập.

## Mục tiêu học tập

- Xin quyền định vị khi ứng dụng đang mở và đọc một lần vị trí theo yêu cầu.
- Đọc latitude, longitude, accuracy và timestamp để hiểu nguồn và mức bất định của dữ liệu vị trí.
- Tự triển khai Haversine và truy vấn địa điểm theo khoảng cách.
- Quan sát cách React cập nhật sơ đồ và kết quả khi đầu vào thay đổi.

## Công nghệ

Project dùng template `blank-typescript` với Expo SDK 58, React Native 0.88, TypeScript, React Hooks và React Native `StyleSheet`. Expo quản lý cấu hình native. `expo-status-bar` và `react-native-safe-area-context` xử lý thanh trạng thái và vùng an toàn trên màn hình. Các mô-đun này dùng được trong Expo Go SDK 58. [Tài liệu Expo SDK 58](https://docs.expo.dev/versions/v58.0.0/)

`expo-location` (~58.0.24) nối ứng dụng với dịch vụ định vị Android/iOS. Demo yêu cầu một phép đo khi người dùng nhấn **Lấy vị trí hiện tại**. Tọa độ dùng ngay trong bộ nhớ để tính kết quả. Ứng dụng không lưu lịch sử, gửi tọa độ đến máy chủ, đăng ký định vị nền hay yêu cầu khóa API. [Tài liệu chính thức của expo-location](https://docs.expo.dev/versions/latest/sdk/location/)

`expo-device` cung cấp cờ `isDevice` để ghi đúng nhãn nguồn khi tọa độ đến từ trình giả lập. [Tài liệu expo-device](https://docs.expo.dev/versions/v58.0.0/sdk/device/#deviceisdevice)

## Cấu trúc chính

```text
lbs-demo/
├── App.tsx                         # Điều phối vị trí, bán kính và kết quả
├── index.ts                        # Đăng ký App với Expo
├── app.json                        # Tên ứng dụng và cấu hình Expo
├── src/
│   ├── components/
│   │   ├── LocationInfo.tsx         # Nút chọn nguồn, tọa độ, trạng thái
│   │   ├── SpatialVisualization.tsx # Sơ đồ tọa độ và vòng bán kính
│   │   ├── RadiusSelector.tsx       # Nút chọn bán kính
│   │   ├── NearbyPlacesList.tsx     # Kết quả theo thứ tự gần đến xa
│   │   └── styles.ts               # Màu sắc và kiểu khung dùng chung
│   ├── services/locationService.ts   # Gọi API định vị foreground
│   ├── utils/geoUtils.ts             # Kiểm tra, tính và chiếu tọa độ
│   ├── data/mockPlaces.ts            # Ba địa điểm và hai tọa độ mẫu
│   └── types/location.ts            # Kiểu vị trí, địa điểm, kết quả
├── README.md
└── DEMO_GUIDE.md
```

## Cài đặt và chạy

1. Cài **Node.js 24 LTS** bằng trình cài đặt cho hệ điều hành của bạn. Mở terminal mới, chạy `node -v` và `npm -v` để kiểm tra. Expo SDK 58 yêu cầu ít nhất Node.js 22.13. [Tải Node.js](https://nodejs.org/en/download), [yêu cầu Expo SDK 58](https://docs.expo.dev/versions/v58.0.0/#each-expo-sdk-version-depends-on-a-react-native-version)
2. Cài **Expo Go dành cho SDK 58** qua Google Play hoặc App Store. Nếu cửa hàng đã sang SDK khác, kiểm tra bản phù hợp cho Android hoặc máy giả lập từ trang tải của Expo. [Tải Expo Go](https://expo.dev/go), [xử lý lỗi lệch SDK](https://docs.expo.dev/troubleshooting/expo-go-version-mismatch/)
3. Từ thư mục chứa project, chạy:

   ```bash
   cd lbs-demo
   npm ci
   npx expo start
   ```

   `npm ci` cài đúng các phiên bản trong `package-lock.json`. Trên Windows PowerShell, nếu chính sách chặn script `npm.ps1` hoặc `npx.ps1`, dùng `npm.cmd ci` và `npx.cmd expo start`.

4. Kết nối điện thoại và máy tính với cùng Wi-Fi. Trên **Android**, mở Expo Go và dùng chức năng quét QR. Trên **iOS**, chạy `npx expo login` trên máy tính, đăng nhập cùng tài khoản Expo trong Expo Go, rồi dùng Camera quét QR. Đăng nhập phục vụ công cụ Expo Go trên iOS. Màn hình demo không có tính năng đăng nhập. [Hướng dẫn kết nối thiết bị](https://docs.expo.dev/get-started/start-developing/), [đăng nhập Expo Go trên iOS](https://docs.expo.dev/troubleshooting/expo-go-sign-in-required/)
5. Với Android Emulator hoặc iOS Simulator đã cài Expo Go phù hợp, nhấn **A** hoặc **I** trong terminal. iOS Simulator cần macOS. Nếu mạng Wi-Fi chặn kết nối giữa hai thiết bị, thử khởi động lại bằng `npx expo start --tunnel` rồi quét QR mới. [Hướng dẫn chạy Expo](https://docs.expo.dev/get-started/start-developing/)

Ứng dụng mở ở **Vị trí mô phỏng A · 500 m**. Để thử định vị, bật dịch vụ **Vị trí** của thiết bị, nhấn **Lấy vị trí hiện tại** và cấp quyền khi được hỏi. Để quay lại tọa độ mẫu, nhấn **Mô phỏng A** hoặc **Mô phỏng B**.

## Luồng Input – Processing – Output

| Giai đoạn | Dữ liệu và thao tác |
| --- | --- |
| Input | Tọa độ người dùng theo độ, ba địa điểm trong `mockPlaces.ts`, bán kính tính bằng mét. |
| Processing | Location Acquisition lấy điểm từ thiết bị hoặc chọn mẫu. Haversine tính khoảng cách đến từng điểm. Filtering giữ điểm có khoảng cách ≤ bán kính. Sorting xếp các điểm theo khoảng cách tăng dần. |
| Output | Danh sách kèm khoảng cách, tổng số điểm, điểm gần nhất và sơ đồ dùng cùng kết quả lọc. |

`App.tsx` dùng `useState` cho vị trí và bán kính. Thay đổi một trong hai giá trị làm React render lại, gọi `findNearbyPlaces()` với đầu vào mới và cập nhật cả sơ đồ lẫn danh sách.

### Các hàm cần đọc

| Hàm | Vai trò |
| --- | --- |
| [`getCurrentDeviceLocation(signal?)`](src/services/locationService.ts) | Gọi `requestForegroundPermissionsAsync()`, dùng `canAskAgain` để hướng dẫn sau khi từ chối quyền, kiểm tra `hasServicesEnabledAsync()` rồi đo bằng `getCurrentPositionAsync()`. |
| [`isValidCoordinates(point)`](src/utils/geoUtils.ts) | Kiểm tra giá trị hữu hạn và đúng phạm vi vĩ độ, kinh độ. |
| [`haversineDistance(pointA, pointB)`](src/utils/geoUtils.ts) | Đổi độ sang radian, tính góc ở tâm bằng Haversine và nhân bán kính Trái Đất 6.371.000 m. Chặn giá trị trung gian về đoạn [0, 1] trước khi lấy căn. |
| [`findNearbyPlaces(user, places, radiusMeters)`](src/utils/geoUtils.ts) | Dùng `map()` để bổ sung khoảng cách, `filter()` để chọn điểm trong bán kính và `sort()` để xếp thứ tự. Trả về `places`, `total` và `nearest` (`null` nếu không có điểm). |
| [`projectLocalOffset(origin, point)`](src/utils/geoUtils.ts) | Ước lượng độ lệch Đông và Bắc theo mét để vẽ sơ đồ gần người dùng. |

`getCurrentPositionAsync()` dùng `Accuracy.High` để yêu cầu mức chính xác cao. Accuracy trả về là bán kính bất định do thiết bị ước tính. Ứng dụng cảnh báo nếu thiếu số đo hoặc nếu bán kính sai số lớn hơn bán kính tìm kiếm. Timestamp là thời điểm tọa độ được đo, hiển thị theo giờ thiết bị. App chờ phép đo tối đa 15 giây sau khi đã xử lý quyền và kiểm tra dịch vụ. Khi chuyển sang mô phỏng, App bỏ qua phản hồi đang chờ của yêu cầu cũ.

### Kết quả để đối chiếu

| Vị trí | Bán kính | Kết quả theo thứ tự |
| --- | ---: | --- |
| A | 500 m | Thư viện 111 m, Căn tin 334 m |
| B | 500 m | Nhà sách 111 m, Căn tin 445 m |
| A | 100 m | 0 địa điểm |
| A | 300 m | Thư viện 111 m |
| A | 1.000 m | Thư viện 111 m, Căn tin 334 m, Nhà sách 667 m |

Hai tọa độ trùng nhau cho khoảng cách **0 m**. Việc lọc và sắp xếp dùng số đo đầy đủ, còn danh sách làm tròn khi hiển thị.

## Tích hợp vào project khác

1. Trong project Expo đích, chạy `npx expo install expo-location expo-device` để chọn các bản khớp SDK. Sao chép `src/types/location.ts`, `src/utils/geoUtils.ts` và `src/services/locationService.ts`, giữ cấu trúc tương đối để các import hoạt động.
2. Trong hàm xử lý nút, dùng `await getCurrentDeviceLocation()` bên trong `try/catch`. Hiển thị lỗi từ `error.message` nếu có. Có thể truyền `AbortController.signal` và gọi `abort()` khi rời màn hình. Bỏ qua kết quả `null` khi yêu cầu đã bị hủy.
3. Với kết quả hợp lệ, truyền tọa độ, danh sách `Place[]` và bán kính tính bằng mét vào `findNearbyPlaces(position, places, radiusMeters)`. Bạn có thể sao chép riêng `geoUtils.ts` và `types/location.ts` để dùng thuật toán trong project TypeScript độc lập.
4. Khi tạo bản native riêng bằng Expo, khai báo thông điệp xin quyền foreground qua `locationWhenInUsePermission` trong config plugin `expo-location`, như [app.json](app.json). Expo Go dùng thông điệp quyền do bản Expo Go cài sẵn cung cấp. [Cấu hình Expo Location](https://docs.expo.dev/versions/v58.0.0/sdk/location/#configuration-in-app-config)

## Giới hạn của demo

- Haversine tính độ dài cung trên mô hình Trái Đất hình cầu. Ứng dụng không quy đổi ra quãng đường đi bộ hoặc lái xe.
- Sơ đồ minh họa dùng phép chiếu gần đúng quanh người dùng. Điểm cách hơn 2 km được thông báo ngoài khung. Khi trình diễn ở xa vùng dữ liệu mẫu, truy vấn với vị trí thiết bị thường trả về 0 điểm.
- Chất lượng phép đo tùy thiết bị, quyền hệ thống và môi trường. Vị trí lấy từ trình giả lập hoặc được hệ điều hành báo là mô phỏng có nhãn **Vị trí mô phỏng · Thiết bị**.

Kịch bản từng thao tác và mốc thời gian nằm trong [DEMO_GUIDE.md](DEMO_GUIDE.md).
