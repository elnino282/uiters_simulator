> Đã thay thế 15/11/2026 – xem [BASKETBALL.md](../../BASKETBALL.md)

# Phân tích cơ chế gameplay: Basketball Stars (Y8)

Ngày phân tích: 2026-11-15. Mục đích: lấy cơ chế thể loại (bóng rổ đối kháng 1v1/2v2 góc nhìn ngang) làm tham chiếu
cho minigame **Đối kháng bóng rổ** ở sân UIT. Đây là tài liệu nghiên cứu, không phải bản sao: minigame của chúng ta
dùng nhân vật, tên, art, âm thanh, sân và giao diện riêng. Không đưa mã, hình, âm thanh hay dữ liệu của game gốc vào repo.

Tài liệu đi kèm:
- [PARAMETERS.md](PARAMETERS.md): bảng thông số và quy đổi sang hệ 640×360 của dự án.
- [MECHANICS_SPEC.md](MECHANICS_SPEC.md): state machine và công thức.
- [GODOT_ARCHITECTURE.md](GODOT_ARCHITECTURE.md): kiến trúc Godot đề xuất.
- [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md): kế hoạch theo giai đoạn.
- [FIGMA_REVIEW.md](FIGMA_REVIEW.md): rà soát wireframe Figma.

## 0. Nhãn độ tin cậy

| Nhãn | Nghĩa |
|---|---|
| **[XM]** | Xác minh từ mã JavaScript công khai của bản game đang chạy (hằng số, điều kiện, công thức). |
| **[ĐO]** | Xác minh bằng đo trong lúc chơi (ghi toạ độ theo frame, quan sát màn hình). |
| **[ƯL]** | Ước lượng hoặc suy ra từ các giá trị [XM] (có ghi cách tính và sai số). |
| **[GT]** | Giả thuyết: suy luận hợp lý nhưng chưa kiểm chứng. |

## 1. Phương pháp và giới hạn

1. **Mở trang và tìm bản chạy.** Trang Y8 nhúng game bằng một iframe khai báo trong `#item-container`
   (`async_content`). Bản chạy là thư mục HTML5 công khai `storage.y8.com/y8-studio/html5/madpuffers/Basketball_2019_new/`,
   tiêu đề trang "Basketball Legends", phiên bản hiển thị 1.0.7y, nhà phát triển Mad Puffers. **[XM]**
2. **Xác định engine.** Phaser CE **2.6.4** (canvas 1066×640), vật lý **Nape**, animation xương **DragonBones**
   (30 fps), logic khoá `desiredFps = 40` (bước 0,025 s). Gói mã chính `basketball_legends_2019.min.js` (≈1,16 MB,
   webpack, TypeScript biên dịch, giữ tên lớp). **[XM]**
3. **Phân tích tĩnh.** Tách gói thành 110 module, đọc các module gameplay: `ObjectsData`, `Constants`, `PlayerObject`,
   `BallObject`, `BasketObject`, `ArenaObject`, `MatchProcessor`, `MainGameCore`, `NapePhysics`, `BaseAIController`,
   `AIController2`, `AISkillsData`, các controller người chơi, `EnergyBar`, `ShieldObject`, `Teleport`, `TimerObject`,
   `MatchData`, `TournamentData`, `ScoresCalculator`, `Inventory`. Bản sao gói chỉ nằm ở scratchpad, không chạy.
4. **Phân tích động.** Chơi Quick Match (thua 3:4), mở menu 1 Player và Tournament; ghi toạ độ cầu thủ và bóng bằng
   `requestAnimationFrame`; đọc thời lượng animation từ dữ liệu DragonBones đã nạp trong bộ nhớ của trang. Phím được
   gửi bằng sự kiện bàn phím tổng hợp vì phím từ trình duyệt nhúng không tới canvas.
