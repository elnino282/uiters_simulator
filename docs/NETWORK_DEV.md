# Network development

How to run the game server and several clients on one machine, and how to reach a local server from a Web build
through a Cloudflare quick tunnel. Design: PD-047 in [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md); code:
[ARCHITECTURE.md](ARCHITECTURE.md). Commands run from the repository root; use the full path of the
Godot 4.7.2 editor if `godot` is not on `PATH` (on macOS: `/path/to/Godot.app/Contents/MacOS/Godot`).

## What it does

- A headless Godot server (`game/scenes/net/server_main.tscn`) accepts WebSocket clients, spawns one figure per
  player at the gate A spawn point, and decides every position. Each player has a distance budget that refills at
  walking speed with tolerance (180 px/s) and saves up at most 49 px (`NetMovementRules.refill`), so sending more
  positions never moves it faster; a longer step is cut. The first position a player reports on the campus is taken
  within 160 px (`FIRST_REACH`) of where the server holds it or of the gate spawn, and moved that close when it is
  further off. When a player leaves a room, by changing room or because its connection ended, the server holds where it
  stood for its account for a day (`POSITION_HOLD_SECONDS`, persisted in `position_holds.json` beside the database by
  `PositionHolds` via atomic temp+rename writes: flushed every `POSITION_HOLD_FLUSH_SECONDS` = 30 s when dirty,
  every 5 s while a deploy's notice is on, and in `NetServer.stop()`; never stores peer IDs, session tokens, or `placed` flags; uses Unix expiry timestamps so offline
  holds never extend across restarts), so it appears there in the next room or after a server restart. SIGTERM ends
  the process without `stop()` (TB-11), so a deploy or a crash loses the movement since the last flush. In another room on the same connection it just walks on, with no
  first position to claim, so changing rooms moves nobody. A position that is not a number is ignored, and a level the server does not know counts as a private
  interior.
