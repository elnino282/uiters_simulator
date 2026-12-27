/**
 * Chứa phép tính địa lý thuần TypeScript để học và tái sử dụng mà không cần Expo.
 * locationService dùng hàm kiểm tra tọa độ; App dùng kết quả lọc cho danh sách
 * và SpatialVisualization dùng phép chiếu cục bộ để vẽ sơ đồ.
 */
import type { Coordinates, NearbyPlacesResult, Place } from '../types/location';

const EARTH_RADIUS_METERS = 6_371_000;
const DEGREES_TO_RADIANS = Math.PI / 180;

/**
 * Kiểm tra dữ liệu đầu vào của LBS trước khi dùng trong phép tính địa lý.
 *
 * @param point Tọa độ theo độ, có thể đến từ thiết bị hoặc dữ liệu địa điểm.
 * @returns true nếu hai giá trị hữu hạn và nằm trong phạm vi kinh độ, vĩ độ.
 */
export function isValidCoordinates(point: Coordinates): boolean {
  return (
    Number.isFinite(point.latitude) &&
    Number.isFinite(point.longitude) &&
    Math.abs(point.latitude) <= 90 &&
    Math.abs(point.longitude) <= 180
  );
}

/**
 * Dùng công thức Haversine để ước tính độ dài cung ngắn nhất trên bề mặt Trái Đất.
 * LBS dùng khoảng cách địa lý này để lọc theo bán kính. Tính khoảng cách theo đường
 * đi cần thêm dữ liệu tuyến đường.
 *
 * @param pointA Tọa độ hợp lệ của điểm thứ nhất theo độ.
 * @param pointB Tọa độ hợp lệ của điểm thứ hai theo độ.
 * @returns Khoảng cách chưa làm tròn, tính bằng mét.
 */
export function haversineDistance(pointA: Coordinates, pointB: Coordinates): number {
  // Bước 1: Các hàm lượng giác nhận radian, nên đổi vĩ độ và độ chênh tọa độ.
  const latitudeA = pointA.latitude * DEGREES_TO_RADIANS;
  const latitudeB = pointB.latitude * DEGREES_TO_RADIANS;
  const deltaLatitude = (pointB.latitude - pointA.latitude) * DEGREES_TO_RADIANS;
  const deltaLongitude = (pointB.longitude - pointA.longitude) * DEGREES_TO_RADIANS;

  // Bước 2: Kết hợp độ chênh Bắc–Nam và Đông–Tây, có hiệu chỉnh theo vĩ độ.
  const haversine =
    Math.sin(deltaLatitude / 2) ** 2 +
    Math.cos(latitudeA) * Math.cos(latitudeB) * Math.sin(deltaLongitude / 2) ** 2;

  // Bước 3: Chặn sai số số thực để hai căn bậc hai nhận giá trị trong [0, 1].
  const clampedHaversine = Math.max(0, Math.min(1, haversine));
  const centralAngle = 2 * Math.atan2(
    Math.sqrt(clampedHaversine),
    Math.sqrt(1 - clampedHaversine),
  );

  // Bước 4: Đổi góc ở tâm thành độ dài cung bằng bán kính trung bình của Trái Đất.
  return EARTH_RADIUS_METERS * centralAngle;
}

/**
 * Thực hiện truy vấn địa điểm lân cận theo bán kính quanh người dùng.
 * Tính, lọc và sắp xếp với số đo đầy đủ để giữ đúng thứ tự và ranh giới tìm kiếm.
 *
 * @param user Tọa độ người dùng đã qua kiểm tra.
 * @param places Danh sách địa điểm có tọa độ hợp lệ.
 * @param radiusMeters Bán kính tìm kiếm tính bằng mét.
 * @returns Kết quả đã sắp xếp, tổng số điểm và địa điểm gần nhất nếu có.
 */
export function findNearbyPlaces(
  user: Coordinates,
  places: readonly Place[],
  radiusMeters: number,
): NearbyPlacesResult {
  const matches = places
    // map tạo mảng mới, giữ thông tin gốc và bổ sung khoảng cách ở mỗi phần tử.
    .map((place) => ({ ...place, distanceMeters: haversineDistance(user, place) }))
    // filter giữ điểm nằm trong hoặc đúng trên ranh giới tìm kiếm.
    .filter((place) => place.distanceMeters <= radiusMeters)
    // sort đổi thứ tự trong mảng vừa lọc. Khoảng cách nhỏ nhất nằm ở đầu.
    .sort((first, second) => first.distanceMeters - second.distanceMeters);

  return { places: matches, total: matches.length, nearest: matches[0] ?? null };
}

/**
 * Xấp xỉ vị trí của một địa điểm gần trên mặt phẳng cục bộ, lấy người dùng làm gốc.
 * Dùng vĩ độ giữa hai điểm để ước lượng độ co của kinh tuyến. Phép chiếu chỉ phục vụ
 * vẽ sơ đồ LBS trong phạm vi nhỏ. Bộ lọc tính khoảng cách bằng Haversine.
 *
 * @param origin Tọa độ người dùng, sẽ nằm ở tâm sơ đồ.
 * @param point Tọa độ địa điểm gần gốc.
 * @returns Độ lệch tính bằng mét theo hướng Đông và Bắc từ tâm sơ đồ.
 */
export function projectLocalOffset(origin: Coordinates, point: Coordinates) {
  const deltaLatitude = (point.latitude - origin.latitude) * DEGREES_TO_RADIANS;
  // Chọn chênh lệch kinh độ ngắn nhất kể cả khi đi qua kinh tuyến ±180°.
  const deltaLongitude = ((point.longitude - origin.longitude + 540) % 360 - 180)
    * DEGREES_TO_RADIANS;
  const meanLatitude = (point.latitude + origin.latitude) / 2 * DEGREES_TO_RADIANS;

  return {
    eastMeters: EARTH_RADIUS_METERS * deltaLongitude * Math.cos(meanLatitude),
    northMeters: EARTH_RADIUS_METERS * deltaLatitude,
  };
}
