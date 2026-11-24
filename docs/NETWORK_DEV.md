# Network development (G1)

How to run the game server and several clients on one machine, and how to reach a local server from a Web build
through a Cloudflare quick tunnel. Design: PD-047 in [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md); code:
[ARCHITECTURE.md](ARCHITECTURE.md), "Network spike". Commands run from the repository root; use the full path of the
Godot 4.7.2 editor if `godot` is not on `PATH` (on macOS: `/path/to/Godot.app/Contents/MacOS/Godot`).

## What it does (G1, rooms since G2b, chat since G2c)

- A headless Godot server (`game/scenes/net/server_main.tscn`) accepts WebSocket clients, spawns one placeholder
  figure per player at the gate A spawn point, and decides every position: a step longer than walking speed allows is
  cut.
- A client connects only when the game is started from the title screen (**Bắt đầu**). Running `main.tscn` directly
  and every test suite stay offline. Without a server the **connection screen** opens ("Không kết nối được máy chủ"):
  **Thử lại** connects again, **Xem thử trường (không lưu)** lets the player walk the campus with "Ngoại tuyến" in the
  room's place. The same screen opens when an open connection drops (since 2026-11-24).
- Once connected, the **room screen** (Chọn phòng) opens: type a display name (2–16 characters, remembered in
  `user://settings.cfg`), then **Vào phòng** (the shared room UIT), **Vào phòng bạn** with a 6-character code, or
  **Tạo mã phòng** for a new private room. At most 20 players per room. The joined room shows top-left
  ("Phòng K7F2QA · 8/20 người", **Sao chép mã**); players in other rooms are not shown.
- Other players appear as the player placeholder sprite and move smoothly (about 100 ms behind), with their name on a
  tag above the head; your own figure shows "Bạn".
- **Chat** (G2c): **T** or **Enter** opens the field in the bottom-left box (the player stands still while typing),
  **Enter** sends and keeps it open, **Enter** on an empty field or **Esc** closes it. Messages reach your room only and
  show in the box and in a bubble over the sender for 4 s. The server refuses messages over 120 characters and more
  than one a second (a green "Hệ thống" line says why), masks the words in `game/data/chat/blocked_words.txt`, and
  announces "X đã vào phòng" / "X đã rời phòng".

- **Character** (G4): the first login of an account opens the character creator (Figma 56:85: hair, colours, skin,
  top, bottom, display name, major). **Tiếp tục** saves the profile on the server; later logins skip it. Every
  player sees the others' looks.
- **First quest and progress** (G5a): the server keeps each account's quest step and items (`players.progress_json`,
  schema 2; an older `uiters.db` is migrated in place when the server opens it). The client sends each quest event that
  moved its quest on; the server replays it on its own copy and answers with its progress, so a client that went
  wrong is put right. Receiving the student card adds the lanyard and the UIT polo is put on; both are stored in the
  look and the others see them at once. Inside Tòa A a player is hidden from the room and sends no position. Logging in
  again restores the step and the items; the player always starts at the gate spawn.
- **Wardrobe** (G5b): **I** opens "Thẻ SV & Tủ đồ". **Lưu** sends the look with the G4 profile message; the server
  allows only owned clothes and accessories (the UIT polo, the freshman cap), keeps the lanyard with the card, and
  shows the new look to the room at once.
- **Login** (G3): after **Bắt đầu** the login screen (Figma 56:42) opens before the room screen. The Web build signs in
  with Google; only verified `@gm.uit.edu.vn` accounts get in. A desktop build cannot show Google's sign-in, so it logs
  in with a name, and only on a server started with `--dev-login`. The server keeps one account per Google account in
  SQLite (`players`); the name typed on the room screen is saved to it. One window per account at a time.

## Accounts and Google sign-in (G3)

- **Database:** SQLite through the `godot-sqlite` addon (v4.9, MIT, `game/addons/godot-sqlite/`; the repository keeps
  only the debug libraries for macOS, Windows and Linux and the Linux release library, because only the server uses
  it). The file is `user://uiters.db` beside the server (on macOS `~/Library/Application Support/Godot/app_userdata/
  University Pixel Life/uiters.db`), or `-- --db /path/file.db`. Back it up by copying the file while the server is
  stopped.
