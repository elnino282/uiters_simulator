# UIT 8-Ball Pool (PD-102, PD-103)

Minigame bida 8 bi nhìn từ trên xuống ở bốn bàn bida Tòa A tầng 2: đấu máy ba mức và bạn bè 1v1 online do server chạy
trận. Trạng thái: **mới có thiết kế, chưa có code**. PD-102 (module, vật lý, luật, máy, điểm vào) và PD-103 (online) đang
`Proposed`; chỉ làm phần nào đã được chấp nhận. Bốn bàn hiện vẫn là `InspectableSpot` báo "sắp có" (PD-093).

Chủ dự án đã chốt: giữ độ phân giải 640×360 như mọi minigame (khung Figma 1280×720 là bản 2×); online bản đầu là 1v1 tại
bàn, có giữ chỗ khi rớt mạng và đấu lại, không Elo, không mời từ xa; luật WPA rút gọn; art chính thức do script vẽ bằng
code trong `game/art_source/`.

## 1. Chạy

- **Trên campus (bước P5):** lên Tòa A tầng 2, tới một trong bốn bàn bida ở sảnh trò chơi, bấm E ("Chơi bida"): Kiểu đấu
  → Độ khó → Cách chơi → trận → kết quả, như bóng đá và cầu lông.
- **Scene chơi thử (bước P4):** `game/scenes/minigames/pool/prototype.tscn`, mở trong Godot rồi bấm F6.

Một ván dài khoảng 3 đến 6 phút.

| Có ở bản đầu | Không có ở bản đầu |
|---|---|
| Đấu máy Dễ, Vừa, Khó | Elo, bảng xếp hạng, mời từ xa, khán giả |
| Bạn bè 1v1 online tại bàn, server quyết định mọi kết quả | 9 bi, giải đấu, cược |
| Đường ngắm, kéo lực, xoáy trên, dưới, trái, phải | Nhảy bi, massé, nâng gậy |
| Giữ chỗ khi rớt mạng, đấu lại | Gọi lỗ, luật ba lỗi liên tiếp |
| Chuột, bàn phím, cảm ứng (Web di động) | Gậy và bàn sưu tầm, vật phẩm |

## 2. Điều khiển

| Việc | Chuột | Cảm ứng | Bàn phím (`InputMap` `pl_*`, phím game đã dùng, PD-046) |
|---|---|---|---|
| Ngắm | Kéo trên mặt bàn, gậy xoay quanh bi cái | Kéo một ngón | A / D; giữ Shift để chỉnh tinh |
| Lực | Kéo thanh lực xuống, thả là đánh | Như chuột | W / S rồi phím đánh |
| Xoáy | Bấm biểu tượng bi cái, kéo chấm đỏ | Như chuột | Mở bảng xoáy rồi W, A, S, D |
| Đặt bi cái | Kéo bi cái | Kéo bi cái | W, A, S, D rồi xác nhận |
| Tạm dừng | Esc | Nút tạm dừng | `pause` |

Kéo ngắm, hủy ngắm và bản vá `touchcancel` trên Web theo `ShootoutScreen` của Ném bóng. Vùng chạm tối thiểu 44×44 px
game ([art/UI_STYLE.md](art/UI_STYLE.md) mục 12). Ngắm và lực tách nhau vì kéo một lần cho cả hai thiếu chính xác trên
điện thoại.

## 3. Luật (WPA rút gọn)

1. Xếp 15 bi tam giác, bi 8 ở giữa, hai góc đáy khác nhóm; các vị trí còn lại theo hạt giống của trận (server cấp khi
   online). Người mở phòng chờ phá trước; ván đấu lại thì đổi người phá.
2. Phá: bi cái đặt sau vạch đầu bàn. Bi 8 rơi khi phá thì đặt lại ở điểm chân bàn, không thua. Bi cái rơi khi phá là lỗi.
3. Bàn mở sau cú phá. Nhóm (trơn 1–7, sọc 9–15) thuộc về người đầu tiên đưa hợp lệ bi của đúng một nhóm vào lỗ sau cú phá.
4. Lỗi: bi cái rơi lỗ; không chạm bi nào; chạm trước bi không thuộc nhóm mình (bi 8 chỉ hợp lệ khi nhóm mình đã hết);
   sau chạm không có bi nào vào lỗ và không bi nào chạm băng; hết 30 giây (chỉ online).
