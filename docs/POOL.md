# UIT 8-Ball Pool (PD-102, PD-103)

Minigame bida 8 bi nhìn từ trên xuống ở bốn bàn bida Tòa A tầng 2: đấu máy ba mức và bạn bè 1v1 online do server chạy
trận. Code đã có đủ cho cả hai kiểu đấu (module `game/scripts/minigames/pool/`, PD-102; phần online PD-103). Còn chờ chủ dự án: khung Figma và art chính thức (bàn, bi, HUD đang vẽ bằng code), đo bản
Web trên điện thoại (mục 10). Bản phối âm thanh mới ở mục 8 chưa phát hành.

Chủ dự án đã chốt: giữ độ phân giải 640×360 như mọi minigame (khung Figma 1280×720 là bản 2×); online 1v1 có giữ chỗ khi rớt mạng, đấu lại,
giao hữu xuyên phòng và xếp hạng tại bàn; luật WPA rút gọn; art chính thức do script vẽ bằng
code trong `game/art_source/`.

## 1. Chạy

- **Trên campus:** lên Tòa A tầng 2, đứng sát một trong bốn bàn bida ở sảnh trò chơi từ phía có lối đi rồi bấm **E** ("Chơi bida"). Màn vào trận
  (chọn mức, nhớ mức lần trước) → trận → kết quả (Đấu lại hoặc Rời bàn), như bóng đá và cầu lông. Cách chơi là một nút ở màn đó; ván đầu có câu nhắc ngắn trên bàn. Đấu 1v1 mở khi đang ở trong phòng
  online: màn vào trận → phòng chờ của bàn đó → trận → kết quả.
- **3 cú mẫu:** lần đầu vào Luyện tập có ba cú xếp sẵn (thẳng, chéo, nhẹ tay), mỗi cú tối đa ba lần, rồi thành bàn tập tự do.
  Enter hoặc Bỏ qua là vào bàn tự do ngay; sau đó nút **3 cú mẫu** nằm cạnh Xếp lại bàn.
- **Luyện tập:** nút Luyện tập ở màn vào trận vào thẳng bàn, một mình: đủ 15 bi, không lượt, không lỗi, không nhóm, không
  thắng thua. Bi cái rơi lỗ thì được đặt lại ở bất kỳ đâu; hết bi thì bàn tự xếp lại; nút **Xếp lại bàn** xếp lại khi
  bi đã dừng (cú đầu là cú phá, bi cái sau vạch đầu bàn); lúc bi đang lăn nút tắt và dòng thông báo ghi "Chờ bi dừng để
  xếp lại". Khay trên cùng hiện cả 15 bi, bi đã vào lỗ mờ đi. Thoát bằng
  Dừng → Rời bàn. Không có màn kết quả, không gửi gì lên server, không sao, không ĐRL.
- **Scene chơi thử:** `game/scenes/minigames/pool/prototype.tscn`, mở trong Godot rồi bấm F6: chọn mức máy hoặc
  Luyện tập một mình, có dòng đo thời gian mỗi tick. Khi export, feature tag `pool_playtest` đổi scene chính sang scene này (chưa có
  preset export riêng); cách đo bản Web: [PLAYTEST.md](PLAYTEST.md), mục Chơi thử bida.

Một ván dài khoảng 3 đến 6 phút.

| Đã có | Chưa có |
|---|---|
| Đấu máy Dễ, Vừa, Khó | Khán giả |
| Giao hữu, mời xuyên phòng, xếp hạng Elo tại bàn | 9 bi, giải đấu, cược |
| Đường ngắm, kéo lực, xoáy trên, dưới, trái, phải | Nhảy bi, massé, nâng gậy |
| Giữ chỗ khi rớt mạng, đấu lại | Gọi lỗ, luật ba lỗi liên tiếp |
| Luyện tập một mình; chỉ chuột và cảm ứng (Web di động) | Gậy và bàn sưu tầm, vật phẩm |

## 2. Điều khiển

| Việc | Chuột | Cảm ứng |
|---|---|---|
| Ngắm | Bấm hoặc kéo trên mặt bàn, gậy xoay quanh bi cái; lăn chuột trên bàn để ngắm tinh | Kéo một ngón; hai nút mũi tên chỉnh từng chút |
| Lực | Kéo thanh lực xuống, thả là đánh; kéo ngắn thì không đánh | Như chuột |
| Xoáy | Kéo chấm đỏ trên bi trắng ở góc phải | Như chuột |
| Đặt bi cái | Kéo bi cái | Kéo bi cái |
| Tạm dừng | Nút Dừng hoặc Esc | Nút II |

