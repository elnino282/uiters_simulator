# Bóng bàn (PD-104, PD-114)

Minigame bóng bàn 3D ở bốn bàn bóng bàn Tòa A tầng 2: vợt đi theo chuột hoặc ngón tay, lực và hướng cú đánh lấy từ
chuyển động của vợt. Người chơi có thể đấu máy ba mức hoặc đấu 1v1 qua mã trận và lời mời xuyên phòng campus.

Chủ dự án đã chốt: sân là scene 3D thật, vẽ ở bội số nguyên của lưới 640×360, không làm mịn, màu `upl_core_v1` (mục 11; HUD
và menu theo [UI_STYLE.md](art/UI_STYLE.md)); phòng là khu bốn bàn bóng bàn Tòa A; đấu máy Dễ, Vừa, Khó như các
minigame khác; HUD, menu, màn kết quả lắp từ các khung đã duyệt; trận đấu máy lưu lên server và cộng ĐRL như bida (mã
game `pingpong_npc`).

Cơ chế chơi lấy cảm hứng từ thể loại bóng bàn điều khiển bằng con trỏ trên trình duyệt. Hình ảnh, giao diện, âm thanh
và tên là của UITERS; không dùng mã nguồn hay tài nguyên của game nào khác (mục 9).

## 1. Chạy

- **Scene chơi thử:** `game/scenes/minigames/pingpong/prototype.tscn`, mở trong Godot rồi bấm F6: chọn mức máy, bật
  "Hiện số đo" để xem tốc độ cú đánh, số tick tới lần nảy, độ cao đỉnh, độ dài loạt đánh, thời gian tick, FPS và kích
  thước lớp 3D. Khi export, feature tag `pingpong_playtest` đổi scene chính sang scene này (chưa có preset riêng): thêm
  tag vào Custom Features của preset Web, xuất ra `builds/pingpong/`, rồi bỏ thay đổi của `export_presets.cfg`.
- **Trên campus:** lên Tòa A tầng 2, tới khu bóng bàn ở góc tây bắc, đứng sát một bàn từ phía có lối đi rồi bấm **E** → chọn mức (nhớ mức lần trước) → vào
  trận; Cách chơi là một nút ở màn đó, trận đầu có câu nhắc ngắn. Esc lùi một màn; trong trận Esc hoặc nút Dừng mở bảng tạm dừng (Rời trận thì không tính kết quả).
  **Tập 5 quả** (nút ở màn vào trận): năm quả giao chậm, mỗi quả một điều (đỡ, đánh chéo, vung mạnh, xoáy ngược, tự do), mỗi
  quả đánh tối đa hai lần, cả bài dưới 40 giây. Enter hoặc Bỏ qua là xong ngay; không gửi server, không sao, không ĐRL.
  Hết trận có màn kết quả (điểm, số cú đánh, cú ăn điểm, lỗi tự đánh hỏng, loạt đánh dài nhất) với Đấu lại, Rời bàn, một câu khen hoặc gợi ý, và nút lên mức khi thắng hay thử mức dễ hơn khi thua.
  `PingpongWiring` chạy luồng này; các màn là khung dùng chung của các minigame đối kháng với chữ của bóng bàn, nền là
  phòng bóng bàn 3D. Hàng **Chơi với người** có **Đấu tại chỗ** và **Mã, link, xếp hạng** khi chơi online.
- **Lưu kết quả:** khi online, mỗi trận đấu máy gửi lên server là `pingpong_npc` (`PingpongScoreGame`): người chơi phải
  đứng ở bàn đó trên tầng 2 (`data/minigames/pingpong/pingpong_places.tres`), trận dài ít nhất 18 giây, và điểm phải
  là điểm kết thúc hợp lệ (11 điểm hơn 2, hoặc chạm 21). Trận lưu được thì cộng ĐRL như các minigame khác; không tính
  Elo, không có bảng xếp hạng.

### 1a. Bạn bè 1v1 (PD-114, PD-115)