- A client connects only when the game is started from the title screen (**Bắt đầu**); it gives the WebSocket
  handshake and the protocol hello 10 s each (Godot's default of 3 s stays on the server). Running `main.tscn` directly
  and every test suite stay offline. Without a server the **connection screen** opens ("Không kết nối được máy chủ"):
  **Thử lại** connects again, **Xem thử trường (không lưu)** lets the player walk the campus with "Ngoại tuyến" in the
  room's place. The same screen opens when an open connection drops, or goes silent: the server sends each logged-in
  player a keepalive every 5 s (`NetServer.KEEPALIVE_SECONDS`, protocol 21), and a client that hears none for 15 s
  (`NetClient.SILENCE_SECONDS`, counted from the login) while the game loop runs closes the connection (NET-13). A player who was logged in and in a room is then
  put back without asking: the screen counts down "Kết nối lại sau n giây… (lần k/8)" while the game connects again
  (after 1, 2, 4, 8, 15, 30, 30 and 30 seconds, two minutes in all, so that a server restart or a deploy is ridden out;
  NET-08; on the Web the browser's `online` event tries at once), logs in again (with the session token the server issued after a Google login, kept in memory; a dev login keeps its
  name) and joins the same room; a step without an answer for 15 s, or an attempt that has not opened after 21 s (`NetClient._opening_stuck`), starts over with the next one (a
  private room by its code; the shared room it was in, `UIT2` included, for 30 s while that has a place, NET-12, then
  wherever there is one). A private room whose last member's connection
  ended stays open for ten minutes (`NetServer.empty_room_grace`, PX-26), so that member, or a friend with its link, can come to it. The open private rooms outlast a server restart the same way:
  their codes are kept in `open_rooms.json` beside the database (`OpenRooms`), and the new server opens them again for ten
  minutes; a code that was not open is refused as ever. A player inside a building stays on its floor where it
  stood: the client keeps the level, sends it again on joining, and the server takes the first position reported there
  within 96 px (`ARRIVAL_REACH`) of one of the level's arrival points (`SharedLevels.arrivals`), its entry or the spot
  held for the player in that level (`connection_screen_test`, Tòa C floor 2). If the login or the room is refused, the login
  screen or the room screen takes over (the room screen says why). After the eighth failed attempt Thử lại is the
  player's again, and picks the session up the same way (same room, floor and place).
- **A silent player in a match**: a dead link closes nothing, and a hidden tab stops the game loop. In a running basketball,
  football, badminton or table tennis match the server closes the connection of a player whose keys have not come for
  5 s (`ServerMatchHub.SILENT_TICKS`), and the seat is held as after any lost connection. Not counted: the time before
  its first keys (the game may still be loading), a match that stands still, and pool, which has a shot clock.
- **One place per account** (NET-07, protocol 21): a login of an account that is online on another connection takes
  the session over. The server tells the old client (`NetLobby._taken_over`), cleans it up as a lost connection (the
  minigame round, the badminton, pool and classroom seats and the shared room are held as after a drop, and the new
  connection gets them back) and closes it 2 s later (`NetServer.TAKE_OVER_CLOSE_SECONDS`; the client closes it on the
  notice). The old client shows "Tài khoản vừa vào ở nơi khác" and does not connect again by itself (no retry
  schedule, no `online` event, no level change): only its Thử lại takes the session back, so two tabs never take it
  from each other on their own. The client still tries a login again on ALREADY_ONLINE ("Phiên trước của bạn chưa
  đóng, đang thử lại…"), which this server no longer sends.
- **Login** (G3): after **Bắt đầu** the login screen opens before the room screen. The Web build and the
  `Android Hosted` app sign in with any Google account (PD-100). A desktop build cannot show Google's sign-in, so it logs in with a
  name, and only on a server started with `--dev-login`. The server keeps one account per Google account in SQLite
  (`players`); the name typed on the room screen is saved to it. One window per account at a time (the newest one).
- **Rooms** (G2b): once logged in, the **room screen** (Chọn phòng) opens (ONB-02: not for a new account, which goes
  from the character creator into UIT, nor for a remembered login, which goes back into its last room): type a display name (2–16 characters,
  remembered in `user://settings.cfg`), then **Vào phòng** (the shared room UIT), **Vào phòng bạn** with a 6-character
  code, or **Tạo mã phòng** for a new private room. At most 20 players per room; when the shared room is full the
  next player lands in "Phòng UIT chung 2" (`UIT2`, then `UIT3`…), which closes when it empties. A player whose
  connection ended in one of them and who asks for the shared room within 30 s goes back to that one while it has a
  place (`NetServer.ROOM_HOLD_SECONDS`, NET-12); it holds no place against others. A player whose name
  someone in UIT already has (case and look-alike letters ignored) lands in `UIT2` the same way; a private room refuses
  it with "Tên đã có người dùng trong phòng". The joined room shows top-left
  ("Phòng K7F2QA · 8/20", **Chép link**; a build with no Web page to link to has **Sao chép mã**); players in other rooms are not shown.
- Other players appear with their own look and move smoothly (75 to 250 ms behind, as the connection needs), with their name on a tag above
  the head; your own figure shows "Bạn".
- **Esc → Cài đặt → Hiện ping và FPS** (off by default) shows "Ping 45 ms · 60 FPS" at the bottom centre: the way to
  the server and back, measured every 2 s in a room.
- **Chat** (G2c): **T** or **Enter** opens the field in the bottom-left box (the player stands still while typing),
  **Enter** sends and keeps it open, **Enter** on an empty field or **Esc** closes it. Messages reach your room only and
  show in the box and in a bubble over the sender for 3–8 s (longer lines longer). The server refuses messages over
  120 characters and, past three at once, more than one a second on average per account, across room changes and
  reconnects (the line stays as "Chưa gửi" with the reason, Gửi lại and Bỏ), masks the words in `game/data/chat/blocked_words.txt`, and
  announces "X đã vào phòng" / "X đã rời phòng".
- **Server limits against abusive clients** (SEC-H1, SEC-M1, SEC-M6, SEC-L1, SEC-L2): text longer than four times
  its limit is refused before any work (chat and whispers over 480 characters, join and profile names over 64, join
  codes over 24, a dev login name over 64, other login values over 8192, a look over 4096). `SceneMultiplayer`
  `server_relay` is off: clients reach only the server. A connection must log in within five minutes
  (`NetServer.LOGIN_DEADLINE_SECONDS`, checked with each keepalive round; the login screen opens only once connected) and gets room information only after login.
  Logins per connection: five at once, then one every two seconds, one at a time; after ten refused or held back the
  connection is closed. Accepted joins per account: ten at once, then one every two seconds (refused ones cost
  nothing there; one over the limit gets no answer). Joins asked for, refused ones included: thirty at once, then five a
  second (`JOIN_TRY_RATE`), because checking the name is the costly part. Database requests per account (`NetServer.may_query`: friends list,
  friend request, letters, letter sent or heard, rating, Elo board, profile save and mini-card, block, unblock, report
  of private messages): twenty at once, then two a second; one held back is dropped (a friend request or a letter
  answers "too fast", the Elo board a notice to wait). Blocking someone already blocked only repeats the event. Requests past a limit are dropped
  without a new refusal value, so the protocol is unchanged.
- **Character** (G4): the first login of an account opens the character creator (hair, colours, skin, top, bottom,
  display name, major). **Tiếp tục** saves the profile on the server; later logins skip it. Characters are 24×32
  paperdolls (`char_paperdoll_v04`, PD-078). Every player sees the others' looks.
- **First quest and progress** (G5a): the server keeps each account's quest step and items (`players.progress_json`;
  an older `uiters.db` is migrated in place when the server opens it). The client sends each quest event that moved its
  quest on; the server replays it on its own copy and answers with its progress, so a client that went wrong is put
  right. A talk, visit or photo counts only when the player's server figure is in the target's level and within
  128 px of it (photos 256 px; `ServerProgress.SPOTS`, read off the level scenes and kept equal to them by
  `progress_test`), SEC-M4. Receiving the student card adds the lanyard to the saved look and the room sees it at
  once. Huy's polo and cap are stored in the inventory and can be equipped through a profile save. Logging in again
  restores the step and the items; the player always starts at the gate spawn.
- **Interiors** (PD-050): the levels listed in `game/data/net/shared_levels.tres` (Tòa A floors 1 and 2, the Tòa C
  classroom and floors, the Tòa B floors) are shared: players of the same room inside them see each other, and the server keeps their positions
  inside the level's bounds. Any other interior is private: the player is hidden from the room and sends no position.
- **Wardrobe** (G5b, G12): **I** opens Tủ đồ (the second tab of the **Esc** menu). Closing it sends the look
  with the profile message; the server allows only items the account owns, keeps the lanyard with the card, and shows
  the new look to the room at once.

## Accounts and Google sign-in (G3)

- **Database:** SQLite through the `godot-sqlite` addon (v4.9, MIT, `game/addons/godot-sqlite/`; the repository keeps
  only the debug libraries for macOS, Windows and Linux and the Linux release library, because only the server uses
  it). The file is `user://uiters.db` beside the server (on macOS `~/Library/Application Support/Godot/app_userdata/
  University Pixel Life/uiters.db`), or `-- --db /path/file.db`. Back it up by copying the file while the server is
  stopped.
- **OAuth clients:** Google Cloud project `uiters`, Google Auth Platform → Clients, two Web application clients. The
  server picks one and sends it to the client with `auth_info` (`NetConfig.google_client_id`):
  - "Uiters Web", the project setting `uiters/auth/google_client_id`, used by a release build. Authorised JavaScript
    origin: only the hosted build `https://uiters.vinci-048.tech` (G11, [DEPLOYMENT.md](DEPLOYMENT.md)).
  - "Uiters Dev (localhost)", the project setting `uiters/auth/google_client_id_dev`, used by every debug build (the
    editor, `godot --headless` from a checkout). Origins: `http://localhost:8060` and `http://localhost`.

  `-- --google-client-id ID` overrides both. The client secrets are not used and are stored nowhere. A page served from
  `localhost` signs in only against a debug server, so the staging tunnel (`deploy/ctl.sh tunnel`, a release server)
  cannot finish a Google sign-in; check sign-in on the public site.
- **Who can sign in:** any Google account. Google Auth Platform → Audience must be **External**; Branding holds the home
  page and `https://uiters.vinci-048.tech/privacy.html`; the scopes stay `openid email profile`, which need no Google
  review. Google's test-user list does not limit an app with only these scopes; confirm with an account that is not on it.
- **Android:** the app asks for a token for "Uiters Web" too, so the server checks one client ID. Google also needs an
  OAuth client of type Android in the same project, with the package `com.uiters.simulator` and the SHA-1 of the signing
  key ([DEPLOYMENT.md](DEPLOYMENT.md) §8).
- **How the server checks a token:** it downloads Google's public keys (`https://www.googleapis.com/oauth2/v3/certs`,
  cached for the `max-age` Google sends) and checks the RS256 signature, `iss`, `aud` (the client ID), `exp` (60 s
  skew), that Google verified the email and that the token carries the `nonce` the server sent this connection with
  `auth_info` (PD-109: 32 random bytes in hex, one per connection, used up by a Google login that succeeds; the Web page
  passes it to `google.accounts.id.initialize`, the Android plugin to `GetSignInWithGoogleOption`). A token copied from
  someone else's login is refused as a bad token on any other connection. The `hd` claim and the email's domain only decide whether the student number
  comes from the email (UIT) or is made up (`YY99xxxx`). The server needs internet access for the keys.