Trận bida không chơi bằng bàn phím: không phím nào ngắm, chỉnh lực, xoáy, đặt bi hay đánh; phím duy nhất là Esc
(`pause`). `InputMap` chỉ còn `pl_nudge_left` và `pl_nudge_right`, không gán phím, do hai nút mũi tên của màn cảm
ứng giữ. Nút Dừng và Xếp lại bàn không nhận tiêu điểm bàn phím.

Sau mỗi cú đánh, điểm xoáy về giữa. Con trỏ hoặc ngón tay bị lấy mất giữa chừng (`touchcancel`, mất tiêu điểm cửa sổ)
thì cú kéo bị hủy, không đánh. Vùng chạm tối thiểu 44×44 px game ([art/UI_STYLE.md](art/UI_STYLE.md) mục 12). Ngắm và
lực tách nhau vì kéo một lần cho cả hai thiếu chính xác trên điện thoại. Trận online vẫn chạy khi mở bảng tạm dừng.

## 3. Luật (WPA rút gọn)

1. Xếp 15 bi tam giác, bi 8 ở giữa, hai góc đáy khác nhóm; các vị trí còn lại theo hạt giống của trận (server cấp khi
   online). Đấu máy: người chơi phá. Online: chủ phòng chờ phá; hai người vừa đấu xong mà đấu lại ở bàn đó thì đổi
   người phá.
2. Phá: bi cái đặt sau vạch đầu bàn. Bi 8 rơi khi phá thì đặt lại ở điểm chân bàn, không thua. Bi cái rơi khi phá là
   lỗi; phá quá nhẹ (không bi nào vào lỗ, không bi nào chạm băng) cũng là lỗi như mọi cú khác (điểm 4).
3. Bàn mở sau cú phá. Nhóm (trơn 1–7, sọc 9–15) thuộc về người đầu tiên đưa hợp lệ bi của đúng một nhóm vào lỗ sau cú phá.
4. Lỗi: bi cái rơi lỗ; không chạm bi nào; chạm trước bi không thuộc nhóm mình (bi 8 chỉ hợp lệ khi nhóm mình đã hết);
   sau chạm không có bi nào vào lỗ và không bi nào chạm băng; hết 30 giây (chỉ online).
5. Sau lỗi, đối thủ đặt bi cái ở bất kỳ đâu trên bàn, không chồng lên bi khác.
6. Đưa bi nhóm mình vào lỗ hợp lệ thì đánh tiếp; không thì đổi lượt.
7. Thắng: đưa bi 8 vào lỗ hợp lệ sau khi nhóm mình đã hết. Thua ngay: bi 8 vào lỗ khi nhóm mình chưa hết, hoặc bi 8 vào
   lỗ trong một cú có lỗi.
8. Online: cùng một người hết giờ ba lần liên tiếp là bỏ cuộc.

Không gọi lỗ ở bất kỳ cú nào, kể cả bi 8.

Điểm trên trang kết quả là số bi của mỗi bên: bi nhóm mình đã vào lỗ, cộng bi 8 nếu thắng bằng bi 8 (tối đa 8). Đấu máy
mỗi mức có ba sao riêng: thắng; thắng không phạm lỗi; thắng và có chuỗi ba bi liền ([PROGRESSION.md](PROGRESSION.md) §2.11).

## 4. Trợ giúp ngắm

Tính bằng hình học, không chạy mô phỏng (`PoolAim`): tia từ bi cái tới điểm chạm đầu tiên (bi hoặc băng), vòng "bi ma" ở
điểm chạm, một vạch hướng đi của bi mục tiêu và một vạch hướng đi của bi cái sau chạm. Đường ngắm không tính xoáy. Độ
dài hai vạch theo mức máy (`guide` trong `ai_*.tres`: Dễ 1,0 · Vừa 0,7 · Khó 0,45); online cố định 0,7. Ngắm vào bi
sai nhóm thì vòng bi ma đổi thành dấu cấm.

## 5. Vật lý

Lõi tự viết, bước cố định, không dùng `RigidBody2D` (PD-045, PD-102): `PoolSim`.

- Mỗi bi giữ vị trí, vận tốc, vận tốc bề mặt do lăn và xoáy ngang. Bi trượt rồi mới lăn: đánh dưới tâm thì bi cái lùi
  sau chạm (kéo), đánh trên tâm thì đi tiếp (đẩy), đánh giữa thì dừng. Xoáy ngang đổi góc bật khỏi băng.
- 60 tick mỗi giây; mỗi tick chia bước con sao cho không bi nào đi quá 0,4 bán kính một bước, tối đa 16 bước con, vận
  tốc tối đa 1400 px/giây, nên cú phá không xuyên bi.