**Đấu tại chỗ** mở thẳng phòng chờ hai ghế. Bạn cùng phòng campus đến đúng bàn và cũng chọn **Đấu tại chỗ**.
Cả hai bấm **Sẵn sàng**, rồi chủ trận bấm **Bắt đầu**. Trận này không tính Elo.

**Mã, link, xếp hạng** mở trang tạo phòng và nhập mã, với **Quay lại**, **Xếp hạng** và **BXH Elo** ở hàng dưới.
Cả hai chọn **Xếp hạng** ở cùng bàn, cùng phòng campus để tính Elo. **BXH Elo** hiện 5 người dẫn đầu và hạng của mình.
Trận riêng dưới đây là giao hữu xuyên phòng.

1. Chủ phòng đứng ở bàn, chọn **Mã, link, xếp hạng → Tạo phòng**. Mỗi bàn trong từng phòng campus có một trận riêng.
   Mã, **Chép link**, **Chép mã** và danh sách bạn online để **Mời** nằm chung một màn. Link mở bản Web và đưa người
   nhận vào thẳng ghế trống sau khi họ đăng nhập, vào campus và đủ điều kiện chơi. Mã hết hạn hoặc phòng đủ người thì
   màn nhập mã hiện lý do, mã đã điền sẵn. Nếu trình duyệt chặn quyền chép, có thể sao chép dòng liên kết bằng tay.
2. Người đã đăng nhập và ở trong bất kỳ phòng campus nào có thể chọn **Menu → Bạn bè → Nhập mã trận**,
   nhập mã tại bàn hoặc bấm **Đồng ý** trên thẻ mời. Thẻ hiện 15 giây rồi thu vào Bạn bè. Lời mời có hiệu lực
   tối đa 2 phút, hết sớm khi mã đổi, phòng đủ người hoặc đóng.
   - Đầu danh sách bạn hiện số lời mời đang chờ. Bấm **Hủy mời** bên cạnh tên để thu hồi thẻ của riêng người đó.
     Chủ bàn nhận thông báo khi người nhận **Bỏ qua**, bận, rời phòng hoặc khi lời mời hết hạn.
   - Bấm **Làm mới** để cập nhật danh sách. Người đang chơi trò khác hoặc đang có ghế online hiện **Đang bận**.
     Máy chủ kiểm tra lại lúc mời và thu hồi lời mời đang chờ nếu bạn đó vào trò khác.
   - Lời mời không giữ ghế. Hủy lời mời không thu hồi mã đã gửi riêng. Muốn vô hiệu hóa cả link lẫn mã cũ, bấm **Đổi mã**.
3. Mã trận gồm 6 ký tự, bỏ I, O, 0, 1, có hiệu lực 10 phút (bàn cũng được giữ chừng đó) và tách riêng với mã phòng campus. Ai có mã cũng có thể
   vào ghế trống nếu hai bên không chặn nhau. Chủ trận có thể **Đổi mã** hoặc **Mời ra** (tự đổi mã).
   Khách vào là đã sẵn sàng, chủ phòng chỉ bấm **Bắt đầu**. Khách cần thêm thời gian thì bấm **Chờ mình chút**; khi
   đó chủ phòng chưa bắt đầu được. Mã hết hiệu lực lúc trận bắt đầu. Đấu tại chỗ và Xếp hạng vẫn cần cả hai bấm
   **Sẵn sàng**.
   Trong lúc chờ có thể sang tab khác để gửi link: ghế vẫn giữ, tên tab đổi thành "● … đang chờ bạn · UITERS" khi bạn vào.
   Người kia vắng thì màn chờ ghi rõ và có nút **Chơi với máy trong lúc chờ**; họ quay lại thì ván với máy kết thúc.
4. Sau 3 giây đếm ngược, mỗi người nhìn từ phía gần bàn. Trên cả hai máy, người ở ghế đầu cầm vợt đỏ,
   người ở ghế thứ hai cầm vợt xanh dương. Bảng điểm hiện hai người, quyền giao, thời gian còn lại
   và độ trễ xác nhận thao tác ước tính. Khi trễ từ 150 ms hoặc lâu chưa có cập nhật, chỉ báo mạng đổi màu.
   Mỗi lần giao có 15 giây. Quá giờ mất điểm, hai lần giao liên tiếp của cùng người đó quá giờ
   thì thua trận. Mở menu vẫn chạy đồng hồ và trận.
