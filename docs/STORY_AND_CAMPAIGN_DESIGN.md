# Kịch Bản Tổng Thể & Phân Tích Nghiệp Vụ — University Pixel Life (UITers Simulator)

> **Vai trò thực hiện:** Senior Business Analyst  
> **Ngày lập:** 2026-11-14  
> **Phạm vi tài liệu:** Phân tích khoảng trống (Gap Analysis) dựa trên codebase hiện tại (`game/`, `docs/`), chuyển dịch kiến trúc sang **Online Multiplayer Co-op có chiều sâu cốt truyện**, thiết kế **4 Tuyến nhân vật người chơi**, **trải nghiệm bước vào phòng (`PD-018`)**, **chiến dịch UIT Sport**, và **kịch bản 4 Chương với Logic tác động & Đa End-Game**.  
> **Lưu ý tính xác thực (`CAMPUS_REFERENCE.md`):** Mọi tên tòa nhà (Tòa A–E, Nhà ăn, Canteen, Cổng A, Cổng B) và cụm sân thể thao (bóng chuyền, bóng rổ, cầu lông, pickleball cạnh Nhà ăn; sân bóng đá trước Tòa C) bám theo dữ liệu đã ghi nhận trong `docs/campus/APPEARANCE_EVIDENCE.md` và `game/data/campus/ground_v02_surfaces.json`. Toàn bộ nhân vật, tổ chức sự kiện, nội thất phòng hư cấu, cốt truyện và lời thoại đều là **nội dung hư cấu phục vụ gameplay**.

---

## Phần 1: Phân Tích Nghiệp Vụ & Đánh Giá Khoảng Trống (As-Is vs. To-Be)

### 1.1. Hiện trạng Codebase (As-Is)
Qua kiểm tra trực tiếp mã nguồn Godot 4.7.2 (`Compatibility` renderer, viewport `640×360`, lưới `16×16`) và hệ thống tài liệu `docs/`:

| Hạng mục | Hiện trạng thực tế trong codebase | Giới hạn so với yêu cầu mới |
|---|---|---|
| **Chế độ chơi & Lưu trữ** | `GDD.md` định hướng single-player offline; `SaveService` ghi 1 slot cục bộ (`user://save_slot_1.json`) từ `GameState.to_snapshot()`. | Chưa bỏ được offline; chưa có khái niệm Room/Session online hay đồng bộ nhiều người chơi. |
| **Luồng cốt truyện & Chương** | Mới có **Chương 1** (`quest_orientation_day`, 7 bước 0–6 trong `CHAPTER_1.md`). Kết thúc bằng `ChapterCompleteScreen` với **1 kết quả cố định** ("Chương 1 hoàn thành"). | Thiếu chuỗi chương tiếp nối; chưa có cơ chế kết thúc chương thay đổi theo hành động. |
| **Logic & Tác động lựa chọn** | `DialogueChoice` (PR 1.2) đã có UI chọn đáp án 1 tầng, nhưng `ARCHITECTURE.md` ghi rõ: *"Choices change no state"*. `PD-007` (Command) đang ở trạng thái `Deferred`. | Lựa chọn chỉ mang tính trang trí, chưa tác động đến cờ, chỉ số, đồng đội hay kết cục. |
| **Nhân vật người chơi** | Chỉ có 1 avatar mặc định (`Player`), chưa có tùy biến xuất thân/tuyến truyện riêng (`MVP_CAMPUS_TOUR.md` §3 mới dừng ở ý tưởng chọn ngành). | Người chơi online bước vào sẽ giống hệt nhau, không có động cơ hay cốt truyện cá nhân. |
| **Không gian phòng (Interiors)** | Các điểm cửa đã đặt sẵn (`loc_toa_b_door`, `loc_toa_b_lobby`, `loc_toa_c_door`, `loc_toa_d_door`, `loc_toa_e_door`, `loc_nha_an_door`, `loc_cafe_voi`), nhưng `door_nha_an` và `counter_cafe_voi` đang trả lời `"Đang chuẩn bị"`. `PD-018` (`game.tscn` + `LevelHost`) đã được `Accepted` nhưng chưa implement. | Chưa bước được vào bên trong bất kỳ tòa nhà nào; thiếu trải nghiệm không gian phòng. |
| **Khu thể thao (UIT Sport)** | `ground_v02_surfaces.json` đã vẽ cụm sân thể thao (`court_or_plaza_1355dcb5`…`96fd0bea` cạnh Nhà ăn) và sân bóng đá (`court_or_plaza_2f155981` trước Tòa C). | Hoàn toàn là nền đồ họa tĩnh, chưa có `LocationTrigger`, NPC hay gameplay UIT Sport. |
| **Thời gian & Dẫn nhịp** | `TimeSystem` (`PD-020`) và `NPCSpawner` theo buổi (`PD-023`) mới ở mức thiết kế/đề xuất, chưa chạy trong `GameplayRoot`. | Mọi NPC đứng cố định một chỗ (`stationary`), HUD luôn cố định chữ `"Sáng"`. |

---

### 1.2. Ma trận ánh xạ 9 yêu cầu từ ghi chú (Requirement Traceability Matrix)