- Các va chạm xảy ra cùng lúc (cú phá) được giải chung theo thứ tự số bi cố định. Bi vào lỗ rời khỏi mô phỏng ngay.
- Vị trí làm tròn về lưới 1/256 px, vận tốc cắt về phía 0, nên năng lượng không tăng.
- Không có ngẫu nhiên và không có đồng hồ trong lõi: cùng một cú đánh trên cùng một thế bàn luôn cho cùng kết quả trong
  một tiến trình. Không cam kết kết quả trùng từng bit giữa trình duyệt, server Linux và máy arm64; phần online không
  cần điều đó (mục 7).

Số đang dùng (`PoolTable`, `PoolParams`; `table.tres` và `match.tres` giữ giá trị mặc định của hai script):

| Thông số | Giá trị |
|---|---|
| Mặt chơi / bán kính bi | 464×232 px · 6 px |
| Miệng lỗ góc / lỗ giữa | 18 px · 13 px |
| Ma sát trượt / lăn / xoáy ngang | 0,2 · 0,022 · 0,06 |
| Đàn hồi bi với bi / băng | 0,95 · 0,8 |
| Ma sát băng | 0,2 |
| Điểm chạm gậy lệch tâm tối đa | 0,45 bán kính |
| Một cú dài nhất | 1500 tick (25 giây), sau đó bi bị dừng |

Điểm chạm bị chặn ở 0,45 bán kính; không mô phỏng trượt gậy.

## 6. Máy đấu

Ba mức là ba file tham số (`ai_easy`, `ai_normal`, `ai_hard`), cùng một bộ não (`PoolAI`):

| Tham số | Dễ (Minh) | Vừa (Khoa) | Khó (Quân) |
|---|---|---|---|
| Sai số góc (độ) / lực | 0,75 · 0,12 | 0,45 · 0,07 | 0,22 · 0,04 |
| Xác suất đánh hỏng hẳn một cú | 0,20 | 0,14 | 0,07 |
| Số cú đem mô phỏng thử | 0 (chỉ hình học) | 4 | 8 |
| Góc cắt lớn nhất dám đánh (độ) | 50 | 62 | 72 |
| Tính chỗ đứng của bi cái cho cú sau | không | ít (0,25) | có (0,6) |
| Dùng xoáy | không | không | có |
| Đánh an toàn khi không có cú ăn | không | có (0,3) | có (0,6) |
| Thời gian "nghĩ" (tick) | 60–120 | 50–110 | 45–90 |

Máy liệt kê từng bi hợp lệ với từng lỗ theo cách ngắm bi ma, bỏ đường bị chắn và góc cắt quá ngưỡng của mức, chấm điểm
theo góc cắt và quãng đường, rồi mô phỏng thử nhóm đứng đầu bằng chính lõi vật lý trên một bản sao của bàn. Việc mô
phỏng chia nhỏ qua nhiều khung hình (bản Web không có luồng) và kết quả không phụ thuộc cách chia. Máy chỉ chạy trên máy
người chơi; online không có ghế máy. `pool_balance_test` giữ dải tỉ lệ ăn bi trên 100 thế bàn: Dễ 25–45%, Vừa 45–65%,
Khó 65–85%, và Khó thắng Dễ ít nhất 8 trên 10 ván.

## 7. Online 1v1 (PD-103, PD-115)

- **Chơi với bạn bè** cho phép tạo phòng, chia sẻ liên kết, mời bạn xuyên phòng hoặc xem bảng Elo.
  Trận riêng luôn là giao hữu. Để tính Elo, hai người cùng chọn **Xếp hạng** ở cùng bàn trong cùng phòng.
  Trong hai chế độ này cả hai có 60 giây để đồng ý đấu lại.

- **Giao hữu tại bàn:** hai người cùng phòng đứng ở cùng một bàn, chọn Đấu tại chỗ; người tới trước làm chủ phòng chờ, cả hai Sẵn
  sàng rồi chủ phòng Bắt đầu (như cầu lông). Người không đứng ở bàn (kể cả đứng đúng chỗ đó ở tầng 1) bị từ chối. Mở
  phòng chờ bida thì rời phòng chờ của trò khác.
- **Server giữ quyền:** server chạy trận theo thời gian thực và quyết định bi, lượt, nhóm, lỗi, đồng hồ. Client chỉ gửi
  hướng ngắm, cú đánh và chỗ đặt bi cái; server chỉ nhận của đúng người đang giữ lượt, đúng cú đang chờ, và mỗi lệnh
  đúng một lần dù gói bị gửi lại.