5. Mất kết nối giữa loạt đánh (kể cả khi máy không gửi gì quá 5 giây, như đứt sóng hay ẩn tab) thì quả bóng đó vẫn chơi nốt, vợt của người vắng không đỡ; rớt mạng không giữ lại được
   một quả sắp thua. Tới lần giao kế tiếp trận đứng yên chờ, tối đa 30 giây một lần và 60 giây cả trận cho mỗi người (tính
   cả các lần đếm ngược khi quay lại). Đăng nhập lại đúng tài khoản trong hạn để nhận lại ghế và đếm ngược 3 giây trước
   khi chơi tiếp; màn của người ở lại giữ nguyên. Rời trận, hết hạn nối lại hoặc rớt mạng khi 60 giây đó không còn đủ thì thua;
   nếu điểm cuối đã ngã ngũ thì tính theo tỉ số. Nếu cả hai đều vắng khi hết hạn thì hủy.
6. Máy chủ ghi một kết quả cho cả trận (`pingpong`, `friend_1v1`), cộng ĐRL theo quy tắc chung, chỉ thay đổi Elo nếu đấu xếp hạng.
   Màn kết quả hiện trạng thái lưu, điểm, cú đánh, cú ăn điểm, lỗi và loạt dài nhất. Nếu cả hai còn ở bàn, hai bên
   có 60 giây cùng chọn **Đấu lại** để đổi người giao đầu tiên. Rời bàn trở về vị trí đang đứng trong phòng của mình.

## 2. Điều khiển

- Vợt luôn nằm dưới con trỏ chuột, không cần bấm. Trên màn chạm, vợt đi theo ngón tay khi ngón đang chạm (vẽ cao hơn
  ngón một chút để không bị che) và đứng yên khi nhấc ngón. Khi một ngón đang giữ vợt, game bỏ qua chuyển động
  chuột mà trình duyệt có thể gửi kèm mỗi lần kéo. Nhấc ngón lên là có thể dùng chuột lại.
- Con trỏ lên cao thì vợt tiến về phía lưới và nhỏ dần; sang hai bên thì vợt nghiêng ra ngoài. Vợt còn nghiêng theo
  hướng đang vung.
- **Trúng bóng:** vợt đánh trúng khi nó che quả bóng *như nhìn trên màn hình*, bóng đã nảy ở nửa bàn của mình; không cần
  đúng độ sâu. Vợt chạm bóng ở chỗ gần tâm vợt nhất trên đường vung. Trước khi bóng nảy, vợt đi qua bóng mà không chạm.
- **Giao bóng:** bóng chờ lơ lửng trên nửa bàn của người giao và đi theo vợt sang hai bên. Quẹt vợt qua bóng để giao;
  vợt đứng yên hoặc nhích chậm thì không tính. Quả giao nảy bên sân mình rồi mới sang.
- **Cú đánh:** vung về phía lưới càng nhanh thì bóng đi càng mạnh, bay càng thấp và rơi càng sâu. Giữ vợt đứng yên
  trên đường bóng là chặn bóng.
- **Hướng bóng theo đúng cú vung nhìn trên màn hình:** vung thẳng lên thì bóng đi thẳng dọc bàn, dù vợt đang ở giữa
  hay sát biên; vung từ phải sang trái thì bóng sang trái, từ trái sang phải thì sang phải; vung càng chéo bóng càng
  chéo (tối đa khoảng 30°), vung ngang hẳn bóng vẫn qua lưới và đi về bên đó. Hướng tính theo lúc vợt chạm bóng: lấy
  đà ngược chiều hay vừa di vợt ngang tới chỗ bóng không làm lệch cú đánh.