- **OAuth client:** Google Cloud project `uiters`, Google Auth Platform → Clients → "Uiters Web" (Web application).
  Its client ID is the project setting `uiters/auth/google_client_id`; the server may override it with
  `-- --google-client-id ID`. The client secret is not used and is stored nowhere. Authorised JavaScript origins:
  `http://localhost:8060`, `http://localhost` and the hosted build `https://uiters.vinci-048.tech` (G11, [DEPLOYMENT.md](DEPLOYMENT.md)).
- **Testing mode:** the OAuth app is in "Testing", so only the test users listed under Google Auth Platform →
  Audience can sign in (the owner's UIT account is there). To let every UIT student in, complete Branding and press
  **Publish app**; the `openid email profile` scopes need no Google review.
- **How the server checks a token:** it downloads Google's public keys (`https://www.googleapis.com/oauth2/v3/certs`,
  cached for the `max-age` Google sends) and checks the RS256 signature, `iss`, `aud` (the client ID), `exp` (60 s
  skew), `hd = gm.uit.edu.vn` and a verified `@gm.uit.edu.vn` email. The server needs internet access for the keys.
- **Dev login:** `--dev-login` lets anyone log in with a bare name (account `dev:<name>`). Never use it on a server
  other people can reach; a release export ignores it.

## Server address

The client picks the first of:

1. the command line: `-- --server ws://HOST:PORT` (desktop);
2. the page URL of a Web build: `index.html?server=wss://HOST` (Web);
3. the project setting `uiters/network/server_url`, which is `ws://127.0.0.1:9080` for development.

The server listens on `-- --port N` (default 9080).

## 1. Run the server

```sh
godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080 --dev-login
```

It prints `NetServer: listening on port 9080 (dev login on)`. Drop `--dev-login` to allow Google sign-in only (desktop
windows then cannot log in). Stop it with Ctrl+C.

## 2. Run two clients

Open two game windows. Each starts on the title screen; press **Bắt đầu** in both.

```sh
godot --path game
```

```sh
godot --path game
```

Each window shows "Đã kết nối máy chủ" and the login screen: type a name in "Tên (dev)" and press **Vào (dev)** (each
window its own name), then the room screen opens. To share a private room: in window 1 type a name and
press **Tạo mã phòng**; the code shows top-left (**Sao chép mã** copies it). In window 2 type another name, enter the
code and press **Vào phòng bạn**. Each window then shows the other player's figure at the gate. Walk in one window and watch the
figure move in the other. Press **T** in one window, type a message and press **Enter**: both windows show it in the
chat box and in a bubble over the sender. A third window in the shared room UIT sees neither the figures nor the chat.
To use another server, add `-- --server ws://HOST:PORT` to each command.

From the editor: **Debug → Customize Run Instances**, enable 2 instances, then F5.

## 3. Web build through a tunnel

A page served over `https` may only open `wss://` sockets. A Cloudflare quick tunnel gives the local server a
temporary `wss://` address without an account.

1. Install `cloudflared` (it is not part of the repository; on macOS `brew install cloudflared`).
2. Start the server (step 1), then in another terminal:

   ```sh
   cloudflared tunnel --url http://localhost:9080
   ```

   It prints an address such as `https://random-words.trycloudflare.com`. The WebSocket address is the same host with
   `wss://`.
3. Export the Web build (export templates for Godot 4.7.2 must be installed):

   ```sh
   godot --headless --path game --export-release "Web" ../builds/web/index.html
   mkdir -p builds/web/opening
   cp game/web/opening/hero.webp game/web/opening/wordmark.png game/web/opening/uit_logo.png builds/web/opening/
   cp game/assets/ui/title/ui_title_flag_yard_v01.png builds/web/opening/title.png
   ```

   The `opening/` files are the loading screen's pictures (`deploy/deploy.sh` copies them too). Without them the page
   still loads, with a plain progress screen.

4. Serve it over HTTP and open it with the server in the query:

   ```sh
   python3 -m http.server 8060 --directory builds/web
   ```

   `http://localhost:8060/index.html?server=wss://random-words.trycloudflare.com`

   Without a tunnel, a local page can use the server directly: `http://localhost:8060/index.html?server=ws://127.0.0.1:9080`.
