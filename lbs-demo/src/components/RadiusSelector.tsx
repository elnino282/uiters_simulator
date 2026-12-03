/**
 * Hiển thị bốn bán kính cho truy vấn LBS và gửi lựa chọn về App.
 * Bán kính tập trung ở App để nút, danh sách và vòng tròn luôn dùng cùng giá trị.
 */
import { Pressable, StyleSheet, Text, View } from 'react-native';

import { colors, sectionStyles } from './styles';

const RADIUS_OPTIONS = [
  { meters: 100, label: '100 m' },
  { meters: 300, label: '300 m' },
  { meters: 500, label: '500 m' },
  { meters: 1000, label: '1.000 m' },
];

type Props = {
  radiusMeters: number;
  onChangeRadius: (radiusMeters: number) => void;
};

export function RadiusSelector({ radiusMeters, onChangeRadius }: Props) {
  return (
    <View style={sectionStyles.card}>
      <Text accessibilityRole="header" style={sectionStyles.title}>Bán kính tìm kiếm</Text>
      <View style={styles.options}>
        {RADIUS_OPTIONS.map(({ meters, label }) => {
          const selected = meters === radiusMeters;
          return (
            <Pressable
              key={meters}
              accessibilityRole="button"
              accessibilityLabel={`Bán kính ${label}`}
              accessibilityState={{ selected }}
              onPress={() => onChangeRadius(meters)}
              style={({ pressed }) => [
                styles.option,
                selected && styles.selected,
                pressed && styles.pressed,
              ]}
            >
              <Text style={[styles.label, selected && styles.selectedLabel]}>{label}</Text>
            </Pressable>
          );
        })}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  options: { flexDirection: 'row', flexWrap: 'wrap', gap: 6 },
  option: {
    minHeight: 44,
    flexBasis: 58,
    flexGrow: 1,
    justifyContent: 'center',
    borderWidth: 1,
    borderColor: colors.line,
    borderRadius: 10,
    paddingHorizontal: 4,
    paddingVertical: 6,
  },
  selected: { backgroundColor: colors.navy, borderColor: colors.navy },
  label: { color: colors.ink, fontSize: 13, fontWeight: '700', textAlign: 'center' },
  selectedLabel: { color: colors.surface },
  pressed: { opacity: 0.75 },
});