- **Xoáy** sinh từ chuyển động của vợt lúc chạm, không có nút riêng:
  - vung ngang → xoáy ngang: bóng cong ngược lại một chút khi bay (đúng vật lý), không đủ để đổi bên;
  - vung tới nhanh → xoáy tới: bóng chúi xuống nên cú mạnh vẫn rơi trong bàn, nảy xong vọt đi;
  - kéo vợt lùi lúc chạm → xoáy lùi: bóng bay nổi, nảy ngắn và chậm lại;
  - bóng xoáy ngang tới vợt thì bật lệch theo chiều xoáy.
  Quả bóng có một mảng sáng để thấy nó quay.
- Esc hoặc nút Dừng mở bảng tạm dừng trên máy tính. Trên điện thoại, chạm II ở góc trên phải hoặc dùng Quay lại
  trên Android. Nút II cao 50 px và tránh vùng khuyết. Cách chơi trong bảng tạm dừng hiện hướng dẫn theo kiểu điều khiển đang dùng.
  Khi ứng dụng mất tiêu điểm, game mở bảng tạm dừng và nhả ngón giữ vợt. Trận online vẫn tiếp tục. Mũi tên chuột ẩn khi nó là vợt.

## 3. Luật

Trận tới 11 điểm, cách 2 điểm, tối đa 21; mỗi bên giao 2 quả rồi đổi, từ 10 đều thì đổi sau mỗi điểm; người chơi giao
trước.

| Sự kiện trong loạt đánh | Kết quả |
|---|---|
| Bóng nảy lần đầu bên người nhận | Đánh tiếp |
| Bóng nảy lần hai bên người nhận, hoặc rời bàn sau khi đã nảy ở đó | Điểm cho người đánh |
| Bóng nảy bên sân của chính người đánh, hoặc ra ngoài mà chưa chạm sân đối thủ | Điểm cho đối thủ |
| Bóng chạm lưới rồi vẫn sang | Đánh tiếp |
| Bóng chạm mép trên của bàn (tâm bóng cao hơn mặt bàn) | Tính là một lần nảy ở nửa bàn đó |
| Bóng chạm cạnh bên hay mặt dưới của bàn | Không tính là nảy |
| Vợt gặp bóng khi nó chưa nảy bên mình, hoặc bóng do chính mình vừa đánh | Không chạm, đánh tiếp |

Không cho chặn bóng sát lưới trước khi nảy: ở đó chỉ cần vẩy vợt liên tục là thắng máy. Quả giao chạm lưới rồi sang vẫn
đánh tiếp (không giao lại). Một luật tuỳ chọn trong `match.tres`: quả giao phải nảy bên sân người giao trước
(`serve_own_bounce`, **đang bật**, như bản tham chiếu).

## 4. Vật lý và cú đánh

Đơn vị mét và giây; bàn thật 2,74 × 1,525 m, cao 0,76 m, lưới 0,1525 m, bóng bán kính 20 mm. Mỗi tick 60 Hz chia bốn
bước con. Mọi con số nằm trong `game/data/minigames/pingpong/match.tres` (`PingpongParams`).

- **Bay:** trọng lực 5,6 m/s² (thấp hơn thật để bóng bay chậm và nổi như bản tham chiếu, ước lượng từ số đo khoảng
  5 m/s²), lực cản bậc hai, lực Magnus của xoáy (`magnus`).
- **Nảy bàn:** độ nảy giảm khi bóng rơi mạnh; bàn ma sát với bóng, và một phần tốc độ bề mặt của xoáy thành tốc độ bóng
  (`spin_bite`): xoáy tới làm bóng vọt, xoáy lùi làm bóng khựng, xoáy ngang làm bóng lệch. Phần này không vượt quá năng
  lượng cú nảy vừa mất, nên bóng không bao giờ nảy ra mạnh hơn lúc tới.
- **Cạnh bàn:** mặt bàn là một tấm dày 5 cm (`table_thickness`). Bóng dội ra khỏi mép, cạnh bên và mặt dưới theo hướng
  của điểm chạm, không xuyên qua bàn.
