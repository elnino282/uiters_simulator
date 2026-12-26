# UIT Badminton (PD-074)

Minigame cầu lông 1 đấu 1, đấu máy hoặc online (mục 7d), nhìn ngang: một nút đánh và một nút trượt cứu cầu. **Đã có trên
campus** (hai bãi sân cầu lông, mục 7c), kết quả trận lưu lên server khi online; vẫn giữ scene chơi thử
riêng. Có thể lực, cú trượt bằng Shift và luật chống bấm loạn (mục 4b). Art (mục 7b) và tiếng cầu lông ở mức bản
nháp, chủ dự án chưa duyệt. Vật lý, luật và mạng đã được chơi thử bằng máy trên bản game thật (mục 7d); chưa có số đo với người chơi.

## 1. Chạy

- **Trên campus:** chạy game, tới biển **Sân cầu lông** của một trong hai bãi sân (phía tây campus, cạnh con đường
  chéo; biển nằm ở phía đi từ Tòa B sang), bấm E ("Chơi cầu lông").

- Trong Godot: mở `game/scenes/minigames/badminton/prototype.tscn` rồi bấm F6.
- Dòng lệnh: `godot --path game res://scenes/minigames/badminton/prototype.tscn`.
- Khi export: feature tag `badminton_playtest` đổi scene chính sang scene này (chưa có preset export riêng).
  Art đọc hai bảng JSON bằng `FileAccess`, nên preset nào có cầu lông cũng cần `data/minigames/badminton/*.json`
  trong `include_filter` (như bóng rổ): các preset `Web`, `Web Hosted` và `Linux Server` đã có (bản export `Web Hosted`
  có hai file trong `index.pck`).

Thẻ mở đầu cho chọn **Tập đánh** (bên kia đứng yên, cầu tự giao sau 3 giây) hoặc **Đấu máy Dễ / Vừa / Khó**, và ba
công tắc: hiện điểm rơi của cầu, trợ lực cho chạm sớm, giảm chuyển động.

## 2. Điều khiển

| Việc | Phím (`InputMap`) |
|---|---|
| Chạy | A / D hoặc ← / → (`bd_left`, `bd_right`) |
| Nhảy | W, ↑ hoặc Space (`bd_jump`) |
| Đánh, giao cầu | J, S hoặc ↓ (`bd_swing`) |
| Trượt cứu cầu | Shift (`bd_dash`) |
| Tạm dừng | Esc (`pause`) |

Không thêm phím vật lý nào (PD-046): Shift đã là phím lướt của bóng rổ. Trên màn cảm ứng (`BadmintonTouchHud`),
cụm trái có `←` / `→` (`bd_left`, `bd_right`) và nút mũi tên lên để nhảy (`bd_jump`). Cụm phải có `Trượt`
(`bd_dash`, dùng hình nút Lướt của bóng rổ) và nút chính `Đánh` có hình vợt và cầu
(`bd_swing`, giữ `Phải` + `Đánh` để bỏ nhỏ hoặc giao ngắn, giữ `Trái` + `Đánh` để phông cầu cao), cùng nút `II` (`pause`) ở góc trên phải để tránh đè nhãn cấp độ;
trang Cách chơi tự chuyển sang sơ đồ chạm (`VersusHowTo.LayoutKind.BADMINTON`) và cho phép bấm "Đã hiểu, vào trận".

## 3. Luật

- Rally-point: ai thắng điểm thì giao cầu. **Chạm 11, cách 2, trần 15.**
- Sân có biên: cầu rơi ngoài vạch cuối sân (x = 64 và x = 576) là mất điểm của người đánh cuối; cầu rơi trong nửa
  sân nào thì bên kia được điểm. Cầu mắc lưới rơi lại phía mình là mất điểm.
- Lưới cao 70 px (x = 320), ngang vai nhân vật như lưới thật 1,55 m. Mắt lưới chỉ treo 34 px dưới băng lưới, bên
  dưới để hở: cầu rúc vào mắt lưới thì mất gần hết đà rồi rơi xuống, cầu **chui gầm lưới** thì bay tiếp nhưng là lỗi của người đánh.
  Cầu chạm đúng băng lưới thì chậm lại nhưng vẫn qua.
- **Cầu chạm người là lỗi của người bị chạm**, kể cả khi quả cầu đang bay ra ngoài hay người đó vừa đánh nó. Thân
  tính là khung hẹp 10 px từ cổ chân tới cổ (56 px; 44 px khi đang chống dậy sau cú trượt). Trong lúc vợt đang vung tới
  cầu hoặc đang trượt cứu thì không tính, vì cầu gặp vợt trước.
- Không ai được đánh hai lần liên tiếp. Không với vợt qua lưới.
- Trong một tick, mọi việc xử theo đúng thứ tự quả cầu gặp trên đường bay: vợt, thân người, lưới, sàn. Đường bay trong
  tick được dò từng đoạn nhỏ, nên cú đập nhanh nhất (hơn 50 px mỗi tick) cũng không xuyên qua vợt, người hay lưới. Cầu đã chạm sàn hay mắt lưới
  thì không cứu được nữa; **cùng một thời điểm thì sàn thắng**. Băng lưới chỉ tính một lần mỗi lần cầu qua lưới. Cầu rơi
  đúng chân lưới (x = 320) tính cho nửa sân mà nó vừa bay ra; rơi thẳng đứng ở đó thì lỗi người đánh cuối.
- Giao cầu: người giao **đứng yên** trong ô giao cầu, bấm đánh là giao cao sâu; **giữ hướng về lưới** khi bấm là giao
  ngắn. Chờ quá 3 giây thì tự giao cao. Người nhận được dịch chuyển nhưng phải đứng sau vạch giao cầu ngắn (cách lưới
  76 px) cho tới khi cầu được giao. Phím đánh giữ từ trước lúc giao không tự đánh tiếp: phải nhả ra rồi bấm lại.
