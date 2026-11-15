> Đã thay thế 15/11/2026 – xem [BASKETBALL.md](../../BASKETBALL.md)

# Kiến trúc Godot đề xuất: minigame Đối kháng bóng rổ

Trạng thái: **đã duyệt** (owner, 2026-11-15). Các quyết định cấu trúc PD-038, PD-039, PD-040, PD-042 là `Accepted`, PD-041 chấp nhận phạm vi trong
[PATTERN_DECISIONS.md](../../PATTERN_DECISIONS.md); chưa triển khai tới khi owner chấp nhận. Stack giữ nguyên:
Godot 4.7.2, GDScript có kiểu, Compatibility renderer, viewport 640×360, lưới 16 px, lọc nearest.

## 1. Mục tiêu và phạm vi

- Minigame **nguyên bản** chơi ở sân bóng rổ trong campus: nhân vật là sinh viên UIT, art pixel của dự án, tên kỹ năng
  riêng. Cơ chế theo [MECHANICS_SPEC.md](MECHANICS_SPEC.md); thông số khởi điểm theo [PARAMETERS.md](PARAMETERS.md).
- Giai đoạn đầu **offline**: 1v1 và 2v2 với NPC, 2 người cùng bàn phím, 3 độ khó, luyện tập. Giải đấu là tuỳ chọn sau.
- **Chừa chỗ cho online** (phòng chờ, Elo, Android trong Figma) bằng cách tách mô phỏng khỏi input và khỏi hiển thị,
  nhưng **không** viết mã mạng, không backend, không cảm ứng ở giai đoạn này (AGENTS.md cấm phụ thuộc mạng khi chưa
  được phép; GDD hiện là single-player, desktop web).

## 2. Nguyên tắc áp dụng

| Nguyên tắc (AGENTS.md) | Cách áp dụng |
|---|---|
| Tách render, mô phỏng, dữ liệu, UI | `BasketballMatchSim` là `RefCounted`, không có node. View chỉ đọc trạng thái. |
| Mô phỏng không sống trong node hình ảnh | Vị trí, vận tốc, điểm, đồng hồ nằm trong sim; sprite chỉ vẽ lại. |
| Typed signals, nối ở scene hoặc composition root | `BasketballWiring` (tách khỏi `GameplayRoot`, như `save_wiring.gd`) nối minigame với `ModeController`, `GameState`, HUD. |
| Inject dependency | `configure(rules, physics, roster, ai_profiles, rng_seed)`; không `get_node("/root/...")`. |
| Không autoload mới | Không có. Minigame là scene con của HUD trong `main.tscn` (shell PD-018 chưa có). |
| Dữ liệu là `Resource` có ID | `bb_rules_default.tres`, `bb_ai_easy.tres`, `npc_*` cho cầu thủ. |
| InputMap cho phím gameplay | Thêm action `bb_*` (§6). |
| Pattern chỉ khi có vấn đề thật | Strategy cho nguồn input (người / AI / mạng sau này), enum State cho cầu thủ, bóng, trận (như PD-006). Không dùng GoF State object. |

## 3. Vì sao tự viết vật lý thay vì `CharacterBody2D`/`RigidBody2D`

- Cần **tất định** (seed RNG + bước cố định) để test headless lặp lại được và để sau này đồng bộ mạng bằng input.
- Hình học rất ít: sàn, 2 tường, 2 bảng, 6 điểm vành, cảm biến, hộp cầu thủ, vòng tròn bóng. Va chạm vòng–điểm,
  vòng–hộp, vòng–đoạn thẳng đủ dùng.
- Game tham chiếu đã "đặt cứng" phần lớn vận tốc (chạy, nhảy, nảy sàn, cướp), chỉ va vành là vật lý thật.
- `PhysicsServer2D` không đảm bảo tất định qua máy và khó chạy trong `RefCounted`.

Đánh đổi: phải tự viết va chạm bóng–vành và tự kiểm. Lưới chỉ là hình trang trí (`Line2D` có lò xo đơn giản trong view),
không ảnh hưởng bóng.

## 4. Sơ đồ thành phần