- **Lưới:** bóng thấp hơn mép lưới bị chặn lại; bóng chạm mép thì lăn qua và mất bớt tốc độ.
- **Tường:** bóng bay ra quá 4,5 m (`out_distance`) thì dội vào tường và rơi xuống sàn (`wall_bounce`), không dừng giữa
  không trung.
- **Vợt:** tốc độ vợt đo trên bốn tick gần nhất (máy vẽ 30 hay 60 khung/giây đều ra cùng cú đánh). Độ lớn tăng nhanh
  giảm chậm để đỉnh của cú vung còn nguyên lúc chạm bóng; hướng là hướng vợt vừa đi, và chỉ phần tốc độ cũ theo hướng
  đó được giữ, nên cú lấy đà hay cú di vợt ngang trước đó không lẫn vào. Vùng trúng là một elip nửa rộng 12 cm, nửa cao 14 cm quanh tâm vợt, xét trên tia nhìn từ
  mắt của ghế (`sight_height`, `sight_depth`, `hit_reach`).
- **Cú đánh:** tốc độ tới của bóng = `stroke_swing` × tốc độ vung tới + `stroke_rebound` × tốc độ bóng dội lại, kẹp
  trong 2,5–8 m/s (giao bóng 2,4–3,7 m/s); hướng theo độ chéo của cú vung *như mắt của ghế nhìn thấy*
  (`PingpongSim.seen_across`: vợt đi xa dần ở một bên thì trông như trôi vào giữa, phần đó được trừ đi; `stroke_aim`,
  `aim_limit`); vợt đang vung thì bóng không giữ lại vận tốc ngang cũ, vợt đứng yên thì giữ một phần; độ nâng do trò
  chơi giải để bóng qua lưới, có tính lực Magnus (cú nhẹ qua cao 14 cm, cú mạnh qua sát 5 cm), vì con trỏ chỉ có hai
  chiều. Bóng thấp ở phía sau bàn được nâng thêm cho vừa qua đầu bàn.
- **Xoáy của cú đánh:** ngang `spin_side` (nhỏ: lệch do xoáy không quá 1/4 độ lệch do hướng vung), tới `spin_top` (phần tốc độ vung vượt `top_from`), lùi `spin_back`, trần
  `spin_cap` 200 rad/s; `spin_react` là mức bóng xoáy bật lệch khỏi vợt. Quả giao chỉ nhận xoáy ngang.

## 5. Máy

Ba mức trong `ai_easy.tres`, `ai_normal.tres`, `ai_hard.tres` (`PingpongAIParams`): độ trễ phản xạ, tốc độ đưa vợt,
dải lực vung, vùng nhắm trả bóng, và sai số ngắm. Sai số ngắm lớn dần theo tốc độ bóng tới, độ xoáy của nó, quãng vợt
phải với và độ dài loạt đánh; máy không còn "đoán sai hẳn" ngẫu nhiên. Máy bay thử quả bóng trên một bản sao của trận
để biết nó sẽ ở đâu (kể cả quả giao nảy bên sân người giao), thử vài cú vung có xoáy và chọn cú rơi gần điểm nhắm nhất,
rồi điều khiển vợt bằng đúng loại đầu vào của người chơi.

Máy đấu máy (16 trận mỗi cặp): loạt đánh trung bình 3,0 cú (Dễ), 5,3 cú (Vừa), 11,0 cú (Khó); mức trên thắng mức dưới
16–0; không quả giao nào hỏng, không cú nào ra ngoài. Lối chơi rập khuôn (vẩy vợt liên tục, vòng tròn, chỉ chặn, chờ sát
lưới) thua mức Vừa. Chưa so với độ khó của bản tham chiếu (mục 6).

## 6. Còn phải đo và chỉnh

Số đo lấy từ một game bóng bàn cùng thể loại chạy trong trình duyệt của ứng dụng: script phát chuyển động chuột và đọc
vị trí bóng, bóng đổ, vợt từ điểm ảnh mỗi khung hình; chỉ đo hành vi, lấy bàn làm thước. Mới đo được một lượt (quả giao
thẳng, nhanh); các nhóm còn lại cần khung trình duyệt hiển thị suốt lúc đo, hoặc một đoạn quay 60 khung/giây.