- Quả giao không ai đỡ mà rơi trước vạch giao cầu ngắn bên kia là **lỗi giao cầu** (thường do chạm băng lưới).
- Đấu máy mở bằng đếm ngược 3-2-1; ai giao trước do seed quyết định.

## 4. Một nút, nhiều cú đánh

Vợt chạm được cầu trong vành 18–70 px quanh ngực, trừ hình nêm 41° sau lưng (cầu sát người phía trên ngực, dưới 32 px, thì nêm chỉ còn 20°: cầu ngang mặt vừa lướt qua đầu vẫn chạm được, tính là Muộn). **Vị trí của cầu quanh ngực lúc chạm
quyết định cú đánh** (hướng cầu là tiếp tuyến của cung vợt cộng một độ lệch lên-trước, ý tưởng lấy từ bản tham khảo):

| Cầu ở đâu lúc chạm | Cú đánh |
|---|---|
| Trên và sau đầu | Clear cao sâu |
| Ngay trên đầu, hoặc phía trước mà đường cầu gần như ngang | Drive phẳng, nhanh |
| Phía trước, cao, đường cầu đi xuống | Smash; nhảy lên đánh thì mạnh hơn 25% (càng xa phía trước, ngang ngực thì càng cắm) |
| Dưới ngực | Đỡ nâng cao sâu |
| Thấp, ngoài tầm vợt | Không đánh được bằng nút đánh: phải **trượt cứu cầu** bằng Shift (mục 4b) |
| **Giữ hướng về lưới**, chân chạm đất | Bỏ nhỏ: cầu rơi ngay sau lưới (gặp cầu thấp sát lưới thì là bỏ nhỏ sát lưới) |
| **Giữ hướng ra sau**, cầu trên ngực | Phông cầu cao sâu về cuối sân, dù cầu ở trước hay sau đầu |

Tốc độ lúc rời vợt và đường bay của từng cú (đo trong lõi, từ giữa và cuối sân; km/h quy đổi theo tỉ lệ sân):

| Cú | Tốc độ rời vợt | Tới sàn sau | Góc rơi |
|---|---|---|---|
| Smash trên không | 125–160 km/h | 0,1–0,4 giây | 40–45° |
| Drive | 80–110 km/h | 0,6–0,7 giây | 58–64° |
| Phông cầu, đỡ nâng sâu | 85–185 km/h (càng xa lưới càng mạnh) | 1,2–1,5 giây | 81–86° |
| Bỏ nhỏ, bỏ nhỏ sát lưới | 20–43 km/h | 0,75–0,85 giây | 69–81° |

Vung có ba pha: lấy đà 2 tick, vợt chạm được cầu 6 tick, hồi 9 tick (vung hụt hồi thêm 12 tick). Giữ phím không vung
lại; bấm trong 6 tick cuối của một cú vung thì được nhớ.

### Timing (chất lượng chạm)

| Khoảng cách cầu–ngực lúc chạm | Xếp loại | Kết quả |
|---|---|---|
| 46–60 px | **Perfect** | Mạnh hơn 15%, bỏ nhỏ sát lưới nhất, đỡ được smash sâu như thường |
| 32–46 px | Tốt | Cú đánh chuẩn |
| trên 60 px (đầu vợt, do bấm sớm) | Sớm | Vẫn qua lưới nhưng **không được ghìm trong sân**: từ giữa sân dễ ra ngoài |
| dưới 32 px (sát người, do bấm muộn) | Muộn | Còn 70% lực. Chạm phía trước, trên ngực thì cầu được bẻ lên cho qua băng lưới nếu đủ lực (từ cuối sân vẫn rơi ngắn); các ca khác không trợ lực |

Trợ lực: mọi cú không Muộn được nâng cho qua băng lưới ít nhất 10 px, kể cả khi gặp cầu thấp ngay sát lưới (đường bay
tự ngắn lại cho vừa); cú Tốt và Perfect được ghìm rơi trong vạch
cuối sân 16 px. Vì vậy biên sân là hệ quả của timing.

Đỡ smash: smash gặp dưới ngực mà không Perfect thì chỉ là cú chặn, cầu rơi ngắn 100 px sau lưới để đối thủ tấn công
tiếp.

## 4b. Thể lực, trượt cứu cầu và chống bấm loạn (27/11)

Mỗi người có 100 thể lực, hiện bằng thanh nhỏ dưới chân (xám khi không đủ để trượt, nháy đỏ khi hết hơi).

| Việc | Thể lực |
|---|---|
| Vung vợt | −6 (không đủ 6 thì không vung được) |
| Vung hụt | thêm −8, và hồi vợt thêm 12 tick |
| Smash trên không | thêm −14 |
| Trượt cứu cầu | −35 |
| Hồi | +18 mỗi giây, sau 24 tick không tiêu gì |

- **Hết hơi** (dưới 20): mọi cú đánh còn 75% lực, smash không được cộng lực nhảy, hồi vợt thêm 4 tick, không trượt
  được. Một cú vung là mệt hay không được chốt **lúc bắt đầu vung** (cú cứu cầu thì lúc chạm); bỏ nhỏ khi mệt vẫn chính
  xác nhưng vẫn hồi vợt chậm. Game hô "MỆT!" và nhắc "đừng bấm đánh liên tục".
- **Trượt cứu cầu (Shift):** chỉ khi đứng trên sân, không đang vung, đủ 35 thể lực. Trượt theo hướng đang giữ (không
  giữ thì về phía lưới) 420 px/s trong 14 tick (≈ 98 px). Đúng trong 14 tick đó, cầu thấp hơn ngực và trong tầm 90 px phía
  trước được **tự cứu**: đỡ nâng cao 80% lực (cứu một quả smash thì chỉ chặn ngắn). Sau đó chống dậy 22 tick, chạy
  30% tốc độ. Trượt hụt vẫn mất thể lực và thời gian.