5. Sau lỗi, đối thủ đặt bi cái ở bất kỳ đâu trên bàn, không chồng lên bi khác.
6. Đưa bi nhóm mình vào lỗ hợp lệ thì đánh tiếp; không thì đổi lượt.
7. Thắng: đưa bi 8 vào lỗ hợp lệ sau khi nhóm mình đã hết. Thua ngay: bi 8 vào lỗ khi nhóm mình chưa hết, hoặc bi 8 vào
   lỗ trong một cú có lỗi.
8. Online: cùng một người hết giờ ba lần liên tiếp là bỏ cuộc.

Không gọi lỗ ở bất kỳ cú nào, kể cả bi 8.

## 4. Trợ giúp ngắm

Tính bằng hình học, không chạy mô phỏng: tia từ bi cái tới điểm chạm đầu tiên (bi hoặc băng), vòng "bi ma" ở điểm chạm,
một vạch ngắn hướng đi của bi mục tiêu và một vạch ngắn hướng đi của bi cái sau chạm. Đường ngắm không tính xoáy. Khi
đấu máy, hai vạch dài ở mức Dễ và ngắn ở mức Khó; online thì cố định. Ngắm vào bi sai nhóm thì vòng bi ma đổi thành dấu
cấm.

## 5. Vật lý

Lõi tự viết, bước cố định, không dùng `RigidBody2D` (PD-045, PD-102).

- Mỗi bi giữ vị trí, vận tốc, vận tốc bề mặt do lăn và xoáy ngang. Bi trượt rồi mới lăn: đánh dưới tâm thì bi cái lùi
  sau chạm (kéo), đánh trên tâm thì đi tiếp (đẩy), đánh giữa thì dừng. Xoáy ngang đổi góc bật khỏi băng.
- 60 tick mỗi giây; mỗi tick chia bước con sao cho không bi nào đi quá 0,4 bán kính một bước, có trần số bước con và
  trần vận tốc, nên cú phá không xuyên bi.
- Va chạm giải theo thứ tự số bi cố định. Bi vào lỗ rời khỏi mô phỏng ngay.
- Không có ngẫu nhiên và không có đồng hồ trong lõi: cùng một cú đánh trên cùng một thế bàn luôn cho cùng kết quả trong
  một tiến trình. Không cam kết kết quả trùng từng bit giữa trình duyệt, server Linux và máy arm64; phần online không
  cần điều đó (mục 7).

Số khởi điểm, sẽ chỉnh theo cảm giác chơi rồi ghi vào `game/data/minigames/pool/match.tres`:

| Thông số | Giá trị khởi điểm |
|---|---|
| Mặt chơi / bán kính bi | khoảng 464×232 px · 6 px (chốt cùng khung Figma) |
| Ma sát trượt / ma sát lăn | 0,2 · 0,01 |
| Đàn hồi bi với bi / băng | 0,95 · 0,85 |
| Ma sát băng | 0,2 |
| Điểm chạm gậy lệch tâm tối đa | 0,45 bán kính |

Điểm chạm bị chặn ở 0,45 bán kính; không mô phỏng trượt gậy.

## 6. Máy đấu

Ba mức là ba file tham số, cùng một bộ não (như `BadmintonAIParams`):

| Tham số | Dễ | Vừa | Khó |
|---|---|---|---|
| Sai số góc và lực | lớn | vừa | nhỏ |
| Số cú đem mô phỏng thử | 0 (chỉ hình học) | ít | nhiều |
| Tính chỗ đứng của bi cái cho cú sau | không | ít | có |
| Dùng xoáy | không | không | có |
| Đánh an toàn khi không có cú ăn | không | có | có |

Máy liệt kê từng bi hợp lệ với từng lỗ theo cách ngắm bi ma, bỏ đường bị chắn và góc cắt quá 80°, chấm điểm theo góc cắt
và quãng đường, rồi mô phỏng thử nhóm đứng đầu bằng chính lõi vật lý. Việc mô phỏng chia nhỏ qua nhiều khung hình (bản Web
không có luồng) và kết quả không phụ thuộc cách chia. Máy "nghĩ" từ 0,8 đến 2 giây. Máy chỉ chạy trên máy người chơi;
online không có ghế máy. Con số cụ thể chốt bằng `pool_balance_test` ở bước P3.

