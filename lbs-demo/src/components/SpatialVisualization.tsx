/**
 * Vẽ sơ đồ LBS bằng View và StyleSheet, không tải bản đồ.
 * App cung cấp tọa độ, bán kính và kết quả lọc. geoUtils quy đổi tọa độ thành
 * độ lệch phẳng, còn component đổi đơn vị mét sang kích thước trên màn hình.
 */
import { useState } from 'react';
import { StyleSheet, Text, View } from 'react-native';

import type { Coordinates, NearbyPlacesResult, Place } from '../types/location';
import { haversineDistance, projectLocalOffset } from '../utils/geoUtils';
import { colors, sectionStyles } from './styles';

const PLOT_HEIGHT = 242;
const PLOT_PADDING = 21;
const LOCAL_DISTANCE_METERS = 2_000;
const LEGEND = [
  { color: colors.blue, label: 'Bạn' },
  { color: colors.green, label: 'Trong bán kính' },
  { color: colors.gray, label: 'Ngoài bán kính' },
];

type Props = {
  user: Coordinates | null;
  places: readonly Place[];
  radiusMeters: number;
  result: NearbyPlacesResult | null;
};

/**
 * Chuẩn bị độ lệch và tỉ lệ vẽ cho sơ đồ bán kính quanh người dùng.
 * Chỉ chiếu địa điểm trong phạm vi 2 km để giữ hình vẽ có ý nghĩa khi vị trí thật
 * cách xa vùng minh họa. Một tỉ lệ chung cho hai trục giữ vòng tìm kiếm tròn.
 *
 * @param user Tọa độ người dùng, đặt tại tâm khung.
 * @param places Danh sách điểm minh họa có tọa độ hợp lệ.
 * @param radiusMeters Bán kính tìm kiếm hiện tại.
 * @param width Bề rộng khung đo được từ bố cục React Native.
 * @returns Các điểm có thể vẽ và tỉ lệ đổi từ mét sang điểm ảnh giao diện.
 */
function layoutDiagram(user: Coordinates, places: readonly Place[], radiusMeters: number, width: number) {
  const visiblePlaces = places
    .filter((place) => haversineDistance(user, place) <= LOCAL_DISTANCE_METERS)
    .map((place) => ({ place, ...projectLocalOffset(user, place) }));

  // Cần đủ chỗ cho cả vòng tròn lẫn điểm xa nhất theo từng trục.
  const eastExtent = Math.max(radiusMeters, ...visiblePlaces.map((point) => Math.abs(point.eastMeters)));
  const northExtent = Math.max(radiusMeters, ...visiblePlaces.map((point) => Math.abs(point.northMeters)));
  const scale = Math.min(
    (width / 2 - PLOT_PADDING) / eastExtent,
    (PLOT_HEIGHT / 2 - PLOT_PADDING) / northExtent,
  );
  return { visiblePlaces, scale };
}