- **Không còn cứu cầu tự động** bằng nút đánh: cầu ngoài tầm vợt mà không trượt thì mất điểm.

**Vì sao hết spam.** Trước đây vung vợt không tốn gì và cầu rơi qua vùng với tới trong khoảng 20 tick, nên bấm liên
tục vẫn trúng. Giờ mỗi cú hụt tốn 14 thể lực và khóa vợt 29 tick; bấm loạn cạn sức trong vài giây rồi đánh yếu hoặc
không vung nổi. Số đo (`badminton_balance_test`, 12 trận trước máy Dễ): người bấm loạn ghi 44 điểm, thua 133, hết
hơi 168 lần, hụt 751 cú; người chỉ vung khi cầu vào tầm ghi 132, thua 19, không hết hơi lần nào, hụt 5 cú.

### Khắc chế

| Tình huống | Cú nên đánh | Bị khắc bởi |
|---|---|---|
| Đối thủ đứng sâu | Bỏ nhỏ (giữ về lưới) | Lên lưới kịp: bỏ nhỏ lại, hoặc nhảy chụp lưới |
| Đối thủ lên lưới | Phông cầu (giữ ra sau) hoặc đỡ nâng sâu ra sau lưng | Lùi kịp: smash nếu cầu hụt sâu |
| Đối thủ đứng im chờ | Đánh thẳng vào người | Vung hoặc bước tránh |
| Cầu cao và ngắn | Smash | Đứng giữa sân, chạm Perfect để đỡ sâu (không Perfect chỉ chặn ngắn); hoặc trượt cứu |
| Đối thủ vừa trượt cứu cầu | Đánh sang khoảng trống trong 22 tick họ chống dậy | Chỉ trượt khi không chạy kịp |
| Đối thủ hết hơi | Kéo rally, ép chạy hai đầu sân | Giữ thể lực: bớt smash, không vung hụt |

**Hơn nhau ở bốn thứ:** nhịp chạm (Perfect mạnh hơn 15% và đỡ được smash), chọn cú theo vị trí đối thủ, giữ thể
lực, và đọc smash. Màn kết quả trên campus so hai bên theo đúng các thứ đó: Perfect trên số lần chạm, ăn điểm trực
tiếp, tự đánh hỏng, smash, cứu cầu, vung hụt.

### Đối chiếu với cầu lông chuẩn (rà soát 26/11)

| Luật thật (BWF) | Trong game | Xử lí |
|---|---|---|
| Lưới cao 1,55 m, sâu 0,76 m, hở bên dưới | Trước đây là một bức tường từ băng lưới xuống sàn | **Đã sửa:** mắt lưới 34 px, chui gầm là lỗi |
| Giao cầu đứng yên trong ô giao cầu | Trước đây người giao chạy được tới sát lưới rồi giao | **Đã sửa:** người giao đứng yên |
| Quả giao phải qua vạch giao cầu ngắn (1,98 m) | Trước đây không có luật này | **Đã sửa:** rơi trước vạch là lỗi |
| Người nhận đứng trong ô, không di chuyển trước khi giao | Được dịch chuyển sau vạch giao cầu ngắn | Nới có chủ ý: cho người chơi chọn vị trí |
| Sân đơn 13,40 m; vạch biên, vạch giao cầu | Sân 512 px, vạch vẽ đúng tỉ lệ dọc sân | **Đã sửa** phần hình (mục 7b) |
| Cầu chạm vạch là trong | Đúng (x = 64 và 576 là trong) | Giữ |
| Đánh hai lần, với vợt qua lưới là lỗi | Không thể xảy ra | Giữ |
| Ván 21 điểm, cách 2, trần 30, thắng 2/3 ván | Chạm 11, cách 2, trần 15, một ván | Giữ theo lựa chọn của chủ dự án (trận khoảng 3 phút) |
| Giao cầu chéo sân, đổi ô theo điểm chẵn lẻ | Không có (sân nhìn ngang, không có chiều sâu) | Bỏ |
| Cầu chạm người là lỗi | Đúng (mục 3) | Giữ |
| Lực cản không khí tỉ lệ bình phương tốc độ | Đúng (mục 5): cầu rời vợt rất nhanh, hãm gấp rồi rơi gần thẳng đứng | Giữ |
| Cầu rơi ở tốc độ tới hạn 6,8 m/s (420 px/s ở đây) | 400 px/s | Giữ: chậm hơn 5% cho dễ đón |

## 5. Số liệu (px và giây; `game/scripts/minigames/badminton/core/badminton_params.gd`)

| Thông số | Giá trị |
|---|---|
| Trọng lực cầu / tốc độ rơi tới hạn | 986 px/s² · 400 px/s |
| Lực cản | g × (v / 400)², ngược chiều bay: tỉ lệ bình phương tốc độ |
| Tỉ lệ | 38,2 px là 1 m; mọi thứ chạy nhanh hơn thật 1,6 lần; 1 px/s ứng với 0,0581 km/h |
| Mắt lưới giữ lại / băng lưới giữ lại | 6% đà ngang, 30% đà dọc · 45% |
| Chạy / bật nhảy / trọng lực người | 220 px/s · 420 px/s · 1465 px/s² (đỉnh ≈ 60 px) |
| Lấy đà / hãm và đổi hướng (mỗi tick) | 40 · 60 px/s: đổi hướng gọn, không trượt đà |
| Tốc độ đánh theo cung vợt / cộng về lưới / cộng lên | 1500 · 750 · 350 px/s; cú đi lên mạnh thêm tới ×1.4 |
| Đỡ nâng / phông cầu (về lưới, lên) | 1750, 2150 · 2150, 2350 px/s |
| Perfect / Muộn / cứu cầu / smash trên không | ×1.15 · ×0.7 · ×0.8 · ×1.25 |
| Bỏ nhỏ rơi sau lưới (Perfect / Tốt / Sớm) | 45 · 75 · 130 px |