```mermaid
flowchart LR
    subgraph Campus["main.tscn (campus)"]
        Court["World/BasketballCourt<br/>Interactable court_basketball"]
        GR["Gameplay (GameplayRoot)"]
        BW["BasketballWiring"]
        MC["ModeController<br/>+ MINIGAME"]
        GS["GameState<br/>+ minigame_stats"]
    end
    subgraph Minigame["HUD/BasketballMinigame (CanvasLayer)"]
        Flow["BasketballFlow<br/>menu → trận → kết quả"]
        Sim["BasketballMatchSim<br/>(RefCounted)"]
        Inputs["Input sources<br/>Keyboard / AI / (Net)"]
        View["BasketballCourtView<br/>(Node2D)"]
        HUD["BasketballHud<br/>(Control)"]
    end
    Court -- "interacted" --> BW
    BW -- "request(MINIGAME)" --> MC
    BW -- "open(context)" --> Flow
    Flow -- "configure / tick" --> Sim
    Inputs -- "BasketballCommand" --> Sim
    Sim -- "signals" --> View
    Sim -- "signals" --> HUD
    Flow -- "finished(result)" --> BW
    BW -- "record_match" --> GS
    BW -- "release(MINIGAME)" --> MC
```

## 5. Scene, node, script

Đường dẫn theo quy ước `game/{scenes,scripts,data}/<domain>/`, domain = `minigames/basketball`.

### 5.1 Scene

| Scene | Gốc | Con chính | Vai trò |
|---|---|---|---|
| `scenes/minigames/basketball/basketball_minigame.tscn` | `CanvasLayer` (`BasketballMinigame`, process_mode ALWAYS cho lớp menu) | `Flow` (script), `Screens` (Control), `MatchHost` (Node2D chứa trận), `PausePanel` | Toàn bộ minigame; ẩn khi không dùng. |
| `scenes/minigames/basketball/basketball_match.tscn` | `Node2D` (`BasketballMatch`) | `CourtView`, `Hud`, `Countdown`, `Banner` | Một trận; tạo mới mỗi trận. |
| `scenes/minigames/basketball/court_view.tscn` | `Node2D` (`BasketballCourtView`) | `Floor` (Sprite2D), `HoopLeft`/`HoopRight` (`hoop_view.tscn`), `Players` (Node2D), `Ball` (`ball_view.tscn`), `Fx` | Vẽ sân 640×360. |
| `scenes/minigames/basketball/player_view.tscn` | `Node2D` (`BasketballPlayerView`) | `Shadow`, `Sprite` (AnimatedSprite2D), `Ring` (vòng chân đánh dấu người chơi), `ShotTimer` (vòng canh thời điểm) | Một cầu thủ. |
| `scenes/minigames/basketball/ball_view.tscn` | `Node2D` | `Shadow`, `Sprite`, `Trail` | Bóng + bóng đổ cho biết độ cao. |
| `scenes/minigames/basketball/hoop_view.tscn` | `Node2D` | `Board`, `Rim`, `Net` (Line2D), `Shield` | Rổ, lưới trang trí, khiên. |
| `scenes/minigames/basketball/hud.tscn` | `Control` (`BasketballHud`) | `Scoreboard`, `Clock`, `SuperMeterP1/P2`, `DashPips`, `EventToast` | HUD theo Figma 16. |
| `scenes/minigames/basketball/screens/*.tscn` | `Control` | — | 11 Chọn trò, 12 Kiểu đấu, 13 Độ khó, 15 Hướng dẫn, 18 Tạm dừng, 19 Kết quả (14 Phòng chờ online: chưa làm). |

Ghi chú: "Ném bóng 60 s" (Figma 07/08) là minigame khác; màn 11 chỉ là nơi chọn giữa hai trò.

### 5.2 Script và dữ liệu

