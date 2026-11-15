> Đã thay thế 15/11/2026 – xem [BASKETBALL.md](../../BASKETBALL.md)

# Đặc tả cơ chế: state machine và công thức

Đặc tả này mô tả lại cơ chế đã phân tích ([BASKETBALL_STARS_ANALYSIS.md](BASKETBALL_STARS_ANALYSIS.md)) bằng lời và
công thức của dự án, để triển khai lại từ đầu trong Godot. Đơn vị: giá trị gốc (sân 800 px); dự án nhân k = 0,8
([PARAMETERS.md](PARAMETERS.md)). Mục nào là **thiết kế mới của dự án** (không có trong game tham chiếu) được ghi rõ.

## 1. State machine

### 1.1 Cầu thủ

Hai cờ trực giao: `has_ball` và `grounded`. Animation có hậu tố `_wb` khi cầm bóng (idle, run, dash, fly, landing).

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Run: move ≠ 0
    Run --> Idle: move = 0
    Idle --> Airborne: jump
    Run --> Airborne: jump
    Airborne --> Landing: chạm sàn
    Landing --> Idle: 0,23 s
    Idle --> Dash: nhấn đúp, đã hồi
    Run --> Dash: nhấn đúp, đã hồi
    Dash --> Run: 0,37 s (bắt đầu hồi 1 s)
    Idle --> Steal: action, không bóng
    Run --> Steal: action, không bóng
    Steal --> Idle: 0,43 s (đòn ở 0,27 s)
    Idle --> BlockStance: giữ block, không bóng
    BlockStance --> Idle: nhả (0,17 s)
    Idle --> PumpFake: giữ block, có bóng
    PumpFake --> Idle: nhả (0,13 s)
    Idle --> SetShot: action, có bóng
    SetShot --> Idle: nhả bóng ở 0,13 s, xong 0,27 s
    Airborne --> Dunk: action trong vùng úp
    Dunk --> Landing: bóng vào/bật ra
    Idle --> Stunned: bị cướp
    Run --> Stunned: bị cướp
    Stunned --> Idle: 1,1 s
    Idle --> Super: super, năng lượng đầy
    Airborne --> Super: super (Khiên)
    Super --> Idle: kết thúc kỹ năng
    Idle --> Emote: có bàn thắng
    Emote --> Idle: giao bóng lại
```

Quy tắc chung:
- `can_act = false` trong Landing, SetShot, Steal, Stunned, Dunk, Super (trừ Khiên), Emote, Dash.
- Trong Airborne: lái ngang đầy đủ; `action` có bóng = ném (hoặc úp nếu trong vùng); `action` không bóng bị bỏ qua.
- Nhảy khi có bóng là nhảy tấn công: tiếp đất mà chưa ném thì **tự ném**.
- Nhảy khi đội kia cầm bóng hoặc đang ném: bật thanh chặn tới khi tiếp đất.
- `can_take_ball` = false trong Steal, Stunned, BlockStance, Dunk và ngay sau cú ném đứng; true lại khi xong.

### 1.2 Bóng

```mermaid
stateDiagram-v2
    [*] --> TipOff
    TipOff --> Held: chạm tay
    Held --> Shot: ném
    Held --> Dunking: úp
    Held --> Loose: bị cướp / rơi khỏi tay
    Shot --> RimContact: chạm vành/bảng
    Shot --> Blocked: chạm thanh chặn hợp lệ
    Shot --> Bouncing: chạm sàn
    Shot --> Scored: qua cảm biến trên rồi dưới
    RimContact --> Scored: qua cảm biến trên rồi dưới
    RimContact --> Held: chạm tay (bật bảng)
    RimContact --> Bouncing: chạm sàn
    Blocked --> Held: chạm tay
    Blocked --> Bouncing: chạm sàn
    Dunking --> Scored
    Dunking --> Loose: úp hỏng
    Loose --> Held: chạm tay
    Loose --> Bouncing: chạm sàn
    Bouncing --> Held: chạm tay
    Scored --> [*]