| # | Yêu cầu từ ghi chú & Prompt | Giải pháp nghiệp vụ (To-Be) | Điểm nối vào kiến trúc hiện tại |
|---|---|---|---|
| 1 | **Bỏ offline** | Chuyển mô hình sang **Online Co-op Room (2–4 người chơi/phòng, hỗ trợ solo-with-online-presence hoặc ghép phòng nhanh)**. Dùng giao thức `WebSocketMultiplayerPeer` để chạy mượt trên **Web Export** (HTML5) lẫn Desktop. | Thay `SaveService` cục bộ làm nguồn chân lý bằng **Room/Profile Server Snapshot**; tách `WorldSessionState` (chung cả phòng) và `PlayerPersonalState` (riêng từng người). |
| 2 | **Cần logic** | Mọi hành động đều quy đổi qua **Causal State Machine**: Biến số chỉ số (`Stats`), Cờ sự kiện (`Flags`), Ngân sách buổi (`TimeSystem` `PD-020`), và Điều kiện tiên quyết (`requires_flags`, `min_stats`). | Mở rộng `GameState`, `DialogueRunner`, `QuestTracker` để đánh giá điều kiện đa tầng thay vì chỉ kiểm tra `has_flag` đơn giản. |
| 3 | **Game cần có kịch bản tác động** | Thiết kế **Ma trận Tác động Chéo**: Hành động cá nhân của 1 người chơi (vd: giữ bí mật vs. chia sẻ, giúp đồng đội vs. rush cá nhân, chơi fair-play vs. tiểu xảo) làm thay đổi biến số chung của cả phòng. | Mở rộng `DialogueChoice` (hỗ trợ `stat_deltas`, `set_flags`, `sync_to_room`) và bổ sung `ConsequenceResolver` (pure `RefCounted`, tuân thủ `PD-002`). |
| 4 | **Có cốt truyện** | Xây dựng **Mùa 1 gồm 4 Chương liên hoàn** (từ Ngày nhập học → Bí ẩn phòng Lab & Quỹ UIT Sport → Giải đấu UIT Sport → Lễ bảo vệ & Tổng kết tại Hội trường E), có mở – thân – cao trào – kết rõ ràng. | Mở rộng từ `quest_orientation_day` (Chương 1) sang chuỗi `ChapterDefinition` (`chapter_1` … `chapter_4`). |
| 5 | **Có câu chuyện đưa vào** | Lồng ghép **Micro-story / Lore địa điểm & NPC**: mỗi tòa nhà, bảng tin (`board_cafe_voi`), tấm bia đá (`ReadableSign`), và 5 NPC sẵn có (Bảo vệ, An, Huy, Bình, Chi) đều mang một mảnh chuyện đời thường sinh viên UIT. | Tận dụng `JournalSystem` (`PD-021`) để mở khóa trang **"Hồ sơ Nhân vật & Chuyện Khuôn viên"** bên cạnh trang Địa điểm. |
| 6 | **Mỗi nhân vật (người chơi online) có cốt truyện** | Xây dựng **4 Tuyến Nguồn Gốc (Player Origins)**: mỗi người chơi online chọn 1 tuyến khi vào sảnh chờ, có **vật phẩm riêng, mục tiêu ẩn riêng, lựa chọn thoại độc quyền và kết cục cá nhân** song hành cùng cốt truyện chương. | Thêm `OriginDefinition` resource (`origin_id`, `starting_item`, `personal_quests`, `exclusive_flags`). |
| 7 | **Có cảm giác bước vào phòng** | Kích hoạt `PD-018` (`game.tscn` + `LevelHost` + `LevelExit`) cho **7 không gian nội thất**: Tòa A, Tòa B, Tòa C (CLB), Tòa D (Đoàn-Hội), Tòa E (Hội trường), Nhà ăn/Canteen, Phòng Dụng cụ Thể thao. | Gắn `LevelExit` vào các cửa đã có (`loc_toa_*_door`, `loc_nha_an_door`), thêm transition + đổi audio/ánh sáng/camera room bounds. |
| 8 | **Tham gia UIT Sport** | Biến cụm sân cạnh Nhà ăn và Sân bóng đá trước Tòa C thành trung tâm của **Chương 3**: chuẩn bị phòng thay đồ, tập luyện/chiến thuật, thi đấu co-op nhiều hiệp và xử lý khủng hoảng giữa trận. | Thêm `loc_sport_courts`, `loc_football_pitch`, `interior_sport_locker.tscn` và `SportMatchState` đồng bộ online. |
| 9 | **Có end game mỗi chương & Có thể bị thay đổi kết quả** | Mỗi chương kết thúc bằng màn **End-Game Resolution** gồm **3–4 Kết cục Chung (World Endings)** + **Kết cục Cá nhân (Personal Ending)**, hoàn toàn phụ thuộc logic hành động của các người chơi trong chương đó, và **cờ kết quả sẽ truyền sang chương sau (Carry-over)**. | Nâng cấp `ChapterCompleteScreen` thành `ChapterEndingScreen` đọc từ `EndingEvaluator` (đánh giá cây điều kiện ưu tiên từ trên xuống). |

---

## Phần 2: Luật Logic Cốt Lõi & Kiến Trúc Tác Động (Causal System Design)

Để thỏa mãn triệt để **"Cần logic"** và **"Có thể bị thay đổi kết quả"**, kịch bản không được viết kiểu "rẽ nhánh giả" mà phải vận hành trên **5 Trục Biến Số Logic (Simulation Variables)** lưu trong `GameState` (đồng bộ online theo phòng hoặc theo từng người chơi):

### 2.1. Các trục biến số điều phối kịch bản

| Biến số | Phạm vi | Thang giá trị | Nguồn tăng / giảm | Tác động trực tiếp |
|---|---|---|---|---|
| `team_trust` | **Chung cả phòng** (World) | `0 .. 100` (khởi đầu `50`) | Tăng khi phối hợp mở cửa/chia sẻ manh mối/cứu đồng đội bị kẹt; Giảm khi chơi ích kỷ, giấu thông tin, đổ lỗi. | Mở khóa lựa chọn phối hợp ở Chương 2–3; dưới `30` ở Chương 3 dẫn tới tan rã nội bộ (`Ending 3D`). |
| `campus_reputation` | **Chung cả phòng** (World) | `0 .. 100` (khởi đầu `40`) | Tăng khi tuân thủ nội quy, chụp ảnh truyền thông đúng sự thật, xử lý sự cố văn minh; Giảm khi lách luật ở Cổng A, làm hư hại dụng cụ, gian lận thi đấu. | Quyết định thái độ của Bảo vệ, Phòng CTSV (Tòa A), Đoàn-Hội (Tòa D) và Hội đồng Tòa E. |
| `sport_readiness` | **Chung cả phòng** (World) | `0 .. 100` (khởi đầu `0`) | Tăng từ việc bảo vệ quỹ dụng cụ (Ch.2), tập luyện tại sân cạnh Nhà ăn, họp chiến thuật trong phòng thay đồ; Giảm khi bỏ tập hoặc mang `debt_burden`. | Quyết định độ khó, thanh thể lực và tỷ lệ thành công các pha phối hợp tại **UIT Sport (Ch.3)**. |
| `integrity_vs_shortcut` | **Từng người chơi** (Personal) | `-50 .. +50` (`0` cân bằng) | Dương (`+`): trung thực, fair-play, minh bạch; Âm (`-`): lách luật, dùng chiêu trò, che giấu sai phạm. | Định hình **tính cách và kết cục cá nhân** của từng người chơi online; mở/khóa các nhánh thoại đạo đức. |
| `personal_resolve` | **Từng người chơi** (Personal) | `0 .. 10` | Hoàn thành các bước của **Tuyến Cốt Truyện Cá Nhân** trong từng chương (tìm manh mối riêng, đối diện nỗi sợ riêng). | Quyết định người chơi có vượt qua được xung đột nội tâm của bản thân ở **End Game Chương 4** hay không. |

### 2.2. Chu trình Logic Thời gian & Phối hợp Online (`TimeSystem` PD-020)
- Mỗi chương (từ Chương 2 trở đi) chia thành **3–4 Buổi (`Sáng → Trưa → Chiều → Tối`)**.
- Thay vì đồng hồ đếm ngược gây áp lực mù quáng, thời gian trôi theo **Hành động Trọng yếu (Action Slots)**: một buổi chỉ chứa tối đa **2–3 hành động chính** trước khi trời chuyển sang buổi tiếp theo.
- **Lý do nghiệp vụ (Logic Online Co-op):** Một người chơi đơn lẻ **không thể** tự mình đi hết cả Phòng Lab Tòa B, Văn phòng Tòa D và Nhà ăn trong cùng một buổi. Các người chơi online **bắt buộc phải phân công nhau** (vd: Player 1 & 2 vào Tòa B làm bài thực hành, Player 3 sang Tòa D kiểm tra hồ sơ, Player 4 ra Nhà ăn gặp Chi lấy manh mối) rồi hẹn gặp lại ở Canteen (`loc_cafe_voi`) vào buổi Trưa để ghép manh mối! Nếu tất cả chạy chung 1 chỗ hoặc bỏ bê 1 nhánh → **kết quả chương tự động chuyển sang nhánh thiếu dữ liệu / mất cơ hội**.

---

## Phần 3: Cốt Truyện Cá Nhân Cho Từng Người Chơi Online (4 Tuyến Nhân Vật)

Khi ghép phòng online (2–4 người; nếu phòng 2 người thì 2 tuyến còn lại có thể xuất hiện dưới dạng NPC hỗ trợ tại điểm hẹn), mỗi người chơi chọn **1 trong 4 Tuyến Nhân Vật** dưới đây. Không có tuyến nào là "vai phụ": mỗi tuyến nắm một mảnh ghép kỹ năng và một câu chuyện đời riêng.