| Script (`scripts/minigames/basketball/`) | Kiểu | Trách nhiệm |
|---|---|---|
| `basketball_rules.gd` | `Resource` (`BasketballRules`) | Luật: thời gian, hiệp phụ, điểm, `target_score` (0 = tắt), vạch 3 điểm, chế độ đội. |
| `basketball_physics.gd` | `Resource` (`BasketballPhysics`) | Hằng số vật lý/hình học ([PARAMETERS.md](PARAMETERS.md) cột Dự án). |
| `basketball_ai_profile.gd` | `Resource` (`BasketballAIProfile`) | Một bậc AI (bảng §7.2 phân tích). ID `bb_ai_*`. |
| `basketball_player_def.gd` | `Resource` (`BasketballPlayerDef`) | Cầu thủ: `npc_id`, `super_kind`, `accuracy`, `dunk_chance`, `super_cooldown`, frames. |
| `basketball_command.gd` | `RefCounted` (`BasketballCommand`) | Input một bước: `move`, `jump`, `action`, `block`, `dash`, `super` (cờ "vừa nhấn" và "đang giữ"). |
| `basketball_input_source.gd` | `RefCounted` (`BasketballInputSource`) | Giao diện: `func command_for(player_index, snapshot) -> BasketballCommand`. Strategy (PD-039). |
| `basketball_keyboard_input.gd` | extends InputSource | Đọc InputMap `bb_p1_*` / `bb_p2_*`, nhận nhấn đúp → dash. |
| `basketball_ai_input.gd` | extends InputSource (`BasketballAI`) | Máy trạng thái AI (§5 đặc tả), bộ hẹn giờ, đọc snapshot. |
| `basketball_delay.gd` | `RefCounted` | Ba loại bộ hẹn giờ AI (Full, Negative, Use). |
| `basketball_player_sim.gd` | `RefCounted` (`BasketballPlayerSim`) | `enum State`, vị trí, vận tốc, cờ, năng lượng siêu, hồi dash. |
| `basketball_ball_sim.gd` | `RefCounted` (`BasketballBallSim`) | `enum State`, vị trí, vận tốc, chủ sở hữu, va chạm. |
| `basketball_hoop.gd` | `RefCounted` | Hình học rổ, cảm biến, khiên. |
| `basketball_shot_model.gd` | static funcs | Quỹ đạo, sai số, phân loại 2/3 điểm (thuần, dễ test). |
| `basketball_match_sim.gd` | `RefCounted` (`BasketballMatchSim`) | `enum Phase`, `tick(dt)`, đồng hồ, điểm, cướp, chặn, siêu kỹ năng, phát signal. Seed RNG. |
| `basketball_snapshot.gd` | `RefCounted` | Bản chụp chỉ đọc cho AI/view (và mạng sau này). |
| `basketball_match.gd` | `Node2D` | Bước cố định 60 Hz trong `_physics_process`, gom command từ các nguồn, gọi `sim.tick`. |
| `basketball_court_view.gd`, `basketball_player_view.gd`, `basketball_ball_view.gd`, `basketball_hoop_view.gd` | Node2D | Đọc sim, nội suy giữa hai bước, chọn animation theo `State`. |
| `basketball_hud.gd` | Control | Điểm, đồng hồ, thanh siêu, hồi dash, toast sự kiện. |
| `basketball_flow.gd` | Node (`BasketballFlow`) | Luồng màn: chọn trò → kiểu đấu → độ khó → hướng dẫn (lần đầu) → trận → kết quả; `open(context)`, `signal finished(result)`. |
| `basketball_match_result.gd` | `RefCounted` | Kết quả: tỉ số, thắng/thua, chế độ, độ khó, thống kê từng cầu thủ, MVP. |
| `scripts/gameplay/basketball_wiring.gd` | `RefCounted` hoặc Node con của GameplayRoot | Nối court → mode → minigame → GameState → autosave. |

Dữ liệu (`data/minigames/basketball/`): `bb_rules_default.tres`, `bb_physics_default.tres`, `bb_ai_tier_1.tres` …
`bb_ai_tier_8.tres` (Dễ = 1–2, Vừa = 3–4, Khó = 5–6, giải đấu dùng tới 8), `bb_player_*.tres` (tham chiếu `npc_*`).

## 6. Input

Trận đấu dùng **góc nhìn ngang** (owner 2026-11-15), nên chỉ có trái/phải và độ cao. InputMap mới (PD-014). Bố cục
giữ tinh thần Figma màn 15 (J ném, K cướp, L chặn, Shift lướt) nhưng sửa theo cơ chế đã phân tích. Khi minigame mở,
mode MINIGAME tắt các phím campus (E, M, Tab, C, J, I).