- **Sessions (PD-088, SEC-L2):** after each login the server sends that client a random session token and keeps only its
  SHA-256 in the `sessions` table. A login with the token swaps it for a new one, which the client saves in its place;
  the old token is still accepted for one more login within 120 s (`ServerLogin.GRACE_SECONDS`, a reconnect whose new
  token was lost with the connection), then never again. A token expires 30 days after its last use, and every token of
  a session 90 days after the Google or dev login it started from (`SESSION_MAX_DAYS`). The Web build saves the token in
  `user://settings.cfg` (IndexedDB in the browser) and logs in with it on the next press
  of the boot screen, straight back into the last room (the connection screen says "Đang đăng nhập…" meanwhile; the room
  screen opens instead when that room is closed or none is remembered); an expired token is forgotten and the login screen
  opens without an error line; a token refused because the database does not answer is kept for the next start. Desktop builds do not save it
  (`GameShell.persist_session`), so several dev windows on one machine never share a login. **Đăng xuất** deletes the
  session on the server and on the device; **Đăng xuất mọi nơi** (Cài đặt → Quyền riêng tư, asked twice) deletes every
  session of the account, so no other device logs in with its token, then logs this device out the same way. Protocol version: see `NetProtocol.VERSION`; server and Web build go out
  together.
- **No answer (UI-02):** a login, a saved session, a join or a new character that the server does not answer within 15
  seconds (`OnlineScreensWiring.ANSWER_SECONDS`) gives the screen's buttons back with "Máy chủ chưa trả lời. Thử lại?"
  (for a saved session, the connection screen's Thử lại and Xem thử trường); an answer that comes later still counts.
- **Dev login:** `--dev-login` lets anyone log in with a bare name (account `dev:<name>`). Never use it on a server
  other people can reach; a release export ignores it.

## Server address

The client picks the first of:

1. the command line: `-- --server ws://HOST:PORT` (desktop);
2. the page URL of a Web build: `index.html?server=wss://HOST` (the "Web" export only: the "Web Hosted" export ignores
   `?server=` and always uses its own page's `/ws`);
3. the project setting `uiters/network/server_url`, which is `ws://127.0.0.1:9080` for development.

The server listens on `-- --port N` (default 9080).

The public server has a second address (`uiters/network/fast_url`, PD-126), which `NetClient` uses instead of
`wss://uiters.vinci-048.tech/ws` unless that one opened first at the start. It is used only when the address picked above
is that one (`uiters/network/fast_url_of`), never by a local or staging build. Setup: [DEPLOYMENT.md](DEPLOYMENT.md) §12.

## 1. Run the server

Once per clone or worktree, import the project first. Git ignores `game/.godot`, and without it the scripts do not parse
and the server never listens:

```sh
godot --headless --path game --editor --quit
```

Then start the server:

```sh
godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080 --dev-login
```

It prints `NetServer: listening on port 9080 (dev login on)`. Drop `--dev-login` to allow Google sign-in only (desktop
windows then cannot log in). `--class-demo` makes every classroom lesson use the 15 fixed questions in
`data/minigames/classroom/demo_lesson.json` without saving scores or granting rewards. A multiplayer quiz uses
the same fixed first 15 questions in demo mode and draws its playoff questions from the packaged bank.
Stop the server with Ctrl+C.

For a local quiz, use two to four clients as in section 2 and follow the classroom steps in
[PLAYTEST.md](PLAYTEST.md). The server needs the bundled SQLite extension for local logins. If it reports
that the extension is missing, check for an untracked `game/addons/godot-sqlite/.gdignore` hiding it.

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
press **Tạo mã phòng**; the code shows top-left (**Sao chép mã** copies it; the hosted Web build has **Chép link**, a `#room=CODE` link). In window 2 type another name, enter the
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
   cp game/assets/ui/boot/ui_logo_uit_mark_v02.png builds/web/opening/logo.png
   ```

   `opening/logo.png` is the loading screen's logo (`deploy/deploy.sh` copies it too). Without it the page still
   loads, with a plain progress bar. The page also links `manifest.webmanifest` (a phone's "add to home screen"), which
   only `deploy/build.sh` copies: a local build logs one 404 for it and works the same.

4. Serve it over HTTP and open it with the server in the query:

   ```sh
   python3 -m http.server 8060 --directory builds/web
   ```

   `http://localhost:8060/index.html?server=wss://random-words.trycloudflare.com`

   Without a tunnel, a local page can use the server directly: `http://localhost:8060/index.html?server=ws://127.0.0.1:9080`.
5. Open a second tab (or a desktop client with `-- --server wss://random-words.trycloudflare.com`) and check that the
   two players see each other.

A quick tunnel is for testing only: its address changes every time and it has no uptime guarantee. The hosted build
(G11) is the "Web Hosted" export, which finds its server on its own page (`wss://<host>/ws`) and runs on the VPS; see
[DEPLOYMENT.md](DEPLOYMENT.md).

## Automated check

`game/tests/net_test.gd` runs a real WebSocket server and two clients in one process (each client on its own
`MultiplayerAPI` branch) and checks spawn, position sync, interpolation, the movement budget and a disconnect:

```sh
godot --headless --path game --fixed-fps 60 --script res://tests/net_test.gd
```

`net_rooms_test.gd` covers the rooms (G2b); `chat_test.gd` covers chat between three clients (room-only delivery, the
length and rate limits, the word filter, names, join and leave lines); `chat_panel_test.gd` covers the chat box in the
shell against a real server. `progress_test.gd` covers the first quest's progress (G5a): the schema migration,
replayed events, the lanyard and polo seen by another client, `away`, and logging in again. `social_privacy_test.gd`
covers privacy and blocking between three players, and the two-player demo of `PLAYTEST.md`. `net_abuse_test.gd`
covers the limits against abusive clients and `net_anti_cheat_test.gd` the movement budget, first positions, piano
notes and NPC match checks. `fuzz_server_test.gd` sends the server valid, altered and nonsense requests in any order, from
fixed seeds (`-- --rounds 200 --seed 7` runs others): no script error, and nothing left of a peer that is gone.

## 4. Google sign-in on the Web build

1. Start the server (step 1; `--dev-login` is optional) and export the Web build (section 3, its export command).
2. Serve `builds/web` on port 8060 (section 3, step 4) and open `http://localhost:8060/index.html?server=ws://127.0.0.1:9080`
   in a normal browser (Chrome, Safari, Edge). Use `localhost`, not `127.0.0.1`: only the registered origin works.
   The built-in browser of the Claude desktop app blocks Google's sign-in popup.
3. Press anywhere on the boot screen ("Nhấn để bắt đầu"), then Google's **Đăng nhập bằng Google** button in the panel,
   and pick a Google account, UIT or not. A new account gets the character creator with the Google name filled in (empty
   if it is longer than 16 characters), then enters the room UIT; a known one gets the room screen. The server stores
   one `google:` account in SQLite.

## Known limits

- The server checks speed only, not walls: it has no campus collision. In a shared interior it also keeps the
  position inside the level's bounds.
- The server checks only that a reported quest event happened near its target (`ServerProgress.SPOTS`), not that the
  conversation took place. For Ném bóng it replays the recorded throws and saves its own count (PD-108); for the piano
  every claimed hit must match a note the client sent during the round. The summary of a match against the computer is
  the client's word within the plausibility checks (`ScoreGame.is_possible`, PD-056).
- On the campus and in interiors the local player is never corrected by the server; a step the server cuts changes
  only what the others see. Online versus matches are different: the server runs the match and the client predicts
  its own movement and reconciles with the server's snapshots (PD-055, `MatchClient`).
- Logging out (Esc → Cài đặt → Đăng xuất, pressed twice, or Đăng xuất on the room screen) ends the session, closes the
  connection and returns to the title screen; **Bắt đầu** connects again and asks for a login.
- Several game windows on one machine all use the same server; a test suite that presses Bắt đầu also tries
  `ws://127.0.0.1:9080`, so do not leave a development server on 9080 while running the suites.

## 5. Online versus on one machine (G9; side-view 1v1 since G8R)

1. Server: `godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080 --dev-login`
2. Two client windows: `godot --path game`. Each window logs in with a different name and joins the room UIT.
   To try a slow connection, add `-- --net-lag-ms 200` (100 ms each way) to one or both windows; try 100 to 200.
3. Both walk to the basketball court behind Tòa C and press E → Chơi Đối kháng → Đấu tại sân. The first to join hosts
   the match.
4. Both press Sẵn sàng and the host presses Bắt đầu. A match lasts 60 seconds; a tie plays a 15-second overtime,
   repeated until one side leads (`match_seconds`, `overtime_seconds` in `MatchParams`).
5. Keys: A/D run, W (↑, Space, L) jump, hold J and release to shoot (a quick tap is a pump fake), K steal, Shift dash,
   I super shot, Esc pause (the match keeps running).
6. Check:
   - **Jump block:** one player shoots and the other jumps close by; both windows show "CHẶN!", the ball bounces off
     and the screen shakes slightly.
   - **Steal:** stand in front of the ball handler and press K; a miss leaves the stealer off balance for a moment.
   - **Super shot:** when the Siêu ném box is full and reads "SIÊU NÉM sẵn sàng · I", press I; the ball leaves a fire
     trail and goes in.
   - **The "Trễ N ms" chip** (measured delay) at the top right. With `--net-lag-ms 200` it reads about 200 and your own
     run, jump and shot meter still respond at once.
   - **Chat** (T or Enter) during the match.
7. End of the match: the result screen shows Elo before and after (two new players: +16 / −16) and the Elo
   leaderboard. Open the court menu again: the Đối kháng card shows the new Elo.
8. Dropping out: close one window during a match; an NPC plays in its place. Reopen it within 30 seconds, log in with
   the same name and join the room UIT: the player is put back into the match. After 30 seconds that player loses and
   the Elo changes. When both windows drop and neither comes back, the match is cancelled with no Elo change.
9. A third player at the court who picks Đấu tại sân while a match is on gets a notice and watches.

### 5b. Online badminton on one machine (PD-101)

1. Server and two client windows as in steps 1 and 2 above (two different names, both in the room UIT;
   `-- --net-lag-ms 100` or `200` on a window to try a slow connection).
2. Both walk to the same badminton court area west of Tòa B and press E at its sign → Giao hữu. The first to come
   plays the left half and hosts; the second joins the same lobby and plays the right half. One player alone cannot
   start: there is no computer seat.
3. Both press Sẵn sàng and the host presses Bắt đầu. After the 3-2-1 the server's pick serves (the swing key; hold
   toward the net for a short serve). First to 11, win by 2, cap 15.
4. Check:
   - **Timing:** a swing that looks on time in the window hits; with `--net-lag-ms 200` the player's own run, jump and
     swing still answer at once. Right after the other player's stroke the shuttle may slide a little on a slow link.
   - **Fairness:** with `--net-lag-ms 200` on one window only, the other one's chip climbs by up to 100 ms: the server
     holds what it sends to the faster player by the difference (`BadmintonServerMatch.BALANCE_LIMIT`), so both have
     about the same time to answer. The delay comes from the `view_tick` of the clients' input message.
   - **Points:** both windows show the same score; a point never shows in one window and is then taken back.
   - **Pause:** Esc opens the pause; the other window sees the match run on and the paused player stand still.
5. End of the match: both windows show the result with what it brought (ĐRL, a challenge). Đấu lại leads back to the court's
   lobby, where the first to press waits for the other.
6. Leaving: press Esc → Rời trận (xử thua) in one window. The other window reads "… đã rời trận · bạn thắng" and then
   shows the result as a win.
7. Dropping out (NET-04): cut one window's connection for 5 s in the middle of a rally (stop the server's port with a
   firewall rule, or close the window and log in again). The court stands still in both, the other window reads "Đối
   thủ mất kết nối · chờ N giây" counting down from 30; once the window is back in the room it is put back into the
   match on its own half, with the same score, both count 3-2-1 for 2 s (`RESUME_TICKS`), and play goes on. Away for more
   than 30 s (`BadmintonServerMatch.REJOIN_TICKS`), or for more than 60 s in all of the match (`AWAY_BUDGET`), it has
   lost, once the other player is there; with both out of time the match is cancelled. The server keeps a match's result
   for the account for 120 seconds (`ServerBadmintonMatches.MISSED_SECONDS`) and sends it (`ended`, marked `missed`) when the account is back
   in the same room: the card "Trận đã kết thúc" then reads "Bạn bị xử thua vì mất kết nối". Without it (too late,
   another room) the card keeps "lúc bạn mất kết nối".
