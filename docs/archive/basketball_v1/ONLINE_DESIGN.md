> Đã thay thế 15/11/2026 – xem [BASKETBALL.md](../../BASKETBALL.md)

# Thiết kế kỹ thuật online: Đối kháng bóng rổ

Trạng thái: **bản nháp đề xuất** (2026-11-15). Phạm vi online đã được owner chấp nhận (PD-041). Các lựa chọn kỹ thuật
ở đây: PD-042 `Accepted` (owner, 2026-11-15), PD-043 hoãn, trong [PATTERN_DECISIONS.md](../../PATTERN_DECISIONS.md); chưa triển khai.
Phần online của cả campus (màn 01–10: thấy nhau đi lại, chat) dùng chung tầng mạng này nhưng **không** thiết kế ở đây.

Liên quan: [GODOT_ARCHITECTURE.md](GODOT_ARCHITECTURE.md) (sim, nguồn input), [MECHANICS_SPEC.md](MECHANICS_SPEC.md),
[FIGMA_REVIEW.md](FIGMA_REVIEW.md) (màn 12, 14, 18, 19 online).

## 1. Mục tiêu và ràng buộc

| Mục tiêu / ràng buộc | Hệ quả |
|---|---|
| 1v1 và 2v2 giữa sinh viên trong cùng phòng; ô trống do NPC lấp (Figma 14). | Tối đa 4 người một trận, 2–4 trận/phòng. |
| Cảm giác điều khiển như bản offline: chạy, nhảy, lướt không trễ. | Dự đoán phía client cho cầu thủ của mình. |
| Kết quả và Elo không thể bị client sửa. | Máy chủ là nguồn sự thật (authoritative). |
| Chạy trên Web export (Godot 4.7.2), desktop và Android sau này. | Giao thức **WebSocket** (trình duyệt không mở được UDP/TCP thô). WebRTC trên desktop cần plugin GDExtension: không dùng. |
| AGENTS.md: không plugin, không API trả phí, không bí mật trong client. | Máy chủ viết bằng chính Godot (headless) + GDScript; không dịch vụ BaaS; client không giữ khoá nào. |
| Sim đã là `RefCounted`, bước cố định (PD-039). | Máy chủ chạy **cùng mã sim**; client dùng cùng mã để dự đoán. |

## 2. Các phương án đồng bộ

| Phương án | Ưu | Nhược | Kết luận |
|---|---|---|---|
| **A. Máy chủ authoritative + dự đoán client + nội suy** | Chống gian lận; không cần tất định tuyệt đối giữa máy; người mạng chậm không làm chậm người khác; chuẩn cho game hành động 2–4 người. | Phải viết đối chiếu (reconciliation), nội suy, bù trễ cho cướp/chặn. | **Chọn.** |
| B. Lockstep tất định (chỉ gửi input) | Băng thông rất nhỏ. | Cả trận chờ người chậm nhất; một lệch số học là hỏng trận; GDScript trên Web/desktop/Android không cam kết tất định số thực tuyệt đối; dễ gian lận (client biết hết trạng thái). | Loại. |
| C. Rollback (GGPO) P2P | Cảm giác tốt nhất cho đối kháng 1v1. | Cần tất định chéo nền tảng và P2P (WebRTC → plugin trên desktop); vẫn cần máy chủ cho Elo; phức tạp nhất. | Loại cho v1. |
| D. Dịch vụ có sẵn (Nakama, Photon, Firebase…) | Có sẵn phòng, tài khoản. | Thêm hạ tầng/tài khoản bên ngoài, có thể trả phí, ngôn ngữ khác; trái AGENTS.md nếu chưa được phép. | Loại cho v1. |

## 3. Kiến trúc

