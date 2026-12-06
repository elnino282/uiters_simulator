/**
 * Định nghĩa dữ liệu dùng chung giữa dịch vụ định vị, thuật toán và giao diện.
 * Các kiểu này tách tọa độ khỏi nguồn vị trí và giúp App nhận biết dữ liệu mô phỏng.
 */
export type Coordinates = {
  /** Vĩ độ tính bằng độ, dương về phía Bắc và nằm trong đoạn [-90, 90]. */
  latitude: number;
  /** Kinh độ tính bằng độ, dương về phía Đông và nằm trong đoạn [-180, 180]. */
  longitude: number;
};

export type SimulationSample = 'A' | 'B';

export type SimulatedLocation = Coordinates & {
  source: 'simulation';
  sample: SimulationSample;
};

export type DeviceLocation = Coordinates & {
  // Hệ điều hành có thể báo tọa độ do trình giả lập hoặc nguồn mô phỏng cung cấp.
  source: 'device' | 'device-simulation';
  /** Bán kính bất định theo thiết bị, tính bằng mét; null nếu thiếu dữ liệu. */
  accuracy: number | null;
  /** Mốc ghi nhận tọa độ, tính bằng mili giây kể từ Unix epoch. */
  timestamp: number | null;
};

export type UserLocation = DeviceLocation | SimulatedLocation;

export type Place = Coordinates & {
  id: number;
  name: string;
  description: string;
  category: string;
};

export type NearbyPlace = Place & { distanceMeters: number };

export type NearbyPlacesResult = {
  places: NearbyPlace[];
  total: number;
  nearest: NearbyPlace | null;
};