### Tuyến 1: **"Người Giữ Nhịp"** — Kẻ cầu toàn mang lời hứa cũ
- **Hồ sơ:** Tân sinh viên ngành Kỹ thuật Phần mềm. Từng là trưởng ban tổ chức một CLB cấp 3 nhưng để sự kiện đổ bể vì không dám giao việc cho người khác.
- **Vật phẩm riêng:** `item_old_club_badge` (Huy hiệu CLB sứt góc).
- **Kỹ năng tương tác đặc biệt:** Đọc được *Bảng tiến độ & Sổ phân công* trong các phòng (Tòa A, Tòa D, Phòng Thay đồ); phát hiện lỗi logic trong kế hoạch của nhóm.
- **Xung đột cá nhân xuyên suốt 4 chương:**
  - *Ch.1:* Muốn tự mình hoàn thành mọi thủ tục thật nhanh để ghi điểm với chị An hay dừng lại đợi đồng đội đang kẹt?
  - *Ch.2:* Khi nhóm trễ deadline Lab Tòa B, có dám **chia module cho đồng đội xử lý** dù sợ họ làm sai?
  - *Ch.3 (UIT Sport):* Làm Đội trưởng điều phối chiến thuật hay tự mình gánh bóng?
  - *Ch.4:* Đứng trên sân khấu Hội trường E: nhận công về mình hay đặt tên cả nhóm lên slide đầu tiên?
- **Nhánh Kết cục Cá nhân:** *"Lãnh Đạo Đích Thực"* (tin tưởng đồng đội) vs. *"Độc Tài Cô Độc"* (thành công nhưng không ai ở lại).

### Tuyến 2: **"Mắt Xích Ngầm"** — Kẻ tò mò trước những dòng log lệch nhịp
- **Hồ sơ:** Tân sinh viên ngành An toàn Thông tin / Mạng máy tính. Quen nhìn thế giới qua các lỗi hệ thống; luôn hoài nghi quy trình hành chính và không dễ tin người.
- **Vật phẩm riêng:** `item_debug_notebook` (Sổ tay ghi log lỗi).
- **Kỹ năng tương tác đặc biệt:** Tương tác được với *Máy tính Lab (Tòa B)*, *Bảng thông báo nội bộ (Tòa D)*, *Camera/Cổng từ giả lập (Cổng A & Cổng B)* để tìm ra dấu vết bị chỉnh sửa.
- **Xung đột cá nhân xuyên suốt 4 chương:**
  - *Ch.1:* Nhận ra hệ thống quẹt thẻ / danh sách tân sinh viên ở bàn A-E có 1 dòng tên bị trùng bất thường — báo ngay cho Huy hay im lặng giữ làm quân bài?
  - *Ch.2:* Phát hiện người sửa lịch mượn phòng & quỹ UIT Sport là một đàn anh đang kẹt đường cùng — **bóc phốt công khai** hay **vá lỗ hổng giúp anh ta giữ thể diện**?
  - *Ch.3 (UIT Sport):* Bắt được bằng chứng đội đối thủ gian lận danh sách VĐV — tung ra ngay giữa trận gây náo loạn hay giải quyết theo đúng quy trình BTC?
  - *Ch.4:* Đối mặt với sự thật về lỗ hổng hệ thống đăng ký ngay trước Hội đồng Tòa E.
- **Nhánh Kết cục Cá nhân:** *"Người Gác Cổng Thầm Lặng"* (công lý có tình người) vs. *"Thợ Săn Sự Thật Lạnh Lẽo"* (đúng quy trình nhưng đánh mất lòng tin bạn bè).

### Tuyến 3: **"Ngọn Lửa Sân Đấu"** — Người sợ bước lại vạch xuất phát
- **Hồ sơ:** Tân sinh viên ngành Hệ thống Thông tin. Từng là VĐV bóng rổ/bóng đá phong trào giỏi nhưng mang ám ảnh chấn thương và trận thua khiến cả đội cũ tan rã.
- **Vật phẩm riêng:** `item_worn_wristband` (Băng cổ tay cũ).
- **Kỹ năng tương tác đặc biệt:** Kiểm tra chất lượng mặt sân (`court_or_plaza_*`), mở khóa thoại chuyên môn với **Bình** ở Canteen và HLV/Trọng tài ở Phòng Dụng cụ.
- **Xung đột cá nhân xuyên suốt 4 chương:**
  - *Ch.1:* Đi ngang sân bóng trước Tòa C chỉ đứng nhìn từ xa hay dám rủ đồng đội chụp ảnh check-in sân đấu?
  - *Ch.2:* Thấy quỹ UIT Sport có nguy cơ bị cắt — đứng ra vận động đồng đội giữ giải đấu hay mặc kệ vì sợ lại thất vọng?
  - *Ch.3 (UIT Sport):* Điểm rơi tâm lý khi tỷ số bất lợi: **tự mình đột phá bất chấp chấn thương & thể lực** hay **lùi về làm nền, chuyền bóng cho đồng đội ghi điểm**?
  - *Ch.4:* Tháo băng cổ tay cũ hay đeo nó như một kỷ niệm đã được chữa lành?
- **Nhánh Kết cục Cá nhân:** *"Trở Lại Sân Đấu"* (chữa lành qua tinh thần đồng đội) vs. *"Ngọn Lửa Tự Thiêu"* (cháy hết mình nhưng kiệt sức và tự cô lập).

### Tuyến 4: **"Người Ghi Chép"** — Ống kính đi tìm tiếng nói thật
- **Hồ sơ:** Tân sinh viên ngành Khoa học Dữ liệu / Truyền thông CLB. Giỏi quan sát, nhớ mặt mọi người, nhưng mắc chứng ngại đám đông — luôn trốn sau máy ảnh (`PhotoView`).
- **Vật phẩm riêng:** `item_press_pass_draft` (Thẻ CTV CLB Truyền thông thực tập).
- **Kỹ năng tương tác đặc biệt:** Mở khóa **Hidden Story Shots** khi dùng phím `C` (`PhotoView`) — chụp được những góc khuất (tờ giấy nháp sau bàn phát thẻ, bức ảnh giải cũ ở Tòa D, nụ cười sau quầy Nhà ăn) để chuyển hóa thành **bằng chứng cảm xúc**.
- **Xung đột cá nhân xuyên suốt 4 chương:**
  - *Ch.1:* Dùng ảnh chụp làm nhiệm vụ cho xong hay lắng nghe câu chuyện phía sau từng địa điểm từ Chi & Bình?
  - *Ch.2:* Chọn góc ảnh "giật tít câu view" về bê bối mất quỹ Tòa D hay đưa góc nhìn đa chiều để cứu lấy không khí trường?
  - *Ch.3 (UIT Sport):* Có dám bỏ máy ảnh xuống một hiệp để trực tiếp tiếp nước, cổ vũ và thay thế vị trí khi đội thiếu người?
  - *Ch.4:* Tự mình bước lên micro tại Hội trường E thuyết trình bộ ảnh tài liệu của cả học kỳ hay nhường mic cho người khác?
- **Nhánh Kết cục Cá nhân:** *"Tiếng Nói Của Khuôn Viên"* (vượt qua sự nhút nhát để kết nối cộng đồng) vs. *"Bóng Ma Sau Ống Kính"* (mãi chỉ là người đứng ngoài quan sát).

---

## Phần 4: Thiết Kế "Cảm Giác Bước Vào Phòng" (Interior Experience Specification)

Để khắc phục triệt để cảm giác "chỉ đi ngoài sân nhìn vỏ nhà", toàn bộ các cửa đã đánh dấu trong codebase sẽ dẫn vào **7 Scene Nội Thất (`interior_*.tscn`)** chạy dưới `LevelHost` (`PD-018`).

