# Bóng rổ đối kháng (Basketball Versus) – University Pixel Life

> Ngày 15/11/2026 · Trạng thái: **ĐÃ DUYỆT** · Figma màn 11–19 **đã vẽ kèm prototype** · Audit repo **đã xong** (mục 2).
> Tối 15/11: bỏ Chương 1, game chỉ online; **duyệt PD-044, PD-045, PD-046**; sân là **2 sân phía sau Tòa C**. Lộ trình chung và prompt ở [ONLINE_PLAN.md](ONLINE_PLAN.md).
> Giữ nguyên chế độ **Ném bóng** (kéo chuột để ngắm). Không dùng asset hay code của Basketball Stars.

> Gộp ở bước G0 (15/11) từ `basketball-versus-proposal.md` và `basketball-versus-audit.md` (handoff). Số PD theo repo: PD-044, PD-045, PD-046 (handoff ghi PD-038, PD-039, PD-040; xem [ONLINE_PLAN.md](ONLINE_PLAN.md) mục 1).

## Mục lục
- [0. Quyết định đã duyệt (15/11)](#0-quyết-định-đã-duyệt-1511)
- [1. Research: Basketball Stars (MadPuffers, 2019)](#1-research-basketball-stars-madpuffers-2019)
  - [1.1 Lưu ý nhầm tên](#11-lưu-ý-nhầm-tên)
  - [1.2 Thông tin đã xác minh (CrazyGames, Poki)](#12-thông-tin-đã-xác-minh-crazygames-poki)
  - [1.3 Chưa xác minh](#13-chưa-xác-minh)
  - [1.4 Điều học được (chỉ nguyên tắc)](#14-điều-học-được-chỉ-nguyên-tắc)
- [2. Audit repo (15/11)](#2-audit-repo-1511)
  - [2.1 Kết luận nhanh](#21-kết-luận-nhanh)
  - [2.2 Hiện trạng chi tiết](#22-hiện-trạng-chi-tiết)
  - [2.3 Sân bóng rổ trên bản đồ](#23-sân-bóng-rổ-trên-bản-đồ)
  - [2.4 Mức tái sử dụng thực tế](#24-mức-tái-sử-dụng-thực-tế)
  - [2.5 Quyết định của chủ dự án (15/11)](#25-quyết-định-của-chủ-dự-án-1511)
  - [2.6 Ảnh hưởng tới lộ trình](#26-ảnh-hưởng-tới-lộ-trình)
- [3. Gameplay](#3-gameplay)
  - [3.1 Chế độ ở sân](#31-chế-độ-ở-sân)
  - [3.2 Luật trận](#32-luật-trận)
  - [3.3 Hành động và điều khiển](#33-hành-động-và-điều-khiển)
  - [3.4 Bản sắc UIT](#34-bản-sắc-uit)
- [4. Thiết kế kỹ thuật](#4-thiết-kế-kỹ-thuật)
  - [4.1 Góc nhìn top-down 3/4](#41-góc-nhìn-top-down-34)
  - [4.2 Module (không thêm autoload, theo PD-018 / PD-045)](#42-module-không-thêm-autoload-theo-pd-018--pd-045)
  - [4.3 Vật lý bóng](#43-vật-lý-bóng)
  - [4.4 AI](#44-ai)
  - [4.5 Animation (paperdoll 16×32, 4 hướng)](#45-animation-paperdoll-1632-4-hướng)
  - [4.6 Online](#46-online)
- [5. Figma (đã vẽ, 15/11)](#5-figma-đã-vẽ-1511)
- [6. Roadmap (theo ngày; khớp các bước G trong ONLINE_PLAN.md)](#6-roadmap-theo-ngày-khớp-các-bước-g-trong-online_planmd)
  - [Rủi ro](#rủi-ro)
- [7. Còn mở](#7-còn-mở)
- [Nguồn](#nguồn)

---

## 0. Quyết định đã duyệt (15/11)
| # | Hạng mục | Quyết định |
|---|---|---|
| 1 | Phạm vi | Làm **tất cả giai đoạn** P0–P5. Ước lượng tính theo **ngày** vì làm cùng agent |
| 2 | Sân, luật thắng | **Cả sân, 2 rổ**. Đội nào **chạm 11 điểm** trước thì thắng |
| 3 | Ném trong đối kháng | **Kiểu Basketball Stars**: giữ phím Ném để nhảy, thả đúng lúc theo vòng canh thời điểm |
| 4 | Ném bóng (chế độ cũ) | **Giữ kéo chuột** để ngắm |
| 5 | Tính điểm | **2 / 3 điểm**: trong vạch 2 điểm, ngoài vạch 3 điểm |
| 6 | Siêu cú, kỹ năng ngành | **Không** có cả hai |
| 7 | Bạn bè 1v1 | Trước hết là **online trong phòng**. Chưa làm 2 người cùng bàn phím |
| 8 | Phím PC | Giữ nguyên: **J** ném (giữ/thả; chạm nhanh là giả ném), **K** cướp, **L/Space** chặn, **Shift** lướt, **I** chuyền. Úp rổ = lướt + ném khi ở gần rổ. Không có phím U |
| 9 | Android | Xuất **APK** |
| 10 | BXH đối kháng | Điểm xếp hạng kiểu **Elo**. Đấu NPC không đổi Elo |
| 11 | NPC ở sân | **Không** đặt NPC luyện tập đứng sẵn |
| 12 | Audit, Figma | Đã audit (chỉ đọc) và đã vẽ Figma |
| 13 | Kiến trúc | **PD-044** mode `MINIGAME`, **PD-045** module `minigames/basketball/` + trận trong scene sân riêng, **PD-046** action `bb_*`: duyệt |
| 14 | Vị trí | **2 sân bóng rổ phía sau Tòa C** (chủ dự án xác nhận qua ảnh bản đồ game) |

---

## 1. Research: Basketball Stars (MadPuffers, 2019)

### 1.1 Lưu ý nhầm tên
Có hai game cùng tên:
- **Bản MadPuffers** (HTML5, CrazyGames/Poki): đối tượng nghiên cứu.
- **Bản Miniclip** (mobile): ném bằng vuốt, có PvP online thật. Các review trên Pocket Gamer, Gamezebo nói về bản này.

### 1.2 Thông tin đã xác minh (CrazyGames, Poki)
| Hạng mục | Nội dung |
|---|---|
| Phát hành | MadPuffers, 5/2019, HTML5, chạy trên web (desktop, mobile, tablet) |
| Chế độ | 1v1, 2v2; Quick Match, Tournament; chọn vai tấn công/phòng thủ; 3 kiểu chơi 2 người cùng máy |
| Thời lượng | Trận 1 phút |
| Điều khiển | WASD/mũi tên; ném và cướp chung 1 phím; giả ném và chặn chung 1 phím; lướt bằng bấm đúp hướng; super shot |
| Ném | Càng gần rổ càng khó bị chặn; ném vội dễ bị chặn hoặc cướp |
| Kỹ năng riêng | Mỗi cầu thủ một kỹ năng |

### 1.3 Chưa xác minh
Góc nhìn ngang và sân nửa (khả năng cao); có ném 3 điểm hay không (hai nguồn mâu thuẫn); cơ chế cướp và úp rổ chi tiết; AI; không có online thật (giả định).

### 1.4 Điều học được (chỉ nguyên tắc)
1. Ít phím, mỗi phím có nghĩa theo ngữ cảnh.
2. Trận ngắn, nhịp nhanh.
3. Rủi ro theo khoảng cách: ném xa dễ bị chặn, gần rổ khó bị chặn.
4. Đối kháng trực tiếp tạo khoảnh khắc xã hội. Với Uiters, chơi chung máy được thay bằng **online trong phòng**.

---

## 2. Audit repo (15/11)
> Gộp nguyên văn từ `basketball-versus-audit.md`. Đây là ảnh chụp repo tại `bddc79d` (VS7), trước PR #55; thiết kế bóng rổ của PR #55 nay ở [archive/basketball_v1/](archive/basketball_v1/GODOT_ARCHITECTURE.md).

> Chỉ đọc, không sửa file nào. Repo `elnino282/uiters_simulator`, nhánh `feat/chapter1-vs7`, commit `bddc79d` (VS7). Working tree: chỉ có các file skill Sprite Forge chưa track.
> Nguồn: `AGENTS.md`, `docs/PROJECT_STATUS.md`, `docs/PATTERN_DECISIONS.md`, `game/project.godot`, `game/scripts/**`, `game/data/campus/ground_v02_surfaces.json`, `docs/campus/*`.
> **Tối 15/11, chủ dự án đã chốt cả 3 câu hỏi ở mục 2.5.**

### 2.1 Kết luận nhanh
1. **Chưa có hệ thống ném bóng nào.** Không có code bóng rổ, minigame, vật lý bóng hay sân trong `game/scripts`, `game/scenes`, `game/data`. **P0 phải dựng lõi ném từ đầu** (`BallSim`, `ShotSolver`), dùng chung cho Ném bóng và Đối kháng.
2. **Chưa có code mạng.** Không có `MultiplayerPeer`, WebSocket hay `rpc`. Online phụ thuộc hạ tầng phòng chưa tồn tại.
3. **Repo đang là Chương 1 chơi một mình** (VS0–VS7). Chủ dự án đã quyết định **bỏ Chương 1**, game chỉ online (mục 2.5).
4. **Kiến trúc hợp với đề xuất.** `GameplayRoot` là mediator (156 dòng, giới hạn ~150) và nối từng hệ thống qua các file `*_wiring.gd` dạng RefCounted. Bóng rổ đi theo đúng mẫu này: `BasketballWiring` + `MatchSim` dạng RefCounted, không thêm autoload.

### 2.2 Hiện trạng chi tiết
| Hạng mục | Thực tế trong repo | Ảnh hưởng tới Đối kháng |
|---|---|---|
| Engine, hiển thị | Godot 4.7.2, Compatibility, viewport 640×360, ô 16×16 | Đúng như thiết kế |
| Autoload | Không có. PD-009 đã bị **PD-018** thay thế (giữ trạng thái không cần autoload) | Trích dẫn đúng là "không autoload (PD-018)" |
| Mediator | `GameplayRoot` + `album_wiring`, `chapter_wiring`, `guidance_wiring`, `save_wiring`, `stuck_wiring` | Thêm `BasketballWiring`; gỡ `chapter_wiring`, `save_wiring`, `stuck_wiring` khi bỏ Chương 1 sẽ giải phóng chỗ trong `GameplayRoot` |
| Chế độ chơi | `ModeController` (PD-033): `EXPLORE, DIALOGUE, MAP, PHOTO, MENU`; chỉ EXPLORE cho di chuyển, Pause đứng ngoài | Thêm mode **`MINIGAME`** (PD-044) |
| Player | `CharacterBody2D`, `move_speed = 120`, `set_controls_enabled`, `set_uniform` (đổi palette áo) | Không đụng tới. Làm `Athlete` riêng cho minigame |
| Phím | WASD/mũi tên, E tương tác, Esc pause, M bản đồ, Tab nhiệm vụ, **C chụp ảnh, J sổ tay, I túi đồ** | **Trùng phím:** J (Ném) và I (Chuyền). Dùng action riêng `bb_*` chỉ chạy trong mode MINIGAME (PD-046); các màn J/I/C bỏ qua phím khi mode khác EXPLORE |
| Tương tác | `Interactable`, `InteractionDetector`, `InteractionHintSensor`, `GateCheckpoint`, `ReadableSign` | Dùng `Interactable` làm điểm vào sân |
| Dữ liệu | Resource có kiểu, ID ổn định (`npc_*`, `quest_*`, `loc_*`, `item_*`) | Thêm `loc_basketball_court_1/2` và `.tres` tham số trận |
| Save | `SaveService` + `GameState.to_snapshot()` (PD-019), 1 slot | Gỡ khỏi luồng khi chuyển online; điểm và Elo lưu trên server |
| UI | Theme VT323 (`ui_theme.tres`), pause menu, toast, bag, journal | Font **Uiters Pixel chưa có trong repo**; bản sao ở `ref/uiters_online_handoff/fonts/` |
| Test | 45 bước Godot trong `.github/workflows/validate.yml`, kèm test Python | Mỗi logic mới cần suite GDScript và phải thêm vào CI trong cùng PR |
| Quy tắc art | Không tự sinh art nếu chưa được yêu cầu; đăng ký asset trong `docs/art/manifests/` | Greybox trước; animation paperdoll cần yêu cầu rõ ràng |

### 2.3 Sân bóng rổ trên bản đồ
- **Chủ dự án xác nhận 15/11: 2 sân bóng rổ nằm phía sau Tòa C** (ảnh chụp bản đồ game: hai mặt sân xanh dương trên bãi cỏ, sau dãy nhà dài của Tòa C).
- Ground v02 vẽ các mặt sân này từ các record `court_or_plaza_*` trong `game/data/campus/ground_v02_surfaces.json`. Bước G0 phải **tìm đúng 2 ID** bằng cách đối chiếu toạ độ với Tòa C, rồi ghi vào [`docs/CAMPUS_REFERENCE.md`](CAMPUS_REFERENCE.md) (xong ở G0).
- Theo `AGENTS.md`: không đổi layout campus. Đặt `Interactable` trong `main.tscn`, **không** đặt trong scene campus được sinh tự động.
- Trận đấu chạy trong **scene sân riêng** (PD-045), không mô phỏng trên chính map campus. Vạch sân và cột rổ trên bản đồ để đợt art sau.

### 2.4 Mức tái sử dụng thực tế
| Thành phần | Dùng lại | Ghi chú |
|---|---|---|
| `Interactable`, detector, prompt | Có | Điểm vào sân |
| `ModeController` | Có, thêm một mode | PD-044 |
| Mẫu `*_wiring.gd` | Có | `BasketballWiring` |
| Pause menu, toast, theme | Có | Màn kết quả và HUD trận là màn mới |
| `Player`, animation | Một phần | Chỉ dùng chung sprite/palette; Athlete là node mới |
| Lõi ném, vật lý bóng | **Không có** | Viết mới ở P0 (bước G6) |
| Mạng, phòng, BXH server | **Không có** | Bước G1–G3, G9 |

### 2.5 Quyết định của chủ dự án (15/11)
1. **Hướng sản phẩm:** **bỏ Chương 1 chơi một mình và chế độ chương**, tập trung online. Code dùng lại / gỡ: [ONLINE_PLAN.md](ONLINE_PLAN.md) mục 3.
2. **PD-044, PD-045, PD-046: duyệt.**
   - PD-044: `ModeController` thêm mode `MINIGAME`. Các overlay J, I, C, M bỏ qua phím khi mode khác EXPLORE.
   - PD-045: Minigame bóng rổ là module `minigames/basketball/` với lõi RefCounted chạy được headless (`BallSim`, `ShotSolver`, `MatchRules`, `MatchSim`), nối qua `BasketballWiring`. Trận chạy trong scene sân riêng.
   - PD-046: Action riêng cho minigame (`bb_*`) dùng chung phím vật lý J/K/L/Shift/I; chỉ hoạt động trong mode MINIGAME.
3. **Vị trí sân:** 2 sân phía sau Tòa C.

### 2.6 Ảnh hưởng tới lộ trình
- Lộ trình chung chuyển sang G0–G11 trong [ONLINE_PLAN.md](ONLINE_PLAN.md). Bóng rổ nằm ở G6 (Ném bóng), G8 (Đối kháng offline), G9 (Đối kháng online), G11 (APK).
- G6 cần điểm vào sân và khung minigame, không cần mạng cho phần lõi. Phần gửi điểm lên server cần G1–G3.

---

## 3. Gameplay

### 3.1 Chế độ ở sân
Đứng ở một trong 2 sân sau Tòa C, nhấn **E** → màn 11:
- **Ném bóng** (giữ nguyên): 60 giây, kéo chuột, BXH điểm. Mỗi rổ 1 người. Từ G6a có hai chế độ: **Arcade** (60 giây,
  đồng hồ chạy từ cú ném đầu) và **Luyện tập** (không giờ, tự chọn 1 trong 5 vị trí, quỹ đạo dự đoán cả đường).
  Góc nhìn ném kiểu Basketball FRVR (không thấy nhân vật): bóng ở giữa đáy màn hình, vuốt về phía rổ rồi thả (độ dài
  là lực, góc lệch là hướng), camera lướt sang vị trí kế sau mỗi cú; sân vẽ theo ảnh sân sau Tòa C.
  Xếp loại cú vào rổ: **Hoàn hảo** (không chạm vành hay bảng, lọt trong 35 % bán kính vành quanh tâm, +2), **Bóng sạch**
  (không chạm vành hay bảng, +1), **Đập bảng**, **lăn vành** (0); cộng thêm 2/3 điểm theo vị trí và thưởng chuỗi.
- **Đối kháng:** Đấu NPC 1v1, Đấu NPC 2v2 (Dễ / Vừa / Khó), Bạn bè 1v1 (online), 2v2 Online (thiếu người thì NPC lấp chỗ). Trận chiếm cả sân; online mỗi sân 1 trận một lúc trong mỗi phòng.

### 3.2 Luật trận
- **Cả sân, 2 rổ**, mỗi đội tấn công một rổ.
- **Chạm 11 điểm** thắng. Không có đồng hồ trận.
- **2 điểm** trong vạch, **3 điểm** ngoài vạch; úp rổ tính 2 điểm.
- Sau khi ghi điểm, đội kia nhận bóng ở cuối sân của mình.
- Kiểu arcade: không phạm lỗi, không luật 24 giây, không ném phạt.
- Trận **online** có giới hạn **6 phút**: hết giờ đội nhiều điểm hơn thắng, hòa thì bàn thắng vàng (PD-052). Trận với NPC không có đồng hồ.

### 3.3 Hành động và điều khiển
| Hành động | PC | Android (APK) | Cơ chế |
|---|---|---|---|
| Di chuyển | WASD | Cần điều khiển ảo trái | Tự dẫn bóng khi cầm bóng |
| Ném | Giữ **J**, thả | Giữ/thả nút Ném | **Vòng canh thời điểm** quanh cầu thủ; thả trong vùng xanh thì tỉ lệ vào cao; bị kèm sát thì vùng xanh hẹp lại |
| Giả ném | Chạm nhanh J | Chạm nhanh Ném | Lừa đối thủ nhảy chặn |
| Úp rổ | Shift rồi J khi gần rổ | Lướt rồi Ném | Gần như chắc vào, vẫn chặn được nếu đúng lúc |
| Cướp | **K** | Nút Cướp | Hình nón phía trước; hồi chiêu 0,6 s; hụt thì khựng ngắn |
| Chặn | **L / Space** | Nút Chặn | Nhảy đúng lúc bóng còn thấp gần người chặn |
| Lướt | **Shift** + hướng | Nút Lướt | Hồi chiêu ~1,5 s |
| Chuyền (2v2) | **I** | Nút Chuyền | Chuyền cho đồng đội gần nhất; chuyền tới người đang nhảy sát rổ thành alley-oop |

### 3.4 Bản sắc UIT
Cầu thủ là avatar của người chơi. NPC là sinh viên hư cấu. Không kỹ năng ngành, không siêu cú.

---

## 4. Thiết kế kỹ thuật

### 4.1 Góc nhìn top-down 3/4
- **Toạ độ 2,5D:** vị trí mặt sân `(x, y)` + độ cao `z`; vẽ ở `(x, y − z)`; luôn vẽ bóng đổ ở `(x, y)`.
- **Vào rổ:** bóng đi xuống qua mặt phẳng vành, nằm trong bán kính vành.
- **Chặn:** khoảng cách 3D giữa tay và bóng nhỏ hơn ngưỡng trong cửa sổ thời gian.
- **Y-sort** theo `y` mặt sân.
- **Camera:** sân cả 2 rổ rộng hơn màn hình, nên camera **trượt ngang theo bóng**, khóa trục dọc. Cần thử zoom ×1 và ×2 ở bản greybox.

### 4.2 Module (không thêm autoload, theo PD-018 / PD-045)
```
game/scripts/minigames/basketball/
  core/   BallSim, ShotSolver (dùng chung với Ném bóng), MatchRules, AthleteState, MatchSim (60 Hz)
  input/  Intent; LocalInput / AIInput / NetInput
  ai/     BasketballAI (chấm điểm hành động; độ khó trong .tres)
  view/   CourtView, AthleteView, BallView, HUD
  modes/  ShootoutMode (Ném bóng), VersusMode
game/scripts/gameplay/basketball_wiring.gd   (nối vào GameplayRoot như các *_wiring.gd khác)
game/data/minigames/basketball/*.tres        (tham số trận, độ khó AI)
```
- Một `MatchSim` cho cả offline (chạy trên máy) và online (chạy trên server, máy khách gửi `Intent`).
- Vào trận: `ModeController.request(MINIGAME)`; ra trận: `release(MINIGAME)`.
- Trận chạy trong scene sân riêng; không thêm node vào scene campus được sinh tự động.
- Tham số trong `.tres`: tốc độ, hồi chiêu, cửa sổ chặn, độ rộng vùng xanh, độ khó AI.

### 4.3 Vật lý bóng
Tự tích phân bước cố định (không `RigidBody2D`) để tất định. Trạng thái: cầm, dẫn, bay, bật vành/bảng, lăn, ngoài biên.

### 4.4 AI
Tấn công: xuyên rổ / ném / giả ném / lướt qua người, chấm theo khoảng cách, khoảng trống, tỉ số. Phòng thủ: đứng giữa người cầm bóng và rổ, nhảy chặn, cướp theo xác suất. Độ khó chỉ đổi tham số (phản ứng 400 / 250 / 150 ms).

### 4.5 Animation (paperdoll 16×32, 4 hướng)
Dẫn bóng 4 · lướt 2 · nhảy ném 3 · chặn 2 · cướp 2 · úp rổ 3 · ăn mừng 2 · bóng 4 khung xoay + bóng đổ. Khoảng 18 khung × 4 hướng × mỗi lớp paperdoll: **rủi ro art lớn nhất**. Theo `AGENTS.md`, art chỉ được sinh khi có yêu cầu rõ; làm greybox trước.

### 4.6 Online
- Server quyết định; tick 60 Hz, snapshot 20 Hz.
- Máy khách dự đoán chuyển động của mình, nội suy người khác ~100 ms; bóng luôn theo server.
- Bù trễ cho chặn/cướp tối đa 150 ms.
- Mất kết nối: NPC thay chỗ; vào lại trong 30 s thì nhận lại vị trí.
- **Elo:** K = 32, ban đầu 1200. 2v2 dùng Elo trung bình đội. Rời trận online tính thua.

### 4.7 Đã dựng ở G8 (17/11)
- **Lõi** (`core/`, không node, tất định): `MatchParams` (`match.tres`), `AthleteState`, `MatchRules`, `MatchSim`, `CourtFrame`, `ShotModel`.
  `MatchSim.step(intents)` chạy một tick 60 Hz; cùng seed và cùng `Intent` cho ra cùng trận từng byte; `snapshot()`/`restore()` cho G9.
  `BallSim` và `ShotSolver` của Ném bóng được dùng lại nguyên vẹn: bóng luôn bay trong hệ tọa độ của một rổ (`CourtFrame`).
- **Sân:** x dọc sân −480…480, y ngang sân −100…100, vành rổ ở (±440, 0), vạch 3 điểm bán kính 150 quanh vành. Đội 0 (Đỏ) tấn công rổ +x.
- **Hành động:** chạy 130 px/s (cầm bóng 112), lướt 10 tick hồi 90 tick, ném nhảy với vòng canh thời điểm (thả ở tick 17 ± 4 là xanh;
  bị kèm trong 40 px thì vùng xanh hẹp tới 40 %), giả ném (thả trước tick 7), úp rổ (J khi đang lướt hoặc giữ Shift trong 70 px quanh rổ),
  cướp (với tới 22 px phía trước ở tick 4; hụt thì đứng khựng 18 tick), chặn (tay cách bóng ≤ 16 px trong 14 tick đầu của cú ném, hoặc đánh bật
  bóng khỏi tay người đang ném/úp rổ), chuyền thấp cho đồng đội gần nhất (đối thủ đứng chắn bắt được), alley-oop (bắt bóng chuyền khi đang nhảy sát rổ).
- **Ném vào hay không là vật lý thật:** chất lượng canh thời điểm quyết định điểm rơi lệch tâm vành bao xa, rồi `BallSim` bay và chạm vành/bảng như Ném bóng.
- **AI** (`ai/BasketballAI`, `ai_easy/normal/hard.tres`): thấy sân trễ 24/15/9 tick, nghĩ lại mỗi 12/8/5 tick; có bóng thì úp rổ, ném khi trống,
  chuyền, lướt, giả ném, hoặc dẫn vòng qua người kèm; không bóng thì đứng chắn giữa người mình kèm và rổ nhà, thỉnh thoảng áp sát cướp, nhảy chặn.
- **Input:** `Intent` (hướng + nút theo mức, 24 bit); `LocalInput` đọc WASD và action `bb_throw/steal/block/dash/pass` (PD-046); `AIInput`.
- **Hiển thị** (`view/`): `VersusScreen` (màn 63:75), `VersusCourt`, `VersusHoop`, `AthleteView`, `VersusBall`, `VersusArt`. View chỉ đọc
  `AthleteState`; art lấy qua `VersusArt` từ `athlete_frames.json` và `versus_art.json`, thiếu file nào thì vẽ hình greybox. Đổi art không đụng lõi.
- **Luồng:** `VersusWiring` (thuộc `BasketballWiring`): Chọn kiểu đấu 61:150 → độ khó 61:292 → cách chơi 62:200 → trận → kết quả 64:161. Đấu NPC không tính Elo.
- **Test:** `match_rules_test`, `match_sim_test`, `basketball_ai_test`, `versus_menus_test`, `versus_test`.

### 4.8 Đã dựng ở G9 (17/11) – trận online, Elo
- **Server:** `ServerMatches` (`scripts/net/server_matches.gd`) giữ một `ServerMatch` cho mỗi sân của mỗi phòng, tick 60 Hz từ `NetServer`.
  `ServerMatch` (`basketball/net/`, không node, không socket) có phòng chờ rồi chạy `MatchSim`; snapshot 20 Hz.
- **Dây:** `NetMatch` là node con "Match" của mỗi `NetRoom`: RPC phòng chờ, `Intent` (kèm 2 cái trước đó, có số thứ tự), snapshot, sự kiện, kết quả.
- **Client:** `MatchClient` dự đoán chuyển động của mình (`MatchSim.step_movement`), vẽ người khác và bóng chậm 6 tick (100 ms), bóng theo server.
- **Bù trễ:** cướp và chặn xét theo vị trí người chơi đã thấy, lùi tối đa 9 tick (150 ms) (`MatchParams.lag_comp_ticks`).
- **Phòng chờ** (Figma 62:58, `VersusLobby`): Đội Đỏ / Đội Xanh lá, Đổi đội, Sẵn sàng, chủ trận Bắt đầu, ô trống do NPC lấp, mời người trong phòng
  (giới hạn 1 lời mời / 5 giây). Mở phòng chờ phải đứng ở sân. Sân đang có trận thì người khác chỉ vào xem được.
- **Rớt mạng:** ghế giữ theo tài khoản; NPC chơi thay; đăng nhập lại và vào phòng trong 30 giây thì nhận lại ghế; quá hạn hoặc bấm Rời trận là rời trận
  (tính thua; 1v1 kết thúc ngay).
- **Giờ trận:** 6 phút (PD-052); bảng điểm hiện đồng hồ; hòa khi hết giờ thì "Bàn thắng vàng".
- **Elo** (`EloRules`, PD-055): K = 32, đầu 1200, 2v2 lấy trung bình đội, người rời trận nhận điểm của bên thua. Trận có NPC không tính Elo nhưng vẫn lưu lịch sử.
  Lưu ở `ratings`, `matches`, `match_players` (schema 4) trong một transaction. Màn kết quả hiện Elo trước/sau và BXH Elo; thẻ Đối kháng ở menu sân hiện Elo.
- **Chat trong trận** là chat phòng (PD-054): ô chat vẫn hiện, gợi ý phím nhường chỗ.
- **Giả lập trễ để chơi thử:** chạy client với `-- --net-lag-ms 200` (bản phát hành bỏ qua).
- **Test:** `elo_test`, `versus_netcode_test` (đường truyền giả lập 100/200 ms, 10 % mất gói), `versus_online_test` (socket thật và trong shell).

---

## 5. Figma (đã vẽ, 15/11)
File: https://www.figma.com/design/x5P1rmDvcDGn8Jp3A7Yxiz · section **"Đối kháng bóng rổ (11–19)"** · flow prototype **"Đối kháng bóng rổ"** (bắt đầu ở màn 11).

| # | Màn | Node | Nội dung |
|---|---|---|---|
| 11 | Chọn trò ở sân | 61:49 | Hai thẻ Ném bóng / Đối kháng |
| 12 | Chọn kiểu đấu | 61:150 | NPC 1v1, NPC 2v2, Bạn bè 1v1, 2v2 Online |
| 13 | Chọn độ khó | 61:292 | Dễ / Vừa / Khó + bảng luật trận |
| 14 | Phòng chờ trận | 62:58 | Đội Đỏ / Đội Xanh lá, ô NPC nét đứt, mời bạn, Sẵn sàng / Bắt đầu |
| 15 | Cách chơi | 62:200 | Tab PC / Android, 8 hành động |
| 16 | HUD PC | 63:75 | Bảng điểm "ĐỎ 7 – 5 XANH · Chạm 11 · Lượt", vòng canh thời điểm, gợi ý vùng ném 2/3 điểm, chữ nổi "CHẶN!", gợi ý phím, ping, Esc |
| 17 | HUD Android | 63:201 | Cần điều khiển ảo; nút Ném (lớn), Chặn, Cướp, Lướt, Chuyền; nút II; vùng an toàn 48 px |
| 18 | Tạm dừng | 64:81 | Tiếp tục, Cách chơi, Cài đặt, Rời trận; "Trận online vẫn đang chạy" |
| 19 | Kết quả + Elo | 64:161 | Thắng/Thua, tỉ số, MVP, thống kê; Elo +18 → 1258; BXH Elo top 5 + dòng của mình; Đấu lại / Rời sân |

**Prototype:** 11 → 12 → 13 (NPC) hoặc 14 (online) → 15 → 16 → Esc → 18 → Tiếp tục / Cách chơi / Rời trận. Bấm bảng điểm ở 16 để mô phỏng hết trận → 19 → Đấu lại (14) / Rời sân (11). Có nút Esc quay lại ở 12, 13, 14.

**Màu đội:** Đỏ = `nhấn/phím E` (#c46c56), Xanh lá = `trạng thái/xong` (#527a49). Không dùng xanh dương.

---

## 6. Roadmap (theo ngày; khớp các bước G trong ONLINE_PLAN.md)
| Giai đoạn | Bước | Nội dung | Ước lượng |
|---|---|---|---|
| P0 | G6 | Mode `MINIGAME`; lõi `BallSim` / `ShotSolver` mới; chế độ Ném bóng (kéo chuột); điểm vào ở 2 sân sau Tòa C; điểm gửi server; test + CI. **G6a xong 16/11** (chơi được trên máy; HUD tối giản kiểu arcade, Luyện tập, tạm dừng riêng, phản hồi cú ném); **G6b xong 16/11** (điểm trên server theo điểm, BXH Tuần này / Mọi lúc, Đang xem, băng đô khi 1 lượt vào 20 quả) | 2 ngày |
| P1–P2 | G8 | Đấu NPC 1v1 và 2v2: Athlete, dẫn bóng, ném canh thời điểm, chặn, cướp, lướt, chuyền, alley-oop, luật 2/3 điểm chạm 11, camera, HUD, AI 3 mức. **Làm 17/11** (mục 4.7); art Athlete và sân vẽ bằng script theo yêu cầu của chủ dự án, cắm qua `AthleteView`/`VersusArt` | 5–6 ngày |
| P3–P4 | G9 | Online: `NetInput`, server chạy `MatchSim`, phòng chờ trận, NPC lấp chỗ, Elo + BXH, người xem | 4–6 ngày |
| P5 | G11 | APK Android (cảm ứng), animation đầy đủ, âm thanh, cân bằng | 2–3 ngày |

**P3–P4 cần** server headless + hệ thống phòng (G1–G3).

### Rủi ro
| Rủi ro | Mức | Giảm thiểu |
|---|---|---|
| Đọc độ cao khi nhảy ở góc 3/4 | Cao | Bóng đổ rõ, phóng đại `z`, greybox trước |
| Khối lượng animation paperdoll | Cao | Ít khung, tay/bóng là sprite riêng |
| Trùng phím J/I/C | Trung bình | Action `bb_*` + mode `MINIGAME` (PD-046) |
| Camera trượt ngang làm khó quan sát 2v2 | Trung bình | Thử zoom ×1; mũi tên chỉ người ngoài khung |
| Độ trễ WebSocket | Trung bình | Server quyết định, dự đoán, bù trễ có giới hạn; test 100–200 ms |
| Chọn nhầm polygon sân | Thấp | Đối chiếu toạ độ với Tòa C, chủ dự án duyệt ID ở G0 |

---

## 7. Còn mở
- Zoom camera khi đấu cả sân (hiện ×1, trượt ngang theo bóng: PD-053).
- Cân bằng: mọi con số nằm trong `match.tres` và `ai_*.tres`; chỉnh sau khi chủ dự án chơi thử (Cổng 2).
- Hằng số Elo (K, giá trị khởi đầu) chốt sau playtest.
- Vạch sân và cột rổ trên bản đồ campus (đợt art sau, cần yêu cầu riêng).

## Nguồn
- CrazyGames – Basketball Stars: https://www.crazygames.com/game/basketball-stars-2019
- Poki – Basketball Stars: https://www.poki.com/en/g/basketball-stars
- Pocket Gamer (bản Miniclip): https://www.pocketgamer.com/basketball-stars/review/
- Gamezebo (bản Miniclip): https://www.gamezebo.com/reviews/basketball-stars-review-shoot-to-thrill/