8. A third player at that court who picks Giao hữu during the match is told "Sân đang có trận".

### 5c. Online pool on one machine (PD-103)

The room’s third `NetMatch` node, `Pool`, was added in protocol 18. Both builds must use the current version.

1. Server and two client windows as in steps 1 and 2 of section 5 (two different names, both in the room UIT;
   `-- --net-lag-ms 100` or `200` on a window to try a slow connection).
2. Both go into Tòa A, up to floor 2, to the same pool table of the game hall, and press E → Giao hữu. The first to
   come hosts; the second joins the same lobby. One player alone cannot start: there is no computer seat.
3. Both press Sẵn sàng and the host presses Bắt đầu. The host breaks, cue ball in hand behind the head string; each
   shot has 30 seconds.
4. Check:
   - **Shot:** the cue goes through the ball at once in the shooter's window and the balls run a moment later in both;
     at rest both windows show the same table, the same groups and the same turn.
   - **Aim:** the other window sees the shooter's cue turn.
   - **Clock:** letting it run out is a foul and gives the other player the cue ball in hand; three in a row forfeit.
   - **Pause:** Esc opens the pause; the match runs on.
5. End of the game: both windows show the result with what it brought and how the game ended. Đấu lại leads
   back to the table's lobby, where the first to press waits; in the next game the other player breaks.