### 4.1. Quy chuẩn 5 giác quan pixel khi bước vào phòng
Mỗi `LevelExit` tại cửa tòa nhà không đơn thuần dịch chuyển tọa độ, mà phải kích hoạt chuỗi **5 bước chuyển cảnh**:
1. **Ngưỡng cửa & Âm thanh:** Khi nhấn `E` tại cửa (hoặc bước vào vùng cửa mở), phát SFX *mở cửa gỗ/kính trượt*, màn hình fade đen ngắn (`0.25s`), sau đó phát tiếng bước chân trên gạch/sàn gỗ.
2. **Không gian & Ánh sáng đặc trưng:** Mỗi phòng có bảng màu sàn, độ sáng và nhiệt độ màu riêng (hành lang sáng mát, phòng Lab ánh màn hình xanh, Nhà ăn ấm vàng, Hội trường E ánh đèn sân khấu tập trung).
3. **Bầu không khí âm thanh (Room Ambience):** Ra khỏi tiếng gió/xe đường Hàn Thuyên ngoài trời; vào phòng nghe tiếng quạt/điều hòa nhẹ (Phòng Lab), tiếng thìa đĩa lách cách (Nhà ăn), hoặc tiếng vang hội trường (Tòa E).
4. **Camera & Tỉ lệ cận cảnh:** Khóa `CampusMap` (phím `M` không mở bản đồ sân trường khi đang ở trong phòng — đúng quy tắc `MVP_CAMPUS_TOUR.md` §8.2), camera đặt giới hạn sát tường phòng để tạo cảm giác bao bọc ấm cúng/ngột ngạt đúng kịch bản.
5. **Tương tác đặc trưng trong phòng (Room Storytelling Props):** Mỗi phòng có ít nhất 2–3 điểm tương tác kể chuyện (`ReadableProp` / `Interactable`) — không phải phòng rỗng!

### 4.2. Danh sách 7 không gian nội thất & câu chuyện bên trong

| Scene nội thất | Cửa nối ngoài sân (`loc_*`) | Không khí & Đạo cụ kể chuyện bên trong | Vai trò trong các Chương |
|---|---|---|---|
| `interior_toa_a_office.tscn` | `loc_toa_a_front` | Quầy tiếp nhận hồ sơ, tủ kính cúp truyền thống, bảng nội quy, cửa vào Thư viện có bàn đọc sách. | **Ch.1:** Nộp cam kết cuối; **Ch.2:** Xem quy chế kỷ luật; **Ch.4:** Nộp hồ sơ dự án. |
| `interior_toa_b_lab.tscn` | `loc_toa_b_door` / `lobby` | 2 dãy máy tính sáng màn hình code, bảng trắng ghi sơ đồ thuật toán, góc bàn giảng viên/trợ giảng. | **Ch.2:** Làm bài Lab nhóm có áp lực thời gian; Tuyến 2 soi log lỗi hệ thống. |
| `interior_toa_c_club.tscn` | `loc_toa_c_door` | Không gian mở từ Sảnh C bước vào phòng CLB: áp phích UIT Sport các năm trước, bàn họp tròn, giá treo áo giải đấu. | **Ch.1:** Manh mối phụ; **Ch.3:** Nơi họp cổ động & xem bảng xếp hạng. |
| `interior_toa_d_council.tscn` | `loc_toa_d_door` | Văn phòng Đoàn – Hội: cờ phướn, thùng thiết bị thể thao đóng bụi, bàn trưởng ban có xấp đơn đăng ký bị gạch đỏ. | **Ch.2:** Tâm điểm điều tra vụ thất lạc quỹ & đơn UIT Sport; **Ch.3:** Xác nhận đội hình. |
| `interior_nha_an_cafe.tscn` | `loc_nha_an_door` / `loc_cafe_voi` | Không gian ăn uống thật sự (thay cho `"Đang chuẩn bị"`): quầy cơm/nước, dãy bàn dài, góc bảng tin sinh viên. | **Ch.1–4:** Điểm hẹn buổi Trưa ghép manh mối; nơi nghe "chuyện hậu trường" từ Chi & cô căn tin. |
| `interior_sport_locker.tscn` | Điểm mới tại cụm sân cạnh Nhà ăn | Phòng dụng cụ & thay đồ UIT Sport: dãy tủ locker, rổ bóng/vợt cầu lông/pickleball, bảng chiến thuật nam châm. | **Ch.3:** Chuẩn bị trước trận, giải quyết mâu thuẫn nội bộ, chọn chiến thuật thi đấu. |
| `interior_toa_e_hall.tscn` | `loc_toa_e_door` | Hội trường E (hư cấu hóa không gian tầng 12): bục phát biểu, màn hình chiếu lớn, hàng ghế đại biểu, cánh gà kỹ thuật. | **Ch.4:** Sân khấu cao trào & Lễ tổng kết End Game toàn mùa. |

---

## Phần 5: Kịch Bản Chi Tiết 4 Chương (Cốt Truyện – Tương Tác – Đa End Game)

```mermaid
flowchart TD
    Origin["Khởi tạo Online Room (2-4 người)\nChọn Tuyến Nhân Vật (1..4)"] --> Ch1["CHƯƠNG 1: CỔNG TRƯỜNG & TẤM THẺ ĐẦU TIÊN\n(Mở rộng quest_orientation_day)"]
    Ch1 -->|End 1A / 1B / 1C| Ch2["CHƯƠNG 2: NHỮNG CĂN PHÒNG KHÓA KÍN\n(Phòng Lab Tòa B & Văn phòng Tòa D)"]
    Ch2 -->|End 2A / 2B / 2C / 2D| Ch3["CHƯƠNG 3: UIT SPORT — BẢN LĨNH TRÊN SÂN ĐẤU\n(Phòng Thay Đồ, Sân Cạnh Nhà Ăn & Sân Bóng Tòa C)"]
    Ch3 -->|End 3A / 3B / 3C / 3D| Ch4["CHƯƠNG 4: HỘI TRƯỜNG E — DẤU ẤN UITER\n(Tổng hợp Tác động & Grand Endings)"]
```

---

### CHƯƠNG 1: "CỔNG TRƯỜNG & TẤM THẺ ĐẦU TIÊN"
*(Mở rộng trực tiếp từ `quest_orientation_day` trong codebase hiện tại — thay thế kết thúc tuyến tính 1 chiều)*

#### 1. Cốt truyện & Câu chuyện đưa vào
- **Bối cảnh:** Sáng đầu tuần nhập học tại Cổng A đường Hàn Thuyên. Cả nhóm tân sinh viên (2–4 người chơi online) hẹn nhau làm thủ tục nhập học.
- **Câu chuyện đưa vào:** Trên bảng tin trước Canteen (`board_cafe_voi`) có dán một tờ thông báo bị xé nửa góc: *"Hội thao UIT Sport & các CLB tân sinh viên năm nay có nguy cơ thu hẹp quy mô vì thiếu đơn đăng ký xác nhận từ khóa mới."* Ở bàn phát thẻ sân A-E, chị **An** giữ nụ cười ấm áp nhưng thỉnh thoảng nhìn đồng hồ lo lắng, còn **Huy** đang rối vì tập hồ sơ thiếu một tờ xác nhận. Trong khi đó, **Bình** (trước Canteen) và **Chi** (bị lạc trước Nhà ăn) là hai mảnh ghép giúp người chơi hiểu thực tế đời sống ở trường.

#### 2. Diễn biến nhiệm vụ & Điểm tác động Logic
Giữ nguyên 7 bước nền tảng đã chạy tốt (`Gate A` → `Sân A-E` → `Thẻ SV` → `Ảnh Tòa E` → `3/5 Địa điểm` → `Áo UIT`), bổ sung **3 nút thắt logic online & bước vào phòng**:

1. **Nút thắt 1 — Cổng A (`GateCheckpoint`):**
   - Một người trong phòng (ngẫu nhiên hoặc do lag hồ sơ kịch bản) bị thiếu/nhòe mã trên giấy báo nhập học.
   - *Lựa chọn tác động:*
     - **A. Trung thực trình bày với Chú Bảo vệ & cùng đồng đội xác minh:** Chú Bảo vệ hỏi thêm 1 câu quy chế (phải đọc bia đá `StoneSignReader` để trả lời đúng). Kết quả: `+10 campus_reputation`, `+10 integrity_vs_shortcut`.
     - **B. Lách qua lúc bảo vệ xoay người / mượn thẻ người qua trước:** Vào nhanh hơn, không cần đọc bia đá, nhưng bị đánh dấu cờ `flag: gate_sneaked`, `-15 campus_reputation`, `-15 integrity_vs_shortcut`.
2. **Nút thắt 2 — Hành trình Sân Trường & Nhà Ăn (`Bình` & `Chi`):**
   - Trong lúc đi chụp 3/5 địa điểm (`PhotoView`), **Chi** đang đứng rối trước `loc_nha_an_door` vì mất định hướng (chưa biết mở bản đồ `M` hoặc đánh rơi phiếu đăng ký CLB gần đó).
   - *Lựa chọn tác động:*
     - **A. Dừng lại dẫn Chi vào sảnh trong Nhà ăn (`interior_nha_an_cafe`) nghỉ và nhặt giúp phiếu:** Tốn thêm 1 lượt di chuyển/thời gian nhưng mở khóa câu chuyện thật của Chi + tìm thấy `item_torn_sport_flyer` (mảnh thông báo UIT Sport), `+15 team_trust`.
     - **B. Chỉ hướng qua loa rồi chạy đi chụp ảnh cho kịp top đầu:** Về bàn phát thẻ nhanh, nhưng Chi buồn, bỏ lỡ mảnh thông báo, `-10 team_trust`.
3. **Nút thắt 3 — Bước vào Tòa A (`interior_toa_a_office`) để chốt Chương 1:**
   - Sau khi mặc áo đồng phục (`item_uit_shirt`), An nhờ cả nhóm mang biên bản xác nhận bước qua cửa vào **Phòng tiếp nhận hồ sơ Tòa A** (lần đầu kích hoạt cảm giác *bước vào phòng*!).
   - Tại đây, hệ thống kiểm tra dữ liệu của tất cả người chơi trong phòng online để quyết định **End Game Chương 1**.

#### 3. Các End Game của Chương 1 (Thay đổi theo hành động)

| Ending ID | Tên Kết Cục | Điều kiện Logic kích hoạt | Hệ quả Carry-over sang Chương 2 |
|---|---|---|---|
| **End 1A** | **Tân Binh Gắn Kết** *(True End)* | Tất cả người chơi đều vào được Tòa A; `team_trust >= 60`; không ai dính `gate_sneaked`; tìm được `item_torn_sport_flyer`. | Mở khóa sớm danh sách CLB & suất dự phòng UIT Sport; **An** và **Chi** tin tưởng tuyệt đối, cung cấp mật mã/giấy giới thiệu ở Ch.2. |
| **End 1B** | **Kẻ Độc Hành Xuất Sắc** *(Pragmatic End)* | Hoàn thành mặc áo & nộp hồ sơ đúng hạn, nhưng `team_trust < 60` (có người bỏ mặc đồng đội / không giúp Chi). | Cá nhân nhận danh hiệu nhanh nhẹn (`flag: rush_starter`), nhưng nhóm không có `item_torn_sport_flyer` và bị trừ điểm phối hợp đầu Ch.2. |
| **End 1C** | **Vết Nứt Đầu Mùa** *(Fail-Forward End)* | Có người dính `gate_sneaked` bị Bảo vệ báo về Tòa A, hoặc nộp hồ sơ khi thiếu thành viên trong phòng. | Toàn nhóm dính cờ `flag: probation_warning` (Nhắc nhở nội quy). Đầu Chương 2 phải đi trực phụ Tòa A/Cổng A để gỡ cảnh cáo mới được mở khóa đăng ký UIT Sport! |

---

### CHƯƠNG 2: "NHỮNG CĂN PHÒNG KHÓA KÍN & BÍ MẬT PHÒNG LAB"

#### 1. Cốt truyện & Câu chuyện đưa vào
- **Bối cảnh:** Giữa học kỳ 1. `TimeSystem` (`Sáng → Trưa → Chiều`) chính thức vận hành.
- **Câu chuyện đưa vào:** Hai biến cố ập đến cùng lúc:
  1. Bài thực hành nhóm đầu tiên ở **Phòng Lab Tòa B (`interior_toa_b_lab`)** sắp hết hạn nộp vào cuối buổi Chiều.
  2. Trên bảng tin Canteen và sảnh Tòa C rộ tin: **Ngân sách & suất sân thi đấu UIT Sport của khóa tân sinh viên bị hủy đột ngột** trên hệ thống của **Văn phòng Đoàn-Hội Tòa D (`interior_toa_d_council`)**.
  - Sự thật ẩn phía sau: Một đàn anh khóa trên tên **Minh** (phụ trách hệ thống & thiết bị tại Tòa D, nhân vật hư cấu) từng lỡ tay làm mất/hỏng bộ thiết bị cũ và sửa tạm dữ liệu lịch mượn phòng để che giấu chờ tiền tự bù, khiến lịch của khóa mới bị đẩy ra ngoài. Anh ta thường ngồi lặng ở **Cổng B** (khu vực vắng sau Tòa D — tận dụng `GateBArtSet` chưa có gameplay trong codebase!) vào buổi Trưa.

#### 2. Diễn biến chia việc Online & Tương tác trong Phòng
- **Buổi Sáng (Phân chia nhiệm vụ):** Vì mỗi người chỉ làm kịp 1 cụm việc trong buổi Sáng:
  - *Nhóm A bước vào Phòng Lab Tòa B:* Giải quyết bài test/debug trên máy tính trong phòng. (Người chơi **Tuyến 1 & 2** có lợi thế thấy gợi ý ẩn trên bảng trắng và log server).
  - *Nhóm B bước vào Văn phòng Đoàn-Hội Tòa D:* Xin xem sổ mượn sân & rương dụng cụ. (Người chơi **Tuyến 3 & 4** nhận ra số lượng bóng/vợt bị thiếu và chụp lại trang sổ bị tẩy xóa).
- **Buổi Trưa (Điểm hẹn Nhà ăn / Canteen `interior_nha_an_cafe`):**
  - Toàn bộ người chơi online tập trung lại trong phòng Nhà ăn/Canteen để ghép dữ liệu từ Tòa B và Tòa D. Nếu buổi Sáng tất cả dồn vào một chỗ → buổi Trưa bị thiếu 1 nửa manh mối, buộc phải hy sinh thời gian buổi Chiều để đi bù!
  - Tại Canteen, **Bình** tiết lộ thói quen trưa hay ra gần **Cổng B** của đàn anh Minh.