5. Open a second tab (or a desktop client with `-- --server wss://random-words.trycloudflare.com`) and check that the
   two players see each other.

Checked on 2026-11-16 (macOS, `cloudflared` 2026.11.0): a Web tab and a desktop window joined through the tunnel and saw
each other. A quick tunnel is for testing only: its address changes every time and it has no uptime guarantee. Hosting is G11:
the "Web Hosted" export finds its server on its own page (`wss://<host>/ws`) and runs on the VPS, see
[DEPLOYMENT.md](DEPLOYMENT.md).

## Automated check

`game/tests/net_test.gd` runs a real WebSocket server and two clients in one process (each client on its own
`MultiplayerAPI` branch) and checks spawn, position sync, interpolation, the speed limit and a disconnect:

```sh
godot --headless --path game --fixed-fps 60 --script res://tests/net_test.gd
```

`net_rooms_test.gd` covers the rooms (G2b); `chat_test.gd` covers chat between three clients (room-only delivery, the
length and rate limits, the word filter, names, join and leave lines); `chat_panel_test.gd` covers the chat box in the
shell against a real server. `progress_test.gd` covers the first quest's progress (G5a): the schema 2 migration,
replayed events, the lanyard and polo seen by another client, `away`, and logging in again.

## 4. Google sign-in on the Web build

1. Start the server (step 1; `--dev-login` is optional) and export the Web build (section 3, its export command).
2. Serve `builds/web` on port 8060 (section 3, step 4) and open `http://localhost:8060/index.html?server=ws://127.0.0.1:9080`
   in a normal browser (Chrome, Safari, Edge). Use `localhost`, not `127.0.0.1`: only the registered origin works.
   The built-in browser of the Claude desktop app blocks Google's sign-in popup.
3. Press **Bắt đầu**, then Google's **Đăng nhập bằng Google** button in the panel, and pick a test-user UIT account.
   The room screen opens with the Google name filled in (empty if it is longer than 16 characters).

Checked on 2026-11-16: the owner's UIT account signed in from the owner's default browser, the room screen opened, and the server stored one
`google:` account in SQLite.

## Known limits (G1)

- The server checks speed only, not walls: it has no campus collision.
- The server trusts that a reported quest event happened (it only checks that it is the current step): it has no
  world to check a conversation or a visit against.
- Interiors are private: players inside Tòa A do not see each other (G5a).
- The local player is never corrected by the server (prediction and reconciliation come with online matches, G9).
- Leaving for the title screen closes the connection; Bắt đầu connects again as a new player.
- Several game windows on one machine all use the same server; a test suite that presses Bắt đầu also tries
  `ws://127.0.0.1:9080`, so do not leave a development server on 9080 while running the suites.

## 5. Thử đối kháng online trên một máy (G9; nhìn ngang 1v1 từ G8R)

1. Server: `godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080 --dev-login`
2. Hai cửa sổ client: `godot --path game`. Mỗi cửa sổ đăng nhập một tên khác nhau, cùng vào phòng UIT.
   Muốn thử đường truyền chậm thì thêm `-- --net-lag-ms 200` (100 ms mỗi chiều) cho một hoặc cả hai cửa sổ; thử 100 đến 200.
3. Cả hai đi tới sân bóng rổ sau tòa C, bấm E → Chơi Đối kháng → Bạn bè 1v1. Người vào trước là chủ trận.
4. Cả hai bấm Sẵn sàng, chủ trận bấm Bắt đầu. Trận 60 giây; hòa thì hiệp phụ 15 giây.
5. Phím: A/D chạy, W (↑, Space, L) nhảy, J giữ rồi thả để ném (chạm nhanh là giả ném), K cướp, Shift lướt, I siêu ném, Esc tạm dừng (trận vẫn chạy).
6. Cần kiểm tra:
   - **Nhảy chặn:** một người ném, người kia nhảy sát; cả hai cửa sổ thấy "CHẶN!", bóng bật ra, màn rung nhẹ.
   - **Cướp:** đứng trước người đang dẫn bóng rồi bấm K; hụt thì người cướp khựng lại.
   - **Siêu ném:** khi ô Siêu ném đầy và ghi "SIÊU NÉM sẵn sàng · I", bấm I; bóng có vệt lửa và vào rổ.
   - **Chip "Online · N ms"** ở góc phải trên. Bật `--net-lag-ms 200` thì số tăng, động tác của mình vẫn nhạy.
   - **Gõ chat** (T hoặc Enter) trong trận.