6. Dropping out: close one window while the balls run. The other window reads "… mất kết nối · giữ chỗ thêm N giây" and counts down, the balls
   run to rest and the shot is judged; the shot clock stands while it is the absent player's turn. Reopen the window
   within 45 seconds, log in with the same name and join the room UIT: the match is on screen again with the table as
   it stands. After 45 seconds (90 over all absences in one match) the absent player has lost. With both windows gone until then, the match is dropped and
   not saved. Esc → Rời trận is a loss at once.
7. A third player at that table who picks Giao hữu during the match is told "Bàn đang có trận".

**Does the browser simulate pool as the server does? (QA-03)** Two measures, both read-only:
- **The hash.** `PoolSimHash` runs 100 breaks from a fixed seed and hashes every table at rest. Print it with
  `godot --headless --path game --script res://tests/pool_physics_test.gd -- --hash` on macOS, Windows and the Linux
  server (same commit). In the Web build: open the game in Chrome, wait for the title screen, open DevTools
  (F12 → Console) and type `uitersPoolSimHash()`; the line `Pool sim hash (100 breaks, seed …, Web): <hex> (… ms)`
  appears in the console (the page stalls for a few seconds while it runs). Same hex: the same breaks end bit for bit
  the same. Another hex: the client's balls will be corrected by the server's snapshots.
- **The corrections.** In a debug build (the editor or a debug export), each online shot logs
  `Pool online: shot N, C of M snapshots corrected a ball by more than 1 px (largest D px)` when it ends: M snapshots
  were of a tick this window had already run, C of them moved a ball more than 1 px (or in or out of a pocket). Play
  a few shots with `-- --net-lag-ms 150` on a window against a Linux server: C stays 0 where the hashes agree.

### 5d. Shared private games and ranked courts (PD-115)

Use protocol 34 on all clients and the server. Start the local server and two clients as in sections 1 and 2.
Keep one account in UIT and one in a private campus room. At any of the five sports, open the shared online
page (Bạn bè 1v1 for table tennis, Mã, link, xếp hạng for football), then Tạo phòng. On the other
client use Bạn bè → Nhập mã trận, or accept a friend's invitation. The guest is ready on arrival: start as host.
Verify that room codes and positions stay unchanged. Drop and reconnect as the same account within 45 seconds
for pool or 30 seconds for the other sports. Finish, then have both players request a rematch within 60 seconds.

A table waits ten minutes for its guest (`ServerMatchLobbies.HOLD`), and so does its code. A player who hides the tab or
loses the connection keeps the seat meanwhile: the other page says "Đang chờ … quay lại. Phòng vẫn giữ chỗ." and offers
**Chơi với máy trong lúc chờ**, a game that ends (no result, no loss) when the other one is back. A host nobody has come to
yet has the same button (PX-28). The match starts only with both there. On the
Web a tab hidden while such a table waits stays connected up to ten minutes (`NetClient.HIDDEN_HOLD_SECONDS`, polled every
5 s) and its title calls: "● Gia Bình đang chờ bạn · UITERS". To check: create a table, switch to another tab for over a
minute, let the guest open the link, and come back.

Web links use `#match=CODE` and omit query parameters. A page opened with one skips the room screen: it enters the
shared room and the client takes the seat as soon as the player is free; a refusal leaves the code page open with the
code filled in, and a table that is gone shows "Phòng … của … đã đóng". `#room=CODE` opens the game in that private room.
Use a hosted build with the same backend on both devices. A development-only `?server=` override is not
forwarded. Rotate the code to invalidate shared links. Cancelling an invitation only revokes its acceptance.

In a private game the server marks the guest ready on arrival and takes the host's START as its READY. Local and ranked
games need READY from both. No message changed for this, so it needs no protocol bump.

For ranked games, both players must select Xếp hạng at the same court in the same campus room. Basketball
retains its regular Đấu tại sân lobby, including in-room invites and spectators. Check the per-game top five
and each account's rank. Private codes, links and cross-room invitations always lead to unrated games.