| Số | Bản tham chiếu | Của mình | Trạng thái |
|---|---|---|---|
| Quả giao: chạm vợt → nảy bên mình → nảy bên kia | ≈ 85 ms → ≈ 660 ms | ≈ 85 ms → ≈ 690–720 ms | Đã chỉnh theo số đo |
| Máy đánh trả sau khi bóng nảy bên nó | ≈ 370 ms, gần đỉnh, cao ≈ 0,35 m | Tuỳ mức | Đo một lần |
| Trọng lực suy ra | ≈ 5 m/s² | 5,6 m/s² | Đã chỉnh |
| Cú trả của máy: chạm vợt → nảy bên mình | ≈ 420 ms (≈ 5 m/s), nảy thấp ≈ 5 cm | 2,5–8 m/s | Đo một lần |
| Chờ giữa hai điểm | ≈ 0,2 s rồi bóng trượt vào ≈ 0,5 s | 0,75 s | Đã chỉnh |
| Quả giao nảy bên sân người giao trước | Có | Có | Đã chỉnh |
| Bóng chờ cao bao nhiêu, đi theo vợt | ≈ 11 cm, theo vợt | 20 cm, theo vợt | Ước lượng |
| Vợt nghiêng theo hướng vung | Có | Có | Đã làm |
| Camera | Ước lượng từ ảnh chụp | mắt (0; 1,05; 3,22), nhìn về (0; 0; 0,86), 42° | Ước lượng |
| Xoáy: bóng cong, lệch khi nảy, chúi, nảy ngắn bao nhiêu | Chưa đo | Hệ số ở mục 4 | **Chưa đo**: xoáy hiện theo cơ học bóng bàn, chưa khớp số |
| Vợt lệch bao xa vẫn trúng | Chưa đo | Elip nửa rộng 12 cm, nửa cao 14 cm | Chưa đo |
| Điểm thắng, số quả giao mỗi lượt | Chưa đo | 11 điểm, 2 quả | Chưa đo |
| Độ dài loạt đánh với máy ở trận đầu và trận sau | Chưa đo | Mục 5 | Chưa đo |

## 7. Âm thanh

Chỉ giữ phần trọng tâm: **tiếng vợt chạm bóng** (2 bản thu, to bằng nhau) và **tiếng bóng nảy bàn**. Không có tiếng
lưới, tiếng sàn hay âm nền; tiếng ghi điểm, thắng và thua là của phản hồi chung (bên dưới). Phát theo va chạm của trận (`PingpongSim.hits`) bằng bộ
phát của bida (`PoolAudio`) với danh sách `game/data/minigames/pingpong/pingpong_sounds.tres`: va chạm mạnh thì to và
cao hơn, nghe lệch về bên bàn nơi nó xảy ra; tạm dừng thì im. Cùng lực, tiếng vợt cao hơn tiếng bàn 3–5 dB theo mức RMS trong 80 ms đầu.

Ba file ở `game/assets/audio/pingpong/` do `tools/audio/make_pp_sfx.py` dựng từ bản thu CC0 (cắt đúng cú chạm, rút
ngắn tiếng vang của phòng, bắt đầu và kết thúc ở 0, lưu không nén); nguồn, giấy phép và mã băm ở
`game/art_source/pingpong_sfx_cc0_v01/README.md`. Chưa ai nghe thử: cách cắt và mức to chọn theo số đo. Hai bản thu
của OpenGameArt chỉ có 8 kHz nên tiếng bàn hơi đục; bản Freesound là bản nghe thử MP3 của trang (file WAV gốc cần tài
khoản Freesound).

Khi đấu online, tiếng và chớp phát đúng lúc quả bóng đang hiện đi qua chỗ chạm, mỗi cú một lần.