Các số khởi điểm quy đổi từ bản clone mã nguồn mở `b-z/StickFigureBadminton` (990×660, 15 ms một tick) với tỉ lệ
không gian 0.6. Repo đó **không có licence**, nên chỉ cơ chế được viết lại; không dùng code hay asset nào của nó.

## 6. Máy đấu

Máy bấm cùng các nút như người, cùng vật lí, không chạy nhanh hơn người. Sau một độ trễ phản xạ, nó đọc đường bay
bằng chính dự báo của trận (`BadmintonMatch.forecast`, có tính lưới và sàn; cầu sắp mắc lưới thì bỏ), chọn cú đánh theo vị trí muốn đón cầu, chạy tới và vung sao cho vợt tới đúng lúc. Ba
mức chỉ khác thông số (`game/data/minigames/badminton/ai_*.tres`):

| | Dễ (Minh) | Vừa (Lan) | Khó (Khoa) |
|---|---|---|---|
| Phản xạ (tick) | 17 | 14 | 10 |
| Tốc độ chạy | 0.82 | 0.92 | 1.0 |
| Sai số đọc điểm đón (px) | 16 | 11 | 5 |
| Lệch nhịp vung (tick) | ±3 | ±2 | ±2 |
| Đọc sai bất kì / thêm khi bị ép chạy | 14% / +50% | 8% / +40% | 7% / +60% |
| Đọc kịp smash | 35% | 60% | 70% |
| Thích smash / bỏ nhỏ | 10% / 8% | 35% / 20% | 65% / 28% |
| Bỏ cầu đọc là ra ngoài | không | quá 24 px | quá 12 px |
| Chịu trượt cứu cầu (`slide_rate`) | 30% | 60% | 85% |
| Thể lực giữ lại trước khi smash | 0 | 20 | 45 |

Khi hai máy kẹt trong loạt drive phẳng qua lại, máy tự đổi sang chặn mềm (theo tỉ lệ thích bỏ nhỏ), nên rally luôn có
đường kết thúc. Máy sai nhiều hơn khi phải chạy xa so với thời gian có, và khi không đọc kịp smash: điều cầu và smash là cách người
chơi ghi điểm. Tên đối thủ là hư cấu.

Số đo máy đấu máy (`tests/badminton_balance_test.gd`, 12 trận mỗi cặp, seed cố định):

| Cặp | Chạm mỗi rally | Rally dài nhất | Trận trung bình |
|---|---|---|---|
| Dễ – Dễ | 5.7 | 34 | 137 giây |
| Vừa – Vừa | 10.8 | 57 | 188 giây |
| Khó – Khó | 20.7 | 97 | 330 giây |

Mỗi trận, hai máy cộng lại: Dễ trượt 3,1 lần (cứu được 3,1), Vừa 6,2 (6,2), Khó 3,7 (3,7); vung hụt 8,7 / 6,7 / 8,3
lần; không máy nào hết hơi. Điểm do cầu chạm người: 27% / 14% / 15%. Vừa – Vừa dùng đủ các cú (clear, drive, đỡ nâng, bỏ nhỏ, smash đều trên 2%). Mức cao hơn
thắng ít nhất 18/24 trận (`badminton_ai_test`).

Ba lối chơi một kiểu của máy Vừa gặp nhau (24 trận mỗi cặp, số trận thắng trên 48): áp lưới bỏ nhỏ 10, giữa sân drive
27, ép gần–xa 35. Không lối nào thắng áp đảo (test chặn ở 80%).
Đây là số của máy, **chưa có số đo với người chơi**.

## 7. Phản hồi (game feel)

- Hit-stop 2 tick khi smash, 3 tick khi Perfect Smash, dừng đúng ở khung vợt chạm cầu; sau đó hình chiếu bù phần đã bỏ
  qua ở tốc độ gấp đôi nên quả cầu không nhảy cóc. Kèm rung sân, vòng sáng, vài sợi lông cầu văng ra và **tốc độ cú đập
  theo km/h** dưới lời hô; tia lóe tại điểm chạm (vàng khi Perfect); lưới rung khi cầu chạm lưới.
- Quả cầu rời vợt với phần lông đi trước, lật lại, lắc rồi bay đầu lie trước (chỉ là hình). Rơi xuống sàn thì nảy nhẹ
  rồi nằm nghiêng.
- Vợt tới quả cầu lúc chạm (thường lệch dưới 10 px so với tâm mặt vợt): chọn tư thế có vợt gần cầu nhất, còn thiếu vài px thì người rướn theo.
- Tiếng chạm cầu to và sáng hơn theo tốc độ rời vợt.
- Lời hô: HOÀN HẢO!, ĐẬP CẦU!, ĐẬP CẦU HOÀN HẢO!, BỎ NHỎ!, CỨU CẦU!, CHẠM LƯỚI!, ĂN ĐIỂM!, RA NGOÀI!, MẮC LƯỚI!, CHUI GẦM
  LƯỚI!, GIAO CẦU NGẮN!, TRÚNG NGƯỜI!; "Sớm" / "Muộn" cho người chơi.
- Vung hụt thì hô lý do cho người chơi: **HỤT · Sớm** (cầu sắp tới tầm), **HỤT · Muộn** (cầu vừa qua tầm), **HỤT · Ngoài
  tầm** (phải chạy hoặc trượt) hoặc HỤT. Cầu đã chết thì không hô.
