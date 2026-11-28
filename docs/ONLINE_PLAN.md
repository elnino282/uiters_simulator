# Uiters Online – Kế hoạch tổng và prompt Claude Code (15/11/2026)

> Đây là tài liệu gốc cho mọi phiên làm việc từ nay. Game **chỉ có chế độ online**; Chương 1 chơi một mình và khái niệm "chương" bị bỏ.
> Đi kèm: [GDD.md](GDD.md) (GDD online), [BASKETBALL.md](BASKETBALL.md) (proposal + audit bóng rổ). Figma: https://www.figma.com/design/x5P1rmDvcDGn8Jp3A7Yxiz

---

## 1. Quyết định ngày 15/11
| # | Quyết định |
|---|---|
| 1 | **Bỏ Chương 1 và chế độ chương.** Game chỉ online. Phần code dùng lại được thì giữ (mục 3), phần riêng của Chương 1 thì gỡ |
| 2 | **Duyệt PD-044** (mode `MINIGAME`), **PD-045** (module `minigames/basketball/`, trận chạy trong scene sân riêng), **PD-046** (action `bb_*` chỉ chạy trong mode `MINIGAME`) |
| 3 | **Sân bóng rổ: 2 sân phía sau Tòa C**, chủ dự án xác nhận qua ảnh chụp bản đồ game ngày 15/11 |

Các quyết định trước đó vẫn giữ: xem GDD online (mục 2) và proposal bóng rổ (mục 0).

**Số PD trong repo (G0, 15/11).** Bản handoff đánh số PD-038…042, nhưng `main` đã có PD-038…043 với nội dung khác (PR #55,
thiết kế bóng rổ cũ, nay ở `docs/archive/basketball_v1/`). Chủ dự án chọn đánh số mới và chuyển các dòng cũ sang
Superseded ([PATTERN_DECISIONS.md](PATTERN_DECISIONS.md), mục "Online direction: 2026-11-15"):

| Số trong handoff | Số trong repo | Nội dung | Trạng thái |
|---|---|---|---|
| PD-038 | **PD-044** | `ModeController` thêm `MINIGAME`; các overlay J/I/C/M bỏ qua phím khi mode khác EXPLORE | Accepted |
| PD-039 | **PD-045** | Module `minigames/basketball/`, lõi RefCounted chạy headless, `BasketballWiring`, trận trong scene sân riêng | Accepted |
| PD-040 | **PD-046** | Action `bb_*` chỉ chạy trong mode `MINIGAME` | Accepted |
| PD-041 | **PD-047** | Mạng: server Godot headless, `WebSocketMultiplayerPeer`, nhiều phòng trong 1 tiến trình | Accepted |
| PD-042 | **PD-048** | Dữ liệu tài khoản: SQLite trên server, chỉ server ghi | Accepted |

Mọi số PD trong tài liệu này, [GDD.md](GDD.md) và [BASKETBALL.md](BASKETBALL.md) đã đổi sang số trong repo.

## 2. Bản đồ tài liệu
| Tài liệu | Vai trò |
|---|---|
| `ONLINE_PLAN.md` (file này; gốc `uiters-online-master-plan.md`) | Lộ trình, quy trình, prompt |
| [GDD.md](GDD.md) (gốc `online-gdd-draft.md`) | Thiết kế game online (quyết định, màn hình, kỹ thuật) |
| [BASKETBALL.md](BASKETBALL.md) (gốc `basketball-versus-proposal.md` + `basketball-versus-audit.md`) | Thiết kế bóng rổ (Ném bóng + Đối kháng) và hiện trạng repo ngày 15/11 |
| `mvp-campus-tour-gdd.md`, `mvp-implementation-plan.md` | **Đã thay thế**, chỉ còn ghi chú lịch sử. Bản trong repo: [archive/MVP_CAMPUS_TOUR.md](archive/MVP_CAMPUS_TOUR.md), [archive/CHAPTER_1.md](archive/CHAPTER_1.md) |
| `ui-style-decisions.md`, `ui-polish-plan.md`, `art-*-plan.md` | Vẫn dùng cho màu, art tòa nhà. Các bước UI gắn với quest hay sổ tay offline thì bỏ qua. Các file này nằm ngoài repo; trong repo xem [art/UI_STYLE.md](art/UI_STYLE.md) |

Trong repo, các tài liệu này được chép vào `docs/` ở bước G0 (bản gốc nằm ở `ref/uiters_online_handoff/design/`).
`ref/` bị gitignore (trừ `ref/README.md`): các đường dẫn `ref/uiters_online_handoff/...` (font, paperdoll, ui_kit,
tools) chỉ có trên máy chủ dự án, không có trong bản clone.

