# Sản phẩm: UITERS SIMULATOR

Trang này nói game là gì, cho ai và theo nguyên tắc nào, để quyết định một việc có nên làm hay không. Chi tiết thiết kế ở
[GDD.md](GDD.md) và các file spec; đang làm đến đâu ở [PROJECT_STATUS.md](PROJECT_STATUS.md).

## Là gì, cho ai

- Game online pixel-art về đời sinh viên UIT, chơi miễn phí ngay trên trình duyệt (máy tính và điện thoại), có thêm app
  Android dạng APK. Dự án sinh viên, không phải sản phẩm chính thức của trường.
- Cho sinh viên UIT; tài khoản Google nào cũng vào chơi được. Cũng là bài dự thi, chấm ý tưởng và đồ họa.
- Hai trụ: **gặp nhau** (khuôn viên chung, chat, bạn bè, phòng riêng) và **thi đấu** (minigame, 1v1 online).

## Vòng chơi

1. **Phiên chơi:** gặp bạn, chơi minigame.
2. **Ngày, tuần:** thử thách ngày, điểm danh.
3. **Dài hạn:** ĐRL đưa sinh viên qua bốn năm học đến tốt nghiệp, mở đồ và danh hiệu.

Lần đầu chơi: qua cổng, nhận thẻ sinh viên, nhận áo polo, chơi ván đầu tiên ([GDD.md](GDD.md) §2a).

## Nguyên tắc

- **Phần thưởng biết chờ.** Không chuỗi ngày, không đếm ngược để ép quay lại, không lấy lại thứ đã có. Ngoại lệ duy nhất là
  danh hiệu tuần "Thủ khoa" (GDD §2f).
- **Thưởng chỉ để trang trí.** Không ảnh hưởng bảng xếp hạng hay Elo. ĐRL là tiền tệ duy nhất, chỉ tăng, do máy chủ tính
  ([PROGRESSION.md](PROGRESSION.md) §1).
- **Máy chủ quyết định.** Kết quả online và tiến trình do máy chủ giữ ([SECURITY.md](SECURITY.md)).
- **Nói đúng sự thật.** Không bịa thông tin về trường. NPC chỉ nói điều có thật với người chơi đó; lời thoại do người viết,
  không dùng AI (GDD §2g).
- **An toàn khi gặp người lạ.** Ẩn, chặn, báo cáo luôn có sẵn trên thẻ người chơi.
- **Chơi được trên cả chuột, phím và cảm ứng.**

## Không làm, hoặc để sau

- Chơi một mình có cốt truyện, lưu tiến trình trên máy, chế độ khách (GDD §2).
- Xu, cửa hàng, căng tin, thú nuôi; túi đồ nhiều ô, trao đổi đồ (PROGRESSION §1, GDD §5, PD-034).
- NPC đi lại (PD-010), hội thoại AI (PD-012).
- Đổi mặt bằng khuôn viên hoặc thay art đã duyệt.

Muốn làm một việc trong danh sách này thì hỏi chủ dự án trước. Thứ tự làm việc: "Lộ trình" trong
[PROJECT_STATUS.md](PROJECT_STATUS.md#lộ-trình).