`NetLobby/Matches` handles seating, invitations, votes, boards and table-tennis traffic. Table-tennis inputs
carry round, sequence, simulation tick and packed paddle. Snapshots go out at 20 Hz and on contacts, points,
drops and countdown completion. The HUD warns at 150 ms or after 12 ticks without a snapshot. The other
four sports use separate NetMatch nodes, routed only to their two seats for private games.

For football, also try Đấu tại chỗ in the same room at `loc_football_pitch`. Both seats must be ready.
Check that the right player can jump, kick and spend a super from touch controls. Pausing locally should keep
the clock running. Drop either connection and verify that the server freezes both players and the clock, then
restores the correct seat after login. Compare the final score and per-seat statistics, including a draw.
Ranked matches use the `football` board. Matches against the computer still report `football_npc`.

Run `python3 tools/run_godot_suites.py --godot <editor> --only match_lobbies --only football_online --only pingpong_online --only netcode_test --only net_protocol`.
The simulated links approximate 30, 80, 150 and 250 ms RTT in whole 60 Hz ticks. Check real browser latency separately.

### 5e. Five-a-side football on one machine

Use the server and clients from the same revision. Start two clients for co-op or four for 2v2 with separate
dev logins, join the same room and walk to `loc_football_pitch`. Follow the [co-op](PLAYTEST.md#chơi-thử-sân-5-đấu-máy) or
[2v2 playtest](PLAYTEST.md#chơi-thử-sân-5-giao-hữu-2v2).
The existing Football channel takes `friend_2v2`, `coop_easy`, `coop_normal` or `coop_hard` on the local court.
The first co-op request sets the level. The server includes it in the optional `difficulty` field of the lobby
and start dictionaries, including on resume. Both clients confirm readiness at that level. A 2v2 request
cannot join a co-op table. A private 2v2 is a football table of the shared lobby (`NetMatchLobby`) created with four
seats: its code, link and invitations work from any campus room, and it is never ranked. Protocol 34 keeps older clients
out, because they would read the start of such a match as a 1v1. Solo play opens no table and needs no server.

Run `python tools/run_godot_suites.py --godot <editor> --only football_fives` for the rules, scene and loopback
checks. The loopback test needs the bundled SQLite extension visible to the editor, as for 1v1. It starts
a server with an in-memory database, connects four game shells, checks a fifth login, restores a dropped seat
and plays co-op at each level.

## 6. Menu and friends on one machine (G10)

1. Server and two windows as in section 5 (example names: Minh Khoa and Bao Ngoc), both in the room UIT.
2. Window 1: **Esc** opens the menu on the Thẻ SV tab; click through the tabs; **M** opens the Bản đồ tab
   directly; the top right shows Vietnam time, the period of the day and the exploration %.
3. Window 1, **Bạn bè** tab: type `Bao Ngoc` in the Thêm bạn field and press Gửi lời mời. The name shows under
   "Đã gửi"; window 2 gets a notice.
4. Window 2, Bạn bè tab: the name shows under "Lời mời (1/10)". Press Chấp nhận: both see each other under
   "Bạn bè (1/50)" with a green dot and "Phòng UIT".
5. Duplicates: send a request again to someone who is already a friend, or send one back while a request is pending:
   a refusal notice and no new line.
6. Pick a friend in the list: **Rủ chơi** comes first for one in the same room (section 8), **Nhắn riêng** for one in
   another room; one offline has only a line saying nothing can be sent. **Xóa bạn** asks twice.
7. Close window 2: in window 1 the friend turns to a grey dot "Ngoại tuyến". Reopen it, log in with the same name and
   create a private room: it shows "Phòng riêng" (no code).
8. Match lobby (section 5, step 3): friends in the same room come first in the invite list, marked
   "Bạn bè · đang rảnh".
9. Decline a request, then send one back at once from the declined side: it must wait 10 minutes. Send a request,
   cancel it and send it again: the second one is refused for 2 minutes (`FriendRules.WITHDRAW_COOLDOWN`).

## 7. Blocking, reporting and the moderation CLI (PD-084)

1. Two windows in the room UIT as in section 6. Window 1: click window 2's player, press **···**, then **Ẩn tin**: window 2's
   messages no longer show in window 1 (log and bubble); **Hiện tin** brings them back.
2. Window 1: **···**, **Chặn**, then **Bấm lần nữa để chặn**. Neither window gets the other's messages any more, and window 2
   cannot send window 1 a friend request ("Không gửi được tới người này"). Window 1's Bạn bè tab lists window 2 under
   "Đã chặn"; **Bỏ chặn** lifts it. With an invitation from window 2 on the card (or the arrow already leading to
   window 2) at that moment, the card and the arrow go at once (PD-099).
3. Window 2 says something, then window 1 reports it (**···**, **Báo cáo**, a reason): "Đã gửi báo cáo…".
4. With the server's database (the server may keep running):

   ```sh
   godot --headless --path game res://scenes/net/server_main.tscn -- --db <file> --mod reports
   godot --headless --path game res://scenes/net/server_main.tscn -- --db <file> --mod mute <account> 1
   ```

   `reports` shows the report with the room's chat; `find <name>` gives an account id; after `mute`, that player's next
   message is refused with "Bạn bị tạm khóa chat đến …"; `ban <account> <days>` refuses its next login, and a player
   online is disconnected within a minute; both get the lock's own screen with its end (until then
   its friend requests and invitations are refused). `ban <account> <days> cheating` (or `harassment`, `offensive`, `spam`)
   also gives the reason the player reads. `wipe-scores <account> [game]` takes the account off the
   leaderboards; with a mistyped game, or an account without scores, it says "Không có điểm nào…" and exits 1. A
   reporter with 10 open reports is told "Bạn đang có 10 báo cáo chờ xử lý". Reporting the same player again within 10 minutes adds to the open report (one row in `reports`). On
   the VPS the same commands run through `deploy/ctl.sh mod <command>`.

## 8. Meeting invitations (PD-085, PD-098)

1. Two windows in the room UIT. Window 1: click window 2's player; the card says "Cùng ngành" when both chose the same
   major. Press **Rủ chơi**, then **Bóng rổ**: "Đã rủ … · Bóng rổ".
2. Window 2 gets the card "… rủ bạn / Đấu bóng rổ · Sân bóng rổ" with a shrinking bar. **Đồng ý**: window 1 reads
   "… đang tới"; window 2's quest arrow points at the court, and the card says where it leads, with **Hủy chỉ đường**
   (window 1 then reads "… không tới nữa"). On arrival the card offers **Vào trận**. **Bỏ qua** gives "… chưa rảnh".
3. **Chỗ mình** points window 2 at window 1's player, following it as it walks.
4. Window 1 walks into Tòa C and up to floor 2, then asks window 2 (on the campus) to **Chỗ mình**: the card reads
   "Gặp … · Tòa C tầng 2". **Đồng ý**: the arrow points at the Tòa C door, inside at the stair up,
   and on floor 2 at window 1's player; "Đã tới chỗ hẹn" shows next to it.
5. Window 2 walks into Tòa A; window 1 (on the campus) asks it to **Bóng rổ**: window 2's arrow points at the way out,
   then on the campus at the court.
6. Window 2 opens the menu (or sits at the piano); window 1 asks it to **Piano**: no card, only the red dot on Bạn bè
   (or "1 lời mời" over the piano). The tab lists it under "Lời mời đang chờ"; closing the menu brings the card back.
   Left alone for two minutes, both windows read that it lapsed; with window 1 changing rooms first, that it left.
7. Window 1 asks window 2 (on the campus) to **Lớp học**: the arrow points at the Tòa C door and, in the lobby, at the
   CLC door. Standing at either door is not being there: "Đã tới chỗ hẹn" (and window 1's "… đã tới chỗ hẹn") comes
   only once window 2 is in the classroom.

## 9. Private messages (PD-086)

1. Two windows that are friends (section 6); window 2 creates a private room. Window 1, Bạn bè tab: pick window 2's
   name, **Nhắn riêng**: the menu closes and the chat opens with the prefix "Tới …:". Type and press Enter: both read the line
   in the log as "(Riêng) …", though they are in different rooms. Window 2's closed chat box only says "1 tin riêng"; a click on
   it opens the conversation.
2. Type something without sending, choose **Phòng UIT** and back: the draft stays with the friend, the room's field is
   empty (PD-097).
3. Close window 2: window 1's conversation says "… đang ngoại tuyến, chưa gửi được". While a request waits, the Bạn bè
   tab has a dot.
4. Stop the server, send a line before the game notices: it stays as "Chưa gửi". Start the server again; once the game is
   back in the room, **Gửi lại** says it once.

## 10. Bench seats (PD-087)

Run both clients and the local server on protocol 34. An older build must prompt for a reload during the handshake.

1. In UIT, walk both players to the same end of a bench in front of Tòa A. Press **E** or tap “Ngồi” together.
   Exactly one player sits. The other receives a notice and can sit at the other end. Chat and check both bubbles.
2. Move while waiting for a reply. A late grant must leave the player standing and the slot available.
3. Try the same study desk on floors 2 and 3 of Tòa C. Both players can sit at the same coordinates independently.
   Return to the same floor and sit side by side. Both clients should show the same poses and longer bubbles.
4. Move, travel, switch rooms and disconnect in turn. Another player can take the released place. Rejoining
   must leave the player standing outside the furniture. Repeat at the same seat in two separate rooms.

## 11. Remembered login, Đổi phòng and Đăng xuất (PD-088)

1. Server with `--dev-login`, one desktop window, in the room UIT. **Esc → Cài đặt → Đổi phòng**: the room screen opens
   over the game with **Quay lại**; Quay lại gives the controls back in the same room. Đổi phòng again, then
   **Tạo mã phòng**: the player is in a new private room and the room panel shows its code.
2. Đổi phòng, then **Vào phòng**: back in the room UIT; the private room closes at once (the server log shows it).
3. **Esc → Cài đặt → Đăng xuất**: the button asks "Bấm lần nữa để thoát"; the second press returns to the title screen.
   No "Mất kết nối" screen shows.
4. Remembered login needs the Web build (section 3): log in, join a room, reload the page and press the boot screen: the
   player is back in that room without the login screen. **Đăng xuất**, reload, press again: the login screen opens.

## 12. Discord account linking (PD-105)

Needs the Discord application's redirect `http://localhost:9081/api/auth/discord/callback` in the Developer Portal →
OAuth2 → Redirects (the owner adds it; a debug build accepts `http://localhost` and `127.0.0.1`, a release build only
`https://`). Never put the secret in a file of the repository; type it in your own terminal:

```sh
export DISCORD_LINK_ENABLED=1 DISCORD_CLIENT_ID=1580716894455857164
export DISCORD_REDIRECT_URI=http://localhost:9081/api/auth/discord/callback
read -rs DISCORD_CLIENT_SECRET && export DISCORD_CLIENT_SECRET
export DISCORD_TOKEN_KEY="$(openssl rand -base64 32)"   # Huy hiệu Discord (PD-107); leave unset to test without it
godot --headless --path game res://scenes/net/server_main.tscn -- --port 9090 --http-port 9081 --dev-login
```

It prints `NetServer: discord_link: on, HTTP callback port 9081`. Point a client at `ws://127.0.0.1:9090`.

1. Log in, **Esc → Cài đặt → Liên kết**: the Google card says "Tài khoản chính dùng để đăng nhập" and "● Đã kết nối",
   the Discord card "Chưa kết nối" with **Kết nối**.
2. **Kết nối**: the browser opens `http://localhost:9081/api/auth/discord/start?t=…`, a page "Liên kết Discord với tài
   khoản" with your in-game name, a line to close it if that is not your account, and **Tiếp tục**; nothing is sent to
   Discord yet. The row says it is waiting, with **Mở lại trang Discord** (a blocked pop-up; it reopens that page until
   Tiếp tục is pressed) and **Hủy**. **Tiếp tục** sets the `uiters_discord` cookie (no `Secure` on an `http://`
   redirect) and opens Discord's page showing which Discord account approves. Tiếp tục works once, within 2 minutes.
3. **Ủy quyền** on Discord: the tab shows "Đã liên kết Discord", "Liên kết Discord với tài khoản" and the in-game name,
   and the Discord name; the game row shows `@name` and one toast.
4. Close and reopen the game: the row still shows the link, with no new toast.
5. **Ngắt kết nối**, then again to confirm: "Chưa kết nối" and a toast.
6. **Kết nối**, then **Hủy**, then approve on Discord anyway: the tab says the link was cancelled; nothing is linked.
   **Kết nối** again, copy the Discord page's address into another browser (or a private window) and approve there:
   the tab says the page was not opened from the game in this browser; nothing is linked (SEC-M7).
7. **Tham gia** (Cộng đồng card) opens the community invite; it does not link anything. So do the title screen's
   **Discord** button and Bạn bè's **Mở Discord**.
8. Two windows that are friends, in one room. Window 1: **Thẻ SV → Discord → Bạn bè thấy → Bật**. Window 2 clicks
   window 1's player: the card shows `@name` with **Chép**. **Tắt** in window 1, click again: the line is gone. A third window that is not a friend never sees it.
9. Huy hiệu Discord (PD-107; the server line says `roles: on`). Step 3 already turned it on: the page before Discord
   lists what Discord will receive, one toast names both, and the page after Discord says where to get the
   roles. On the Discord server, the user's profile → the UITERS app shows the values (after
   `tools/discord/role_metadata.mjs --apply` on the `DISCORD_CLIENT_ID` application). **Ngắt kết nối**: the values
   disappear from Discord.

Troubleshooting:

| Symptom | Cause and fix |
|---|---|
| Discord says "Invalid OAuth2 redirect_uri" | `DISCORD_REDIRECT_URI` differs from the portal's list by a character (scheme, port, trailing slash) |
| Row greyed, "Tạm tắt trên máy chủ" | Linking is off: the server's start line names the missing setting |
| "Discord đang giới hạn yêu cầu" | Discord answered 429; wait a minute |
| Nothing opens on Kết nối | The browser blocked the pop-up: press **Mở lại trang Discord** |
| "Phiên liên kết đã hết hạn hoặc đã được dùng" | More than 10 minutes, a newer request, Hủy, a server restart, the tab was reloaded, or Tiếp tục was pressed twice or more than 2 minutes after Kết nối |
| **Tiếp tục** ends on "Đường dẫn liên kết không hợp lệ" (403) | The POST did not come from the page itself: the browser sent neither `Sec-Fetch-Site: same-origin` nor an `Origin` equal to the redirect URI's origin (a proxy that strips both, or an address other than the one in `DISCORD_REDIRECT_URI`) |
| "Trang Discord này không được mở từ game trên trình duyệt này" | The callback came without the `uiters_discord` cookie: Discord's page was opened in another browser, the browser blocks cookies, or (Android) the Discord app sent the player back to a different browser |
| The server log warns that Discord refused the client or the app's credentials | `DISCORD_CLIENT_ID` or the secret is wrong (reset it in the portal). Badge rows are kept; pushes start again after a restart or 60 minutes |
| The game asks to reload for a new version | An older Web build against protocol 34 (PD-082): reload the page. The Android app offers **Tải bản mới** instead ([DEPLOYMENT.md](DEPLOYMENT.md) §8) |
| The page before Discord does not mention badges, and the toast names only the link | The server line says `roles: off`: `DISCORD_TOKEN_KEY` is missing or not 32 bytes in base64 |
| A link finishes without badges and the log says `"discord_error":"invalid_scope"` | Discord refuses `role_connections.write` in a request with PKCE (`code_challenge`): the badge request must not carry it. Else the `DISCORD_CLIENT_ID` application has no role-connection metadata: run `tools/discord/role_metadata.mjs --apply` with that application's bot token (`DISCORD_LINK_BOT_TOKEN`) |

## 13. Admin page (PD-125)

Two processes: the game server with its admin port, and `tools/admin_dev.py`, which serves `game/web/admin` with the
headers of `deploy/Caddyfile` and passes `/api/admin` on.

```sh
godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080 --dev-login --db user://admin_dev.db --admin-port 9083 --admin-dev
python tools/admin_dev.py
```

Open `http://localhost:8060` (not `127.0.0.1`: the origin must match) and press **Vào thử ở máy**. `--admin-dev` skips
Google, works in debug builds only and listens on 127.0.0.1. Use a database of its own, never a copy of the live one.

1. A desktop client on port 9080 joins the room UIT: **Tổng quan** lists it with its room.
2. Report a player in the game: **Báo cáo** shows the chat, one card per reported player. **Khóa tài khoản** closes that player's game
   at once and, with the box left checked, the reports. **Người chơi** then lists the player first; the player's page shows until when
   and why, beside **Bỏ khóa tài khoản**. **Lý do người chơi thấy** is what the game shows that player; **Ghi chú nội bộ** stays on this page.
3. **Câu hỏi**: edit one (Ctrl+S or ⌘S saves), **Xem và xuất bản** shows the old and the new words. The next lesson uses it, a lesson under way keeps its questions.
   **Các bản đã xuất bản** goes back to an older one.
4. **Thử thách**: change a target or a reward and save. Today's three stay; the 14-day list shows tomorrow's.
5. **Nhật ký** has a row for each change, also for `--mod` commands (actor `cli`).
6. **Tăng trưởng**, **Giữ chân**, **Hành trình**, **Trò chơi**, **Cộng đồng**: change the days, open a game, open **Bảng số** and take the CSV. On a new
   database they say that there is nothing yet. **Sức khỏe** fills after a minute; stop the server with `kill -9` and start it again: it lists an
   unplanned restart ([ANALYTICS.md](ANALYTICS.md)).
7. Restart the server without `--admin-port`: the published questions and challenges stay.

**With a real Google login**, instead of `--admin-dev`: start the server with `ADMIN_GOOGLE_CLIENT_ID` (a Web client whose
JavaScript origins hold `http://localhost` and `http://localhost:8060`), `ADMIN_ORIGIN=http://localhost:8060` and an empty
`ADMIN_GOOGLE_SUB_HASHES`. The refused login shows your code; restart with it in the list.

| Symptom | Cause and fix |
|---|---|
| "Yêu cầu không đến từ trang quản trị" | The address in the browser differs from `ADMIN_ORIGIN` (scheme, host, port) |
| "Cloudflare chặn thiết bị này" (live site only) | The device has no client certificate, or it ran out ([DEPLOYMENT.md](DEPLOYMENT.md) §11) |
| "Máy chủ game không trả lời (mã 502)" | No server on the admin port; the server's start line says `admin page off (…)` and why |
| The login button does not appear | The browser console names what the Content-Security-Policy or Google (origin not allowed) refused |