- **Buổi Chiều (Cao trào đối chất tại Cổng B & Tòa D / Hoàn thiện Lab Tòa B):**
  - Cả nhóm tìm gặp Minh ở gần Cổng B và đứng trước quyết định tác động lớn nhất chương:
    - **Phương án 1 (Minh bạch + Hỗ trợ):** Thuyết phục Minh cùng vào Văn phòng Tòa D nhận trách nhiệm một phần, đồng thời nhóm góp công kiểm kê lại đồ cũ & dùng kết quả Lab Tòa B chứng minh lỗi đồng bộ lịch → bảo toàn cả người lẫn giải.
    - **Phương án 2 (Tố cáo cứng rắn):** Gửi thẳng ảnh chụp & log lỗi của Tuyến 2/4 lên Phòng CTSV Tòa A (`interior_toa_a_office`).
    - **Phương án 3 (Che giấu / Thỏa hiệp):** Tự nhận phần thiếu về nhóm để đổi lấy suất sân UIT Sport nhanh chóng, giấu nhẹm chuyện của Minh.

#### 3. Các End Game của Chương 2

| Ending ID | Tên Kết Cục | Điều kiện Logic kích hoạt | Hệ quả Carry-over sang Chương 3 (UIT Sport) |
|---|---|---|---|
| **End 2A** | **Sáng Tỏ Trong Phòng Họp** *(Harmony End)* | Hoàn thành bài Lab Tòa B (`lab_passed = true`), tìm đủ 2 manh mối Tòa B + Tòa D, chọn Phương án 1 với `team_trust >= 65`. | `sport_readiness +30`. Suất hạt giống UIT Sport được khôi phục; Minh trở thành cố vấn kỹ thuật thầm lặng ở Ch.3 & Ch.4. |
| **End 2B** | **Công Lý Lạnh Lùng** *(Strict Justice End)* | Hoàn thành Lab Tòa B, chọn Phương án 2 (báo cáo thẳng Tòa A). | Quỹ & sân được trả lại (`sport_readiness +20`), `campus_reputation +15`, nhưng Minh bị kỷ luật rời ban; các thành viên Tòa D giữ khoảng cách, giảm tinh thần cổ vũ ở Ch.3 (`flag: council_cold`). |
| **End 2C** | **Thỏa Hiệp Ngầm** *(Gray End)* | Chọn Phương án 3 che giấu sai phạm hoặc dùng mẹo vượt bài Lab Tòa B (`integrity_vs_shortcut < 0`). | Có vé vào UIT Sport nhưng mang cờ `flag: debt_burden` (tổn hao thể lực/thời gian đầu giải vì phải tự đi mượn đồ bù) và Tuyến 2 có nguy cơ bị lộ bí mật ở Ch.4. |
| **End 2D** | **Trễ Nhịp Giảng Đường** *(Underdog End)* | Rớt bài Lab Tòa B do chia người sai hoặc bỏ quên nhiệm vụ buổi, dẫn đến không kịp xử lý đơn trước giờ đóng cửa Tòa D. | Mất suất chính thức; Ch.3 bắt buộc phải đá/đấu từ **Vòng loại vớt khắc nghiệt** ở sân phụ với `sport_readiness = 0` và áp lực tâm lý nặng nề. |

---

### CHƯƠNG 3: "UIT SPORT — BẢN LĨNH TRÊN SÂN ĐẤU"
*(Trọng tâm theo yêu cầu **"Tham gia uit sport"** — khai thác tối đa cụm sân cạnh Nhà ăn & Sân bóng đá trước Tòa C)*

#### 1. Cốt truyện & Câu chuyện đưa vào
- **Bối cảnh:** Tuần lễ hội thao **UIT Sport** khai mạc rộn ràng khắp khu vực phía bắc khuôn viên (giữa Nhà ăn, Tòa B, Tòa C và sân bóng đá).
- **Câu chuyện đưa vào:**
  - Nhóm người chơi online lập thành **Đội Tân Sinh Viên Liên Ngành** tranh tài qua 2 nội dung: *Vòng phối hợp đa môn tại Cụm Sân Cạnh Nhà Ăn (Cầu lông / Bóng rổ / Pickleball)* và *Trận Chung Kết / Quyết Định tại Sân Bóng Đá trước Tòa C*.
  - **Kịch tính nội bộ & đối thủ:** Đội đối thủ ("Đội Liên Khóa Bất Bại") chế giễu nhóm tân sinh viên chỉ là "dân ngồi máy tính"; trong khi đó, **Bình** giấu chuyện bị trật khớp nhẹ từ buổi tập trước, còn nhân vật **Tuyến 3** phải đối mặt trực tiếp với nỗi ám ảnh sân cỏ năm xưa. Ở góc sân Tòa C (`interior_toa_c_club`), **Chi** phụ trách bảng điểm đang bị áp lực từ đội bạn.

#### 2. Cấu trúc 3 Giai đoạn tương tác & Cảm giác bước vào phòng
1. **Giai đoạn 1 — Phòng Thay Đồ & Dụng Cụ (`interior_sport_locker`) + Khởi động tại Sân Cạnh Nhà Ăn:**
   - Người chơi bước vào **Phòng Thay Đồ Thể Thao**: kiểm tra tủ đồ (nếu mang `debt_burden` từ Ch.2, đồ thiếu buộc phải đi mượn ở Canteen hoặc sửa tạm).
   - *Họp chiến thuật trước bảng nam châm:* Phân vai rõ ràng cho từng người chơi online:
     - Tuyến 3 chọn vị trí chủ lực hay nhường nhịp?
     - Tuyến 1 điều phối chiến thuật công hay thủ?
     - Tuyến 2 kiểm tra danh sách thi đấu hợp lệ / chống phá rối thiết bị.
     - Tuyến 4 chọn cầm máy ảnh chụp phóng sự hay xuống sân làm dự bị tiếp sức (`stamina_boost`).
   - *Tác động từ Chương 1 & 2:* Nếu có `End 1C (probation_warning)` chưa gỡ hết hoặc `council_cold (End 2B)`, đội bị xếp lịch thi đấu giữa trưa nắng (`stamina` tụt nhanh hơn 20%).
2. **Giai đoạn 2 — Thi Đấu Online Co-op trên Sân (Cụm sân Nhà Ăn → Sân Bóng Đá trước Tòa C):**
   - Gameplay kết hợp di chuyển/đứng vị trí + QTE/mini-game phối hợp (chuyền – cắt bóng – dứt điểm / giữ nhịp đồng đội theo signal đồng bộ qua mạng).
   - Các hành động phối hợp chuẩn giữa nhiều người chơi cộng điểm `match_momentum`; chơi cá nhân ích kỷ làm tụt `team_trust` và tăng nguy cơ chấn thương của Bình / Tuyến 3.
3. **Giai đoạn 3 — Khoảnh Khắc Bước Ngoặt Giữa Hiệp 2 (Moral Dilemma):**
   - Tỷ số đang giằng co ở những phút cuối tại **Sân bóng đá trước Tòa C**. Một tình huống nhạy cảm xảy ra:
     - Trọng tài thổi có lợi cho đội mình do lỗi khuất tầm nhìn (hoặc Tuyến 2 phát hiện đội đối thủ có cầu thủ vượt quá quy định nhưng đang bị chấn thương nhẹ — nếu tố ngay họ sẽ bị xử thua trắng).
     - Đồng thời, Bình ra dấu sắp hết sức: **ép Bình đá cố** để thắng hay **rút Bình ra, tin vào Tuyến 4 / người dự bị vào sân**?
   - Quyết định này do **cả phòng bỏ phiếu / người giữ vai đội trưởng chốt** trong phòng/giữa giờ nghỉ!

#### 3. Các End Game của Chương 3

