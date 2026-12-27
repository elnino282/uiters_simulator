/**
 * Thu nhận vị trí thiết bị để App sử dụng mà không phải gọi trực tiếp API hệ điều hành.
 * expo-location nối JavaScript với dịch vụ định vị của Android/iOS. expo-device nhận
 * biết trình giả lập để App ghi đúng nguồn. geoUtils kiểm tra tọa độ trước khi trả về.
 */
import { isDevice } from 'expo-device';
import * as Location from 'expo-location';

import type { DeviceLocation } from '../types/location';
import { isValidCoordinates } from '../utils/geoUtils';

const FIX_TIMEOUT_MS = 15_000;

// Phân biệt lỗi có thông báo do demo tạo với lỗi nhận từ API của thiết bị.
class LocationAcquisitionError extends Error {}

/**
 * Xin quyền khi ứng dụng đang mở, kiểm tra dịch vụ, rồi yêu cầu một lần đo vị trí.
 * App gọi hàm này khi người dùng nhấn nút. Đây là giai đoạn Location Acquisition.
 * Các lỗi được chuyển thành thông báo tiếng Việt để App có thể hiển thị trực tiếp.
 *
 * @param signal Tín hiệu tùy chọn cho biết App đã bỏ yêu cầu, ví dụ khi chuyển sang A/B.
 * @returns Vị trí thiết bị hợp lệ, hoặc null nếu yêu cầu đã bị bỏ.
 * @throws Lỗi quyền truy cập, dịch vụ định vị, tọa độ, quá hạn hoặc lỗi API.
 */
export async function getCurrentDeviceLocation(signal?: AbortSignal): Promise<DeviceLocation | null> {
  // Giữ thông báo đúng với bước API gặp lỗi, kể cả khi API từ chối Promise.
  let errorMessage = 'Không thể kiểm tra quyền định vị. Hãy thử lại hoặc chọn mô phỏng A/B.';
  let timeout: ReturnType<typeof setTimeout> | undefined;

  try {
    if (signal?.aborted) return null;

    // Quyền foreground cho phép lấy vị trí khi app đang mở.
    const permission = await Location.requestForegroundPermissionsAsync();
    if (signal?.aborted) return null;
    if (!permission.granted) {
      const message = permission.canAskAgain
        ? 'Bạn đã từ chối quyền định vị. Hãy thử lại hoặc chọn mô phỏng A/B.'
        : 'Thiết bị không thể hỏi lại quyền. Hãy cấp quyền vị trí cho Expo Go hoặc ứng dụng trong Cài đặt, hoặc chọn mô phỏng A/B.';
      throw new LocationAcquisitionError(message);
    }

    errorMessage = 'Không thể kiểm tra dịch vụ định vị. Hãy thử lại hoặc chọn mô phỏng A/B.';
    const servicesEnabled = await Location.hasServicesEnabledAsync();
    if (signal?.aborted) return null;
    if (!servicesEnabled) {
      throw new LocationAcquisitionError('Dịch vụ định vị đang tắt. Hãy bật Vị trí trong Cài đặt hoặc chọn mô phỏng A/B.');
    }

    errorMessage = 'Không thể lấy vị trí hiện tại. Hãy thử lại hoặc chọn mô phỏng A/B.';
    // Bắt đầu đếm sau hộp thoại xin quyền để người dùng có đủ thời gian phản hồi.
    // Expo cung cấp phép đo một lần, nên timeout chỉ giới hạn thời gian App chờ.
    const timeLimit = new Promise<null>((resolve) => {
      timeout = setTimeout(() => resolve(null), FIX_TIMEOUT_MS);
    });
    const position = await Promise.race([
      Location.getCurrentPositionAsync({
        // High yêu cầu mức định vị cao; accuracy trả về vẫn phụ thuộc vào thiết bị.
        accuracy: Location.Accuracy.High,
        // Android dùng false để demo tự báo trạng thái và tránh hộp thoại cải thiện độ chính xác.
        mayShowUserSettingsDialog: false,
      }),
      timeLimit,
    ]);
    if (signal?.aborted) return null;
    if (!position) {
      throw new LocationAcquisitionError('Định vị quá 15 giây. Hãy thử lại hoặc chọn mô phỏng A/B.');
    }

    // Latitude chỉ hướng Bắc–Nam; longitude chỉ hướng Đông–Tây, đều tính theo độ.
    const { latitude, longitude, accuracy } = position.coords;
    if (!isValidCoordinates({ latitude, longitude })) {
      throw new LocationAcquisitionError('Thiết bị trả về tọa độ không hợp lệ. Hãy thử lại hoặc chọn mô phỏng A/B.');
    }

    // Accuracy là bán kính sai số tính bằng mét. Timestamp là thời điểm thiết bị đo.
    // Giữ null nếu hệ điều hành không có số đo hợp lệ để giao diện báo thiếu dữ liệu.
    return {
      // Một số trình giả lập cung cấp tọa độ mà hệ điều hành không đánh dấu mocked.
      source: !isDevice || position.mocked ? 'device-simulation' : 'device',
      latitude,
      longitude,
      accuracy: accuracy !== null && Number.isFinite(accuracy) && accuracy >= 0 ? accuracy : null,
      timestamp: Number.isFinite(position.timestamp) && Number.isFinite(new Date(position.timestamp).getTime())
        ? position.timestamp
        : null,
    };
  } catch (error) {
    if (signal?.aborted) return null;
    // Lỗi nghiệp vụ do demo tạo có thông báo sẵn. Lỗi của API được giải thích theo bước gọi.
    if (error instanceof LocationAcquisitionError) {
      throw error;
    }
    throw new Error(errorMessage);
  } finally {
    clearTimeout(timeout);
  }
}
