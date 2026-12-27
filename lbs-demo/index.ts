/**
 * Điểm khởi chạy đưa App vào môi trường React Native của Expo Go hoặc bản build riêng.
 * registerRootComponent đăng ký màn hình gốc và thiết lập môi trường Expo.
 */
import { registerRootComponent } from 'expo';

import App from './App';

registerRootComponent(App);