5. **Không vượt bảo vệ.** Không đăng nhập Y8 (chọn "Local Save"), không bỏ qua quảng cáo (đóng bằng nút Close của
   chính quảng cáo), không động tới reCAPTCHA, không sửa trạng thái game.

Giới hạn: chưa chơi hết một giải đấu, chưa đo 2 người cùng máy và 2v2 bằng tay (đọc từ mã), chưa đo cảm ứng di động.
Nội dung trang Y8 nói "Basketball Stars"; bản đang chạy là "Basketball Legends 2019" cùng nhà phát triển. Phân tích
dưới đây là của bản đang chạy.

## 2. Hệ toạ độ và sân

- Thế giới logic 800 px rộng; hiển thị phóng 1,3333 (1066×640). Trục y hướng xuống. **[XM]**
- Sàn: mặt trên ở **y = 420**. Tường bóng ở x 0–5 và 795–800; tường cầu thủ ở x −80…−40 và 840…845, nên cầu thủ
  có thể đi ra ngoài mép màn hình khoảng 30–40 px còn bóng thì không. **[XM]**
- Rổ: tâm vành cách tường **55 px** (x = 55 và 745), vành ở **y = 200** (cao hơn sàn 220 px), bán kính vành 30
  (ba điểm va chạm bán kính 7 ở hai mép và giữa), bảng 12×120 px phía sau vành, lưới gồm 9 thân động nối khớp. **[XM]**
- Cả sân nằm gọn trong một màn hình, **không cuộn camera**. **[ĐO]**
- Đội trái (`SIDE = −1`) tấn công rổ phải; đội phải (`SIDE = 1`) tấn công rổ trái. **[XM]**

## 3. Điều khiển

| Hành động | 1 người (cả hai bộ phím) | P1 (2 người) | P2 (2 người) | Nguồn |
|---|---|---|---|---|
| Chạy trái/phải | ← → hoặc A D | A D | ← → | [XM] |
| Dash | Nhấn đúp hướng (lần nhấn mới cách lần nhả trước < 460 ms) | A A / D D | ← ← / → → | [XM] |
| Nhảy (có bóng = nhảy tấn công) | ↑ hoặc W | W | ↑ | [XM] [ĐO] |
| Hành động: ném (có bóng) / cướp (không bóng) | X hoặc L | B | L | [XM] |
| Chặn (không bóng) / giả ném (có bóng) | ↓ hoặc S (giữ) | S | ↓ | [XM] |
| Siêu kỹ năng | Z hoặc K | V | K | [XM] |
| Tạm dừng / hướng dẫn | nút ‖ và ? trên HUD | | | [ĐO] |

Ghi chú [XM]: hành động chỉ nhận một lần mỗi lần nhấn (phải nhả phím rồi nhấn lại). Chặn/giả ném giữ đến khi nhả.
Trên di động có nút ảo; nút ném đổi biểu tượng khi cầm bóng.

## 4. Di chuyển, nhảy, va chạm cầu thủ