- **Màn hình:** server gửi ảnh chụp bàn ngay lúc cú đánh được áp, rồi mỗi 3 tick khi bi lăn, mỗi 6 tick khi ngắm. Kết
  cục một cú đã định ngay khi gậy chạm bi, nên client chạy trọn cú bằng lõi vật lý từ ảnh chụp đầu tiên: mạng khựng thì
  bi vẫn lăn đều, chậm hơn server thì chạy nhanh thêm một chút (tối đa 4 tick mỗi khung hình) thay vì nhảy cóc; chỉ khi
  chậm quá 2,5 giây (ví dụ tab bị ẩn) mới lấy thẳng bàn mới nhất. Mỗi ảnh chụp được so với bàn ở đúng tick đó; khác thì
  lấy theo ảnh mới nhất rồi chạy tiếp tới đúng tick đang hiện, bi không lùi. Kết quả một cú (lỗi, nhóm,
  lượt, thắng thua) chỉ hiện khi server đã xét. Gậy của đối thủ xoay theo hướng ngắm server chuyển.
- **Cú đánh của mình:** gửi đi ngay khi thả tay; gậy lao tới trong khoảng thời gian server vẫn mất để trả lời gần đây
  (5 đến 24 tick) và tựa ở bi tới khi bi chạy, nên trễ mạng không thành một khoảng đứng hình.
- **Đồng hồ:** 30 giây mỗi cú; hết giờ là lỗi.
- **Rớt mạng:** ghế được giữ 45 giây mỗi lần, tổng các lần vắng của một người trong một trận tối đa 90 giây
  (`hold_ticks`, `hold_total_ticks`), để không ai kéo dài trận bằng cách rớt mạng liên tục; đồng hồ dừng khi tới lượt
  người vắng, đối thủ thấy "mất kết nối · giữ chỗ thêm N giây" đếm lùi. Bi
  đang lăn vẫn lăn tới khi dừng và cú đánh vẫn được xét. Quay lại kịp (cả khi mở lại game) thì vào thẳng trận với bàn
  như server đang giữ. Quá hạn là bỏ cuộc. Nếu lúc đó đối thủ cũng đang vắng thì chờ nốt hạn của đối thủ: đối thủ về kịp là
  thắng, cả hai cùng hết hạn thì trận bị hủy, không lưu. Người vào lại cũng được báo nếu đối thủ đang vắng. Chọn Xem thử
  trường ở màn kết nối thì không chờ nữa: trận đang hiện thành thẻ trận đã kết thúc với nút Về sân (server vẫn giữ ghế
  tới hết hạn), phòng chờ về Kiểu đấu kèm thông báo.
- **Rời trận:** bấm Rời trận là thua ngay.
- **Đấu lại khi giao hữu tại bàn:** Đấu lại mở phòng chờ mới ở bàn đó, người bấm trước chờ; hai người vừa đấu thì đổi người phá.
- **Lưu:** trận lưu là `pool` (chế độ `friend_1v1`), chỉ xếp hạng tính Elo, có cộng ĐRL như các trận online khác. Trận không lưu
  được thì trang kết quả nói rõ.

Trận đấu máy khi online lưu là `pool_npc` (`PoolScoreGame`: đúng bàn, đúng tầng, đủ thời gian, điểm hợp lệ).

Bản server và bản Web phải dùng cùng `NetProtocol.VERSION` khi phát hành.

## 8. Hình, âm thanh, phản hồi

- Bàn nằm ngang giữa màn 640×360, mặt chơi tỉ lệ 2:1, nỉ xanh dương như bàn ở Tòa A tầng 2
  (`prop_toa_a_billiard_table_v01`), bảng màu `upl_core_v1`, viền `#222034`. Bàn, bi, gậy, HUD hiện **vẽ bằng code lúc
  chạy** (`PoolTableView`, `PoolBallArt`, `PoolFx`, `PoolHud`); chưa có file art nào trong `game/assets/`.
- Bố cục màn trận (640×360): dải trên cao 24 px chỉ có đầu, tên, khay bi và đồng hồ; mặt bàn 464×232 px ở
  tỉ lệ 1×, cả khung là 496×264 px; thanh lực sát mép trái, bảng xoáy và các nút cảm ứng sát mép phải; hàng
  dưới có nút Xếp lại bàn (chỉ khi luyện tập), dòng thông báo và nút Dừng. Dòng thông báo chỉ hiện khi có việc: lỗi,
  chia nhóm, bi cái trong tay, đối thủ đang ngắm, mất kết nối, chờ bi dừng (luyện tập); không còn chú giải điều khiển.