## 7. Bạn bè 1v1 online (PD-103)

- **Vào trận:** hai người cùng phòng đứng ở cùng một bàn, chọn Bạn bè 1v1; người tới trước làm chủ phòng chờ, cả hai Sẵn
  sàng rồi chủ trận Bắt đầu (như cầu lông).
- **Server giữ quyền:** server chạy trận theo thời gian thực và quyết định bi, lượt, nhóm, lỗi, đồng hồ. Client chỉ gửi
  hướng ngắm, cú đánh và chỗ đặt bi cái; server chỉ nhận cú đánh của đúng người đang giữ lượt.
- **Đồng hồ:** 30 giây mỗi cú; hết giờ là lỗi.
- **Rớt mạng:** ghế được giữ 45 giây, đồng hồ dừng, đối thủ thấy "Đang chờ nối lại". Quay lại kịp thì nhận lại toàn bộ
  bàn; bi đang lăn vẫn lăn tới khi dừng và cú đánh vẫn được xét. Quá hạn là bỏ cuộc. Cả hai cùng vắng thì trận bị hủy,
  không lưu.
- **Rời trận:** bấm Rời trận là thua ngay.
- **Đấu lại:** Đấu lại mở phòng chờ mới ở bàn đó, người bấm trước chờ; đổi người phá.
- **Lưu:** trận lưu là `pool` (chế độ `friend_1v1`), không Elo, có cộng ĐRL như các trận online khác.

Trận đấu máy khi online lưu là `pool_npc`.

## 8. Hình, âm thanh, phản hồi

- Bàn nằm ngang giữa màn 640×360, mặt chơi tỉ lệ 2:1, nỉ xanh dương như bàn ở Tòa A tầng 2
  (`prop_toa_a_billiard_table_v01`), bảng màu `upl_core_v1`, viền `#222034`. Màu nỉ chốt khi duyệt Figma, vì
  [art/UI_STYLE.md](art/UI_STYLE.md) không dùng xanh dương cho UI.
- Bi 12 px không đủ chỗ cho số: phân biệt bằng màu và dải sọc; khay bi ở HUD vẽ bi 16 px có số.
- Phản hồi: chuyển động nội suy giữa các tick, bóng đổ dưới bi, bi lăn đổi khung hình theo quãng đường, gậy kéo lùi theo
  lực rồi lao tới, rung nhẹ khi phá, bi vào lỗ thu nhỏ rồi hiện ở khay.
- Âm thanh tổng hợp bằng script (như cầu lông): gậy chạm bi, bi chạm bi ba mức theo vận tốc, băng, rơi lỗ, lỗi, thắng.
- Scene chơi thử dùng greybox vẽ bằng code. Art chính thức và âm thanh là bước P8, làm khi chủ dự án yêu cầu, đăng ký
  manifest và chờ duyệt.
- Màn trận, bảng xoáy, thanh lực và HUD chưa có trong Figma: vẽ và duyệt ở bước P4a trước khi code các màn trên campus.

## 9. Đo đối chứng và ngân sách hiệu năng (bước P0b)

Trước khi viết lõi, một nhánh thử (không merge) chạy cùng 20 cú đánh kịch bản trên lõi tự viết tối giản và trên một scene
`RigidBody2D`, rồi ghi số đo vào mô tả PR.

| Tiêu chí | Lõi tự viết | `RigidBody2D` |
|---|---|---|
| Kết quả trùng giữa hai lần chạy và hai lần khởi động | Bắt buộc | Ghi nhận |
| Kết quả giữa macOS, Linux và một trình duyệt | Ghi nhận | Ghi nhận |
| 1.000 cú phá lực tối đa: không xuyên, không chồng bi | Bắt buộc | Ghi nhận |
| Mô phỏng thử một cú mà không đụng bàn đang chơi | Bắt buộc | Ghi nhận có làm được không |
| Tick chậm nhất khi phá, bản Web | ≤ 6 ms trên Chrome máy bàn, ≤ 10 ms trên điện thoại Android tầm trung | Ghi nhận |
| Đẩy bi, kéo bi, xoáy ngang đổi góc bật băng | Có | Ghi nhận |

Nếu lõi tự viết không đạt ngân sách bản Web thì hạ trần vận tốc hoặc trần bước con, không chuyển sang physics body.