| Ending ID | Tên Kết Cục | Điều kiện Logic kích hoạt | Hệ quả Carry-over sang Chương 4 |
|---|---|---|---|
| **End 3A** | **Chức Vô Địch Của Niềm Tin** *(Golden Victory)* | Thắng trận quyết định tại Sân trước Tòa C; chọn **Fair-play & Bảo vệ đồng đội** (không ép Bình quá sức); `team_trust >= 70`. | Nhận `item_uit_sport_trophy`, `campus_reputation +25`. Tuyến 3 gỡ bỏ hoàn toàn ám ảnh (`personal_resolve +3`). Toàn trường nhắc tên đội trước thềm Hội trường E. |
| **End 3B** | **Chiến Thắng Đắng Ngắt** *(Hollow Victory)* | Thắng trận nhưng chọn **ép Bình / tận dụng lỗi trọng tài / tiểu xảo** (`integrity_vs_shortcut <= -20` hoặc `team_trust < 45`). | Có cúp nhưng cờ `flag: team_fractured` bật lên: Bình và Chi không xuất hiện hỗ trợ ở Ch.4; trong Hội trường E xuất hiện câu hỏi chất vấn về đạo đức đội nhóm. |
| **End 3C** | **Thua Trong Ngẩng Cao Đầu** *(Honorable Defeat)* | Chọn Fair-play & bảo vệ sức khỏe đồng đội nhưng thua sát nút về điểm số (thường xảy ra nếu xuất phát khó từ `End 2D`). | Không có cúp, nhưng nhận giải **Phong Cách UIT Sport** (`flag: spirit_award`). Khán giả & giảng viên ở Sảnh C cảm phục, mở khóa một suất bảo trợ đặc biệt ở Chương 4! |
| **End 3D** | **Bỏ Cuộc Giữa Sân** *(Collapse / Forfeit)* | Để `team_trust <= 15` (cãi vã/phản bội nhau trong phòng thay đồ) hoặc không đủ người ra sân / bỏ lỡ giờ thi đấu. | Đội bị loại (`flag: sport_forfeit`). Cờ mất tinh thần lan sang đầu Ch.4 — cả nhóm phải tìm cách vực dậy lại nhau từ vạch số 0 ở Nhà ăn. |

---

### CHƯƠNG 4 (FINALE MÙA 1): "HỘI TRƯỜNG E — DẤU ẤN UITER"

#### 1. Cốt truyện & Câu chuyện đưa vào
- **Bối cảnh:** Tuần cuối học kỳ 1. Toàn bộ hành trình của tân sinh viên quy tụ tại **Ngày Hội Tổng Kết & Bảo Vệ Dự Án Khóa Mới tại Tòa E (Hội trường tầng 12 — `interior_toa_e_hall`)**, liên thông cùng các khâu chuẩn bị cuối ở Tòa A, Tòa B và bữa cơm tổng kết tại Nhà ăn.
- **Câu chuyện đưa vào:**
  - Nhóm người chơi online phải trình bày dự án tổng kết học kỳ (gắn kết câu chuyện công nghệ với đời sống sinh viên UIT: từ chiếc Album ảnh Ngày đầu `JournalSystem`, công cụ sửa lỗi lịch phòng Tòa B–D, đến tinh thần UIT Sport).
  - *Biến cố cao trào:* Ngay trước giờ lên sân khấu Hội trường E, dữ liệu trình chiếu bị lỗi hoặc một bí mật từ các chương trước bị khơi lại (vd: nếu từng có `gate_sneaked`, `debt_burden (End 2C)`, hoặc `team_fractured (End 3B)` thì Hội đồng & người xem sẽ đặt câu hỏi xoáy thẳng vào vết nứt đó!).
  - Từng người chơi ở **4 Tuyến Nhân Vật** phải bước lên dùng đúng năng lực và sự trưởng thành cá nhân của mình để vá lỗi cùng nhau:
    - Tuyến 1 phân công nhịp trình bày;
    - Tuyến 2 xử lý sự cố kỹ thuật/dữ liệu trên sân khấu;
    - Tuyến 3 giữ vững tinh thần đồng đội trước áp lực hội trường;
    - Tuyến 4 đưa bộ ảnh/câu chuyện thật của trường lên màn hình lớn (`JournalSystem` Album!).

#### 2. Ma trận Tổng hợp Đa End Game Toàn Mùa (4 World Endings + Personal Epilogues)

Hệ thống `EndingEvaluator` đánh giá tổng trạng thái từ **Chương 1 → Chương 4**:

| Grand Ending | Tên Kết Cục Toàn Mùa | Điều kiện Logic tổng hợp | Bức tranh Kết thúc tại Hội trường E |
|---|---|---|---|
| **Grand End A** | **Bản Giao Hưởng UIT** *(True Ending)* | `team_trust >= 75`, `campus_reputation >= 70`, không mang cờ tiêu cực chưa giải (`debt_burden`, `team_fractured`, `sport_forfeit`), ít nhất 3/4 người chơi đạt `personal_resolve >= 7`. | Hội trường E vỗ tay không ngớt. Toàn bộ NPC đồng hành (Chú Bảo vệ, An, Huy, Bình, Chi, Minh) đều có mặt ở hàng ghế đầu. Nhóm nhận vinh danh "Thế hệ Tân binh Kiểu mẫu", mở khóa **New Game+ / Mùa 2 (Học kỳ II & Dự án Liên trường)**. |
| **Grand End B** | **Đỉnh Cao Cô Độc** *(Success without Bond)* | Điểm thành tích/dự án cao (`lab_passed`, thắng UIT Sport `End 3A/3B` hoặc hoàn thành thuyết trình cá nhân), nhưng `team_trust < 45` hoặc có `team_fractured`. | Dự án được hội đồng chấm điểm tốt, nhưng khi bước ra khỏi cửa Tòa E xuống `loc_courtyard_a_e`, các thành viên lặng lẽ rẽ về các hướng khác nhau — một chiến thắng lạnh lẽo. |
| **Grand End C** | **Ánh Đèn Sau Cơn Mưa** *(Redemption Ending)* | Xuất phát vấp ngã ở các chương đầu (`End 1C`, `End 2D`, hoặc `End 3C/3D`), nhưng ở Chương 4 cả nhóm đồng lòng chọn đối mặt sự thật, giúp đỡ lẫn nhau để hoàn thành bài thuyết trình (`team_trust >= 60` lúc kết thúc). | Không giành giải nhất, nhưng câu chuyện đứng dậy sau vấp ngã của nhóm chạm đến trái tim cả hội trường. Chi và Bình đón nhóm ngoài sảnh Tòa E với nụ cười nhẹ nhõm. |
| **Grand End D** | **Kỳ Học Chưa Khép** *(Bittersweet / Reset End)* | Gãy đổ liên tiếp ở cả chuyên môn lẫn niềm tin (`team_trust < 40` và thất bại ở sự cố Hội trường E / lộ gian lận chưa khắc phục). | Bài bảo vệ bị hoãn sang kỳ phụ. Đêm xuống ngoài Cổng A, nhóm ngồi lại cùng nhau nhìn tấm thẻ sinh viên — nhận ra đại học mới chỉ bắt đầu và chọn làm lại từ đầu (cho phép Replay chương yếu để đổi kết cục!). |

> **Đặc tả Epilogue Cá nhân:** Ngay sau màn hình *Kết Cục Chung của Phòng*, mỗi người chơi online nhận **Thẻ Tổng Kết Tuyến Nhân Vật Riêng** (hiển thị 1 trong 2 kết cục cho Tuyến 1/2/3/4 dựa trên `integrity_vs_shortcut` và `personal_resolve` của riêng tài khoản đó).

---

## Phần 6: Đặc Tả Kỹ Thuật Cho Đội Phát Triển (BA Technical Handoff)