- Bi đường kính 12 px, không ghi số. Bi trơn có chấm trắng rộng khoảng 3 px khi nhìn thẳng, bi sọc có hai đầu trắng
  và dải màu ở giữa. Bi 8 màu đen có chấm trắng lớn hơn trên bàn. Khay bi hiển thị từng nhóm và làm mờ bi đã vào lỗ.
- Khi có tai thỏ hoặc thanh hệ thống, các nút dời vào trong và bàn giữ nguyên kích thước. Nếu vùng an toàn
  rộng dưới 588 px, thanh lực chuyển sang phải, dưới bảng xoáy và trên hai nút chỉnh hướng.
- Phản hồi: bi trượt mượt giữa các tick, bóng đổ và ánh đèn trên bi, chấm trên bi xoay theo khi bi lăn, gậy kéo lùi theo
  lực, lao tới, đi tiếp qua chỗ bi rồi rút ra (cả cú của máy và của đối thủ online), rung nhẹ khi phá mạnh, bi vào lỗ
  chìm dần, chữ lớn khi phạm lỗi, khi chia nhóm và khi thua. Thanh lực đổi màu và ghi phần trăm khi kéo; đồng hồ có vạch
  cạn dần; tới lượt mình thì tên sáng lên, dòng dưới bàn ghi "Tới lượt bạn" và các bi được đánh có viền vàng tắt dần.
  Bi cái trong tay kéo đè lên bi khác thì nằm sát cạnh bi đó; chỗ không đặt được thì vòng quanh bi cái đổi đỏ.
- Hiệu ứng trên bàn (`PoolFx`, vẽ bằng code, dưới các bi, lấy từ va chạm của lõi nên hai người chơi thấy như nhau): vệt
  sau bi chạy nhanh, bụi lơ ở đầu gậy, vòng lan ở chỗ hai bi chạm mạnh, bụi ở băng, quầng sáng quanh lỗ vừa nhận bi; tối
  đa 28 dấu cùng lúc, tự tắt trong chưa tới nửa giây. Bật "Giảm chuyển động (mọi môn)" thì chỉ còn quầng sáng ở lỗ.
- Phản hồi chung (`GameFeel`, giống bóng bàn và Lớp học): bi cái chạm bi là mức nhỏ (vài tia, không rung); bi của chính
  mình vào lỗ hợp lệ là mức vừa (bàn khựng 4 khung hình, rung nhẹ, "+1" bay lên phía trên lỗ, chỉ nghe tiếng bi rơi,
  không có chuông thưởng; cú không vào bi nào của mình hay phạm lỗi thì chuỗi về lại từ đầu); hết ván là đoạn kết
  chung ([UI_STYLE.md](art/UI_STYLE.md) mục 6, "Đoạn kết trận"), "Sát nút!" khi người thua chỉ còn bi 8. Không rung khi đang ngắm; khựng chỉ dừng
  hình vẽ của bàn, trận (và kết nối online) vẫn chạy. Bật "Giảm chuyển động (mọi môn)" thì không rung, không khựng, tia
  và pháo giấy còn một nửa.
- Âm thanh theo va chạm vật lý (`PoolAudio`, danh sách âm `pool_sounds.tres`): mỗi tick màn trận đưa các va chạm của
  lõi (`PoolSim.hits`) cho `PoolAudio`, nên đấu máy và online nghe như nhau. Va chạm càng mạnh càng to (theo căn bậc
  hai của lực, khoảng thay đổi 9 dB cho bi chạm bi) và cao hơn một chút. Mỗi lần phát lệch cao độ ngẫu nhiên tối đa 1,5% và chọn một
  biến thể khác lần trước; âm nằm lệch trái hoặc phải theo vị trí trên bàn. Một tick chỉ phát 2 tiếng bi, 1 tiếng
  băng, 1 tiếng lỗ mạnh nhất; hai bi (hoặc bi và băng) vừa kêu thì im 5 tick, chạm dưới 14 px/s không kêu. Cú phá có
  tiếng riêng, một lần mỗi cú, tính là một tiếng bi của tick đó. Giảm 3 dB cho va chạm phụ cùng tick hoặc trong
  8 tick đầu kể từ tiếng phá, giữ rõ cú chạm bi cái và tiếng rơi lỗ. Tiếng băng thấp nhất ở mức −22 dB trước
  thanh Hiệu ứng. 16 đầu phát dùng chung: hết chỗ thì âm mới chỉ lấy
  đầu phát có âm sắp hết (còn 2 tick) và không to hơn nó, không lấy của tiếng rơi lỗ, phá bi, lỗi; không
  có thì bỏ, không cắt ngang âm nào. Tiếng bi lăn là một âm dài 12 giây phát một lần mỗi cú, độ to theo tổng vận tốc
  các bi (đổi từng nấc 1 dB), cao độ không đổi, tắt khi bi dừng. Khi bi đứng yên không âm nào phát: không có tiếng
  phòng, nhạc nền hay tiếng khán giả.