| Cơ chế | Mô tả | Nguồn |
|---|---|---|
| Chạy | Vận tốc ngang đặt thẳng ±250 px/s (±212,5 khi cầm bóng, 85%). Không có gia tốc: bắt đầu và đổi hướng tức thì. Khi chạy, ma sát chân = 0. | [XM] |
| Dừng | Thả phím: ma sát chân trở lại, vận tốc ×0,95 mỗi bước khi đã ở trạng thái idle; thực tế dừng gần như ngay. | [XM] |
| Tốc độ đo | ≈238 px/s trung bình trên 0,7 s (chênh ≈5% so với 250, có thể do bước 40 Hz và lúc ma sát). | [ĐO] |
| Điều khiển trên không | `move()` không kiểm tra chạm đất: **lái ngang toàn phần khi đang bay**. | [XM] |
| Nhảy | Vận tốc lên 600 px/s; trọng lực cầu thủ = 450 × hệ số gravMass 3 = 1350 px/s². Lý thuyết: đỉnh 133 px, thời gian bay 0,89 s. | [XM] [ƯL] |
| Nhảy đo được | Bay ≈0,82 s, cao ≈125 px (ngưỡng phát hiện 1 px, lượng tử 25 ms). Gia tốc hiệu dụng ≈1 450 px/s². | [ĐO] |
| Tiếp đất | Animation landing 7 frame (0,23 s), không hành động được tới khi xong. | [XM] |
| Cầu thủ với nhau | Không va chạm (đi xuyên qua nhau). Chỉ khi đối thủ đang **đứng chặn** (giữ ↓) thì có thêm thân chặn 20×70 va chạm với cầu thủ, khối lượng hấp dẫn ×2. | [XM] |
| Bóng với thân cầu thủ | Không va chạm; chỉ có cảm biến tay (30×80) để bắt bóng và "thanh chặn" khi nhảy chặn. | [XM] |
| Hitbox thân | Hộp 20×70 tâm tại thân (đứng: tâm y = 385). | [XM] |
| Đứng chờ có bóng | Sau 3–4 s đứng yên cầm bóng: diễn hoạt "dắt bóng" ngẫu nhiên 1 trong 3 kiểu (0,67–1,03 s). Thuần trình diễn. | [XM] |

## 5. Bóng

### 5.1 Trạng thái và quyền sở hữu

- Trạng thái bóng: `up` (tung giữa sân), `inHands`, `shooting`, `basket` (đã chạm vành/bảng), `dunk`, `block`, `steal`,
  `down` (rơi khỏi tay), `bounce`, `score`. **[XM]**
- **Bắt bóng:** bóng chạm cảm biến tay của cầu thủ có cờ `canTakeInHands` thì vào tay, **trừ khi** bóng đang
  `shooting` hoặc `inHands`. Nghĩa là không thể cắt một cú ném đang bay; chỉ chặn được bằng nhảy chặn. Sau khi bóng
  chạm vành/bảng (`basket`) thì ai cũng bắt được, kể cả khi bóng còn trên vành (không có luật goaltending). **[XM]**
- Cầu thủ cầm bóng: bóng rời khỏi mô phỏng vật lý và được vẽ trong tay. **[XM]**

### 5.2 Ném

- Có bóng + **nhảy** = nhảy tấn công. Trong lúc bay nhấn **hành động** để ném. Nếu không nhấn, cầu thủ **tự ném khi
  tiếp đất** (không có lỗi chạy bước). **[XM]**