```

- Held: bóng không có vật lý, theo tay cầu thủ.
- **Shot không bắt được** (chỉ chặn). Mọi trạng thái khác bắt được bằng cảm biến tay.
- Bouncing: mỗi lần chạm sàn đặt vy = −400 (nảy đều).
- Ghi điểm: một bộ đếm cho mỗi rổ, đặt lại khi có cú ném mới hoặc cú chặn: cảm biến trên → `armed`; cảm biến dưới khi
  `armed` → ghi điểm; cảm biến dưới khi chưa `armed` → huỷ cho tới cú ném sau.

### 1.3 Trận đấu

```mermaid
stateDiagram-v2
    [*] --> Countdown
    Countdown --> TipOff: 1,33 s, còi
    TipOff --> Live: bóng vào tay
    Live --> ScoredPause: ghi điểm
    ScoredPause --> Inbound: 1,5 s ăn mừng + 0,5 s chuyển cảnh
    Inbound --> Live: đội bị ghi điểm cầm bóng ở cuối sân nhà
    Live --> SuperPause: siêu kỹ năng bắt đầu
    SuperPause --> Live: kết thúc
    Live --> BuzzerWait: hết giờ, bóng đang bay
    Live --> Final: hết giờ, bóng không bay
    BuzzerWait --> Final: bóng vào hoặc chạm sàn
    Final --> Overtime: hoà
    Overtime --> Countdown: 15 s mới
    Final --> Result: có đội thắng, 1,5 s
    Result --> [*]
```

Đồng hồ chỉ chạy trong `Live`. `ScoredPause`, `SuperPause`, `BuzzerWait` dừng đồng hồ.

### 1.4 AI

```mermaid
stateDiagram-v2
    [*] --> JumpBall
    JumpBall --> Attack: đội mình có bóng
    JumpBall --> Defend: đội kia có bóng
    Attack --> Rebound: mình ném
    Defend --> Rebound: đối thủ ném
    Rebound --> LooseBall: bóng tự do
    Attack --> LooseBall: mất bóng
    Defend --> LooseBall: bóng tự do
    LooseBall --> Attack: nhặt được
    LooseBall --> Defend: đối thủ nhặt
    Rebound --> Attack: bắt bật bảng
    Rebound --> Defend: đối thủ bắt
    Defend --> OffBallDefend: 2v2, người kia kèm bóng
```

## 2. Chuyển động

```
mỗi bước dt:
  nếu move ≠ 0 và can_act:  vx = move · (has_ball ? v_run_ball : v_run)        # không gia tốc, cả trên không
  nếu move = 0 và grounded: vx = vx · 0,95^(dt/0,025) rồi kẹp về 0 khi |vx| < 5
  nếu jump nhấn mới và grounded và can_act: vy = −v_jump; grounded = false
  vy += g_player · dt;  x += vx·dt;  y += vy·dt
  nếu y ≥ y_ground: y = y_ground; vy = 0; grounded = true → on_land()
  dash: vx = 1,7 · v_run · dir trong 0,37 s; hồi 1 s sau khi kết thúc
```

Tích phân bán ẩn (cập nhật v trước rồi x) cho kết quả ổn định ở 60 Hz.

## 3. Công thức ném

### 3.1 Điểm nhả và khoảng cách

```
side = +1 nếu đội tấn công rổ trái, −1 nếu rổ phải
(xr, yr) = (x − side·35, y − 50)        # nhảy;   ném đứng: (x − side·20, y − 50)
n = khoảng cách từ xr tới tường sau rổ đích   # vành ở n = 55
```

### 3.2 Quỹ đạo lý tưởng

Chọn độ cao đỉnh `a` trên vành theo `n` (bảng ở [PARAMETERS.md §3](PARAMETERS.md#3-bóng)), nhân (1 ± U(0; 0,1)),
kẹp ≤ 185. Với `g_b` = trọng lực bóng, vành ở `y_rim`, tâm vành ở `x_rim`:

```
H     = yr − (y_rim − a)                # quãng bóng phải bay lên tới đỉnh
vy    = −√(2·g_b·H)
t_up  = √(2·H / g_b)
t_dn  = √(2·a / g_b)
vx    = (x_rim − xr) / (t_up + t_dn) · 1,035
```

### 3.3 Sai số

```
v_term  = 0            nếu yr < 235
        = 0,1          nếu yr ≥ 295
        = 0,1·(yr − 235)/60   ở giữa