| Action | Ý nghĩa | 1 người | P1 (2 người) | P2 (2 người) |
|---|---|---|---|---|
| `bb_pN_left` / `bb_pN_right` | Chạy; nhấn đúp = lướt | A D, ← → | A D | ← → |
| `bb_pN_shoot` | Có bóng: **giữ = nhảy tấn công, thả trên không = ném** (giữ tới khi chạm đất thì tự ném); đứng yên nhấn nhanh khi đang chạm đất = ném đứng sau 0,13 s [GT: ngưỡng phân biệt nhấn nhanh 0,1 s, cần playtest] | J | F | Numpad 1 |
| `bb_pN_jump` | Không bóng: nhảy (chặn, tranh bật bảng). Có bóng: nhảy tấn công như giữ ném | L, W, Space | W | ↑ |
| `bb_pN_steal` | Không bóng: cướp | K | G | Numpad 2 |
| `bb_pN_block` | Không bóng: đứng chặn (giữ). Có bóng: giả ném (giữ) | S, ↓ | S | ↓ |
| `bb_pN_dash` | Lướt (ngoài nhấn đúp) | Shift | H | Numpad 3 |
| `bb_pN_super` | Siêu kỹ năng (giai đoạn G8) | U | T | Numpad 0 |
| `pause` (có sẵn) | Tạm dừng | Esc | Esc | Esc |

Khác Figma màn 15 (chi tiết ở [FIGMA_REVIEW.md](FIGMA_REVIEW.md)): không có "Shift + J úp rổ" (úp là tự động khi ném
trong vùng úp); giả ném là giữ S (không phải "chạm nhanh J", vì phân biệt chạm/giữ trên phím ném sẽ trễ cú nhảy);
hồi lướt 1 s như tham chiếu (Figma ghi 1,5 s); không có phím chuyền (owner 2026-11-15: 2v2 không chuyền bóng, như
tham chiếu).

## 7. Signal

| Nguồn | Signal | Người nghe |
|---|---|---|
| `Interactable` (court) | `interacted(actor: Node2D)` (có sẵn) | `BasketballWiring` |
| `ModeController` | `mode_changed(mode)` (có sẵn; thêm `MINIGAME`) | `GameplayRoot` (khoá người chơi, ẩn HUD campus) |
| `BasketballFlow` | `match_requested(setup: BasketballMatchSetup)` | `BasketballMinigame` |
| `BasketballFlow` | `finished(result: BasketballMatchResult)` | `BasketballWiring` |
| `BasketballFlow` | `closed()` (rời không đấu) | `BasketballWiring` |
| `BasketballMatchSim` | `phase_changed(phase: Phase)` | `BasketballMatch`, `BasketballHud` |
| `BasketballMatchSim` | `clock_changed(seconds_left: float)` | `BasketballHud` |
| `BasketballMatchSim` | `scored(team: int, points: int, kind: StringName, by_player: int)` | Hud, CourtView (fx), thống kê |
| `BasketballMatchSim` | `possession_changed(team: int, player: int)` | View (vòng chân), AI |
| `BasketballMatchSim` | `shot_released(player: int, quality: float, is_three: bool)` | View (vòng canh thời điểm), Hud toast |
| `BasketballMatchSim` | `stolen(by_player: int, from_player: int)` / `blocked(by_player: int)` | Hud toast, thống kê |
| `BasketballMatchSim` | `super_ready(player: int)` / `super_used(player: int, kind: StringName)` | Hud, Fx |
| `BasketballMatchSim` | `match_ended(result: BasketballMatchResult)` | `BasketballFlow` |
| `BasketballPlayerSim` | `state_changed(player: int, state: State)` (như PD-006) | `BasketballPlayerView` |

Sim phát signal; view và HUD không gọi ngược vào sim ngoài đọc trạng thái.

## 8. Vòng bước cố định