- Chữ nhỏ **Bỏ nhỏ** trên đầu người chơi khi cú sắp đánh sẽ là bỏ nhỏ (đang giữ về lưới, chân chạm đất, cầu sắp tới tầm).
- Cứu cầu sát sàn có bụi và tiếng bật; cứu xong, đánh tiếp rồi ăn điểm trong cùng rally thì hô **CỨU CẦU PHẢN CÔNG!**
  (không cộng điểm).
- Quả cầu có viền tối để nổi trên nền tường sáng; dấu điểm rơi màu vàng, tính cả khi cầu sẽ mắc lưới.
- Vệt cầu khi bay nhanh, bóng cầu trên sàn, dấu điểm rơi, mũi tên khi cầu vượt mép trên màn hình.
- Khán giả to dần khi rally từ 8 chạm hoặc ở điểm quyết định. Sau điểm kết thúc trận, phần ăn mừng chiếu chậm một nửa; trong lúc còn đánh thì nhịp phím không đổi.
- Hết trận trên campus là đoạn kết chung ([UI_STYLE.md](art/UI_STYLE.md) mục 6, "Đoạn kết trận"); "Sát nút!" khi hơn 1 điểm hoặc cả hai
  đã cùng tới điểm quyết định (deuce).
- Tất cả chỉ ở phần hình: bật "Giảm chuyển động" (trên campus: Cài đặt → Minigame, chung với bóng đá) cho cùng một trận đấu (`badminton_prototype_test` kiểm).
- Tiếng cầu lông riêng (`tools/audio/make_bd_sfx.py`, tổng hợp bằng script, không dùng mẫu ngoài): vợt chạm
  cầu, đập cầu (smash), cú mềm, vung, vung hụt, cầu rơi, chạm lưới, trượt, thở mệt. Khán giả, còi, nhạc vẫn của bóng rổ.

Kết quả trận: ba sao của mức (thắng; thắng cách từ 3 điểm; thắng và có từ 3 Perfect Smash; [PROGRESSION.md](PROGRESSION.md) §2.11)
và rally dài nhất, lưu trên máy (`LocalSettings`, mục `badminton`).

## 7b. Art (bản nháp)

Vẽ bằng script của dự án, không dùng mô hình sinh ảnh hay API trả phí; nguồn ở `game/art_source/bd_side_v01/`
(`README.md` ở đó ghi cách dựng lại), file chạy ở `game/assets/minigames/badminton/side_v01/`, bảng số liệu ở
`game/data/minigames/badminton/{side_court_v01,athlete_bd_frames}.json`, manifest `bd_side_v01_*` và
`char_athlete_bd_v01` (trạng thái `review`). `BadmintonArt` đọc các bảng này; view không còn vẽ tạm bằng code.

- **Sân:** thảm xanh trên sân bê tông, đủ vạch của sân cầu lông (biên dọc đôi và đơn, vạch cuối sân, vạch giao cầu
  dài của đánh đôi, vạch giao cầu ngắn, vạch giữa). Nền trời, tòa nhà, cây và vỉa hè dùng lại của sân bóng rổ. Đây là
  sân chung chung, **không phải** sân cầu lông UIT đã khảo sát.
- **Lưới:** hai cột, băng trắng, mắt lưới vuông, vẽ như nhìn từ ngang tầm băng lưới hơi lệch một bên nên băng lưới nằm
  ngang: hàng trên của băng (y = 246) đúng là độ cao cầu phải vượt. Nửa xa của lưới vẽ dưới nhân vật, nửa gần và cột
  gần vẽ đè lên nhân vật và quả cầu. Bốn khung: đứng yên và ba khung rung.
- **Vợt và quả cầu:** mỗi thứ 16 khung theo 16 hướng (không xoay sprite lúc chạy). Vợt đặt vào điểm bàn tay của từng
  khung nhân vật; trong 4 tick sau khi chạm, vợt chĩa đúng vào quả cầu.
- **Nhân vật:** bộ tư thế cầu lông dựng trên rig vận động viên v02 (38 khung, 11 động tác): đứng thủ, chạy, nhảy,
  giao cầu, vung cao, smash trên không, đỡ thấp, bỏ nhỏ sát lưới, vươn người cứu cầu, choáng, ăn mừng. Vẫn đổi màu da,
  tóc và áo như các game đối kháng khác.
- Động tác `slide` (lao người, trượt thấp, chống dậy) thay cho `lunge` từ 27/11.
- Chưa có: bước chỉnh tay trong Pixelorama (bóng rổ có, bóng đá và cầu lông chưa).

## 7c. Trên campus (27/11, PD-074 phần b)

- **Vị trí:** hai bãi sân `court_or_plaza_4a61f474` (tâm (-2081, -1992)) và `court_or_plaza_1355dcb5` (tâm
  (-1996, -1859)) do chủ dự án chỉ trên ảnh chụp bản đồ ngày 27/11. Mỗi bãi vẽ 1 sân cầu lông đúng tỉ lệ
  sân đôi 13,40 × 6,10 m, chạy theo chiều dài bãi (`scenes/world/badminton_court_markings.tscn`, chỉ để nhìn; chủ dự
  án chọn 1 sân mỗi bãi ngày 5/12). **Vị trí và số sân chưa khảo sát thực địa.**
