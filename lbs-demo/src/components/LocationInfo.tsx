/**
 * Hiển thị các nút chọn nguồn và số đo từ trạng thái App truyền xuống.
 * Giữ việc hiển thị tách khỏi dịch vụ định vị để nút mô phỏng hoạt động độc lập với quyền vị trí.
 */
import { ActivityIndicator, Pressable, StyleSheet, Text, View } from 'react-native';

import type { SimulationSample, UserLocation } from '../types/location';
import { colors, sectionStyles } from './styles';

type Props = {
  location: UserLocation | null;
  loading: boolean;
  error: string | null;
  radiusMeters: number;
  onRequestLocation: () => void;
  onSelectSample: (sample: SimulationSample) => void;
};

export function LocationInfo({
  location,
  loading,
  error,
  radiusMeters,
  onRequestLocation,
  onSelectSample,
}: Props) {
  const sample = location?.source === 'simulation' ? location.sample : null;
  const accuracy = location && location.source !== 'simulation' ? location.accuracy : null;
  const timestamp = location && location.source !== 'simulation' ? location.timestamp : null;
  const sourceLabels = {
    device: 'Vị trí thật',
    'device-simulation': 'Vị trí mô phỏng · Thiết bị',
    simulation: 'Vị trí mô phỏng',
  };
  const status = loading
    ? 'Đang lấy vị trí từ thiết bị…'
    : error ?? (sample ? `Đang dùng tọa độ mẫu ${sample}.` : 'Đã lấy tọa độ từ thiết bị.');

  // Cảnh báo khi độ bất định có thể ảnh hưởng rõ đến bộ lọc theo bán kính đang chọn.
  let accuracyWarning: string | null = null;
  if (location && location.source !== 'simulation') {
    if (accuracy === null) {
      accuracyWarning = 'Thiết bị không cung cấp độ chính xác. Kết quả dựa trên tọa độ nhận được.';
    } else if (accuracy > radiusMeters) {
      accuracyWarning = 'Sai số vị trí lớn hơn bán kính tìm kiếm. Kết quả có thể thay đổi khi vị trí chính xác hơn.';
    }
  }

  return (
    <View style={sectionStyles.card}>
      <View style={sectionStyles.headingRow}>
        <Text accessibilityRole="header" style={sectionStyles.title}>Vị trí của bạn</Text>
        {location && (
          <View style={[styles.sourceBadge, location.source === 'device' && styles.realBadge]}>
            <Text style={styles.sourceText}>{sourceLabels[location.source]}</Text>
          </View>
        )}
      </View>

      <Pressable
        accessibilityRole="button"
        accessibilityState={{ busy: loading, disabled: loading }}
        disabled={loading}
        onPress={onRequestLocation}
        style={({ pressed }) => [styles.primaryButton, (pressed || loading) && styles.pressed]}
      >
        {loading && <ActivityIndicator color={colors.surface} />}
        <Text style={styles.primaryText}>Lấy vị trí hiện tại</Text>
      </Pressable>

      <View style={styles.samples}>
        {(['A', 'B'] as const).map((option) => (
          <Pressable
            key={option}
            accessibilityRole="button"
            accessibilityState={{ selected: option === sample }}
            onPress={() => onSelectSample(option)}
            style={({ pressed }) => [
              styles.sampleButton,
              option === sample && styles.sampleSelected,
              pressed && styles.pressed,
            ]}
          >
            <Text style={[styles.sampleText, option === sample && styles.selectedText]}>
              Mô phỏng {option}
            </Text>
          </Pressable>
        ))}
      </View>

      <Text
        accessibilityLiveRegion="polite"
        style={[sectionStyles.secondary, error && styles.error]}
      >
        {status}
      </Text>

      {location && (
        <View style={styles.metrics}>
          <View style={styles.metric}>
            <Text style={sectionStyles.secondary}>Latitude</Text>
            <Text style={styles.metricValue}>{location.latitude.toFixed(6)}°</Text>
          </View>
          <View style={styles.metric}>
            <Text style={sectionStyles.secondary}>Longitude</Text>
            <Text style={styles.metricValue}>{location.longitude.toFixed(6)}°</Text>
          </View>
          <View style={styles.metric}>
            <Text style={sectionStyles.secondary}>Accuracy</Text>
            <Text style={styles.metricValue}>
              {accuracy === null ? (sample ? 'Không áp dụng' : 'Chưa có dữ liệu') : `±${Math.round(accuracy)} m`}
            </Text>
          </View>
          <View style={styles.metric}>
            <Text style={sectionStyles.secondary}>Timestamp</Text>
            <Text style={styles.timestamp}>
              {timestamp === null
                ? (sample ? 'Tọa độ cố định' : 'Chưa có dữ liệu')
                : new Date(timestamp).toLocaleString('vi-VN')}
            </Text>
          </View>
        </View>
      )}
      {accuracyWarning && <Text style={styles.warning}>{accuracyWarning}</Text>}
    </View>
  );
}

const styles = StyleSheet.create({
  sourceBadge: { backgroundColor: colors.blueSoft, borderRadius: 20, paddingHorizontal: 10, paddingVertical: 5 },
  realBadge: { backgroundColor: colors.greenSoft },
  sourceText: { color: colors.navy, fontSize: 12, fontWeight: '700' },
  primaryButton: {
    flexDirection: 'row',
    justifyContent: 'center',
    alignItems: 'center',
    gap: 9,
    backgroundColor: colors.blue,
    borderRadius: 12,
    padding: 10,
    minHeight: 48,
  },
  primaryText: { color: colors.surface, fontSize: 15, fontWeight: '700', textAlign: 'center' },
  pressed: { opacity: 0.75 },
  samples: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  sampleButton: {
    flexBasis: 110,
    flexGrow: 1,
    minHeight: 44,
    borderWidth: 1,
    borderColor: colors.line,
    justifyContent: 'center',
    padding: 8,
    borderRadius: 12,
  },
  sampleSelected: { backgroundColor: colors.blueSoft, borderColor: colors.blue },
  sampleText: { color: colors.ink, fontSize: 14, fontWeight: '600', textAlign: 'center' },
  selectedText: { color: colors.blue },
  metrics: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  metric: { width: '47%', flexGrow: 1, backgroundColor: colors.background, borderRadius: 10, padding: 9 },
  metricValue: { color: colors.ink, fontSize: 15, fontWeight: '700', fontVariant: ['tabular-nums'] },
  timestamp: { color: colors.ink, fontSize: 13, fontWeight: '600', fontVariant: ['tabular-nums'] },
  error: { color: colors.error, backgroundColor: colors.errorSoft, padding: 10, borderRadius: 10 },
  warning: { color: colors.warning, backgroundColor: colors.warningSoft, padding: 10, borderRadius: 10, lineHeight: 19 },
});
