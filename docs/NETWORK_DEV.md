# Network development (G1)

How to run the game server and several clients on one machine, and how to reach a local server from a Web build
through a Cloudflare quick tunnel. Design: PD-047 in [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md); code:
[ARCHITECTURE.md](ARCHITECTURE.md), "Network spike". Commands run from the repository root; use the full path of the
Godot 4.7.2 editor if `godot` is not on `PATH` (on macOS: `/path/to/Godot.app/Contents/MacOS/Godot`).

## What it does (G1, rooms since G2b)

- A headless Godot server (`game/scenes/net/server_main.tscn`) accepts WebSocket clients, spawns one placeholder
  figure per player at the gate A spawn point, and decides every position: a step longer than walking speed allows is
  cut.
- A client connects only when the game is started from the title screen (**Bắt đầu**). Running `main.tscn` directly
  and every test suite stay offline. Without a server the game still runs alone and shows "Không kết nối được máy chủ".
- Once connected, the **room screen** (Chọn phòng) opens: type a display name (2–16 characters, remembered in
  `user://settings.cfg`), then **Vào phòng** (the shared room UIT), **Vào phòng bạn** with a 6-character code, or
  **Tạo mã phòng** for a new private room. At most 20 players per room. The joined room shows top-left
  ("Phòng K7F2QA · 8/20 người", **Sao chép mã**); players in other rooms are not shown.
- Other players appear as the player placeholder sprite and move smoothly (about 100 ms behind). Names above heads
  and chat are G2c.

## Server address

The client picks the first of:

1. the command line: `-- --server ws://HOST:PORT` (desktop);
2. the page URL of a Web build: `index.html?server=wss://HOST` (Web);
3. the project setting `uiters/network/server_url`, which is `ws://127.0.0.1:9080` for development.

The server listens on `-- --port N` (default 9080).

## 1. Run the server

```sh
godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080
```

It prints `NetServer: listening on port 9080`. Stop it with Ctrl+C.

## 2. Run two clients

Open two game windows. Each starts on the title screen; press **Bắt đầu** in both.

```sh
godot --path game
```

```sh
godot --path game
```

Each window shows "Đã kết nối máy chủ" and the room screen. To share a private room: in window 1 type a name and
press **Tạo mã phòng**; the code shows top-left (**Sao chép mã** copies it). In window 2 type another name, enter the
code and press **Vào phòng bạn**. Each window then shows the other player's figure at the gate. Walk in one window and watch the
figure move in the other. To use another server, add `-- --server ws://HOST:PORT` to each command.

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
   ```

4. Serve it over HTTP and open it with the server in the query:

   ```sh
   python3 -m http.server 8060 --directory builds/web
   ```

   `http://localhost:8060/index.html?server=wss://random-words.trycloudflare.com`

   Without a tunnel, a local page can use the server directly: `http://localhost:8060/index.html?server=ws://127.0.0.1:9080`.
5. Open a second tab (or a desktop client with `-- --server wss://random-words.trycloudflare.com`) and check that the
   two players see each other.

Checked on 2026-11-16 (macOS, `cloudflared` 2026.11.0): a Web tab and a desktop window joined through the tunnel and saw
each other. A quick tunnel is for testing only: its address changes every time and it has no uptime guarantee. Hosting is G11.

## Automated check

`game/tests/net_test.gd` runs a real WebSocket server and two clients in one process (each client on its own
`MultiplayerAPI` branch) and checks spawn, position sync, interpolation, the speed limit and a disconnect:

```sh
godot --headless --path game --fixed-fps 60 --script res://tests/net_test.gd
```

## Known limits (G1)

- The server checks speed only, not walls: it has no campus collision.
- The local player is never corrected by the server (prediction and reconciliation come with online matches, G9).
- Leaving for the title screen closes the connection; Bắt đầu connects again as a new player.
- Several game windows on one machine all use the same server; a test suite that presses Bắt đầu also tries
  `ws://127.0.0.1:9080`, so do not leave a development server on 9080 while running the suites.