d_term  = bảng theo n (0 … 0,07)
run     = 0,1 · |vx_player| / v_run_ball
M       = 0,01 + v_term + d_term + run + accuracy
D       = ±U(0; 1) · M                   # dấu ngẫu nhiên
nếu |D| ≤ 0,02 : bắn đúng (vx, vy)
nếu D < −0,08  : tính lại với x_rim + 30·side   (ngắn, trước vành)
nếu D > +0,08  : tính lại với x_rim − 30·side   (dài, vào bảng)
còn lại        : (vx·(1 + D), vy)
```

Vì |D| phân bố đều trên [0; M]: `P(chuẩn) = min(1; 0,02/M)`, `P(trượt rõ) = max(0; (M − 0,08)/M)`.
Phần còn lại là cú ném lệch nhẹ; vào hay không do va vành **[GT]**.

### 3.4 Xác suất theo tình huống

Người chơi (accuracy 0,01), nhả ở đỉnh, đứng yên khi giậm, trừ khi ghi khác. **[ƯL]** tính từ công thức [XM].

| Tình huống | M | Chuẩn | Lệch nhẹ | Trượt rõ |
|---|---|---|---|---|
| Sát rổ (n ≤ 100) | 0,02 | 100% | 0% | 0% |
| Tầm trung (n 201–300) | 0,04 | 50% | 50% | 0% |
| Xa 2 điểm (n 401–490) | 0,06 | 33% | 67% | 0% |
| **Điểm ngọt 3 điểm (n 491–540)** | 0,03 | 67% | 33% | 0% |
| Ném rất xa (n > 540) | 0,09 | 22% | 67% | 11% |
| Tầm trung, nhả muộn (mới lên 70 px) | 0,09 | 22% | 67% | 11% |
| Tầm trung, ném đứng | 0,14 | 14% | 43% | 43% |
| Tầm trung, đang chạy hết tốc | 0,14 | 14% | 43% | 43% |
| Máy bậc 1, sát rổ | 0,16 | 13% | 38% | 50% |

### 3.5 Vòng canh thời điểm (thiết kế mới của dự án)

Game tham chiếu **không** hiển thị đồng hồ ném. Figma (màn 15, 16) đề xuất vòng canh thời điểm. Ánh xạ trung thực:
- kim chạy theo thời gian từ lúc giậm tới khi tiếp đất (0 → T_air);
- **vùng xanh** = khoảng `v_term = 0`, tức 0,22–0,67 s (đã lên ≥ 100 px gốc, 80 px dự án);
- vùng vàng = phần `v_term` tăng tuyến tính; vùng đỏ = sát mặt đất;
- vùng xanh **không** đổi theo phòng thủ: owner chốt 2026-11-15 giữ như tham chiếu (người kèm không ảnh hưởng độ
  chính xác; phòng thủ chỉ bằng nhảy chặn, cướp và đứng chặn). Phương án `contest` +0,03 khi bị kèm sát bị loại.

## 4. Cướp, chặn, siêu kỹ năng

**Cướp**
```
nhấn action, không bóng, grounded → Steal (trượt, ma sát 0,08), can_take_ball = false
tại 0,27 s: với mỗi đối thủ grounded có x trong [x; x + 55·facing] → chọn người gần nhất
  người bị cướp: Stunned 1,1 s; nếu cầm bóng: bóng Loose với
  vx = facing · (400 + 200·|Δx|/55), vy = −100
```
Trong 2v2, một cú cướp trúng tối đa một người (người gần hơn).

**Chặn khi nhảy:** khi đội kia cầm bóng hoặc đang ném, cú nhảy bật thanh 10×70 trên đầu. Bóng chạm thanh chỉ tính là
chặn nếu bóng còn ở **phía trước** người chặn theo hướng bay của cú ném. Chặn đặt lại bộ đếm cảm biến. Thanh tắt khi
tiếp đất hoặc khi chạm cảm biến dưới rổ.

**Siêu kỹ năng**
```
energy += dt (khi không Emote và không Super); ready khi energy ≥ cooldown
dùng: chỉ khi match.super_active = false; energy = 0; match.super_active = true (đồng hồ dừng)
Mega Dunk / Alley-Oop: cần bóng; kết quả chắc chắn vào, 2 điểm
Khiên: tấm chắn trên vành nhà 3 s; super_active tắt ngay (đồng hồ chạy tiếp)
Fast Break: lao tới x đích; mỗi đối thủ bị vượt qua: Stunned + mất bóng (bóng về tay mình);
            vượt qua bóng tự do: nhặt