## 10. Các bước làm

Mỗi bước là một PR nhỏ, có test. Trạng thái chung nằm ở [PROJECT_STATUS.md](PROJECT_STATUS.md), dòng PL.

| Bước | Nội dung | Xong khi | Cần chủ dự án |
|---|---|---|---|
| P0a | Tài liệu này, PD-102 và PD-103 `Proposed` | Tài liệu được duyệt | Chấp nhận PD-102 |
| P0b | Đo đối chứng lõi tự viết và `RigidBody2D` (mục 9) | Có đủ số đo | Xem số đo, chốt hướng |
| P1 | Bàn, tham số, cú đánh, lõi vật lý | `pool_physics_test`, `pool_perf_test` đạt | |
| P2 | Vết cú đánh, luật, trận (lượt, đồng hồ, bỏ cuộc) | `pool_rules_test` đạt | |
| P3 | Máy ba mức | `pool_ai_test`, `pool_balance_test` đạt | |
| P4a | Khung Figma: màn trận (máy bàn, cảm ứng), bảng xoáy, thanh lực, HUD | Được duyệt | Duyệt Figma, màu nỉ |
| P4b | Scene chơi thử greybox: bàn, đường ngắm, nhập liệu, HUD cảm ứng | Chơi trọn một ván với máy bằng chuột và cảm ứng | |
| P4c | Đo bản Web bằng tay, ghi cách đo vào [PLAYTEST.md](PLAYTEST.md) | Đạt ngân sách mục 9 | Thử trên điện thoại |
| P5-pre | Tách phần tạo wiring minigame khỏi `GameShell` (không đổi hành vi) | Suite campus của các minigame hiện có đạt | |
| P5 | Trên campus: bốn điểm vào ở Tòa A tầng 2, các màn dùng chung, lưu `pool_npc` | Bấm E ở bàn mở luồng chơi; kết quả được lưu | ID lưu; deploy |
| P6-pre | Tách phần quản lý trận khỏi `NetServer` (không đổi hành vi) | Suite online của bóng rổ, cầu lông, lớp học đạt | Chấp nhận PD-103 |
| P6a | Trận phía server và client, chưa có socket | `pool_netcode_test` đạt ở trễ 100 và 200 ms, mất gói 10% | |
| P6b | Online thật: nút dây `Pool`, phòng chờ, `NetProtocol.VERSION` 18 | Hai client chơi hết một ván; trận lưu `pool` | Tăng `VERSION`; deploy |
| P7a | Giữ chỗ 45 giây, dừng đồng hồ, hủy khi cả hai vắng | Vào lại giữa cú đánh khớp bàn của server | |
| P7b | Đấu lại, đổi người phá | Hai bên bấm Đấu lại và gặp nhau ở phòng chờ | |
| P8 | Âm thanh, art chính thức, tinh chỉnh cảm giác, chơi thử trên điện thoại | Xong checklist chơi thử | Yêu cầu và duyệt art, âm thanh |

## 11. Kiểm chứng (dự kiến)

