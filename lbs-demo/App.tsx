/**
 * Điều phối màn hình LBS duy nhất. App nhận thao tác, giữ trạng thái vị trí và bán kính,
 * rồi truyền kết quả của geoUtils cho sơ đồ và danh sách. Các component con lo hiển thị,
 * còn locationService là nơi duy nhất gọi API định vị thiết bị.
 */
import { useEffect, useRef, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';

// StatusBar chỉnh màu chữ hệ thống. SafeArea chừa tai thỏ và vùng điều hướng trên Android/iOS.
import { StatusBar } from 'expo-status-bar';
import { initialWindowMetrics, SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context';

import { LocationInfo } from './src/components/LocationInfo';
import { NearbyPlacesList } from './src/components/NearbyPlacesList';
import { RadiusSelector } from './src/components/RadiusSelector';
import { SpatialVisualization } from './src/components/SpatialVisualization';
import { colors, sectionStyles } from './src/components/styles';
import { MOCK_PLACES, SIMULATED_LOCATIONS } from './src/data/mockPlaces';
import { getCurrentDeviceLocation } from './src/services/locationService';
import type { SimulationSample, UserLocation } from './src/types/location';
import { findNearbyPlaces } from './src/utils/geoUtils';

const DEFAULT_RADIUS_METERS = 500;

type LocationState =
  | { status: 'ready'; position: UserLocation }
  | { status: 'loading' }
  | { status: 'error'; message: string };

const PROCESSING_STAGES = [
  { title: 'INPUT', items: ['Tọa độ người dùng', 'Danh sách địa điểm', 'Bán kính tìm kiếm'] },
  {
    title: 'PROCESSING',
    items: [
      'Location Acquisition',
      'Haversine Distance Calculation',
      'Filtering',
      'Sorting',
    ],
  },
  { title: 'OUTPUT', items: ['Danh sách kết quả', 'Khoảng cách', 'Địa điểm gần nhất'] },
];

export default function App() {
  // useState giữ giá trị giữa các lần render. Bắt đầu bằng A để vào demo ngay mà không hỏi quyền.
  const [locationState, setLocationState] = useState<LocationState>({
    status: 'ready',
    position: SIMULATED_LOCATIONS.A,
  });
  const [radiusMeters, setRadiusMeters] = useState(DEFAULT_RADIUS_METERS);
  const [showExplanation, setShowExplanation] = useState(false);

  // useRef cập nhật ngay mà không chờ render, nên hai lần nhấn sát nhau chỉ tạo một yêu cầu.
  // Mỗi controller cũng đánh dấu yêu cầu mà App còn chấp nhận kết quả.
  const activeRequest = useRef<AbortController | null>(null);

  useEffect(() => {
    // useEffect chỉ dọn yêu cầu khi rời màn hình. Lấy vị trí bắt đầu trong hàm xử lý nút.
    return () => {
      activeRequest.current?.abort();
      activeRequest.current = null;
    };
  }, []);

  /**
   * Bắt đầu một lần thu nhận vị trí thật khi người dùng nhấn nút.
   * Giao diện báo đang chờ. Chỉ yêu cầu còn hiệu lực mới được cập nhật vị trí hoặc lỗi.
   *
   * @returns Promise hoàn tất khi đã xử lý phản hồi, lỗi hoặc bỏ qua yêu cầu cũ.
   */
  async function requestLocation(): Promise<void> {
    if (activeRequest.current) return;
    const request = new AbortController();
    activeRequest.current = request;
    setLocationState({ status: 'loading' });

    try {
      const position = await getCurrentDeviceLocation(request.signal);
      if (activeRequest.current === request && position) {
        setLocationState({ status: 'ready', position });
      }
    } catch (error) {
      if (activeRequest.current === request) {
        const message = error instanceof Error
          ? error.message
          : 'Không thể lấy vị trí. Hãy thử lại hoặc chọn mô phỏng A/B.';
        setLocationState({ status: 'error', message });
      }
    } finally {
      if (activeRequest.current === request) activeRequest.current = null;
    }
  }

  /**
   * Chuyển đầu vào của LBS sang một tọa độ mẫu do người dùng chọn.
   * Bỏ yêu cầu thiết bị cũ trước khi đổi nguồn để kết quả trả về muộn không ghi đè mô phỏng.
   *
   * @param sample Tên tọa độ mẫu A hoặc B.
   */
  function selectSimulation(sample: SimulationSample): void {
    activeRequest.current?.abort();
    activeRequest.current = null;
    setLocationState({ status: 'ready', position: SIMULATED_LOCATIONS[sample] });
  }

  const location = locationState.status === 'ready' ? locationState.position : null;
  // Kết quả được suy ra từ tọa độ và bán kính mới ở mỗi lần render. Với ba điểm,
  // tính trực tiếp giúp tránh giữ thêm trạng thái kết quả có thể bị lệch với đầu vào.
  const result = location ? findNearbyPlaces(location, MOCK_PLACES, radiusMeters) : null;

  return (
    <SafeAreaProvider initialMetrics={initialWindowMetrics}>
      <StatusBar style="light" />
      <SafeAreaView edges={['top']} style={styles.statusBarInset} />
      <SafeAreaView edges={['left', 'right', 'bottom']} style={styles.screen}>
        <ScrollView>
          <View style={styles.header}>
            <View style={styles.headerContent}>
              <Text accessibilityRole="header" style={styles.appName}>Nearby Places Finder</Text>
              <Text style={styles.subtitle}>Location-Based Services Demo</Text>
            </View>
          </View>

          <View style={styles.content}>
            <LocationInfo
              location={location}
              loading={locationState.status === 'loading'}
              error={locationState.status === 'error' ? locationState.message : null}
              radiusMeters={radiusMeters}
              onRequestLocation={requestLocation}
              onSelectSample={selectSimulation}
            />
            <SpatialVisualization
              user={location}
              places={MOCK_PLACES}
              radiusMeters={radiusMeters}
              result={result}
            />
            <RadiusSelector radiusMeters={radiusMeters} onChangeRadius={setRadiusMeters} />
            <NearbyPlacesList result={result} />

            <View style={sectionStyles.card}>
              <Pressable
                accessibilityRole="button"
                accessibilityState={{ expanded: showExplanation }}
                onPress={() => setShowExplanation((visible) => !visible)}
                style={({ pressed }) => [styles.explanationButton, pressed && styles.pressed]}
              >
                <Text style={styles.explanationTitle}>Hệ thống xử lý như thế nào?</Text>
                <Text importantForAccessibility="no" accessible={false} style={styles.expandIcon}>
                  {showExplanation ? '−' : '+'}
                </Text>
              </Pressable>
              {showExplanation && PROCESSING_STAGES.map(({ title, items }) => (
                <View key={title} style={styles.stage}>
                  <Text accessibilityRole="header" style={styles.stageTitle}>{title}</Text>
                  {items.map((item) => <Text key={item} style={sectionStyles.secondary}>{item}</Text>)}
                </View>
              ))}
            </View>
          </View>
        </ScrollView>
      </SafeAreaView>
    </SafeAreaProvider>
  );
}

const styles = StyleSheet.create({
  statusBarInset: { backgroundColor: colors.navy },
  screen: { flex: 1, backgroundColor: colors.background },
  header: { backgroundColor: colors.navy, paddingHorizontal: 20, paddingVertical: 22 },
  headerContent: { width: '100%', maxWidth: 600, alignSelf: 'center', gap: 5 },
  appName: { color: colors.surface, fontSize: 28, fontWeight: '800', letterSpacing: -0.6 },
  subtitle: { color: '#B1D8F3', fontSize: 14, fontWeight: '600', lineHeight: 20 },
  content: {
    gap: 14,
    paddingHorizontal: 14,
    paddingTop: 16,
    paddingBottom: 24,
    width: '100%',
    maxWidth: 628,
    alignSelf: 'center',
  },
  explanationButton: { flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: 44 },
  explanationTitle: { flex: 1, color: colors.ink, fontSize: 17, fontWeight: '700' },
  expandIcon: { color: colors.blue, fontSize: 23, fontWeight: '600' },
  pressed: { opacity: 0.75 },
  stage: { backgroundColor: colors.background, borderRadius: 10, padding: 12, gap: 3 },
  stageTitle: { color: colors.blue, fontSize: 13, fontWeight: '800', letterSpacing: 0.7 },
});