7. Hết trận: màn kết quả hiện Elo trước/sau (hai người mới: +16 / −16) và BXH Elo. Mở lại menu sân: thẻ Đối kháng hiện Elo mới.
8. Rớt mạng: đóng một cửa sổ giữa trận; NPC chơi thay. Mở lại trong 30 giây, đăng nhập cùng tên, vào phòng UIT: được đưa lại vào trận.
   Quá 30 giây: người đó thua, Elo đổi.
9. Người thứ ba đứng ở sân chọn Bạn bè 1v1 khi sân đang có trận: nhận thông báo và vào xem.

## 6. Thử menu và bạn bè trên một máy (G10)

1. Server và hai cửa sổ như mục 5 (tên ví dụ: Minh Khoa và Bao Ngoc), cùng vào phòng UIT.
2. Cửa sổ 1: **Esc** mở menu ở tab Thẻ SV & Tủ đồ; bấm các tab; **M** mở thẳng Bản đồ; góc trên phải có giờ Việt Nam, buổi và % khám phá.
3. Cửa sổ 1, tab **Bạn bè**: gõ `Bao Ngoc` vào ô Thêm bạn, bấm Gửi lời mời. Tên hiện dưới "Đã gửi"; cửa sổ 2 nhận thông báo.
4. Cửa sổ 2, tab Bạn bè: tên hiện dưới "Lời mời (1/10)". Bấm Chấp nhận: cả hai thấy nhau trong "Bạn bè (1/50)" với chấm xanh và "Phòng UIT".
5. Thử trùng: gửi lại lời mời cho người đã là bạn, hoặc gửi chéo khi đang có lời mời chờ: thông báo từ chối, không có dòng mới.
6. Chọn bạn trong danh sách: **Mời vào trận** (bạn nhận thông báo rủ ra sân) và **Xóa bạn**.
7. Đóng cửa sổ 2: ở cửa sổ 1 bạn chuyển sang chấm xám "Ngoại tuyến". Mở lại, đăng nhập cùng tên, tạo phòng riêng: hiện "Phòng riêng" (không có mã).
8. Phòng chờ trận (mục 5 bước 3): bạn bè cùng phòng đứng đầu danh sách mời, ghi "Bạn bè · đang rảnh".
9. Từ chối một lời mời rồi gửi lại ngay từ phía người bị từ chối: phải chờ 10 phút. Gửi và hủy liên tục 4 lần: lần thứ tư bị chặn.

## 7. Thử các sửa đổi audit Sprint 0 và 1 (24/11/2026)

1. **Không có server:** tắt server rồi chạy `godot --path game`, bấm Bắt đầu. Bảng "Không kết nối được máy chủ" hiện
   với hai nút. Bấm **Thử lại** khi server vẫn tắt: bảng ở lại. Bật server (mục 1), bấm **Thử lại**: màn đăng nhập mở.
2. **Xem thử:** lặp lại bước 1 nhưng bấm **Xem thử trường (không lưu)**: đi lại được, góc trên trái ghi "Ngoại tuyến ·
   Không lưu tiến độ" (sau khi thẻ nhiệm vụ thu về chip).
3. **Rớt mạng:** đang ở trong phòng, tắt server (Ctrl+C): bảng "Mất kết nối máy chủ" hiện, nhân vật đứng yên.
4. **HUD:** vào phòng. Thẻ nhiệm vụ mở ở góc trên trái khoảng 4 giây, rồi thu thành chip nằm dưới bảng phòng. Không
   có thanh emote. Mở menu (Esc) hoặc bản đồ (M): bảng phòng ẩn.