Phản hồi chung (`GameFeel`, giống bida và Lớp học): vợt chạm bóng là mức nhỏ (vài tia phía trên chỗ chạm, càng về
cuối loạt đánh dài càng ít tia); mình ghi điểm là mức vừa (sân khựng 4 khung hình, rung nhẹ, "+1", một nốt nhẹ sau khoảng 60 ms,
cao dần mỗi điểm liên tiếp, mất điểm thì về lại); hết trận là đoạn kết chung ([UI_STYLE.md](art/UI_STYLE.md) mục 6, "Đoạn kết
trận"), "Sát nút!" khi hơn 1 điểm hoặc thắng sau 10-10.
Khựng chỉ dừng hình vẽ của sân, trận vẫn chạy. Bật "Giảm chuyển động (mọi môn)" thì không rung, không khựng, tia còn một
nửa.

## 8. Chưa làm

- Đo bản Web trên điện thoại: FPS, thời gian tick; chưa ai chơi thử bằng tay trên điện thoại.
- Khung Figma cho menu, HUD và màn kết quả. Hiện dùng khung chung của các môn đối kháng và bảng điểm riêng.
- Khi phát hành, cần cập nhật máy chủ và bản Web cùng [phiên bản giao thức](NETWORK_DEV.md#5d-shared-private-games-and-ranked-courts-pd-115). Giữ nguyên cấu trúc cơ sở dữ liệu.

## 9. Nguồn và giấy phép

Mã viết mới bằng GDScript từ cơ học chuẩn (lực cản bậc hai, va chạm có ma sát của quả cầu rỗng, xung lực). Bốn dự án mở
đã xem để tham khảo ý tưởng, không dùng mã hay tài nguyên của dự án nào: `softchris/octo-pong`,
`0x-Professor/3d-Table-tennis` và `dryanguasr/TableTennis` không có file giấy phép; `jamjarlabs/table_tennis` (MIT) là
Pong 2D. Hình của sân vẽ bằng mã của dự án (mục 11). Bản tham chiếu chỉ được đo hành vi qua màn hình: không đọc mã,
không dùng hình, âm thanh, bố cục hay tên của nó.

Âm thanh (CC0 1.0, chủ dự án duyệt ngày 2026-12-11):

| Nguồn | Giấy phép | Dùng |
|---|---|---|
| [Ping pong ball hit](https://freesound.org/people/michorvath/sounds/269718/) (michorvath, Freesound) | CC0 1.0 | Một tiếng vợt chạm bóng |
| [ping pong sounds](https://opengameart.org/content/ping-pong-sounds) (Aj_, OpenGameArt) | CC0 | Tiếng vợt và tiếng bàn |

## 10. Test

| Suite | Kiểm gì |
|---|---|
| `pingpong_physics_test` | Đầu vào số nguyên, thả bóng, năng lượng, lưới, sàn, giao bằng cú quẹt (nảy bên mình trước), cạnh, mép và mặt dưới của bàn, bóng không kẹt trong bàn, tường, cú nảy có xoáy không sinh năng lượng, cú đánh từ sau bàn, vùng trúng theo mắt nhìn, xoáy ngang, tới, lùi và trần xoáy, hướng bóng theo cú vung nhìn thấy (thẳng, phải sang trái, trái sang phải, sau cú lấy đà), vợt nhanh không xuyên bóng, 30 và 60 mẫu/giây, lặp lại y hệt, snapshot, đối xứng hai bên, thời gian tick |
| `pingpong_rules_test` | Bảng luật, luật tuỳ chọn, ai được đánh và lúc nào, lượt giao, điểm kết thúc, cả một trận, chặn bóng, bỏ cuộc |
| `pingpong_ai_test` | Máy đấu máy: trận nào cũng kết thúc, không hỏng quả giao, mức cao đánh dài hơn và thắng mức thấp, lặp lại y hệt |
| `pingpong_audio_test` | Chỉ có tiếng vợt và tiếng bàn, file bắt đầu và kết thúc ở 0, hai bản thu vợt to bằng nhau, cú mạnh to và cao hơn, lệch đúng bên, một trận chỉ phát hai tiếng đó, im khi tạm dừng |
| `pingpong_view_test` | Phép chiếu của camera, con trỏ lên mặt phẳng vợt, độ lắc; con trỏ đi thẳng lên thì bóng đi thẳng; lớp 3D theo hệ số phóng nguyên của cửa sổ, không làm mịn, màu trong bảng, vợt nghiêng theo cú vung, vệt bóng, bóng đổ, chớp chạm |
| `pingpong_prototype_test` | Scene chơi thử qua đầu vào thật: sân 3D, vợt dưới chuột, giao bóng bằng cú vuốt xen lẫn sự kiện chuột trên Web di động, máy trả bóng, tạm dừng, nhấc ngón rồi dùng chuột, kết quả, trận thứ hai |
| `pingpong_campus_test` | Bốn điểm vào ở tầng 2, các màn, trang Cách chơi, trận có mặt hai bên, tạm dừng, kết quả, gửi và nhận điểm `pingpong_npc`, luật kiểm tra của server; với server thật: đứng ngoài bàn bị từ chối, điểm không hợp lệ bị từ chối, trận hợp lệ được lưu và cộng ĐRL |
| `pingpong_netcode_test` | Hai máy dự đoán và đối chiếu với server qua mạng mô phỏng trễ, gói dồn và trùng. Kiểm tra giao bóng, mất mạng giữa loạt đánh, tổng thời gian vắng, rời trận sau điểm cuối, hủy trận, bóng đang hiện không nhảy và hiệu ứng chỉ phát một lần |
| `pingpong_online_test` | WebSocket thật, cùng và khác phòng, mã và lời mời, giao diện hai ghế, chặn, đổi phiên, khôi phục trận, lưu điểm, ĐRL và đấu lại |

## 11. Hình ảnh

Sân là 3D thật, vẽ trên lưới 640×360 ở cả máy tính và màn chạm, rồi phóng nguyên lần như sân 2D. Không khử răng cưa, không thay đổi góc nhìn hoặc vị trí điều khiển. Bóng (vị trí, độ quay, cả lúc nảy), vợt và
độ nghiêng của vợt được vẽ theo từng khung hình giữa hai tick 60 Hz, nên màn hình 120 Hz cũng mượt. Không có đèn: mỗi mặt là một màu `upl_core_v1` hoặc một họa tiết pixel; khối nào cũng
tô theo ánh sáng từ trên bên trái ([STYLE_GUIDE.md](art/STYLE_GUIDE.md)); bóng, vợt và bàn có viền mực `#222034` rộng
1 điểm ảnh của game.

- **Phòng:** góc bốn bàn bóng bàn của Tòa A tầng 2, theo đúng art tầng 2 đã có: sàn gạch kem 60 cm, tường ngoài trắng
  có cửa chớp và dải trần tối sau lưng đối thủ, vệt nắng trên sàn, hai cột trắng chân ốp nâu, một bàn thứ hai và hàng
  ghế xanh ở xa. Bàn mặt xanh đậm vạch kem, thành tối, chân gấp xám có bánh xe, lưới xám nút xanh.
- **Họa tiết:** `game/assets/minigames/pingpong/pp_*_v01.png`, vẽ bằng
  `game/art_source/pingpong_room_v01/make_pingpong_room.py` (dùng bảng màu và hàm vẽ của bộ Tòa A; `--check` so file
  với bản vẽ lại). Trạng thái `review`, chờ chủ dự án duyệt.
- **Phản hồi khi đánh:** vợt nghiêng và chúi theo cú vung (cả vợt máy), vợt đối thủ vươn tới bóng lúc chạm, chớp nhỏ ở chỗ bóng chạm vợt, bàn, lưới, vệt
  sau bóng khi bóng nhanh hơn `trail_speed` (vị trí bóng ở các tick trước), bóng đổ nhỏ lại khi bóng lên cao và nằm trên sàn khi bóng ra ngoài bàn,
  tỉ số sáng lên khi có điểm.