```mermaid
flowchart LR
    subgraph Client["Client (Web / desktop / Android)"]
        UI["Màn 12/14/18/19"]
        NS["NetSession<br/>(RefCounted)"]
        PRED["BasketballNetMatch<br/>dự đoán + nội suy"]
        SIMc["BasketballMatchSim<br/>(bản dự đoán)"]
    end
    subgraph Server["Máy chủ Godot headless (Linux)"]
        WS["ServerTransport<br/>WebSocketMultiplayerPeer"]
        RS["RoomService"]
        LS["LobbyService"]
        MS["MatchService<br/>N × BasketballMatchSim"]
        RT["RatingService (Elo)"]
        PS["ProfileStore (JSON)"]
    end
    UI --> NS
    NS <-- "wss (nhị phân)" --> WS
    PRED --> SIMc
    NS --> PRED
    WS --> RS --> LS --> MS
    MS --> RT --> PS
```

- **Máy chủ:** một tiến trình Godot 4.7.2 chạy `--headless`, scene `scenes/server/server_main.tscn`, cấu hình bằng đối
  số dòng lệnh (`-- --server --port 8765 --data /var/lib/uiters`). Cùng repo, cùng mã sim; preset export "Linux
  dedicated server". Một tiến trình phục vụ nhiều phòng; mỗi trận là một `BasketballMatchSim` chạy 60 Hz.
- **TLS:** Web export chạy trên https nên phải là `wss://`. Đặt reverse proxy (Caddy hoặc nginx) lo chứng chỉ, máy chủ
  Godot nghe `ws://` nội bộ. Không nhúng chứng chỉ hay khoá vào client.
- **Client:** `NetSession` (`RefCounted`, do `GameplayRoot`/wiring tạo, không autoload, PD-009) giữ kết nối, định danh,
  phòng hiện tại. `BasketballNetMatch` thay `BasketballMatch` khi đấu online: gửi input, nhận snapshot, dự đoán.
- **Transport là Strategy:** `NetTransport` với `WebSocketTransport` (thật) và `LoopbackTransport` (test, giả lập trễ,
  dao động, mất gói theo seed). Dùng gói tin thô (`put_packet`), **không** dùng RPC cấp cao của SceneTree vì sim không
  phải node và RPC ràng buộc đường dẫn node.

## 4. Vòng đồng bộ trận

| Thông số | Giá trị đề xuất | Nhãn |
|---|---|---|
| Tick sim máy chủ | 60 Hz | như offline |
| Client gửi input | mỗi tick, gom 2 tick/gói (30 gói/s), kèm 3 input gần nhất để chịu dao động | [ƯL] |
| Máy chủ gửi snapshot | 30 Hz, kèm `ack_seq` input cuối đã áp dụng cho từng client | [ƯL] |
| Độ trễ nội suy (người khác, bóng) | 2 snapshot ≈ 67 ms + dao động đo được | [ƯL] |
| Vùng chịu trễ mục tiêu | RTT ≤ 150 ms chơi tốt; > 250 ms cảnh báo; > 5 s mất kết nối | [GT] cần playtest |
| Băng thông xuống | ≈ 4 cầu thủ × 16 B + bóng 16 B + trận 8 B ≈ 90 B × 30 ≈ 3 KB/s mỗi client | [ƯL] |
| Băng thông lên | ≈ 30 × 12 B ≈ 0,4 KB/s | [ƯL] |

**Dự đoán (client):** chỉ cầu thủ của mình: chạy, nhảy, lái trên không, lướt, đứng chặn, giả ném, animation bắt đầu
cướp/ném. Mỗi snapshot: đặt lại trạng thái cầu thủ mình theo máy chủ ở `ack_seq`, rồi chạy lại các input chưa được xác
nhận (reconciliation). Sai số < 4 px thì làm mượt trong 100 ms thay vì giật.

**Không dự đoán (máy chủ quyết):** ai cầm bóng, cướp trúng hay trượt, chặn, ghi điểm, đồng hồ, siêu kỹ năng. Client
chỉ hiển thị khi snapshot/sự kiện tới.