```gdscript
# basketball_match.gd (phác thảo)
const STEP := 1.0 / 60.0
var _acc := 0.0

func _physics_process(delta: float) -> void:
	_acc = minf(_acc + delta, STEP * 5.0)
	while _acc >= STEP:
		var snap := sim.snapshot()
		for i in sim.player_count():
			sim.set_command(i, _sources[i].command_for(i, snap))
		sim.tick(STEP)
		_acc -= STEP
	view.render(sim, _acc / STEP) # nội suy
```

Tạm dừng: `get_tree().paused` (Esc) dừng `_physics_process`; lớp menu minigame chạy `PROCESS_MODE_ALWAYS`.

## 9. Lưu trữ

`GameState` thêm `minigame_stats` (PD-040, Accepted): theo chế độ và độ khó: số trận, thắng, thua, điểm cao nhất,
chuỗi thắng. Không lưu trận đang dở (rời trận = huỷ). Snapshot tăng `SCHEMA_VERSION` 1 → 2 kèm migrate (thiếu khoá →
rỗng). Autosave sau mỗi trận qua `SaveWiring`.

## 10. Online (trong phạm vi, chưa thiết kế)

Owner chốt 2026-11-15 (PD-041, phạm vi): online và Android **có làm**, sau phần offline (G10–G11). Thiết kế kỹ thuật
đề xuất ở [ONLINE_DESIGN.md](ONLINE_DESIGN.md) (PD-042 `Accepted`; PD-043 hoãn): máy chủ Godot headless authoritative qua
WebSocket, client dự đoán cầu thủ của mình. Mục `BasketballNetInput` dưới đây là phía máy chủ của thiết kế đó.

- `BasketballNetInput` (một `BasketballInputSource` khác) gửi/nhận `BasketballCommand` theo số bước; sim tất định cho
  phép lockstep hoặc rollback.
- Phòng chờ, Elo, bảng xếp hạng cần backend. Cần chốt: nơi chạy máy chủ, mô hình đồng bộ (lockstep hay rollback),
  tài khoản/định danh, công thức Elo, chống gian lận. GDD ("single-player, không backend") phải cập nhật theo.
- Android: thêm `BasketballTouchInput` và màn HUD cảm ứng (Figma 17), cùng cấu hình export Android.

## 11. Kiểm thử

Theo [TESTING_STRATEGY.md](../../TESTING_STRATEGY.md), mỗi suite kế thừa `SceneTreeTest` (PD-005) và thêm vào
`.github/workflows/validate.yml` cùng PR:

| Suite | Kiểm |
|---|---|
| `bb_shot_model_test.gd` | Quỹ đạo đi qua tâm vành khi D = 0 (sai số < 1 px); bảng độ cao đỉnh; ngưỡng 2/3 điểm; xác suất §3.4 với 10 000 mẫu seed cố định. |
| `bb_player_sim_test.gd` | Thời gian bay và đỉnh nhảy trong khoảng mục tiêu; chạy không gia tốc; lái trên không; dash 0,37 s + hồi 1 s; khoá 0,23 s khi tiếp đất; tự ném khi tiếp đất. |
| `bb_ball_sim_test.gd` | Nảy sàn đều; không bắt được bóng `Shot`; bắt được sau khi chạm vành; cảm biến trên → dưới tính điểm, dưới trước thì huỷ. |
| `bb_match_sim_test.gd` | Đếm ngược, tung bóng, đồng hồ dừng sau bàn/siêu/chờ bóng cuối, giao bóng cho đội bị ghi điểm, hiệp phụ khi hoà, `target_score`. |
| `bb_steal_block_test.gd` | Cướp trúng trong 44 px phía trước khi đối thủ đứng đất, trượt khi đối thủ bay; choáng 1,1 s; chặn hợp lệ chỉ từ phía trước. |
| `bb_ai_test.gd` | Cùng seed → cùng chuỗi command; bậc cao ném chuẩn hơn bậc thấp (tỉ lệ trên 50 trận giả lập); AI không đứng yên quá 5 s khi phòng thủ. |
| `bb_flow_test.gd` (`--fixed-fps 60`) | Court → mode MINIGAME → kết quả → GameState → mode EXPLORE; Esc tạm dừng; rời giữa chừng không ghi kết quả. |