- **Vào chơi:** bấm E ở biển của bãi (`World/BadmintonCourts/Court1`, `Court2`, cạnh `Sign1`, `Sign2`). Hai biển nằm ở phía đông, phía người đi từ Tòa B gặp trước: biển 1 ở góc lát gạch giữa hai bãi (-2006, -1920), biển 2 ở mũi phía đông của bãi 2 cạnh đường chéo (-1919, -1873) → chọn độ khó ở màn vào trận → trận →
  kết quả (Đấu lại / Rời sân). Lần đầu được mời **Tập trả cầu** (mục dưới). Rời cửa sổ hay
  chuyển app thì trận tự tạm dừng và nhả mọi phím. Esc trong trận mở màn tạm dừng dùng chung.
  Các màn kế thừa khung đối kháng (`versus_*`), nền là sân cầu lông. Màn **Sân cầu lông** có ba hàng cho đấu với máy,
  chơi với người và hướng dẫn. Hai nút **Tập trả cầu** và **Cách chơi** nằm cạnh nhau ở hàng cuối.
- **Menu chọn bài tập** (`BadmintonLessonMenu`, mở từ nút **Tập trả cầu** ở cả hai sân; nút **Cách chơi** vẫn giữ riêng
  trên màn Sân cầu lông): chọn tự do bất kỳ bài nào trong 3 bài offline (không mở lượt trên server, không ĐRL, không lưu
  sao). **Tập lại** mở lại đúng bài hiện tại; **Quay lại** hoặc Esc/thoát giữa bài về menu chọn bài; nút Back/Esc ở menu
  chọn bài về menu sân; hoàn tất vẫn có **Vào trận máy Dễ**.
  - **Bài 1 · Di chuyển và trả cầu:** tiến độ `Quả 1 / 2` và `Quả 2 / 2` cùng chỉ dẫn ngắn theo thiết bị (bàn phím hoặc
    `BadmintonTouchHud`). Quả 1 rơi trong tầm đứng tại chỗ kèm vòng vàng quanh cầu; quả 2 rơi lệch vài bước, bỏ vòng vàng
    và nhắc tự chạy tới rồi căn nhịp đánh. Hụt hoặc không qua lưới thì phát lại đúng quả và giữ phản hồi lý do hụt.
  - **Bài 2 · Bỏ nhỏ và phông cầu:** bước 1 tập giữ hướng về lưới (`D` / `Phải`) khi đánh để bỏ nhỏ vào vùng mục tiêu gần
    lưới (`x = 320–460`); bước 2 tập giữ hướng ra sau (`A` / `Trái`) khi đánh để phông cầu vào vùng cuối sân (`x = 465–576`).
    Vùng mục tiêu và nhãn được vẽ trên sân (đặt cao hơn cụm nút cảm ứng mobile). Chỉ qua bước khi mô phỏng ghi nhận đúng
    kiểu cú (`drop`/`net_shot` cho bước 1, `clear` cho bước 2) và cầu qua lưới rơi trong vùng mục tiêu; đánh thường, hụt
    hoặc sai vùng thì hiện phản hồi ngắn và phát lại bước đó.
  - **Bài 3 · Trượt cứu cầu:** quả phát thấp lặp lại (`put_in_play`, `(360, 220)`, `(-340, 80)`), ngoài tầm vung vợt đứng
    tại chỗ nhưng cứu được bằng cú trượt. Chỉ qua bài khi mô phỏng ghi nhận cú trượt cứu cầu (`save`) và trả qua lưới hợp
    lệ; đánh thường, trượt hụt hoặc không chạm cầu đều phát lại. Mỗi lần thử lại đưa thể lực về mức khởi đầu để không phải
    đứng chờ, còn chi phí trượt trong mô phỏng và trận đấu thường giữ nguyên.
- **Mã:** `BadmintonWiring` (điều phối, như `FootballWiring`), `BadmintonVersusScreen` (màn trận, kế thừa màn chơi
  thử), nhánh `&"badminton"` trong `GameShell`.
- **Lưu kết quả:** khi online, mỗi trận gửi lên server là `badminton_npc` (`BadmintonScoreGame`): người chơi phải
  đứng trong bãi sân, trận dài ít nhất 21 giây và tỉ số phải là tỉ số mà trận thật có thể kết thúc theo luật chạm 11, cách 2,
  trần 15 (11–0 đến 11–9, 12–10, 13–11, 14–12, 15–13, 15–14).
  Không có bảng xếp hạng và không tính Elo. Mỗi trận lưu được cộng ĐRL như minigame khác (+2, +1 khi thắng, chung
  trần 20/ngày, [PROGRESSION.md](PROGRESSION.md) §2.2). Sao và rally dài nhất vẫn lưu trên máy.
  Màn kết quả nói trận đó mang về gì (sao mới, thử thách, ĐRL và mốc gần nhất); chưa lưu được thì nói lý do kèm **Thử lại**
  (server chỉ lưu một lần), quá 6 giây thì "Chưa xác nhận lưu", ngoại tuyến thì "kết quả không lưu". Phản hồi của trận
  trước đến muộn không đổi thẻ của trận sau. Đấu lại luôn bấm được.
- **Thanh điểm trên bản export (28/11/2026):** bản Web hiện nút Tạm dừng ở góc trái và mất thanh điểm. Bản export
  đóng gói lại scene từ các node; node `Control` viết tay thiếu `layout_mode` bị ghi `layout_mode = 0` thành phần ghi
  đè của scene kế thừa (`badminton_versus.tscn`), áp sau anchor và offset nên bị đẩy về góc trái trên. Các node HUD
  của `prototype.tscn` nay ghi rõ `layout_mode` và `anchors_preset`; `badminton_campus_test` đóng gói lại scene để kiểm.
  `head_football/prototype.tscn` viết cùng kiểu và chưa sửa (chỉ dùng trong bản chơi thử riêng).
  Lưu ý khi export: Godot giữ bản đã chuyển đổi của từng scene trong `game/.godot/exported/` và không làm lại
  `badminton_versus.tscn` khi chỉ scene gốc của nó đổi. Sau lần sửa này phải xoá mục `*-badminton_versus.scn` ở đó
  (hoặc cả thư mục) trước khi export, nếu không bản build vẫn mang scene cũ.