- Ràng buộc của bản Web (Godot phát từng âm bằng trình duyệt, PD-051), `PoolAudio` và `PoolSounds` theo đó: (1) không
  gì chặn tổng các âm, nên mức từng âm được đặt để cả cú phá hết lực cộng lại vẫn dưới mức tối đa;
  (2) âm được nạp cho trình duyệt khi mở bàn, vì âm nạp lúc phát lần đầu sẽ trễ hoặc mất; (3) engine
  lặp một âm bằng cách phát lại khi trình duyệt báo hết, hở vài mili giây mỗi vòng, nên không âm nào của bida lặp;
  (4) mọi file bắt đầu và kết thúc ở 0, không lệch nền, để mỗi lần phát không có tiếng tách; (5) file lưu không nén.
- 17 file âm (0,43 MB, WAV mono 16 bit) do `tools/audio/make_pl_sfx.py` tạo. Tiếng của bàn là bản thu thật, cắt từ gói
  "Pool And Billiards SFX Pack" của Suraj Kispotta (CC0; nguồn, ngày tải và mã băm ở
  `game/art_source/pool_sfx_papapley_v01/README.md`): gậy 4 biến thể, bi chạm bi 5 bản thu chia thành ba nhóm chồng lấn
  theo lực, ưu tiên tiếng sáng cho cú mạnh, băng 3, rơi lỗ 1; tiếng bi lăn lấy từ bản thu bi lăn, chỉ giữ dải 60–900 Hz,
  san đều độ to, lưu ở 11 kHz; tiếng phá bi 2 biến thể ghép từ các bản thu bi chạm bi. Với tiếng gậy và bi, công cụ giữ
  đầu va chạm, nâng phần thân và đuôi từ bản thu trước khi cân mức. Các bản thu của cùng một kiểu va chạm được chỉnh về cùng độ to (năng lượng 30 ms đầu), không phải cùng đỉnh. Tiếng lỗi là một nốt trầm ngắn.
  Nếu cùng bước xử lý có kết quả trận thì chỉ phát âm kết quả. Nhạc thắng và tiếng thua dùng bộ âm chung
  (`make_gf_sfx.py`), bida không còn âm thắng thua riêng.
  Các mức và lựa chọn trên dựa vào số đo, không phải bằng tai: chủ dự án nghe thử theo
  [PLAYTEST.md](PLAYTEST.md).
- Chưa làm, chờ chủ dự án: khung Figma cho màn trận, bảng xoáy, thanh lực và HUD (kèm chốt màu nỉ, vì
  [art/UI_STYLE.md](art/UI_STYLE.md) không dùng xanh dương cho UI); art chính thức do script trong
  `game/art_source/pool_table_v01/` sinh ra, đăng ký manifest rồi duyệt.

## 9. Ngân sách hiệu năng

| Tiêu chí | Ngưỡng |
|---|---|
| Tick chậm nhất khi phá, bản native (`pool_perf_test`) | ≤ 2 ms; cả cú phá ≤ 120 ms |
| Một quyết định của máy Khó, bản native (`pool_ai_test`) | ≤ 400 ms, chia qua nhiều khung hình; test chỉ in thời gian, giới hạn số bước tính |
| Tick chậm nhất khi phá, bản Web | ≤ 6 ms trên Chrome máy bàn, ≤ 10 ms trên điện thoại Android tầm trung |

Bản Web đo bằng tay trên scene chơi thử ([PLAYTEST.md](PLAYTEST.md)): **đạt trên máy bàn** (Chromium trên Mac, năm cú
phá mạnh; số đo trong mô tả PR); **điện thoại chưa đo**. Nếu không đạt thì hạ trần vận tốc
hoặc trần bước con trong `match.tres`, không chuyển sang physics body: một phép đo đối chứng trên cùng các cú đánh cho
thấy `RigidBody2D` cho bi chồng lên nhau và lọt qua băng khi phá, không lặp lại được kết quả trong một tiến trình và
không có xoáy (số đo nằm trong mô tả PR của bước này).

## 10. Trạng thái các phần

Trạng thái chung nằm ở [PROJECT_STATUS.md](PROJECT_STATUS.md), dòng PL.