| Suite | Kiểm gì |
|---|---|
| `pool_physics_test` | Năng lượng không tăng; 1.000 cú phá không xuyên, không chồng bi, không bi nào ra ngoài; mọi bi dừng trong 900 tick; cùng cú đánh cho cùng snapshot; bàn khôi phục từ snapshot bước giống hệt bàn gốc; đẩy đi xa hơn dừng, dừng xa hơn kéo; xoáy ngang đổi góc bật đúng chiều; bi qua miệng lỗ thì vào, bi chạm hàm lỗ thì không |
| `pool_rules_test` | Bảng tình huống: bàn mở, chia nhóm, chạm sai bi, không chạm băng, bi cái rơi, bi 8 sớm, bi 8 kèm lỗi, bi 8 khi phá, thắng hợp lệ; đặt bi cái; hết giờ; bỏ cuộc |
| `pool_ai_test` | Tìm ra cú thẳng; bỏ đường bị chắn; không ngắm bi sai luật; cùng seed cùng cú; chia nhỏ cho kết quả như chạy liền; số tick mô phỏng mỗi quyết định có trần |
| `pool_balance_test` | Tỉ lệ ăn bi trên 100 thế bàn mỗi mức (dải tạm: Dễ 25–45%, Vừa 45–65%, Khó 65–85%); mười trận máy đấu máy đều kết thúc, Khó thắng Dễ ít nhất 8 |
| `pool_perf_test` | Số bước con và số cặp bi phải xét của một cú phá chuẩn dưới trần cố định; tick chậm nhất ≤ 2 ms, cả cú phá ≤ 120 ms, một quyết định của máy Khó ≤ 400 ms (bản native) |
| `pool_netcode_test` | Cú đánh gửi qua mạng mất gói 10% được áp đúng một lần; cú đánh cũ bị từ chối; bàn của client bằng bàn của server ở mỗi snapshot và lúc bi dừng; không hiện kết quả lượt trước server; vào lại giữa cú đánh; đồng hồ dừng khi người giữ lượt vắng; quá hạn là thua; cả hai vắng là hủy |
| `pool_online_test` | Server thật: người không đứng ở bàn bị từ chối; trận lưu `pool`, không Elo, có ĐRL; rời trận là thua; rớt mạng rồi quay lại trong hạn; mở phòng chờ bida thì rời phòng chờ cầu lông |
| `pool_prototype_test`, `pool_touch_test`, `pool_campus_test` | Ngắm, lực, xoáy, luồng màn; cảm ứng gồm `touchcancel`; từ bàn ở tầng 2 tới kết quả và điểm trên server |

Hiệu năng bản Web đo bằng tay trên scene chơi thử (hiện tick chậm nhất và trung bình).

## 12. Nguồn tham khảo và giấy phép

Không thêm dependency, không dùng asset của repo nào dưới đây. Giấy phép đọc từ chính repo ngày 2026-12-09.

| Nguồn | Giấy phép | Được dùng thế nào |
|---|---|---|
| [billiard-clash](https://github.com/Lujain-ALghamdi/billiard-clash) | MIT | Tham khảo bố cục dùng chung client và server, luật là hàm thuần trên vết va chạm, máy ngắm bi ma; viết lại bằng GDScript |
| [pooltool](https://github.com/ekiefl/pooltool) | Apache-2.0 | Phương trình trượt, lăn, xoáy; bi chạm bi có ma sát; băng theo Han 2005; bảng hằng số. Đoạn nào dịch sát thì kèm ghi công Apache-2.0. Không dùng bộ giải bậc bốn "1010" (giấy phép gốc chưa rõ) |
| [tailuge/billiards](https://github.com/tailuge/billiards) | GPL-3.0 | Chỉ học ý tưởng từ các bài báo nó trích; **không dịch code** (bản Web phát tán mã nên cả game sẽ phải theo GPL) |
| [BreakoutShot](https://github.com/danielKlmr/BreakoutShot) | MIT (code); âm thanh chưa rõ giấy phép | Bằng chứng về cách làm bằng `RigidBody2D`; không lấy asset |
| [djtroyal/pool](https://github.com/djtroyal/pool), [jarirepo/pool-game-2d](https://github.com/jarirepo/pool-game-2d), [GDGuru/8ball-pool](https://github.com/GDGuru/8ball-pool) | Không có file giấy phép | Chỉ học ý tưởng: server chỉ nhận cú đánh, đồng hồ dừng khi chờ nối lại, máy chấm cú đánh bằng mô phỏng, hành lang ngắm |
| 8 Ball Pool (Miniclip) | Sản phẩm thương mại | Chỉ học cơ chế chung của thể loại (kéo ngắm, thanh lực, bi ma, đặt bi cái sau lỗi, đồng hồ mỗi lượt); không dùng tên, hình, âm thanh hay bố cục màn |

Các bài báo gốc: Han 2005 (băng), Alciatore TP A-5, A-14 (bi chạm bi), TP A-30 (cú đánh).

## 13. Còn mở

- Màu nỉ (xanh dương như bàn ở Tòa A hay màu khác) và kích thước bàn, bi: chốt khi duyệt Figma (P4a).
- Số liệu vật lý, dải cân bằng của máy và ngân sách hiệu năng là ước lượng: chốt sau P0b và P3.
- Thử thách ngày cho bida, chỗ hẹn "Rủ gặp" ở bàn bida: chưa quyết.
- Để sau: Elo, lời mời từ xa, xem trận, gọi lỗ cho bi 8.
