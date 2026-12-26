/**
 * Trình bày kết quả mà geoUtils đã lọc và sắp xếp, nhận qua App.
 * Component chỉ định dạng số đo theo mét và phân biệt hai tình huống thiếu vị trí, không có kết quả.
 */
import { StyleSheet, Text, View } from 'react-native';

import type { NearbyPlacesResult } from '../types/location';
import { colors, sectionStyles } from './styles';

export function NearbyPlacesList({ result }: { result: NearbyPlacesResult | null }) {
  return (
    <View style={sectionStyles.card}>
      <View style={sectionStyles.headingRow}>
        <Text accessibilityRole="header" style={sectionStyles.title}>Địa điểm lân cận</Text>
        {result && (
          <Text accessibilityLiveRegion="polite" style={styles.count}>{result.total} địa điểm</Text>
        )}
      </View>

      {!result && <Text style={sectionStyles.secondary}>Kết quả sẽ xuất hiện khi có tọa độ.</Text>}
      {result?.total === 0 && (
        <View style={styles.empty}>
          <Text style={styles.name}>Không tìm thấy địa điểm trong bán kính.</Text>
          <Text style={sectionStyles.secondary}>Hãy tăng bán kính hoặc chọn vị trí mô phỏng khác.</Text>
        </View>
      )}

      {result?.places.map((place) => (
        <View key={place.id} style={styles.place}>
          <View style={styles.details}>
            <View style={styles.placeHeading}>
              <Text style={styles.name}>{place.name}</Text>
              {result.nearest?.id === place.id && <Text style={styles.nearest}>Gần nhất</Text>}
            </View>
            <Text style={sectionStyles.secondary}>{place.category}</Text>
          </View>
          {/* Chỉ làm tròn ở đây, sau khi thuật toán đã lọc và sắp xếp bằng số đo đầy đủ. */}
          <Text style={styles.distance}>
            {Math.round(place.distanceMeters).toLocaleString('vi-VN')} m
          </Text>
        </View>
      ))}

      <Text style={sectionStyles.secondary}>
        Dữ liệu địa điểm giả lập. Khoảng cách tính theo cung trên bề mặt Trái Đất.
      </Text>
    </View>
  );
}

const styles = StyleSheet.create({
  count: {
    color: colors.green, backgroundColor: colors.greenSoft, fontSize: 13,
    fontWeight: '700', borderRadius: 20, paddingHorizontal: 10, paddingVertical: 5,
  },
  empty: { padding: 12, gap: 4, backgroundColor: colors.background, borderRadius: 10 },
  place: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
    borderTopWidth: 1,
    borderTopColor: colors.line,
    paddingTop: 12,
  },
  details: { flex: 1, gap: 2 },
  placeHeading: { flexDirection: 'row', alignItems: 'center', flexWrap: 'wrap', gap: 6 },
  name: { color: colors.ink, fontSize: 16, fontWeight: '700' },
  nearest: {
    color: colors.green, backgroundColor: colors.greenSoft, fontSize: 11,
    fontWeight: '700', borderRadius: 12, paddingHorizontal: 7, paddingVertical: 3,
  },
  distance: { color: colors.blue, fontSize: 17, fontWeight: '700', fontVariant: ['tabular-nums'] },
});