## 3. Code Chương 1: giữ gì, bỏ gì
| Thành phần | Quyết định | Vai trò mới |
|---|---|---|
| `Interactable`, `InteractionDetector`, prompt, hint sensor, `ReadableSign` | Giữ | Tương tác trong thế giới, chạy trên client |
| `DialogueRunner`, dữ liệu thoại, `NPC` | Giữ | NPC và bảng thông tin chạy cục bộ |
| `GateCheckpoint`, `GateBarrier` | Giữ | Luồng cổng: giấy báo lần đầu, thẻ SV từ lần sau |
| `InventorySystem`, `item_*` (giấy báo, thẻ SV, áo UIT) | Giữ, đổi nguồn dữ liệu | Vật phẩm thuộc tài khoản, server lưu |
| `QuestTracker`, `quest_orientation_day` | Giữ hệ thống, **viết lại nội dung** | Nhiệm vụ "Trở thành Uiter" (GDD 2a), nhận đồ trong tòa A |
| `ModeController` | Giữ, thêm `MINIGAME` (PD-044) | |
| `GuidanceWiring`, objective pointer | Giữ | Dẫn đường cho nhiệm vụ đầu |
| `JournalSystem` | Giữ | % khám phá trên HUD và tab Sổ tay |
| Pause menu, toast, theme, các control UI | Giữ | Font Uiters Pixel ở G2f; menu 5 tab ở G10 |
| Chụp ảnh, album (`photo_*`, `album_wiring`) | **Tắt khỏi luồng, giữ code** | [MỞ] Có dùng cho tab Sổ tay không |
| `SaveService`, slot `user://save_slot_1.json`, nút Tiếp tục | **Gỡ khỏi luồng** | Tiến độ lưu trên server. Chỉ còn lưu cài đặt cục bộ |
| `ChapterWiring`, `chapter_complete_screen`, `StuckWiring` ("Về bàn phát thẻ"), bàn phát thẻ ở sân A–E, các bước 3–6 của Chương 1 | **Gỡ** | |
| `title_screen` | Thay | Màn 01 Vào game (đăng nhập) |
| `docs/CHAPTER_1.md`, `MVP_CAMPUS_TOUR.md`, `GAMEPLAY_LOOP_PLAYTEST.md` | Chuyển vào `docs/archive/` (xong ở G0) | |

## 4. Sân bóng rổ phía sau Tòa C
- Có **2 sân**, đặt hai điểm vào `loc_basketball_court_1` và `loc_basketball_court_2`, mỗi điểm là một `Interactable` trong `main.tscn` (không đặt vào scene campus được sinh tự động).
- Mỗi sân có 2 chế độ (đề xuất mặc định):
  - **Ném bóng:** mỗi rổ 1 người, chạy trên máy, gửi điểm lên server.
  - **Đối kháng:** chiếm cả sân. Online thì mỗi sân chỉ 1 trận một lúc trong mỗi phòng.
- Ghi vào [`docs/CAMPUS_REFERENCE.md`](CAMPUS_REFERENCE.md) (xong ở G0): "2 sân bóng rổ sau Tòa C, chủ dự án xác nhận 15/11/2026", kèm ID polygon sân trong ground v02. Phải tìm đúng 2 polygon này, không đoán.
- Không vẽ lại art sân trên bản đồ. Vạch sân và cột rổ trên map để ở đợt art sau, cần yêu cầu riêng. Trận đấu chạy trong scene sân riêng (PD-045).
  Đã làm theo yêu cầu riêng ngày 18/11/2026: vạch sân, cột rổ và sân bóng đá cạnh 2 sân rổ, đều là overlay chỉ để hiển thị (xem [`CAMPUS_REFERENCE.md`](CAMPUS_REFERENCE.md)).