| Phần | Trạng thái | Cần chủ dự án |
|---|---|---|
| Lõi vật lý, luật, trận, máy ba mức | Xong, có test | |
| Scene chơi thử, màn trận, đường ngắm, thanh lực, xoáy, HUD cảm ứng | Xong, vẽ bằng code | Chơi thử, góp ý cảm giác |
| Luyện tập một mình; chỉ chuột và cảm ứng; màn trận gọn | Xong, có test | Chơi thử, góp ý bố cục |
| Trên campus: bốn bàn Tòa A tầng 2, các màn dùng chung, lưu `pool_npc` | Xong, đã deploy | |
| Online 1v1: phòng chờ, trận, giữ chỗ 45 giây, đấu lại, lưu `pool` | Xong, đã deploy | |
| Âm thanh | Xong: phát theo va chạm, tiếng bàn là bản thu thật (CC0) | Nghe thử và chỉnh độ to, bản thu nào cho va chạm nào |
| Khung Figma: màn trận, bảng xoáy, thanh lực, HUD | Chưa làm | Duyệt Figma, màu nỉ |
| Art chính thức của bàn, bi, gậy | Chưa làm (đang vẽ bằng code) | Yêu cầu và duyệt art |
| Đo bản Web trên máy bàn và điện thoại | Máy bàn đạt; điện thoại chưa đo | Thử trên điện thoại |

## 11. Kiểm chứng

| Suite | Kiểm gì |
|---|---|
| `pool_physics_test` | Năng lượng không tăng; 1.000 cú phá không xuyên, không chồng bi, không bi nào ra ngoài; mọi bi dừng; cùng cú đánh cho cùng snapshot; bàn khôi phục từ snapshot bước giống hệt bàn gốc; đẩy đi xa hơn dừng, dừng xa hơn kéo; xoáy ngang đổi góc bật đúng chiều; bi qua miệng lỗ thì vào, bi chạm hàm lỗ thì không; đường ngắm |
| `pool_rules_test` | Bảng tình huống: bàn mở, chia nhóm, chạm sai bi, không chạm băng (cả cú phá), bi cái rơi, bi 8 sớm, bi 8 kèm lỗi, bi 8 khi phá, thắng hợp lệ; đặt bi cái; hết giờ; bỏ cuộc; snapshot của trận; luyện tập (không đổi lượt, không lỗi, không kết thúc, bi cái rơi thì đặt lại, xếp lại bàn) |
| `pool_ai_test` | Tìm ra cú thẳng; bỏ đường bị chắn; không ngắm bi sai luật; bi 8 đánh sau cùng; cùng seed cùng cú; chia nhỏ cho kết quả như chạy liền; số tick mô phỏng mỗi quyết định có trần |
| `pool_balance_test` | Tỉ lệ ăn bi trên 100 thế bàn mỗi mức trong dải của mục 6; mười trận máy đấu máy đều kết thúc, Khó thắng Dễ ít nhất 8 |
| `pool_perf_test` | Số bước con và số cặp bi phải xét của một cú phá chuẩn dưới trần cố định; thời gian theo mục 9 |
| `pool_audio_test` | Danh sách âm đủ và dưới 1 MB; mạnh hơn thì to và cao hơn; biến thể không lặp; âm nằm đúng phía bàn; mỗi tick chỉ các va chạm mạnh nhất; bi tựa nhau không kêu rè; tiếng phá một lần; hết đầu phát vẫn giữ tiếng rơi lỗ và không cắt ngang âm nào; tiếng bi lăn theo vận tốc, một cao độ, bật một lần mỗi cú; bi đứng yên thì im; không âm nào lặp; mọi file bắt đầu và kết thúc ở 0, các bản thu cùng kiểu to bằng nhau; cộng mọi âm kể cả bi lăn của 100 cú phá hết lực không vượt 0,95 toàn thang; mọi va chạm rõ trong 30 cú đánh đều có âm; cùng một cú phá nghe như nhau khi bàn được khôi phục từ snapshot như lúc online |
| `pool_prototype_test`, `pool_touch_test` | Scene chơi thử qua đường nhập liệu thật: đặt bi cái, ngắm, lăn chuột, không phím nào đánh được, đường ngắm, thanh lực, xoáy, gậy đi tiếp qua bi, hiệu ứng trên bàn và bản giảm chuyển động, viền các bi được đánh, lượt của máy, tạm dừng, âm thanh, kết quả, sao, luyện tập và nút Xếp lại bàn; cảm ứng gồm `touchcancel`, vùng an toàn (cả bàn, không chỉ các nút) |
| `pool_campus_test` | Bốn điểm vào ở tầng 2, các màn, luyện tập không báo kết quả, trận, kết quả, gửi và nhận điểm `pool_npc`, luật kiểm tra của server |
| `pool_netcode_test` | Không socket, mạng giả trễ 100 và 200 ms, mất gói 10%: cú đánh được áp đúng một lần; lệnh của người không giữ lượt bị bỏ; client không bao giờ xét cú trước server, bi không lùi, không đứng hình khi mạng khựng, cả khi client tính lệch server một chút; bi rơi ở tick cuối vẫn nghe và thấy; bàn bằng bàn của server ở cùng tick và lúc bi dừng; đồng hồ; rời trận; giữ chỗ, tổng thời gian vắng, vào lại giữa cú đánh, hết hạn, cả hai vắng; một ván trọn vẹn |
| `pool_online_test` | Server thật: người không đứng ở bàn tầng 2 bị từ chối; phòng chờ, chỉ chủ phòng bắt đầu; trận lưu `pool`, không Elo, có ĐRL; rời trận là thua; rớt mạng rồi quay lại trong hạn (đối thủ thấy đếm lùi), quá hạn, cả hai vắng; đổi người phá khi đấu lại; mở phòng chờ bida thì rời phòng chờ cầu lông; luồng trong shell kể cả mất kết nối |