**Bóng khi ném:** client vẽ ngay một **bóng tạm** theo quỹ đạo lý tưởng ([MECHANICS_SPEC.md §3.2](MECHANICS_SPEC.md#32-quỹ-đạo-lý-tưởng), không có sai số vì RNG chỉ ở
máy chủ); khi snapshot có bóng thật thì trộn sang trong 100 ms. Bóng cầm trên tay mình bám theo cầu thủ dự đoán.

**Bù trễ cho cướp và chặn:** người chơi nhìn đối thủ ở quá khứ (nội suy + nửa RTT). Ở tốc độ 200 px/s, 100 ms lệch
20 px so với tầm cướp 44 px: quá lớn. Máy chủ giữ lịch sử vị trí 250 ms; khi xử lý đòn cướp/chặn của client X, tua
vị trí đối thủ về thời điểm X nhìn thấy (tối đa 150 ms). **[GT]** cần playtest; có cờ tắt trong `BasketballRules`.

**Đồng hồ và tạm dừng:** đồng hồ chỉ máy chủ chạy. Tạm dừng online không dừng trận (Figma 18): cầu thủ của người đó
đứng yên. Rời trận phải xác nhận.

## 5. Giao thức

Gói nhị phân (`StreamPeerBuffer`, little-endian), byte đầu là loại tin, có `protocol_version` trong HELLO; toạ độ lượng
tử hoá `int16` (×8, độ phân giải 1/8 px), vận tốc `int16` (×4).

| Tin | Chiều | Nội dung |
|---|---|---|
| `HELLO` | C→S | phiên bản giao thức, token (rỗng lần đầu), tên hiển thị, khoa |
| `WELCOME` | S→C | token mới (lần đầu), `player_id`, Elo, lỗi phiên bản |
| `ROOM_JOIN` / `ROOM_STATE` | C→S / S→C | mã phòng 5 ký tự; danh sách người, ai rảnh |
| `LOBBY_CREATE`, `LOBBY_INVITE`, `LOBBY_ACCEPT`, `LOBBY_TEAM`, `LOBBY_READY`, `LOBBY_START`, `LOBBY_STATE` | hai chiều | Figma 14: chủ trận mời, chia Đỏ/Xanh lá, sẵn sàng, bắt đầu |
| `MATCH_START` | S→C | seed, luật, đội hình (người/NPC, bậc), tick bắt đầu, `client_slot` |
| `INPUT` | C→S | `seq`, tick, 3 bản `BasketballCommand` gần nhất (mỗi cái 1 byte cờ + 1 byte hướng) |
| `SNAPSHOT` | S→C | tick, `ack_seq` của người nhận, trạng thái cầu thủ/bóng/trận đã lượng tử |
| `EVENT` | S→C | ghi điểm, cướp, chặn, siêu kỹ năng (để toast và âm thanh khớp máy chủ) |
| `MATCH_END` | S→C | `BasketballMatchResult`, thay đổi Elo từng người, hạng mới |
| `LEAVE` | C→S | rời trận (tính thua) |
| `PING` / `PONG` | hai chiều | đo RTT, 1 lần/giây |

Máy chủ giới hạn: kích thước gói ≤ 512 B, ≤ 60 gói/s mỗi client, tên 2–20 ký tự; vi phạm thì đóng kết nối.

## 6. Định danh, Elo, lưu trữ

**Hoãn (owner 2026-11-15):** định danh, Elo và bảng xếp hạng làm sau. Tới lúc đó người chơi online chỉ có tên hiển
thị trong phiên, không lưu hồ sơ; màn 19 online hiện tỉ số và thống kê, chưa có Elo. Phần dưới là đề xuất cho lúc làm.

**Định danh v1 (đề xuất):** token ngẫu nhiên 128 bit do máy chủ cấp ở lần `HELLO` đầu, client lưu ở `user://`
(Web: IndexedDB). Hồ sơ = tên hiển thị + khoa (Figma BXH ghi "Khánh Linh · KHMT"). Không email, không mật khẩu.
Hạn chế: đổi máy/xoá dữ liệu trình duyệt là mất Elo. **Phương án v2:** đăng nhập Google giới hạn tên miền trường,
OAuth xử lý **ở máy chủ** (client không giữ client secret) — cần owner quyết vì liên quan dữ liệu cá nhân.

**Elo (đề xuất):**

```
E_A = 1 / (1 + 10^((R_B − R_A) / 400))        # 2v2: R của đội = trung bình hai người
R_A' = round(R_A + K · (S − E_A))              # S = 1 thắng, 0 thua (không có hoà: hiệp phụ)
K = 40 cho 10 trận đầu, sau đó 24
Điểm khởi đầu 1200
Trận có NPC lấp chỗ: KHÔNG tính Elo (owner 2026-11-15)
Rời trận / mất kết nối quá 30 s: người rời thua với K đầy đủ; NPC bậc Vừa thay chỗ;
   những người còn lại không đổi Elo (trận đã có NPC)
Đấu NPC offline và 2 người cùng máy: không đổi Elo (Figma 19)
```

**Bảng xếp hạng:** top 5 + dòng của mình, chỉ hiện trong minigame (Figma 19). Tính tại máy chủ.

**Lưu trữ máy chủ:** `ProfileStore` ghi JSON theo người chơi + một file chỉ mục xếp hạng, ghi tạm rồi đổi tên (như
`SaveService`). Đủ cho vài trăm sinh viên; không cần cơ sở dữ liệu hay plugin SQLite ở v1.

## 7. Thành phần Godot

| Script / scene | Kiểu | Vai trò |
|---|---|---|
| `scripts/net/net_transport.gd` | `RefCounted` (Strategy) | `send(peer, bytes)`, `poll()`, signal `packet_received(peer, bytes)`, `peer_connected/disconnected`. |
| `scripts/net/websocket_transport.gd` | extends NetTransport | Bọc `WebSocketMultiplayerPeer` (server và client). |
| `scripts/net/loopback_transport.gd` | extends NetTransport | Test: trễ, dao động, ngắt kết nối theo seed. |
| `scripts/net/net_protocol.gd` | static | Mã hoá/giải mã tin, phiên bản giao thức. |
| `scripts/net/net_session.gd` | `RefCounted` | Phía client: kết nối, HELLO, token, phòng, sảnh; signal `room_changed`, `lobby_changed`, `match_started`, `disconnected(reason)`. |
| `scripts/minigames/basketball/basketball_net_match.gd` | `Node2D` | Thay `BasketballMatch` khi online: input → gói, snapshot → đối chiếu, nội suy, bóng tạm. |
| `scripts/minigames/basketball/basketball_net_input.gd` | extends `BasketballInputSource` | Phía máy chủ: input của client từ xa theo tick, lặp input cuối khi thiếu. |
| `scripts/minigames/basketball/basketball_snapshot_codec.gd` | static | Lượng tử hoá/khôi phục `BasketballSnapshot`. |
| `scenes/server/server_main.tscn` + `scripts/server/server_main.gd` | Node | Đọc đối số, tạo dịch vụ, vòng tick 60 Hz. |
| `scripts/server/room_service.gd`, `lobby_service.gd`, `match_service.gd`, `rating_service.gd`, `profile_store.gd` | `RefCounted` | Như sơ đồ §3. Quy tắc thuần, test được không cần mạng. |

Không node nào của client dùng `get_node("/root/...")`; `NetSession` được inject vào màn 12/14/19 qua `configure()`.

## 8. Kiểm thử

| Suite | Kiểm |
|---|---|
| `net_protocol_test` | Mã hoá ↔ giải mã mọi tin; từ chối gói hỏng, quá cỡ, sai phiên bản. |
| `bb_net_loopback_test` | Máy chủ + 2 client trong một tiến trình qua `LoopbackTransport`, RTT 50/100/150 ms, dao động ±30 ms: trạng thái máy chủ đúng như chạy offline cùng input; sai số dự đoán hội tụ < 2 px trong 200 ms; không giật > 16 px ở RTT 100 ms. |
| `bb_lag_comp_test` | Cướp ở RTT 120 ms trúng khi đối thủ nằm trong tầm trên màn hình người cướp; không trúng quá 150 ms. |
| `rating_service_test` | Công thức Elo, K tạm thời, trận có NPC không tính, rời trận. |
| `profile_store_test` | Ghi tạm rồi đổi tên; file hỏng thì cách ly; token lạ thì tạo hồ sơ mới. |
| `server_smoke` (thủ công/CI tuỳ chọn) | Chạy máy chủ headless trên localhost + 2 client headless chơi một trận giả lập đến `MATCH_END`. |

## 9. Lộ trình G10 (tách nhỏ)

| Bước | Nội dung | Xong khi |
|---|---|---|
| N0 | `NetTransport`, giao thức, máy chủ headless trên localhost, HELLO, **phòng tối giản**: tạo/vào bằng mã 5 ký tự, danh sách người và ai rảnh. Không đi lại, không chat. | 2 client vào cùng phòng bằng mã, thấy nhau trong danh sách. |
| N1 | Trận 1v1 authoritative, chưa dự đoán | Chơi được trên LAN; kết quả do máy chủ. |
| N2 | Dự đoán + đối chiếu + nội suy + bóng tạm | Cảm giác điều khiển ≈ offline ở RTT 100 ms (owner thử). |
| N3 | Sảnh Figma 14, 2v2, NPC lấp chỗ, rời/kết nối lại | 2v2 với 3 người + 1 NPC. |
| N4 | **Hoãn** (owner 2026-11-15): định danh, Elo, bảng xếp hạng, màn 19 online có Elo | Elo đúng công thức sau 20 trận giả lập. |
| N5 | **Chờ máy chủ** (owner cung cấp sau): triển khai, reverse proxy wss, giám sát, sao lưu | Chơi qua Internet từ bản Web. |
| G11 | Android: `BasketballTouchInput`, HUD Figma 17, export APK | Trận online trên điện thoại. |

## 10. Rủi ro

| Rủi ro | Giảm thiểu |
|---|---|
| WebSocket chạy trên TCP: một gói chậm chặn các gói sau (giật). | Gửi kèm 3 input gần nhất; nội suy có đệm theo dao động đo được; snapshot nhỏ. |
| Đối chiếu gây "kéo giật" khi sim client và máy chủ khác nhau. | Cùng mã sim; dự đoán chỉ phần ít phụ thuộc người khác; làm mượt sai số nhỏ. |
| Chi phí và vận hành máy chủ (trả phí, có domain, TLS). | Owner quyết nơi chạy (§11). Dev dùng localhost/LAN. |
| Dữ liệu cá nhân (tên, khoa, đăng nhập trường). | v1 không email; v2 cần owner duyệt và ghi chính sách. |
| GDD và AGENTS.md hiện ghi không backend/không mạng. | Cập nhật GDD khi PD-042/043 được chấp nhận; ghi rõ quyền dùng mạng. |
| Online campus (01–10) dùng chung tầng mạng nhưng chưa thiết kế. | `NetTransport`, `NetSession`, `RoomService` tách khỏi bóng rổ để tái dùng. |

## 11. Quyết định của owner (2026-11-15)

1. **Máy chủ:** owner cung cấp sau. Tới lúc đó phát triển và thử trên localhost/LAN (N0–N3); N5 chờ máy chủ.
2. **Định danh:** chưa cần, làm sau. N4 (định danh, Elo, bảng xếp hạng) hoãn; online dùng tên trong phiên.
3. **Elo khi có NPC lấp chỗ:** không tính.
4. **Thứ tự:** phòng tối giản trước (mã phòng + danh sách người, chưa đi lại, chưa chat), rồi bóng rổ online (N1–N3),
   sau cùng mới mở rộng thành online campus đầy đủ (màn 01–10: thấy nhau đi lại, chat, giờ thật).
