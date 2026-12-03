/**
 * Giữ màu sắc và kiểu khung dùng chung cho màn hình App và các thành phần con.
 * Màu chữ và trạng thái nhất quán giúp đọc các nhãn khi trình chiếu trên màn hình lớn.
 */
import { StyleSheet } from 'react-native';

export const colors = {
  background: '#F0F4F7',
  surface: '#FFFFFF',
  ink: '#14283A',
  muted: '#526779',
  line: '#D8E3EB',
  navy: '#102C41',
  blue: '#155EC2',
  blueSoft: '#E9F3FF',
  green: '#157354',
  greenSoft: '#E6F5ED',
  gray: '#758595',
  warning: '#76501A',
  warningSoft: '#FFF5E3',
  error: '#A32B32',
  errorSoft: '#FFF0F0',
};

export const sectionStyles = StyleSheet.create({
  card: {
    backgroundColor: colors.surface,
    borderColor: colors.line,
    borderRadius: 20,
    borderWidth: 1,
    gap: 14,
    padding: 16,
  },
  title: {
    color: colors.ink,
    fontSize: 19,
    fontWeight: '700',
  },
  secondary: {
    color: colors.muted,
    fontSize: 13,
    lineHeight: 19,
  },
  headingRow: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    justifyContent: 'space-between',
    alignItems: 'center',
    gap: 8,
  },
});