Phần này giúp dev team tích hợp trực tiếp kịch bản trên vào kiến trúc hiện có của `uiters_simulator` mà **không phá vỡ các quy tắc trong `AGENTS.md` và `PATTERN_DECISIONS.md`**.

### 6.1. Đề xuất các Pattern Decisions mới (Chờ Owner duyệt thành `Accepted`)

| ID đề xuất | Nội dung quyết định | Lý do kỹ thuật gắn với codebase |
|---|---|---|
| **PD-038 (Proposed)** | **Online Session Architecture (`WebSocketMultiplayerPeer` + Room State Split):** Bỏ chế độ offline-only. Tách `GameState` thành `RoomWorldState` (đồng bộ bởi Host/Server qua RPC/Snapshot) và `PlayerPersonalState` (gắn `peer_id` & `origin_id`). Hỗ trợ Web export (HTML5 không chạy được raw UDP ENet). | `PROJECT_STATUS.md` xác nhận target chính là **Desktop Web export (WebGL 2.0)**; `GameState` hiện đã có sẵn `to_snapshot()`/`restore()` thuần JSON rất thuận tiện để đồng bộ qua WebSocket. |
| **PD-039 (Proposed)** | **Causal Consequence & Ending Engine:** Mở rộng `DialogueChoice` thêm `set_flags`, `stat_deltas`, `requires_origin`; thêm `EndingDefinition` & `EndingEvaluator` (`RefCounted` thuần, tạo bởi `GameplayRoot`). Nếu số loại effect vượt quá 3–4 loại, xem xét mở lại `PD-007` (Command). | Hiện tại `DialogueChoice` chưa sửa được state; `ChapterCompleteScreen` mới chỉ hiển thị ảnh và thời gian. |
| **PD-040 (Proposed)** | **Interior Transition & Room Ambience (Triển khai trên nền `PD-018`):** Tạo `scenes/main/game.tscn` + `LevelHost` + `LevelFacade` + `LevelExit` cho 7 phòng nội thất. Thêm `RoomProfile` (camera bounds, ambient audio bus, tint). Giữ nguyên `main.tscn` (campus ngoài trời) được cache trong bộ nhớ theo `PD-018` để không tốn công instance lại ~5,000 node. | Giải quyết trực tiếp rủi ro hiệu năng Web trong `PROJECT_STATUS.md` ("about 5,000 nodes") khi ra vào phòng liên tục. |

### 6.2. Sơ đồ luồng dữ liệu & đồng bộ mới (Mở rộng `GameplayRoot`)

```mermaid
flowchart LR
    P["Player Input / Choice\n(Local Peer)"] -->|"Interaction & Dialogue"| DR["DialogueRunner /\nQuestTracker"]
    DR -->|"Effect Deltas"| CR["ConsequenceResolver\n(PD-039)"]
    CR -->|"Personal Deltas"| PS["PlayerPersonalState\n(origin, resolve, integrity)"]
    CR -->|"World Deltas via Network"| NET["RoomSessionSync\n(WebSocket / PD-038)"]
    NET -->|"Authoritative Sync"| WS["RoomWorldState\n(team_trust, rep, readiness, flags)"]
    WS --> EE["EndingEvaluator\n(Ch.1..4 End Games)"]
    PS --> EE
    EE --> UI["ChapterEndingScreen\n(World + Personal End)"]
```

### 6.3. Lộ trình triển khai đề xuất (Incremental Vertical Slices sau VS7)

1. **VS8 — Nền tảng Chuyển Cảnh Phòng (`PD-018` + `PD-040`):**
   - Dựng `game.tscn` + `LevelHost`, chuyển `GameplayRoot` và `HUD` từ `main.tscn` lên shell; bảo toàn 100% các suite CI hiện tại (retarget sang `game.tscn`).
   - Dựng 2 phòng mẫu đầu tiên: `interior_toa_a_office.tscn` và `interior_nha_an_cafe.tscn` (thay câu `"Đang chuẩn bị"` ở `door_nha_an`), hoàn thiện hiệu ứng chuyển cảnh & âm thanh bước vào phòng.
2. **VS9 — Logic Tác Động & Đa End Game cho Chương 1 (`PD-039`):**
   - Mở rộng `DialogueChoice` sửa `GameState` (`team_trust`, `campus_reputation`, `integrity_vs_shortcut`).
   - Dựng `EndingEvaluator` & nâng cấp `ChapterCompleteScreen` thành `ChapterEndingScreen` với 3 End Game (`End 1A / 1B / 1C`) cho Chương 1.
3. **VS10 — Online Room & 4 Tuyến Nhân Vật (`PD-038`):**
   - Tích hợp sảnh chọn Tuyến Nhân Vật (4 Origins) + ghép phòng online qua WebSocket (Room code / Lobby).
   - Đồng bộ vị trí avatar nhiều người chơi trong `main.tscn` và trong phòng; đồng bộ `RoomWorldState`.
4. **VS11 — Chương 2 (`TimeSystem` `PD-020` + `NPCSpawner` `PD-023` + Phòng Lab Tòa B & Tòa D):**
   - Mở khóa `TimeSystem` (Sáng/Trưa/Chiều), `interior_toa_b_lab.tscn`, `interior_toa_d_council.tscn`, khu vực tương tác Cổng B và 4 End Game Chương 2.
5. **VS12 — Chương 3 (Chiến dịch UIT Sport) & Chương 4 (Hội trường E):**
   - Dựng `interior_sport_locker.tscn`, kích hoạt cụm sân cạnh Nhà ăn & Sân bóng đá trước Tòa C thành khu thi đấu co-op UIT Sport.
   - Dựng `interior_toa_e_hall.tscn` và hệ thống tổng hợp Grand Endings toàn mùa.

---

## Phụ lục: Checklist Kiểm Chứng Nghiệp Vụ (BA Acceptance Criteria)

- [x] **Bỏ offline:** Thiết kế chạy trên kiến trúc Online Room-based Co-op (2–4 người) tương thích Web export (`WebSocket`), bỏ phụ thuộc luồng offline đơn lẻ.
- [x] **Cần logic:** Định nghĩa rõ 5 trục biến số (`team_trust`, `campus_reputation`, `sport_readiness`, `integrity_vs_shortcut`, `personal_resolve`), điều kiện buổi (`TimeSystem`) và cây điều kiện kích hoạt từng kết cục.
- [x] **Kịch bản tác động & Thay đổi kết quả:** Mọi lựa chọn ở cổng, phòng Lab, Tòa D, Nhà ăn, sân UIT Sport và Hội trường E đều làm thay đổi trạng thái phòng và dẫn tới **15 End Game riêng biệt** xuyên suốt 4 Chương (3 kết Chương 1 + 4 kết Chương 2 + 4 kết Chương 3 + 4 kết Chương 4), kèm hệ quả truyền qua chương sau.
- [x] **Cốt truyện chương & Câu chuyện cá nhân (người chơi online):** Có cốt truyện tổng thể 4 chương, lồng ghép chuyện bên lề tại từng tòa nhà/NPC, và 4 Tuyến Nhân Vật online với mục tiêu – xung đột – vật phẩm – kết cục riêng.
- [x] **Cảm giác bước vào phòng:** Đặc tả chuẩn 5 giác quan pixel và danh sách 7 scene nội thất gắn đúng vào các cửa `loc_*_door` đã có trong codebase.
- [x] **Tham gia UIT Sport:** Khai thác đúng cụm sân thể thao cạnh Nhà ăn và Sân bóng đá trước Tòa C từ dữ liệu map sẵn có (`ground_v02_surfaces.json`) làm trung tâm Chương 3.
