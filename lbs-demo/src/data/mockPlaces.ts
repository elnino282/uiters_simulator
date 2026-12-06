/**
 * Cung cấp dữ liệu cố định để sinh viên có thể lặp lại cùng một buổi demo.
 * App chọn tọa độ mẫu từ file này và đưa các địa điểm vào bộ lọc trong geoUtils.
 * Tên và tọa độ địa điểm chỉ dùng minh họa.
 */
import type { Place, SimulatedLocation, SimulationSample } from '../types/location';

export const MOCK_PLACES: readonly Place[] = [
  {
    id: 1,
    name: 'Thư viện',
    description: 'Điểm minh họa cho khu đọc và tra cứu tài liệu.',
    latitude: 10.871000,
    longitude: 106.800000,
    category: 'Học tập',
  },
  {
    id: 2,
    name: 'Căn tin',
    description: 'Điểm minh họa cho khu ăn uống.',
    latitude: 10.873000,
    longitude: 106.800000,
    category: 'Ăn uống',
  },
  {
    id: 3,
    name: 'Nhà sách',
    description: 'Điểm minh họa cho nơi bán sách và văn phòng phẩm.',
    latitude: 10.876000,
    longitude: 106.800000,
    category: 'Mua sắm',
  },
];

// Cùng kinh độ để khi chuyển từ A sang B, sinh viên dễ quan sát thay đổi theo trục Bắc–Nam.
export const SIMULATED_LOCATIONS: Record<SimulationSample, SimulatedLocation> = {
  A: { source: 'simulation', sample: 'A', latitude: 10.870000, longitude: 106.800000 },
  B: { source: 'simulation', sample: 'B', latitude: 10.877000, longitude: 106.800000 },
};