5. **Toast:** qua cổng A: "Đã có bản đồ: nhấn M" hiện ngay dưới bảng đồng hồ, có tiếng chuông nhỏ.
6. **Điểm chơi:** làm xong "Trở thành Uiter" trong tòa A: có tiếng nhạc ngắn, dấu "!" hiện trên đàn piano và toast
   "Bản đồ (M) có các điểm chơi". Ra ngoài: mũi tên mép màn chỉ tới điểm chơi gần nhất chưa ghé. Mở bản đồ: bốn ô
   vuông xanh, chú giải có "Điểm chơi". Đăng nhập lại bằng tài khoản đó: không còn thẻ nhiệm vụ và không có mũi tên.
7. **Phím debug:** vào Ném bóng, lăn chuột và bấm P, F, −; rời sân: campus vẫn 1:1, không có lớp màu hồng.
8. **Phóng hình (Sprint 2):** kéo cửa sổ game nhỏ hơn 1280×720: game lấp chiều cao cửa sổ thay vì co về 640×360 ở
   giữa. Kéo to lại: về 2×, pixel đều. Ở màn tiêu đề, **Toàn màn hình** bật và tắt chế độ toàn màn hình.
9. **Bản đồ (Sprint 2):** mở bản đồ (M) rồi đi lại: không giật; ra khỏi tòa A không khựng.
10. **Mở đầu (Sprint 3):** màn tiêu đề ghi **UITERS** trên bảng gỗ, nền là cổng A lia chậm; bảng tên rơi xuống, phụ đề
   tự gõ, thỉnh thoảng một vệt sáng chạy qua chữ. Bấm **Bắt đầu**: hai dải tối đóng lại rồi game mở. Màn đăng nhập
   hiện trên cảnh game, không còn cổng vẽ bằng khối.
11. **Tòa A (Sprint 3):** vào tòa A: sàn đá mài, tường có chân tường, thảm xanh từ cửa tới quầy; An và Huy cao bằng
   nhân vật của bạn (16×32), mặc áo UIT.
12. **Lớp học (Sprint 3):** vào lớp CLC: sàn gạch bóng có ron, tường trước có chân tường, cửa sổ có khung và vệt
   sáng, rèm có nếp. Ngồi vào ghế, bấm **Vào học ngay**: câu 1 hiện ngay. Chọn một đáp án: ba ô còn
   lại chuyển xám đặc, không trong suốt. Hai người cùng ngồi: phải cả hai bấm, dòng dưới nút ghi "1/2 bạn sẵn sàng".
13. **Thử thách ngày (Sprint 4):** làm xong "Trở thành Uiter": sau dòng "Hoàn thành", góc trên trái có chip **Thử thách**;
   bấm Tab: thẻ "Thử thách hôm nay", "Đã xong 0/3" và ba dòng có tiến độ. Chơi một trò có trong danh sách (ví dụ đấu
   máy bóng đá một trận): về campus thẻ tự mở, dòng đó ghi "· Xong". Xong cả ba: toast "Xong thử thách hôm nay · danh
   hiệu Chăm chỉ" và nhãn **Chăm chỉ** hiện trên bảng tên; người chơi khác trong phòng cũng thấy.
14. **Trận đấu máy (Sprint 4):** đấu máy bóng rổ hoặc bóng đá khi đang online, rồi chạy
   `python tools/playtest_report.py --db <đường dẫn uiters.db>`: trận vừa chơi có trong bảng "Đấu với máy".
15. **Lớp học C7:** các bước chơi thử ở [CLASSROOM.md](CLASSROOM.md) mục 14.3: Sổ điểm ở sảnh chờ, "Đã lưu" và bảng xếp
   hạng ở màn kết quả, tổng tuần cộng dồn.
16. **Lớp học C4:** các bước chơi thử hiệp 2 ở [CLASSROOM.md](CLASSROOM.md) mục 14.4.
17. **Lớp học C6:** các bước chơi thử thầy Biến, câu vàng, điểm danh và bục ở [CLASSROOM.md](CLASSROOM.md) mục 14.5.
18. **Âm thanh:** bấm và di chuyển giữa các nút có tiếng; Ném bóng có tiếng ném, chạm vành, vào lưới. Thanh "Hiệu ứng"
   trong Cài đặt chỉnh được âm lượng các tiếng này.