export function SpatialVisualization({ user, places, radiusMeters, result }: Props) {
  // useState lưu chiều rộng thực từ onLayout. Khi thiết bị đổi kích thước, sơ đồ được tính lại.
  const [plotWidth, setPlotWidth] = useState(0);
  const diagram = user && plotWidth > PLOT_PADDING * 2
    ? layoutDiagram(user, places, radiusMeters, plotWidth)
    : null;
  const circleRadius = diagram ? radiusMeters * diagram.scale : 0;
  const hiddenCount = diagram ? places.length - diagram.visiblePlaces.length : 0;

  return (
    <View style={sectionStyles.card}>
      <View>
        <Text accessibilityRole="header" style={sectionStyles.title}>Sơ đồ tìm kiếm</Text>
        <Text style={sectionStyles.secondary}>Sơ đồ minh họa theo tọa độ, không phải bản đồ thực tế.</Text>
      </View>

      <View
        accessibilityElementsHidden
        importantForAccessibility="no-hide-descendants"
        onLayout={(event) => setPlotWidth(event.nativeEvent.layout.width)}
        style={styles.plot}
      >
        <View style={styles.horizontalAxis} />
        <View style={styles.verticalAxis} />
        <Text style={styles.north}>↑ Bắc</Text>
        {!user && <Text style={styles.placeholder}>Cần tọa độ để vẽ sơ đồ.</Text>}
        {diagram && (
          <>
            <View
              style={[
                styles.circle,
                {
                  width: circleRadius * 2,
                  height: circleRadius * 2,
                  borderRadius: circleRadius,
                  left: plotWidth / 2 - circleRadius,
                  top: PLOT_HEIGHT / 2 - circleRadius,
                },
              ]}
            />
            {diagram.visiblePlaces.map(({ place, eastMeters, northMeters }) => {
              // Trục x tăng về bên phải. Trục y trên màn hình tăng xuống dưới nên phải đảo hướng Bắc.
              const x = plotWidth / 2 + eastMeters * diagram.scale;
              const y = PLOT_HEIGHT / 2 - northMeters * diagram.scale;
              // Dùng đúng kết quả Haversine từ App để màu không lệch với danh sách.
              const isNearby = result?.places.some((match) => match.id === place.id);
              const alignLeft = x > plotWidth * 0.55;
              return (
                <View key={place.id} style={[styles.anchor, { left: x, top: y }]}>
                  <View style={[styles.placeMarker, { backgroundColor: isNearby ? colors.green : colors.gray }]} />
                  <Text
                    numberOfLines={1}
                    maxFontSizeMultiplier={1.25}
                    style={[styles.placeLabel, alignLeft && styles.placeLabelLeft]}
                  >
                    {place.name}
                  </Text>
                </View>
              );
            })}
            <View style={[styles.userMarker, { left: plotWidth / 2 - 7, top: PLOT_HEIGHT / 2 - 7 }]} />
          </>
        )}
      </View>

      <View style={styles.legend}>
        {LEGEND.map(({ label, color }) => (
          <View key={label} style={styles.legendItem}>
            <View style={[styles.legendDot, { backgroundColor: color }]} />
            <Text style={sectionStyles.secondary}>{label}</Text>
          </View>
        ))}
        <View style={styles.legendItem}>
          <View style={[styles.legendDot, styles.legendCircle]} />
          <Text style={sectionStyles.secondary}>Vùng tìm kiếm</Text>
        </View>
      </View>
      {hiddenCount > 0 && (
        <Text style={sectionStyles.secondary}>
          {hiddenCount} địa điểm cách bạn hơn 2 km và nằm ngoài khung sơ đồ.
        </Text>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  plot: {
    height: PLOT_HEIGHT,
    backgroundColor: '#EFF6FC',
    borderRadius: 13,
    borderWidth: 1,
    borderColor: colors.line,
    justifyContent: 'center',
    alignItems: 'center',
    overflow: 'hidden',
  },
  horizontalAxis: { position: 'absolute', left: 0, right: 0, top: '50%', height: 1, backgroundColor: colors.line },
  verticalAxis: { position: 'absolute', top: 0, bottom: 0, left: '50%', width: 1, backgroundColor: colors.line },
  north: { position: 'absolute', top: 9, left: 10, color: colors.muted, fontSize: 12, fontWeight: '700' },
  placeholder: { color: colors.muted, backgroundColor: '#EFF6FC', padding: 6 },
  circle: {
    position: 'absolute',
    borderWidth: 1.5,
    borderColor: '#6098DB',
    backgroundColor: '#CFE5FD80',
  },
  anchor: { position: 'absolute', width: 0, height: 0 },
  placeMarker: { position: 'absolute', top: -5, left: -5, width: 10, height: 10, borderRadius: 5 },
  placeLabel: {
    position: 'absolute', top: -8, left: 8, width: 79, color: colors.ink,
    fontSize: 11, fontWeight: '700', lineHeight: 16,
  },
  placeLabelLeft: { left: -87, textAlign: 'right' },
  userMarker: {
    position: 'absolute', width: 14, height: 14, borderRadius: 7,
    borderWidth: 2, borderColor: colors.surface, backgroundColor: colors.blue,
  },
  legend: { flexDirection: 'row', alignItems: 'center', flexWrap: 'wrap', columnGap: 12, rowGap: 4 },
  legendItem: { flexDirection: 'row', alignItems: 'center', gap: 5 },
  legendDot: { width: 8, height: 8, borderRadius: 4 },
  legendCircle: { borderColor: colors.blue, borderWidth: 1 },
});