```

## 5. AI

Mỗi bước AI tạo một `Command` như người chơi (§2). Độ trễ dùng ba loại bộ hẹn giờ:
- `Full(fixed, range)`: kích sau `fixed + U(0; range)` s;
- `Negative(ideal, spread)`: kích sau `ideal ± U(0; spread)` s;
- `UseDelay(range, cooldown)`: kích sau `U(0; range)` s, rồi khoá `cooldown` s (bỏ qua: khoá `cooldown/2`).

| Tham số | Bộ hẹn giờ / dùng | Ý nghĩa |
|---|---|---|
| `accuracy` | M | Độ chính xác ném. |
| `chanceToCompleteDunk` | xác suất | Úp thành công. |
| `jumpBall` | Negative(0,5; jumpBall) | Lệch thời điểm nhảy tranh bóng. |
| `attack` | Full(attack; 0,41) | Trễ ném sau khi giậm (lớn = ném muộn, kém chính xác). |
| `attackAtOnce` | Full(0; attackAtOnce) | Trễ ném lại sau khi bắt bật bảng trong vùng tấn công. |
| `chanceToRebound`, `reboundFixed`, `reboundRange` | xác suất; Full(reboundFixed; reboundRange) | Nhảy tranh bật bảng. |
| `avoidSteal` | xác suất | Né khi đối thủ cướp. |
| `makePump` | xác suất | (Khai báo, không thấy dùng) **[XM]**. |
| `reactOnOpponent` | xác suất | Phản ứng khi bị chắn: dash/dừng/lùi. |
| `makeDash`, `delayDash` | xác suất; UseDelay(0,1; delayDash) | Dash qua người. |
| `defence` | Full(0; defence) | Trễ nhảy chặn. |
| `jumpThrow` | xác suất | Có nhảy chặn khi đối thủ ném. |
| `makeSteal`, `delaySteal` | xác suất; UseDelay(0,1; 0,3 + delaySteal) | Cướp và hồi cướp. |
| `jumpPump` | xác suất | Cắn giả ném. |
| `makeBlock` | xác suất | Đứng chặn khi đối thủ dash tới. |
| `moveDelay` | Full(0,05; moveDelay) | Chu kỳ cập nhật vị trí phòng thủ (thời gian phản ứng). |
| `coolDown` | giây | Hồi siêu kỹ năng. |

Quyết định tấn công (giả mã):
```
khi nhận bóng:
  nếu đang ở sân nhà và U < 0,2 (đồng đội: 0,08):  điểm_ném = 510
  ngược lại:  điểm_ném = U < 0,7 ? 120 + 200·U : 320 + 160·U
  điểm_giậm = điểm_ném ≤ 200 ? điểm_ném + 100 : điểm_ném
mỗi lần moveDelay kích:
  tới điểm_giậm → nhảy và lái về điểm_ném
  bị chắn trong 100 px phía trước:
    dưới rổ nhà → dash nếu được, không thì 50% tiến / 50% đứng
    U < reactOnOpponent → (dash nếu ở vùng dash và U < makeDash) hoặc 50% đứng / 50% lùi
    còn lại → tiến
trên không: ném khi Full(attack; 0,41) kích
```

## 6. Ghi điểm và luật

```
on_score(rim_side, ball):
  team = đội tấn công rổ đó
  pts = 3 nếu (lần ném gần nhất là ném nhảy/đứng) và (điểm giậm ≥ 500 từ tường sau rổ) ngược lại 2
  nếu bóng chạm thanh chặn của chính đội tấn công trước khi vào: pts = 2
  score[team] += pts; đồng hồ dừng; ScoredPause; giao bóng cho đội kia ở cuối sân nhà
hết giờ: nếu bóng đang bay → chờ; sau đó so điểm; hoà → hiệp phụ 15 s
```

Điểm giải đấu (tham chiếu, dùng cho bảng xếp hạng nếu cần):
`1000·vòng + (thắng ? 1000 : 500) + 100·min(điểm; 50) + 30·max(0; cách biệt)`, ×1,5 ở độ khó cao.