- Chưa có: mở khóa đối thủ theo sao, địa điểm "đã ghé" trên bản đồ khám phá.

## 7d. Online 1v1 (PD-101, PD-115)

Server chạy trận và quyết định mọi điểm. Chọn **Chơi với bạn bè** để tạo phòng giao hữu,
chia sẻ liên kết, mời bạn xuyên phòng, xem bảng Elo hoặc đấu xếp hạng. Xếp hạng yêu cầu cả hai chọn cùng
chế độ tại cùng sân trong cùng phòng. Trận riêng và trận xếp hạng cho cả hai 60 giây để chọn Đấu lại.

- **Giao hữu tại sân:** cả hai đứng ở cùng một bãi sân, bấm E → Kiểu đấu → **Đấu tại chỗ** (thẻ chỉ mở khi đang online trong
  phòng). Người vào trước đứng nửa trái và làm chủ trận; người thứ hai vào cùng phòng chờ, đứng nửa phải. Cả hai bấm
  Sẵn sàng, chủ trận bấm Bắt đầu. Không có ghế máy: một người thì không bắt đầu được. Sân đang có trận thì người thứ
  ba bị từ chối ("Sân đang có trận").
- **Luật:** như đấu máy (chạm 11, cách 2, trần 15, đếm 3-2-1 trước quả đầu). Ai giao trước do server chọn.
- **Điều khiển:** phím như đấu máy. Người ở nửa phải quay mặt sang trái: giao ngắn và bỏ nhỏ là giữ **Trái**.
- **Tạm dừng:** Esc mở thẻ tạm dừng nhưng trận vẫn chạy (thẻ ghi rõ); trong lúc thẻ mở nhân vật đứng yên. Nút rời
  ghi "Rời trận (xử thua)".