- Có bóng + **hành động** khi đứng đất = ném đứng (animation 8 frame, nhả bóng ở frame 4 ≈ 0,13 s). **[XM]**
- Điểm nhả: lệch 35 px về phía sau so với hướng tấn công và cao hơn tâm thân 50 px (ném đứng: lệch 20 px). **[XM]**
- **Không có thanh lực hay vòng canh giờ hiển thị.** Kỹ năng ném nằm ở **độ cao lúc nhả bóng** (càng gần đỉnh càng
  chuẩn), **khoảng cách**, **tốc độ chạy lúc ném** và **độ chính xác của nhân vật**. Quỹ đạo do game tự tính sao cho
  bóng đi qua đỉnh rồi rơi vào rổ, sau đó cộng sai số ngẫu nhiên. Công thức: [MECHANICS_SPEC.md §3](MECHANICS_SPEC.md#3-công-thức-ném). **[XM]**
- Độ cao đỉnh quỹ đạo phụ thuộc khoảng cách: gần thì thấp (70 px trên vành), xa thì cao (150 px), tối đa 185. **[XM]**
- Vận tốc ngang tính ra được nhân 1,035 (ném dư 3,5%, bóng hay chạm bảng/mép sau vành rồi rơi vào). **[XM]**
- Sai số lớn hơn ngưỡng thì cú ném nhắm lệch 30 px trước hoặc sau vành (trượt rõ). **[XM]**

### 5.3 Úp rổ

- Nhấn ném khi đang bay trong **vùng úp rổ**: cách tường sau rổ 100–200 px và tâm thân cao ≤ 280 (tức đã lên ≥105 px),
  hoặc gần hơn 100 px và tâm thân ≤ 300. Ba kiểu úp ngẫu nhiên; bóng vào rổ sau 0,3–0,6 s. Trong lúc úp, cầu thủ
  rời mô phỏng vật lý và được tween tới điểm úp, nên không thể bị chặn. **[XM]**
- Úp thành công với xác suất `chanceToCompleteDunk` (người chơi 0,9; máy 0,4–0,9). Thất bại: bóng bật mạnh ra ngoài. **[XM]**
- Úp rổ vẫn tính **2 điểm**. **[XM]**

### 5.4 Ghi điểm

- Vành có hai cảm biến: trên (cao hơn vành 5–10 px) và dưới (thấp hơn 15–20 px), rộng 50 px. Bóng phải chạm cảm biến
  trên **rồi** cảm biến dưới mới tính điểm; chạm dưới trước thì huỷ (chống bóng chui từ dưới lên). **[XM]**
- **3 điểm** nếu vị trí **giậm nhảy** (không phải vị trí nhả) cách tường sau rổ ≥ 500 px, tức ≈445 px tính từ tâm vành,
  **vượt quá giữa sân**. Mọi cú khác (kể cả úp, siêu kỹ năng) 2 điểm. **[XM]** Đã ghi 3 điểm bằng cú nhảy từ cuối sân nhà. **[ĐO]**
- Bóng chạm thanh chặn của **đội tấn công** rồi vào rổ: 2 điểm cho đội đó. **[XM]**

### 5.5 Bật nảy

- Bóng chạm sàn: vận tốc đứng đặt cứng −400 px/s (nảy lên ≈89 px mỗi lần với trọng lực bóng 900 px/s²), không suy
  giảm theo vật lý. **[XM] [ƯL]**
- Vành, bảng, lưới dùng vật liệu Nape (độ nảy vành 0,35, bảng 0,5, bóng 0,6). **[XM]** Kết quả cụ thể khi chạm vành
  do engine vật lý quyết định. **[GT]**

### 5.6 Tranh bóng

- Bóng tự do: ai chạm tay trước thì được. Không có va chạm thân, nên tranh bóng là chạy tới và nhảy đúng lúc. **[XM]**
- **Tung bóng đầu trận:** bóng đặt giữa sân (400, 300), tung lên với vận tốc −500 px/s (đỉnh sau 0,56 s, cao 139 px).
  Hai cầu thủ đứng cách tâm 30 px. **[XM]**

## 6. Kỹ năng

| Kỹ năng | Điều kiện | Hiệu ứng | Thời gian | Nguồn |
|---|---|---|---|---|
| **Cướp bóng** | Không cầm bóng, đứng đất, nhấn hành động. | Trượt tới (ma sát 0,08), đòn trúng ở frame 8 (≈0,27 s). Trúng nếu đối thủ **đứng đất** và trong **55 px phía trước** (hướng đang quay mặt). Đối thủ bị **choáng 1,1 s**; bóng văng về phía trước với vx = 400 + 200·(khoảng cách/55), vy = −100. Đối thủ đang bay thì không cướp được. | Animation 0,43 s | [XM] |
| **Chặn** (nhảy) | Nhảy khi đối thủ cầm bóng hoặc đang ném. | Thêm thanh chặn 10×70 trên đầu. Bóng đang tới từ phía trước chạm thanh → trạng thái `block`, bật ra theo vật lý. Thanh tự mất khi tiếp đất hoặc khi chạm cảm biến dưới rổ. | Theo cú nhảy | [XM] |
| **Chặn** (đứng) | Không bóng, đứng đất, giữ ↓. | Sau 0,1 s thành "tường": thân chặn va chạm cầu thủ, nặng gấp đôi. Nhả phím thì kết thúc (0,17 s). | Giữ tuỳ ý | [XM] |
| **Giả ném** | Có bóng, đứng đất, giữ ↓. | Diễn hoạt nâng bóng (0,13 s); AI có thể nhảy theo. Nhả → hạ bóng (0,13 s). | Giữ tuỳ ý | [XM] |
| **Dash** | Đứng đất, nhấn đúp hướng, đã hồi. | Vận tốc 1,7 × 250 = 425 px/s trong 11 frame (0,37 s) ≈ 156 px. **Hồi 1 s** tính từ khi dash kết thúc. | 0,37 s + 1 s | [XM] [ƯL] |
| **Siêu kỹ năng** | Thanh năng lượng đầy; chỉ một siêu kỹ năng trên sân cùng lúc. | Xem §6.1. | | [XM] |

### 6.1 Siêu kỹ năng và hồi chiêu

- Mỗi cầu thủ có **một** siêu kỹ năng theo nhân vật. Thanh năng lượng hình tròn quanh biểu tượng ở góc HUD, nạp theo
  thời gian thật. Người chơi nạp đầy sau **18 s**; máy 28–48 s tuỳ bậc. Không nạp khi đang ăn mừng/buồn sau bàn thắng
  và khi đang dùng siêu kỹ năng. Đồng hồ trận **dừng** khi siêu kỹ năng đang chạy. **[XM]**

| Siêu kỹ năng | Cần cầm bóng | Hiệu ứng | Điểm |
|---|---|---|---|
| Úp rổ siêu tốc (Mega Dunk) | Có | Rời vật lý, bay thẳng tới điểm úp (≈933 px/s, tối thiểu 0,3 s), úp chắc chắn vào. | 2 |
| Khiên (Defence) | Không | Một tấm 70×10 che miệng rổ nhà trong **3 s**; bóng chạm bật ra (vx 200–300 ra xa, vy −200…−300). | — |
| Chuyền bổng (Alley-Oop) | Có | Tung bóng tới điểm trên rổ, dịch chuyển tức thời (0,4 s + 0,4 s) rồi úp chắc chắn. | 2 |
| Phản công nhanh (Fast Break / Super Dash) | Không | Lao ngang tới x 150 hoặc 650 với ≈800 px/s; đi qua đối thủ cầm bóng thì cướp và làm choáng; đi qua bóng tự do thì nhặt. | — |

Người chơi cầm đội đặc biệt (số thứ tự ≥ 16, thưởng khi lưu online) dùng siêu kỹ năng 2–3; các đội khác 0–1. **[XM]** Tên siêu kỹ năng thấy trên
màn chọn đội: "Mega Dunk", "Defence", "Alley-Oop", "Fast break". **[ĐO]**

## 7. AI đối thủ

AI là bộ điều khiển thay thế bàn phím: mỗi bước nó đặt `move / jump / action / dash / block / super` như một người
chơi ảo. Không gian lận vật lý; độ khó nằm ở **độ trễ phản ứng**, **xác suất** và **độ chính xác ném**. **[XM]**

### 7.1 Chiến lược (máy trạng thái AI)

| Chiến lược | Khi nào | Hành vi | Nguồn |
|---|---|---|---|
| Nhảy tranh bóng | Đầu trận | Nhảy sau 0,5 s ± ngẫu nhiên (biên độ `jumpBall`). | [XM] |
| Tấn công | AI cầm bóng | Chọn điểm tấn công: nếu đang ở sân nhà và gặp xác suất 20% thì ném 3 điểm từ x = 510; nếu không, 70% chọn 120–320, 30% chọn 320–480 (tính từ tường sau rổ đích). Điểm ≤ 200 thì giậm nhảy sớm hơn 100 px để bay vào vùng úp. Tới điểm giậm thì nhảy; trên không ném sau `attack` + U(0; 0,41) s. Gặp đối thủ chắn phía trước trong 100 px: có xác suất `reactOnOpponent` dash qua (nếu ở vùng dash 300–700), dừng hoặc lùi; dưới rổ nhà thì dash thoát. Ăn bóng bật bảng trong vùng tấn công: ném lại ngay sau U(0; `attackAtOnce`) s. | [XM] |
| Né cướp | Đối thủ bắt đầu cướp trong 80 px (140 px nếu đang chạy nhanh) | Xác suất `avoidSteal`: 10% dash, 30% nhảy (nếu trong vùng tấn công), còn lại lùi. | [XM] |
| Phòng thủ | Đối thủ cầm bóng | Đứng giữa đối thủ và rổ nhà, cách 60 px (50 px khi đối thủ bay). Cập nhật vị trí sau mỗi khoảng 0,05 + U(0; `moveDelay`) s. Đối thủ còn sâu ở sân bên kia thì chờ ở "điểm chặn"; nếu đứng yên 5 s thì dâng lên ép toàn sân. Cướp khi đối thủ đứng đất trong 80 px với xác suất `makeSteal` (×1,5 nếu đối thủ sát rổ), hồi giữa hai lần cướp 0,3 + `delaySteal` s. Đối thủ nhảy ném: xác suất `jumpThrow` sẽ nhảy chặn sau U(0; `defence`) s nếu trong 180 px. Đối thủ giả ném trong 90 px: xác suất `jumpPump` sẽ nhảy theo (tối đa 3 lần/lượt). Đối thủ dash tới trong 40–180 px: xác suất `makeBlock` đứng chặn 0,2 s. | [XM] |
| Tranh bóng tự do | Bóng không ai giữ | Chạy tới bóng. Bóng bật vành ở gần (60 px ngang, cao hơn 70 px): nhảy sau `reboundFixed` + U(0; 0,1) s với xác suất `chanceToRebound`. | [XM] |
| Bật bảng | Sau một cú ném | Ném của mình: về điểm bật bảng tấn công (gần rổ đích). Ném của đối thủ: về gần rổ nhà; nếu đối thủ còn đứng đất trong 120 px thì có xác suất nhảy chặn. | [XM] |
| Phòng thủ 2 (2v2, người không kèm bóng) | Đồng đội AI | Giữ vị trí cách tường nhà 250 px, cướp khi được, nhảy khi đối thủ gần 180 px. | [XM] |

Siêu kỹ năng của AI: Mega Dunk dùng sau 0,5–1 s kể từ khi có bóng và đầy năng lượng; Khiên dùng ngay khi đối thủ
ném. AI **không** dùng Alley-Oop và Fast Break, và **không bao giờ giả ném** (tham số `makePump` có khai báo nhưng
không được dùng). **[XM]**

### 7.2 Độ khó (bảng kỹ năng)

Bậc 0 là người chơi (độ chính xác 0,01, úp 0,9, hồi siêu 18 s). Máy có 8 bậc. **[XM]**

| Bậc | accuracy | dunk | rebound | attack | attackAtOnce | avoidSteal | moveDelay | defence | jumpThrow | makeSteal | delaySteal | jumpPump | makeBlock | super (s) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 0,14 | 0,40 | 0,30 | 0,40 | 0,2 | 0,2 | 0,10 | 0,50 | 0,3 | 0,3 | 3,0 | 0,8 | 0,2 | 48 |
| 2 | 0,12 | 0,45 | 0,35 | 0,40 | 0,3 | 0,3 | 0,08 | 0,50 | 0,4 | 0,4 | 2,5 | 0,7 | 0,3 | 48 |
| 3 | 0,10 | 0,50 | 0,40 | 0,35 | 0,4 | 0,4 | 0,06 | 0,45 | 0,6 | 0,5 | 2,0 | 0,6 | 0,4 | 35 |
| 4 | 0,08 | 0,60 | 0,50 | 0,30 | 0,5 | 0,5 | 0,05 | 0,30 | 0,8 | 0,6 | 1,0 | 0,5 | 0,5 | 35 |
| 5 | 0,04 | 0,70 | 0,70 | 0,30 | 0,6 | 0,6 | 0,05 | 0,30 | 1,0 | 0,7 | 1,0 | 0,5 | 0,5 | 28 |
| 6 | 0,03 | 0,75 | 0,80 | 0,20 | 0,7 | 0,7 | 0,05 | 0,20 | 1,0 | 0,8 | 1,0 | 0,4 | 0,5 | 28 |
| 7 | 0,02 | 0,80 | 0,90 | 0,10 | 0,8 | 0,8 | 0,05 | 0,10 | 1,0 | 0,9 | 1,0 | 0,3 | 0,8 | 28 |
| 8 | 0,01 | 0,90 | 1,00 | 0,05 | 0,9 | 0,9 | 0,05 | 0,05 | 1,0 | 0,9 | 1,0 | 0,2 | 1,0 | 28 |

Còn: `jumpBall` 0,45→0,1; `reboundFixed` 0,35→0; `reboundRange` 0,1; `reactOnOpponent` 0,3→0,9; `makeDash` 1;
`delayDash` 5→2 s; `makePump` 0,5. Ý nghĩa từng tham số: [MECHANICS_SPEC.md §5](MECHANICS_SPEC.md#5-ai). **[XM]**

Bậc dùng theo chế độ **[XM]**: Quick Match bậc 2; Random Match bậc 3; đồng đội máy ở chế độ 2 người bậc 4; giải
đấu bậc = 4·độ khó + vòng + 1 (Normal: 1–4, Hard: 5–8; trận tranh hạng ba lùi một bậc).

## 8. Luật chơi, thời gian, chế độ

| Mục | Giá trị | Nguồn |
|---|---|---|
| Thời gian trận | **120 s**; đồng hồ hiển thị m:ss, 10 s cuối hiển thị phần mười giây, có tiếng đếm ở 4…0 s. | [XM] [ĐO] |
| Đếm ngược mở màn | "3, 2, 1, GO!!!" ba nhịp mỗi giây (≈1,33 s), còi rồi mới chơi. | [XM] |
| Đồng hồ dừng | Sau mỗi bàn (tới khi giao bóng lại), khi siêu kỹ năng đang chạy, khi chờ cú ném cuối. | [XM] [ĐO] |
| Sau khi ghi điểm | Mọi cầu thủ diễn hoạt vui/buồn, màn chuyển 0,5 s, **đội bị ghi điểm** giao bóng ở cuối sân nhà (cách tường 50 px). | [XM] [ĐO] |
| Hết giờ | Còi. Nếu bóng đang bay (`shooting`, `basket`, `dunk`, `block`) thì chờ bóng vào hoặc chạm sàn: **cú ném sát giờ vẫn tính**. | [XM] |
| Hoà | **Hiệp phụ 15 s**, lặp tới khi có đội thắng. | [XM] |
| Kết thúc | Sau 1,5 s chuyển màn kết quả: "YOU WIN/YOU LOST", tỉ số, Leaderboard, Restart, Next. | [XM] [ĐO] |
| Không có | Lỗi, ném phạt, đồng hồ 24 s, bàn thắng bị huỷ do goaltending, giới hạn điểm. | [XM] |

Chế độ **[XM] [ĐO]**:
- **1 Player → Tournament:** chọn đội (2 cầu thủ, mỗi người một siêu kỹ năng), 1v1 hoặc 2v2, Normal hoặc Hard. Giải
  16 đội loại trực tiếp (vòng 16, tứ kết, bán kết, chung kết, tranh hạng ba), lưu tiến độ, điểm giải:
  `1000·vòng + 1000 (thắng) hoặc 500 (thua) + 100·điểm ghi (tối đa 50) + 30·cách biệt`, ×1,5 ở Hard.
- **1 Player → Random Match** và **Quick Match** (đội ngẫu nhiên).
- **1 Player → Training:** một mình, không đồng hồ, không đối thủ; sau mỗi cú ném nhận lại bóng.
- **2 Players:** 1v1 người–người; 2v2 mỗi người một đồng đội máy; hợp tác 2 người đấu 2 máy.
- Thành tích (achievements) và thống kê tích luỹ theo trận giải đấu.

## 9. State machine, animation, hitbox

Sơ đồ đầy đủ ở [MECHANICS_SPEC.md §1](MECHANICS_SPEC.md#1-state-machine). Tóm tắt animation của cầu thủ (30 fps) **[XM]**:

| Animation | Frame | Thời lượng | Sự kiện trong animation |
|---|---|---|---|
| idle / idle_wb | 22 / 13 (lặp) | — | tiếng dắt bóng |
| run / run_wb | 19 / 13 (lặp) | — | tiếng bước |
| fly1 (nhảy), landing | — / 7 | — / 0,23 s | |
| throw_land | 8 | 0,27 s | nhả bóng ở frame 4 |
| steal | 13 | 0,43 s | đòn cướp ở frame 8 |
| stun | 33 | 1,10 s | |
| dash / dash_wb | 11 | 0,37 s | |
| blockStart / blockEnd | 3 / 5 | 0,10 / 0,17 s | |
| pumpStart / pumpEnd | 4 / 4 | 0,13 / 0,13 s | |
| dunk1 / dunk2 / dunk3 | 24 / 15 / 24 | 0,8 / 0,5 / 0,8 s | bóng vào ở frame 18 / 9 / 14 |
| megadunk, megadunk_end | 5, 10 | | bóng vào ở frame 4 của end |
| md_start / md_end (Fast Break) | 5 / 5 | 0,17 / 0,17 s | |
| dig1–3 (dắt bóng khi đứng) | 31 / 20 / 24 | 0,67–1,03 s | |
| happiness / sad | 19 lặp / 15 | | |

Hitbox và hurtbox **[XM]**:

| Hình | Kích thước | Va chạm với | Vai trò |
|---|---|---|---|
| Thân (legs) | 20×70 | sàn, tường ngoài | Di chuyển. Là "hurtbox" của cướp: chỉ toạ độ x được so với vùng 55 px. |
| Tay (cảm biến) | 30×80 | bóng (cảm biến) | Bắt bóng. |
| Thanh chặn khi nhảy | 10×70 phía trên tâm | bóng | Chặn cú ném. |
| Thân chặn khi đứng | 20×70 | cầu thủ khác | Chắn đường, nặng gấp đôi. |
| Vùng cướp | đoạn [x, x+55] phía trước | toạ độ x đối thủ (đứng đất) | "Hitbox" của cướp, không phải hình vật lý. |
| Bóng | tròn r = 18 | sàn, tường bóng, vành, bảng, lưới, khiên | |
| Khiên | 70×10 trên vành | bóng | 3 s. |

## 10. Cảm giác điều khiển (tổng hợp)

- Nhanh và "dính tay": không có gia tốc chạy, lái được khi bay, nhảy ngắn (0,8–0,9 s) và rơi nặng.
- Kỹ năng ném dễ hiểu mà vẫn có trần: nhảy rồi nhả gần đỉnh, đứng yên khi giậm, chọn khoảng cách.
- Phòng thủ dựa vào vị trí và thời điểm: cướp chỉ trúng người đang đứng đất trong tầm ngắn phía trước, phạt choáng
  dài 1,1 s; chặn cần nhảy đúng lúc trước mặt người ném.
- Nhịp trận ngắn (2 phút đồng hồ dừng), giao bóng lại cho đội bị ghi điểm, ném xa từ sân nhà là ván bài rủi ro cao.
- Siêu kỹ năng là "nút lật kèo" có hồi dài (18 s), chỉ một cái trên sân cùng lúc.