Hiệu năng bản Web đo bằng tay trên scene chơi thử (hiện tick chậm nhất và trung bình).

## 12. Nguồn tham khảo và giấy phép

Không thêm dependency, không dùng asset của repo nào dưới đây. Giấy phép đọc từ chính repo ngày 2026-12-09.

| Nguồn | Giấy phép | Được dùng thế nào |
|---|---|---|
| [billiard-clash](https://github.com/Lujain-ALghamdi/billiard-clash) | MIT | Tham khảo bố cục dùng chung client và server, luật là hàm thuần trên vết va chạm, máy ngắm bi ma; viết lại bằng GDScript |
| [Pool And Billiards SFX Pack](https://papapleygames.itch.io/pool-and-billiards) (Suraj Kispotta) | CC0 1.0 | 15 bản thu tiếng gậy, bi, băng, lỗ, bi lăn; không lấy nhạc và tiếng đám đông của gói |
| [pooltool](https://github.com/ekiefl/pooltool) | Apache-2.0 | Phương trình trượt, lăn, xoáy; bi chạm bi có ma sát; băng theo Han 2005; bảng hằng số. Đoạn nào dịch sát thì kèm ghi công Apache-2.0. Không dùng bộ giải bậc bốn "1010" (giấy phép gốc chưa rõ) |
| [tailuge/billiards](https://github.com/tailuge/billiards) | GPL-3.0 | Chỉ học ý tưởng từ các bài báo nó trích; **không dịch code** (bản Web phát tán mã nên cả game sẽ phải theo GPL) |
| [BreakoutShot](https://github.com/danielKlmr/BreakoutShot) | MIT (code); âm thanh chưa rõ giấy phép | Bằng chứng về cách làm bằng `RigidBody2D`; không lấy asset |
| [djtroyal/pool](https://github.com/djtroyal/pool), [jarirepo/pool-game-2d](https://github.com/jarirepo/pool-game-2d), [GDGuru/8ball-pool](https://github.com/GDGuru/8ball-pool) | Không có file giấy phép | Chỉ học ý tưởng: server chỉ nhận cú đánh, đồng hồ dừng khi chờ nối lại, máy chấm cú đánh bằng mô phỏng, hành lang ngắm |
| 8 Ball Pool (Miniclip) | Sản phẩm thương mại | Chỉ học cơ chế chung của thể loại (kéo ngắm, thanh lực, bi ma, đặt bi cái sau lỗi, đồng hồ mỗi lượt); không dùng tên, hình, âm thanh hay bố cục màn |

Các bài báo gốc: Han 2005 (băng), Alciatore TP A-5, A-14 (bi chạm bi), TP A-30 (cú đánh).

## 13. Còn mở

- Khung Figma và art chính thức (mục 8): màu nỉ (xanh dương như bàn ở Tòa A hay màu khác) chốt khi duyệt Figma.
- Đo bản Web trên điện thoại (mục 9) và chơi thử trên điện thoại.
- Số liệu vật lý và dải cân bằng của máy là số ban đầu: chỉnh theo cảm giác chơi thật.
- Chỗ hẹn "Rủ gặp" ở bàn bida: chưa quyết.
- Để sau: xem trận, gọi lỗ cho bi 8.