- **Rời trận là thua ngay**, tỉ số giữ nguyên. Người ở lại thấy "… đã rời trận · bạn thắng" rồi tới màn kết quả.
- **Mất kết nối giữa trận thì server giữ ghế 30 giây** (như bóng rổ và bóng bàn; quá 5 giây máy đó không gửi phím nào, chẳng hạn đứt sóng hay ẩn tab, cũng tính là mất kết nối): trận đứng yên ở đúng chỗ đó (không giao
  cầu, không tính điểm), người ở lại thấy "Đối thủ mất kết nối · chờ N giây" đếm ngược. Game tự nối lại và vào lại
  phòng trong 30 giây thì được trả đúng ghế, trận hiện lại như server đang có, đếm 3-2-1 trong 2 giây ("Đã kết nối lại · chuẩn
  bị đánh tiếp") rồi chạy tiếp với tỉ số cũ. Quá 30 giây một lần, hoặc quá 60 giây cộng lại trong cả trận, thì
  người mất kết nối bị xử thua. Cả hai cùng mất kết nối thì trận đợi: một người vào lại mà người kia đã hết giờ thì
  người kia bị xử thua; cả hai đều hết giờ thì trận bị hủy, không lưu. Người vào lại phòng sau
  khi trận đã xong thấy thẻ "Trận đã kết thúc" với nút Về sân; vào lại đúng phòng đó trong 120 giây thì thẻ ghi kết
  quả server gửi ("Bạn bị xử thua vì mất kết nối"), không thì ghi "lúc bạn mất kết nối". Mất kết nối trong phòng chờ
  thì về Kiểu đấu kèm thông báo. Chọn Xem thử trường ở màn kết nối thì ngay lúc đó trận đang hiện thành thẻ "Trận đã
  kết thúc" với nút Về sân (server vẫn giữ ghế tới hết 30 giây), phòng chờ về Kiểu đấu kèm thông báo.
- **Kết quả:** server lưu một trận `badminton` (chỉ tính Elo ở chế độ xếp hạng) và gửi kết quả
  cho cả hai; màn kết quả nói trận mang về gì, hoặc "Máy chủ chưa lưu được trận này". Trận lưu được cộng ĐRL
  như trận bóng rổ online (minigame, chung trần ngày, +20 % khi đấu với bạn bè, [PROGRESSION.md](PROGRESSION.md) §2.2).
  Sao và rally dài nhất trên máy không đổi. Khi giao hữu tại sân, Đấu lại đưa về phòng chờ của sân, chờ người kia.
- **Mạng:** client gửi mặt nạ nút mỗi tick (kèm hai mặt nạ trước đó), server áp mỗi tick một mặt nạ và gửi snapshot 20
  lần mỗi giây. Client vẽ cả sân ở đúng tick mà phím của mình sẽ tới server: mỗi snapshot nó dựng lại trận rồi chạy lại
  các mặt nạ chưa được trả lời, coi như đối thủ giữ nguyên phím. Vì lõi tất định nên quả cầu mình vung vợt vào nằm
  đúng chỗ server sẽ thấy. Phím đối thủ vừa đổi thì snapshot kế tiếp sửa lại; khi bản sửa dời quả cầu hay đối thủ quá
  4 px, chỗ vẽ không nhảy theo mà trôi dần về chỗ đúng (mỗi khung bớt 25 % độ lệch), trận trong máy vẫn là trận đã sửa.
  Chip dưới dải điểm hiện "Trễ N ms" (thời gian khứ hồi của phím) hoặc "Mạng nghẽn". Client không bao giờ tự cộng điểm
  trước server: cầu chạm sàn trên máy mình thì nằm đó, hai người vẫn chạy được, cho tới khi server báo điểm hoặc báo cú
  cứu.
- **Công bằng độ trễ:** người mạng chậm thấy cú đánh của đối thủ muộn hơn nên có ít thời gian đáp hơn. Server biết độ
  trễ của từng bên (mỗi gói phím ghi snapshot mới nhất đã nhận) và giữ tin gửi cho bên nhanh hơn lại đúng phần chênh, tối đa
  100 ms, để hai bên có thời gian đáp gần bằng nhau. Nhân vật của chính mình không bị chậm theo. Hai máy Vừa ngang sức, 32
  trận, trễ khứ hồi 33 và 167 ms: không cân bằng thì bên nhanh thắng 28–4, có cân bằng thì 21–11.
- **Mã:** `core/` thêm `snapshot()`, `restore()`, `forfeit()`; `net/badminton_server_match.gd` (phòng chờ và trận trên
  server), `net/badminton_match_client.gd`; `scripts/net/server_badminton_matches.gd` (sổ trận theo phòng và sân); node
  `Badminton` trong `net_room.tscn`; `badminton_lobby.tscn` (phòng chờ dùng chung, chữ của cầu lông).
- **Chưa có:** xem trận, chat trong trận.
- **Chưa có người chơi thử bằng tay qua Internet**; đã thử bằng hai bản game thật và một server trên cùng máy, có giả lập
  trễ và rớt mạng. Các bước thử trên một máy: [NETWORK_DEV.md](NETWORK_DEV.md) §5b.

## 8. Chưa có và việc tiếp theo

- Chưa mở khóa đối thủ theo sao: cả ba mức mở sẵn.
- Chưa có: thêm bài tập nâng cao ngoài 3 bài hiện có (menu chọn bài gồm 3 bài đã sẵn sàng).
- Online (mục 7d) chưa có chế độ xem trận.
- Art mới ở mức bản nháp (mục 7b): chờ chủ dự án xem, rồi mới chỉnh tay và đổi manifest sang `approved`.

## 9. Kiểm chứng

| Suite | Kiểm gì |
|---|---|
| `badminton_core_test` | Đường bay (lực cản so với lời giải bước nhỏ), không xuyên vật thể ở tốc độ cao nhất, chạm người, các cú khác nhau rõ về tốc độ và quỹ đạo, chạm sát lưới vẫn qua, bước chân, chờ server xử điểm, mắt lưới, băng lưới và gầm lưới, biên sân, pha vung, xếp loại, các cú đánh, bỏ nhỏ, chặn smash, trợ lực, thể lực (chi phí, hồi, hết hơi, bấm loạn), trượt cứu cầu, giao cầu (đứng yên, vạch giao cầu, lỗi giao cầu, giữ phím, tự giao), thứ tự vợt–lưới–sàn, chân lưới, lý do hụt, tính điểm, đối xứng gương, lặp lại được |
| `badminton_ai_test` | Ba mức, cùng seed cùng trận, trả giao cầu ở cả hai ghế, chọn cú đánh, bỏ cầu ra ngoài và cầu mắc lưới, dự báo khớp đường bay, mức cao hơn thắng |
| `badminton_balance_test` | Độ dài rally, tỉ lệ cú đánh, cách kết thúc điểm, mọi trận đều kết thúc, máy có trượt cứu cầu, bấm loạn thua đánh đúng nhịp, không lối chơi nào áp đảo |
| `badminton_prototype_test` | Phím (năm action), bảng art khớp với số liệu trận, tư thế và vợt theo từng cú đánh, cú trượt, thanh thể lực, tiếng hụt và mệt, lưới rung, luồng chọn → trận → tạm dừng → kết quả → đấu lại, lưu sao, lời hô và lời nhắc, vợt tới đúng cầu ở mọi chỗ chạm, cú đập không nhảy cóc sau hit-stop, bấm lại trong một tick, rời cửa sổ, phần hình không đổi trận đấu |
| `badminton_campus_test` | Hai điểm vào trên campus, luồng menu dùng chung, menu chọn bài và cả 3 bài tập offline (thử sai/đúng, bàn phím A/D/J/Shift qua InputMap), trận, tạm dừng, kết quả, trạng thái lưu, báo cáo trận, luật lưu điểm của server |
| `badminton_touch_test` | `BadmintonTouchHud` (←/→/Đánh/Nhảy/Trượt/II), điều khiển `bd_*` thật, menu chọn bài trên mobile và hoàn thành cả 3 bài bằng multi-touch, chống kẹt nút khi pause/kết thúc/thoát bài/rời app, `BadmintonHowTo` chạm, safe-area và giữ nguyên bản PC |
| `badminton_netcode_test` | Snapshot khôi phục trận đúng từng bit, bỏ cuộc, phòng chờ, client khớp server từng tick trên mạng sạch, dự đoán với trễ 100/200 ms và mất gói, cả trận do hai máy đấu qua đường truyền giả, cầu và đối thủ không nhảy sau cú đánh của đối thủ và chip đo đúng độ trễ ở 150/300 ms, rời trận là thua, giữ ghế khi rớt mạng (trận đứng yên, vào lại, đếm trước khi đánh tiếp, hết giờ một lần hay cộng dồn thì thua, cả hai vắng thì đợi, cả hai hết giờ mới hủy), phím tới trễ chỉ kể một lần, cân bằng độ trễ, không đứng hình khi chờ điểm, hàng đợi phím, mạng đứng |
| `badminton_online_test` | Server thật: mở phòng chờ ở sân, bắt đầu, phím tới server, lưu trận `badminton`, ĐRL, rời trận là thua, rớt mạng giữ ghế và vào lại trận, lưu hỏng; trong shell: thẻ Bạn bè 1v1, phòng chờ, trận, tạm dừng không dừng trận, kết quả, Đấu lại, mất kết nối rồi vào lại trận |
| `tests/test_side_view_art.py` (Python) | Sprite trên đĩa đúng với script vẽ, bảng sân và bảng khung nhân vật đúng bố cục |