## 5. Lộ trình (làm cùng agent, tính theo ngày)
| Bước | Nội dung | Ngày | Phụ thuộc | Figma |
|---|---|---|---|---|
| **G0** | Đưa tài liệu vào repo, archive Chương 1, ghi PD-036 Superseded, PD-044…046 Accepted, PD-047…048 Proposed | 0,5 | Merge VS7 trước | – |
| **G0b** | Gỡ code Chương 1 theo mục 3, giữ test xanh | 0,5–1 | G0 | – |
| **G1** | Thử mạng: server headless + client, `WebSocketMultiplayerPeer`, 2 cửa sổ thấy nhau đi lại, chạy qua Cloudflare Tunnel (`wss`) | 1–2 | PD-047 Accepted | – |
| **G2** | Shell `game.tscn` (PD-018), phòng + mã 6 ký tự, sĩ số 20, tên trên đầu, chat + bong bóng. Chia 3 PR: G2a shell, G2b phòng, G2c tên + chat | 2 | G1 | 03, 04 |
| **G2f** | **Đồng bộ font:** Uiters Pixel thay VT323 cho toàn game (theme chung, cỡ 16/32, layout và test đo chữ, UI_STYLE). Làm sau G2b, trước G2c (chủ dự án, 16/11) | 1 | G2b | 10:32 (Kiểu chữ) |
| **G3** | Đăng nhập Google `@gm.uit.edu.vn` (Web), server kiểm token, SQLite `players`; dev-login chỉ để test cục bộ | 1–2 | G2, PD-048, OAuth Client ID | 01 |
| **G4** | Tạo nhân vật paperdoll (mức 2), dây đeo thẻ, Tủ đồ, đồng bộ ngoại hình | 2–3 | G3 | 02 + màn Tủ đồ (vẽ thêm) |
| **G5** | Nhiệm vụ "Trở thành Uiter": cổng, nội thất tòa A (greybox), thẻ + dây, áo, mũ; tiến độ lưu server. Chia 2 PR (chủ dự án, 16/11): **G5a** nhiệm vụ, nội thất, tiến độ trên server, dây và áo hiện ngay (PD-049); **G5b** Tủ đồ (dựng Figma trước, chủ dự án duyệt) và art mũ tân SV bằng `make_paperdoll.py` | 2 | G4 | G5b: 85:110 (11 · Thẻ SV & Tủ đồ; cũ, thay bằng 25 + 26 ở G12) |
| **G6** | Khung minigame + **Ném bóng** (bóng rổ P0) ở 2 sân sau Tòa C, kỷ lục lên server. Chia 2 PR (chủ dự án, 16/11): **G6a** mode, lõi, Ném bóng chơi được trên máy; **G6b** điểm trên server, BXH, mở khóa băng đô khi 1 lượt vào 20 quả (art bằng script). Màn chơi G6a đã tối giản (không còn bảng Kỷ lục), nên "Top tuần" và "Đang xem" của G6b đặt ở màn kết quả hoặc màn chọn trò; chỉ gửi điểm lượt Arcade, không gửi Luyện tập. **G6a xong (PR #68); G6b xong 16/11** (BXH và kỷ lục xếp theo điểm, theo chủ dự án) | 2 | G2 (có thể làm lõi song song từ G1) | 07, 08, 11 |
| **G7** | Piano 7 phím + tool MIDI → beatmap + hiệu chỉnh độ trễ | 2–3 | G6 | 05, 06 |
| **G8** | Đối kháng offline (P1–P2): Athlete, luật, AI 3 mức, 2v2, HUD | 5–6 | G6 | 12, 13, 15, 16, 18, 19 |
| **G9** | Đối kháng online (P3–P4), Elo, BXH SQLite cho mọi minigame, người xem | 4–6 | G8, G3 | 14, 19 |
| **G10** | UI hoàn chỉnh: menu 5 tab, bản đồ M, cài đặt, các màn còn thiếu (font đã đồng bộ ở G2f) | 2–3 | – | 09, 10 + vẽ thêm |
| **G11** | Deploy VPS (Docker + Caddy), bản Web, APK Android, playtest 20 người | 2–3 | Tất cả | 17 |
| **G12-0** | Tài liệu G12: [PROGRESSION.md](PROGRESSION.md), PD-075…077 (Accepted 28/11), GDD 2f | 0,5 | G11 | – |
| **G12a** | Lõi ĐRL: `DrlRules`, schema 5 (`drl_events`), `ServerDrl`, nối mọi nguồn, trần ngày, +20% bạn, toast "+N ĐRL" | 2 | G12-0 | – |
| **G12b** | Năm học + mốc thưởng: bảng mốc dữ liệu, trao vật phẩm/danh hiệu, hộp nhận vật phẩm, huy hiệu năm, tốt nghiệp | 1,5 | G12a | 25 (dải Hồ sơ), 28, 29 |
| **G12c** | Thẻ SV giống thẻ thật (MSSV từ email, Khoá), `StudentCard` dùng chung, tab con Thẻ SV, điểm danh tuần, thẻ thu nhỏ | 2 | G12b | 25 (195:4218), 27 |
| **G12d** | Tủ đồ mới: slot Mũ/Balo/Cầm tay/Thẻ/Danh hiệu, lưới + trạng thái, áo cả bộ | 2–3 | G12b, Art | 26 (195:4306) |
| **G12e** | Sự kiện theo mùa bằng dữ liệu + Giáng sinh (trang trí, thử thách, mũ Noel, ×1,5 ĐRL) | 1–1,5 | G12a | – |
| **G12 Art** | Balo UIT, mũ bảo hiểm, áo theo mốc, mũ, đồ cầm tay, thẻ thực tập, huy hiệu, icon Tủ đồ, cây thông (vẽ bằng code, review) | 2–3 | – | – |

**Tổng khoảng 26–35 ngày.** Rủi ro lớn nhất nằm ở G1 (mạng), nên làm sớm nhất. Lõi Ném bóng (G6) không phụ thuộc mạng, có thể làm song song ở một nhánh khác nếu muốn.

## 6. Cách làm với Claude Code + Figma

### 6.1 Cài một lần
1. Merge PR VS7 (`feat/chapter1-vs7`) vào `main`, để G0 bắt đầu từ `main` sạch.
2. Nối Figma vào Claude Code: chạy `claude mcp add --transport http figma https://mcp.figma.com/mcp`, mở Claude Code, gõ `/mcp` rồi đăng nhập Figma. Kiểm tra bằng cách hỏi "liệt kê frame trong file x5P1rmDvcDGn8Jp3A7Yxiz".
3. Kiểm tra Claude Code tìm được Godot 4.7.2 (`godot --version`).
4. Cài font `ref/uiters_online_handoff/fonts/UitersPixel-*.ttf` lên máy, để Figma hiển thị đúng font.

### 6.2 Vòng lặp mỗi bước
1. `git switch main && git pull && git switch -c feat/<bước>`
2. Mở phiên mới (`/clear`), dán **Mở đầu chung** + prompt của bước.
3. Đọc plan Claude đưa ra, sửa nếu cần, rồi mới cho code.
4. Tự kiểm: F5 trong Godot theo checklist ở cuối prompt, đọc `git diff`.
5. Bảo Claude commit, push và mở PR. CI xanh thì merge.

### 6.3 Quy tắc dựng UI từ Figma (đã ghi sẵn trong prompt)
- Đọc frame bằng `get_design_context` và `get_screenshot` theo node ID ở bảng 6.4.
- Frame Figma 1280×720 tương ứng viewport game 640×360, nên **mọi số đo chia đôi**. Chữ 32 px trong Figma là 16 px trong game.
- Khung gỗ dùng `NinePatchRect` với `ui_kit_wood_v1.png` (có file `.json` ghi margin), **không** dùng ảnh chụp Figma làm texture.
- Font Uiters Pixel bản BMFont (`.fnt`), cỡ 16 hoặc bội số, filter nearest.
- Màu lấy từ biến Figma "UI gỗ", đưa vào theme. **Không** thêm màu xanh dương.
- Chữ tiếng Việt chép nguyên văn từ Figma.
- Màn chưa có trong Figma: vẽ Figma trước bằng prompt F, rồi mới code.

### 6.4 Node ID trong Figma
| Node | Màn |
|---|---|
| 2:15 | Thành phần (Nút/Chính 2:16, Nút/Phụ 2:18, Phím 2:20) |
| 10:32 | Kiểu chữ |
| 56:42 | 01 Vào game |
| 56:85 | 02 Tạo nhân vật |
| 15:548 | 03 Chọn phòng |
| 57:76 | 04 Trong trường (HUD) |
| 16:29 | 05 Minigame piano |
| 59:49 | 06 Kết quả piano |
| 97:118 | 20 Chọn bài piano (vẽ 2026-11-17 theo prompt F; G7) |
| 98:123 | 21 Hiệu chỉnh độ trễ (vẽ 2026-11-17; G7) |
| 99:127 | 22 Tạm dừng piano (vẽ 2026-11-17; G7) |
| 100:140 | 23 Bạn bè (vẽ 2026-11-17; G10) |
| 101:150 | 24 Sổ tay (vẽ 2026-11-17; G10) |
| 17:38 | 07 Minigame bóng rổ (Ném bóng) |
| 59:146 | 08 Kết quả bóng rổ |
| 60:54 | 09 Bản đồ (M) |
| 60:168 | 10 Cài đặt |
| 61:49 | 11 Chọn trò ở sân |
| 61:150 | 12 Chọn kiểu đấu |
| 61:292 | 13 Đấu NPC: chọn độ khó |
| 62:58 | 14 Phòng chờ trận |
| 62:200 | 15 Hướng dẫn điều khiển |
| 63:75 | 16 HUD thi đấu PC |
| 63:201 | 17 HUD thi đấu Android |
| 64:81 | 18 Tạm dừng |
| 64:161 | 19 Kết quả trận + Elo |
| 109:151 | Section Đối kháng bóng rổ v2 (G8R, 2026-11-17) |
| 109:152 | 12 Chọn kiểu đấu v2 (G8R, 2026-11-17) |
| 109:287 | 13 Đấu NPC: chọn độ khó v2 (G8R, 2026-11-17) |
| 109:386 | 14 Phòng chờ trận v2 (G8R, 2026-11-17) |
| 109:522 | 15 Hướng dẫn điều khiển v2 (G8R, 2026-11-17) |
| 109:642 | 19 Kết quả trận + Elo v2 (G8R, 2026-11-17) |
| 112:173 | 16 HUD thi đấu PC v2 (G8R, 2026-11-17) |
| 112:294 | 17 HUD thi đấu Android v2 (G8R, 2026-11-17) |
| 141:138 | Section Lớp học (phác thảo 2026-11-22, chưa duyệt): màn 25–36, node từng màn ở [CLASSROOM.md](CLASSROOM.md) mục 13 |
| 85:110 | 11 · Thẻ SV & Tủ đồ (G5b) – **cũ**, thay bằng 195:4218 và 195:4306 |
| 195:4218 | 25 Thẻ SV (G12c; số 25 của nhóm G12, khác số màn Lớp học) |
| 195:4306 | 26 Tủ đồ (G12d) |
| 208:4223 | 27 Thẻ thu nhỏ (vẽ 2026-11-28 theo prompt F; G12c; chủ dự án thấy ổn 28/11) |
| 207:4220 | 28 Nhận vật phẩm · Lên năm (vẽ 2026-11-28; G12b; chủ dự án thấy ổn 28/11) |
| 209:4224 | 29 Tốt nghiệp (vẽ 2026-11-28; G12b; chủ dự án thấy ổn 28/11) |

---

## 7. Prompt

### Mở đầu chung (dán ở đầu mọi prompt)
```
Đọc AGENTS.md, docs/PROJECT_STATUS.md, docs/ONLINE_PLAN.md, docs/GDD.md và mọi file sẽ sửa.
Làm đúng một bước, trên nhánh hiện tại. Nêu plan (file đụng tới, tiêu chí xong, rủi ro), chờ tôi duyệt rồi mới code.
Xong thì chạy check theo AGENTS.md, báo kết quả thật, nêu rõ check nào chưa chạy. Không push main.
```
Khi bước có UI, thêm:
```
UI theo Figma (MCP figma), file x5P1rmDvcDGn8Jp3A7Yxiz, node <ID>: get_design_context + get_screenshot.
Frame 1280×720 = ×2 viewport 640×360, chia đôi mọi số đo. Khung gỗ = NinePatchRect ui_kit_wood_v1,
font Uiters Pixel BMFont 16px, màu từ biến "UI gỗ" vào theme, chữ tiếng Việt chép nguyên văn.
Không dùng ảnh chụp Figma làm texture. Thêm màn vào ui_gallery.
```

### G0 – Đưa tài liệu online vào repo (chỉ sửa docs)
> Đã làm 15/11/2026. Prompt giữ nguyên văn; số PD trong repo là PD-044…048 (xem mục 1).
```
Dùng skill godot-architecture. Chỉ sửa docs, không đụng code.
Nguồn: ref/uiters_online_handoff/design/ (master plan, GDD online, proposal + audit bóng rổ).
1. Chép: uiters-online-master-plan.md → docs/ONLINE_PLAN.md; online-gdd-draft.md → docs/GDD.md
   (bản GDD cũ chuyển vào docs/archive/); proposal + audit → docs/BASKETBALL.md (gộp, giữ mục lục).
2. Chuyển CHAPTER_1.md, MVP_CAMPUS_TOUR.md, GAMEPLAY_LOOP_PLAYTEST.md vào docs/archive/, thêm dòng
   "Đã thay thế 15/11/2026 – xem ONLINE_PLAN.md" ở đầu mỗi file; sửa mọi link.
3. PATTERN_DECISIONS.md: PD-036 → Superseded (15/11, chủ dự án bỏ Chương 1);
   thêm PD-038, PD-039, PD-040 trạng thái Accepted (nội dung ở BASKETBALL.md mục audit);
   thêm Proposed: PD-041 mạng (server Godot headless, WebSocketMultiplayerPeer, nhiều phòng trong
   1 tiến trình, lọc bằng visibility của MultiplayerSynchronizer, server quyết định);
   PD-042 dữ liệu tài khoản (SQLite trên server, chỉ server ghi, client không giữ save tiến độ).
4. PROJECT_STATUS.md: viết lại ngắn – hướng online, Chương 1 sắp gỡ (G0b), bước tiếp theo G1.
5. CAMPUS_REFERENCE.md: "2 sân bóng rổ sau Tòa C – chủ dự án xác nhận 15/11/2026". Tìm 2 polygon sân
   tương ứng trong game/data/campus/ground_v02_surfaces.json (đối chiếu toạ độ với Tòa C), ghi ID;
   nếu không chắc thì liệt kê ứng viên kèm toạ độ để tôi chọn.
6. README.md, ARCHITECTURE.md: sửa chỗ nói về Chương 1 / chơi một mình.
Chạy python tools/validate_repo.py. Báo danh sách file đổi.
```

### G0b – Gỡ code Chương 1
```
Dùng skill godot-architecture rồi gameplay-feature. Theo docs/ONLINE_PLAN.md mục 3:
- Gỡ: ChapterWiring, chapter_complete_screen, StuckWiring + mục "Về bàn phát thẻ", bàn phát thẻ
  ở sân A–E, các bước 3–6 của quest_orientation_day, luồng SaveService/slot/Tiếp tục.
- Tắt khỏi luồng nhưng giữ file: chụp ảnh, album.
- Giữ nguyên: Interactable, DialogueRunner, NPC, GateCheckpoint, InventorySystem, QuestTracker,
  ModeController, GuidanceWiring, JournalSystem, pause menu, theme.
- quest_orientation_day còn lại: cổng (giấy báo) là bước duy nhất, chờ G5 viết lại.
- Cập nhật hoặc xóa test tương ứng, sửa .github/workflows/validate.yml, GameplayRoot vẫn ≤150 dòng.
Kiểm tra tay: F5 → màn tiêu đề → Bắt đầu → qua cổng bằng giấy báo → đi lại tự do, Esc mở pause.
```

### G1 – Thử kỹ thuật mạng
```
Dùng skill godot-architecture. Chỉ làm khi PD-047 đã Accepted.
Mục tiêu: 2 client thấy nhau đi lại trên campus qua server headless.
- Server: scenes/net/server_main.tscn, chạy `godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080`.
  WebSocketMultiplayerPeer, server quyết định vị trí hợp lệ (giới hạn tốc độ).
- Client: NetClient (không autoload), địa chỉ server lấy từ cấu hình (dev: ws://127.0.0.1:9080).
  MultiplayerSpawner cho người chơi khác (sprite placeholder hiện có), đồng bộ vị trí 20 Hz, nội suy ~100 ms.
- Player cục bộ giữ nguyên Player.gd; người khác là node RemotePlayer riêng.
- Test GDScript: server + 2 client trong 1 tiến trình (MultiplayerAPI riêng theo nhánh scene), kiểm tra spawn,
  đồng bộ vị trí, ngắt kết nối. Thêm vào CI.
- Viết docs/NETWORK_DEV.md: chạy server, chạy 2 client, chạy qua `cloudflared tunnel --url http://localhost:9080`
  để có wss cho bản Web.
Kiểm tra tay: chạy server, mở 2 cửa sổ game, đi lại thấy nhau; export Web, mở qua tunnel, vẫn thấy nhau.
```

### G2 – Shell, phòng, chat
```
Dùng skill godot-architecture rồi gameplay-feature.
1. Làm PD-018: scenes/main/game.tscn là main scene, giữ GameplayRoot, HUD và LevelHost; campus là level.
2. Phòng: phòng chung "UIT" + phòng riêng mã 6 ký tự, tối đa 20 người, lọc đồng bộ theo phòng.
3. Tên trên đầu, chat gõ tay (T mở ô chat, Enter gửi), bong bóng trên đầu, khung chat dưới trái;
   server giới hạn độ dài 120 ký tự, 1 tin/giây, lọc từ cơ bản.
UI theo Figma node 15:548 (Chọn phòng) và 57:76 (HUD). Ô emote để trống, chưa có danh sách bạn bè.
Test: tạo phòng, vào bằng mã, sai mã, phòng đầy, chat qua lại, tin quá dài bị chặn.
Kiểm tra tay: 2 cửa sổ, cửa sổ 1 tạo phòng riêng, cửa sổ 2 nhập mã, chat thấy nhau.
```

### G2f – Đồng bộ font Uiters Pixel (làm sau G2b, trước G2c)
```
Dùng skill pixel-art-integration rồi godot-testing. Font đã có trong repo: game/assets/ui/font/uiters_pixel_*.fnt
(manifest ui_font_uiters_pixel, đăng ký ở G2b). Hiện có hai font: VT323 (ui_theme.tres, cỡ 25/50) cho các màn cũ,
Uiters Pixel (ui_theme_online.tres, cỡ 16/32) cho màn Chọn phòng và khung phòng.
- ui_theme.tres: font mặc định là Uiters Pixel Regular, Bold cho tiêu đề và nút; chỉ cỡ 16 hoặc bội số
  (16 thân bài, 32 tiêu đề lớn); khoảng cách dòng theo GDD mục 6a. Gộp ui_theme_online.tres vào theme chung
  nếu được, để chỉ còn một nguồn màu "UI gỗ".
- Sửa layout đang tính theo VT323 (đơn cách 10 px/ký tự, cỡ 25/50, dòng 32 px): hộp thoại, quest HUD, prompt [E],
  toast, menu tạm dừng, màn tiêu đề, bản đồ (CampusPixelMap đang dùng font dự phòng của engine), nhãn trong thế giới.
- Ký tự ▸ ▼ ✓: kiểm Uiters Pixel có hay không; nếu không thì giữ cách vẽ hiện tại.
- Cập nhật test đo chữ và kích thước (ui_theme_test, ui_screens_test, hud_widgets_test, dialogue_box_test,
  quest_tracker_test, bag_screen_test, photo_view_test, room_screen_test) theo số đo mới; chữ tiếng Việt không tràn.
- VT323 ra khỏi luồng (giữ file, OFL và manifest, ghi trạng thái); UI_STYLE.md cập nhật thang chữ.
- Chụp lại ui_gallery, đối chiếu khung "Kiểu chữ" (Figma 10:32).
Kiểm tra tay: màn tiêu đề, hội thoại ở cổng, quest HUD, toast, menu tạm dừng, bản đồ, màn Chọn phòng: cùng một font.
```

### G3 – Đăng nhập Google UIT
```
Dùng skill gameplay-feature. Chỉ làm khi PD-048 Accepted. Tôi cung cấp OAuth Client ID (Web) khi bạn hỏi;
không ghi Client Secret vào repo hay bản Web.
- Web: nút Google Identity Services trong HTML shell export, ID token đưa vào Godot bằng JavaScriptBridge,
  gửi lên server. Server kiểm chữ ký token, aud = Client ID, hd = gm.uit.edu.vn, rồi tạo hoặc tải
  bản ghi players(id, google_sub, name, major, avatar_json, created_at) trong SQLite (godot-sqlite).
- Dev: server chạy với cờ --dev-login thì nhận tên tùy ý; cờ này không bao giờ bật trong bản phát hành.
- Màn 01 theo Figma node 56:42; nút khách ẩn.
Test: token sai domain bị từ chối, token hết hạn, dev-login tắt thì không vào được.
```

### G4 – Tạo nhân vật, dây thẻ, Tủ đồ
```
Dùng skill pixel-art-integration rồi gameplay-feature.
Art nháp v1 ở ref/uiters_online_handoff/paperdoll_v1/ (16×32, sheet 7 cột × 4 hàng, sinh bằng make_paperdoll.py).
Đăng ký manifest trong docs/art/manifests/ với trạng thái review trước khi dùng.
- Paperdoll nhiều lớp: thân → quần → áo → dây đeo thẻ → tóc → phụ kiện; đổi màu bằng shader palette swap.
- Màn tạo nhân vật theo Figma node 56:85: tóc, màu tóc, màu da, áo (không có polo UIT), quần, tên, ngành.
- Ngoại hình lưu avatar_json trên server, người khác thấy đúng ngoại hình.
- Tủ đồ: mặc hoặc cởi áo UIT (chỉ khi đã có). Figma chưa có màn này: dừng lại, báo tôi chạy prompt F trước.
Không sinh art mới trừ khi tôi yêu cầu.
```

### G5 – Nhiệm vụ "Trở thành Uiter"
```
Dùng skill gameplay-feature rồi npc-development. Theo docs/GDD.md mục 2a.
- Viết lại quest_orientation_day thành: trình giấy báo ở cổng → vào tòa A nhận thẻ SV + dây đeo
  (dây hiện ngay trên sprite) → nhận áo polo UIT → mở khóa mũ tân sinh viên → tự do.
- Nội thất tòa A là level riêng dưới LevelHost: sảnh + quầy nhận đồ, greybox; cửa vào/ra.
- Dùng lại NPC An/Huy làm cán bộ ở quầy (đổi thoại), GateCheckpoint, InventorySystem, GuidanceWiring.
- Tiến độ và vật phẩm lưu trên server theo tài khoản; vào lại game thì đúng bước, đúng đồ.
Test: đi hết chuỗi, thoát giữa chừng rồi vào lại, người khác thấy dây thẻ.
```

### G6 – Khung minigame + Ném bóng (bóng rổ P0)
```
Dùng skill godot-architecture rồi gameplay-feature. Theo docs/BASKETBALL.md; PD-044/045/046 đã Accepted.
1. ModeController thêm MINIGAME; các màn J/I/C/M bỏ qua phím khi mode khác EXPLORE.
2. Khung minigame dùng chung: vào (Interactable) → màn chọn → chơi → kết quả → ra; gửi điểm lên server
   (bảng scores, cột game). Server kiểm điểm hợp lệ cơ bản.
3. Lõi game/scripts/minigames/basketball/core: BallSim (x, y + độ cao z, bước cố định 60 Hz, vành, bảng,
   xác định vào rổ), ShotSolver. RefCounted, chạy headless, có test.
4. Ném bóng: kéo chuột ngược hướng ném, vòng lực, quỹ đạo dự đoán nửa đầu, 60 giây, thưởng liên tiếp.
   Greybox trước, UI theo Figma node 61:49 (chọn trò), 17:38 (chơi), 59:146 (kết quả).
5. Điểm vào: loc_basketball_court_1/2 ở 2 sân sau Tòa C (ID polygon trong CAMPUS_REFERENCE.md), đặt trong main.tscn.
   Nút Đối kháng ở màn 11 hiện nhưng khóa "Sắp có".
Test: BallSim vào rổ/bật vành/trượt, ShotSolver, mode MINIGAME khóa phím J/I, gửi điểm.
Kiểm tra tay: tới sân sau Tòa C, E, Ném bóng, chơi hết 60 giây, thấy kết quả và kỷ lục.
```

### G7 – Piano
```
Dùng skill gameplay-feature. Theo docs/GDD.md mục 4. Đàn đặt trong sảnh tầng trệt tòa A, bên phải, trước phòng A116–A118
(chủ dự án đổi ngày 2026-11-17; trước đó ghi "trước sảnh tòa A").
- tools/midi_to_beatmap.py (mido): MIDI → JSON 7 làn, 3 độ khó; ghi giấy phép từng bài.
- Godot phát sample piano theo chart; tính nhịp theo thời gian phát, không theo delta; màn hiệu chỉnh độ trễ.
- Phím A S D F J K L (action pn_* chỉ chạy trong mode MINIGAME). Người đứng gần nghe và thấy người đang đàn.
UI theo Figma node 16:29 (chơi) và 59:49 (kết quả). Màn chọn bài và hiệu chỉnh chưa có trong Figma → prompt F trước.
Test: parse beatmap, chấm Perfect/Good/Miss, combo, điểm gửi server.
```

### G8 – Đối kháng offline (P1–P2)
```
Dùng skill gameplay-feature. Theo docs/BASKETBALL.md mục 3–4. Greybox trước, chưa đụng art.
- core: MatchRules (cả sân 2 rổ, chạm 11, 2/3 điểm, đổi quyền sau khi ghi điểm), AthleteState, MatchSim 60 Hz
  nhận Intent; input: LocalInput, AIInput; ai: BasketballAI 3 mức, tham số trong .tres.
- Hành động: di chuyển, dẫn bóng, ném giữ/thả với vòng canh thời điểm, giả ném, úp rổ, cướp, chặn, lướt, chuyền.
- Camera trượt ngang theo bóng, khóa trục dọc; bóng đổ luôn hiện.
- 1v1 và 2v2 với NPC. Đấu NPC không đổi Elo.
UI theo Figma: 61:150 (kiểu đấu), 61:292 (độ khó), 62:200 (cách chơi), 63:75 (HUD), 64:81 (tạm dừng), 64:161 (kết quả).
Test: luật tính điểm, chạm 11, chặn/cướp trong cửa sổ thời gian, AI không đứng im, MatchSim tất định với cùng input.
```

### G9 – Đối kháng online + Elo + BXH
```
Dùng skill godot-architecture rồi gameplay-feature.
- Trận online: server chạy MatchSim, client gửi Intent có số thứ tự; dự đoán chuyển động của mình,
  nội suy người khác 100 ms; bóng theo server; bù trễ chặn/cướp ≤150 ms.
- Phòng chờ trận theo Figma node 62:58: mời người cùng phòng, chia đội, NPC lấp chỗ, Sẵn sàng/Bắt đầu.
- Mất kết nối: NPC thay chỗ, vào lại trong 30 giây thì nhận lại.
- Elo: K = 32, khởi đầu 1200, 2v2 dùng trung bình đội, rời trận tính thua. BXH từng minigame chỉ hiện
  ở minigame (màn kết quả node 64:161 và bảng trong thế giới cạnh sân).
Test: giả lập trễ 100–200 ms, mất gói, rời trận, tính Elo.
```

### G10 – Hoàn thiện UI
```
Dùng skill gameplay-feature. Font Uiters Pixel đã đồng bộ ở G2f.
- Menu Esc 5 tab: Thẻ SV & Tủ đồ · Bản đồ (Figma 60:54) · Bạn bè · Sổ tay · Cài đặt (Figma 60:168). M mở thẳng Bản đồ.
- HUD trên phải: giờ thật VN, buổi, % khám phá.
Màn nào chưa có Figma thì dừng và báo tôi.
```

### G11 – Phát hành
```
Dùng skill godot-testing.
- Dockerfile cho server headless + volume SQLite + sao lưu hằng ngày; Caddy cấp TLS cho wss.
- Export Web (HTML shell có Google Sign-In) và APK Android (HUD cảm ứng theo Figma node 63:201).
- docs/PLAYTEST_ONLINE.md: checklist 20 người (vào phòng, chat, nhiệm vụ đầu, 2 minigame, đối kháng online).
Báo rõ những gì chưa chạy được.
```

### G12 – ĐRL, Năm học, Thẻ SV, Tủ đồ, Sự kiện mùa
Prompt từng bước G12-0, G12a…G12e và màn F cần vẽ nằm ở [PROGRESSION.md](PROGRESSION.md) mục 5 (không chép lại để khỏi lệch).
Bước có UI thêm khối "UI theo Figma" ở 6.3; ngoại lệ màu: thẻ SV dùng UIT brand ramp của STYLE_GUIDE.

### F – Vẽ màn còn thiếu trên Figma (dùng trước bước có UI mới)
```
Dùng Figma MCP, file x5P1rmDvcDGn8Jp3A7Yxiz. Đọc trước 2 màn mẫu 61:49 và 64:161 để lấy phong cách.
Vẽ màn "<tên màn>" 1280×720, đặt cạnh các màn cùng nhóm.
Chỉ dùng: component Nút/Chính 2:16, Nút/Phụ 2:18, Phím 2:20; biến màu "UI gỗ"; text style có sẵn;
khung gỗ nhiều lớp giống các màn 11–19. Không thêm màu xanh dương.
Nội dung: <liệt kê vùng, dữ liệu mẫu>. Chụp screenshot kiểm tra chữ không tràn, rồi trả node ID.
```
Màn cần vẽ: Bạn bè, Sổ tay, chọn bài piano, hiệu chỉnh độ trễ, tạm dừng piano, hộp thoại nhận vật phẩm.

### Prompt dùng khi kẹt
```
Dừng code. Tóm tắt: đang làm bước nào, đã xong gì, lỗi gì (log thật), đã thử gì.
Đưa 2 hướng xử lý kèm đánh đổi, chờ tôi chọn.
```
