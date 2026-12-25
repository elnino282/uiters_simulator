# Exercising the real game

Everything here runs on this machine only. `$GODOT` is the Godot 4.7.2 editor (`python tools/test.py doctor` prints it); the
project must have been imported once (`"$GODOT" --headless --path game --editor --quit`).

- [A player in the browser](#a-player-in-the-browser): the default for anything a player sees or does
- [A server to look at](#a-server-to-look-at): what the server thinks, what the database holds
- [Two clients in a script](#two-clients-in-a-script): the quickest look at a server rule
- [Players without a browser](#players-without-a-browser): many players, bad networks, restarts
- [Pictures](#pictures): layout and art

## A player in the browser
The Web build is what players use. `tests/e2e/support/` starts a server on a free port with its own database, serves the
release and drives the page, so an exploration is a short throwaway test. Write it as
`tests/e2e/specs/zz_try.spec.mjs`, and delete it when you are done (keep it, renamed, when it proves something no test did):

```js
import { expect, test, until } from '../support/fixtures.mjs';

test('try', async ({ world }) => {
	const an = await world.player('An Mot');
	await an.join(world.site.url);                                   // page, login, look, campus
	await an.walk('KeyD', (me) => me.x > 60, 'walks right');         // until the SERVER has them there
	await an.page.screenshot({ path: '/tmp/try.png' });              // then look at it
	console.log(world.server.members(), world.server.rows('SELECT id, name, drl_total FROM players'));
	expect(an.received('An Mot')).toBe(true);                        // text in the server's messages
});
```

```bash
cd tests/e2e && GODOT="$GODOT" npx playwright test zz_try
```

- Each run builds the release from this working tree (about a minute). For several tries build it once,
  `node tests/e2e/build.mjs <folder>`, and set `UITERS_WEB_DIR=<folder>/web`: right only while nothing under `game/` changes. The run
  prints which release it tests.
- The game is one canvas: there are no page elements to find, except Google's button. Drive it with keys (`press`, `walk`,
  `type`), or `click(x, y)` in the game's 640x360 coordinates. Read results from `world.server.members()`, `rows()` and
  `received()`; use a screenshot to look, not to assert.
- Wait with `until(...)`, never a fixed sleep: the page draws in software and is slow. Escape closes the chat before you walk.
- Break it: `await world.stopServer()` / `startServer()` (same database), `world.cutLinks()` / `restoreLinks()` (an outage while the
  server runs), `world.site.drop()` (cut, back at once), `an.page.reload()`, a second `world.player`. After a cut add
  `world.allowed.page.push(...LOST_SERVER)`: those console lines are expected then.
- After the test the fixture fails on page errors, requests to other hosts and errors in the server's log. That is a finding.

- **Two pages at once** starve each other on a busy machine, and a page that falls behind loses the server. Keep the default
  size or smaller, not below 640x360 (the game then only asks for a larger window). A key takes about 0.1 s or more: for a line of
  100 characters set `test.setTimeout(600_000)`. Pasting does not reach the canvas.
- **Into the second shared room** without 20 players: two accounts with the same name, `world.googlePlayer('An Mot', { sub: '1' })`
  and `{ sub: '2' }`. A room never holds a name twice, so the second one lands in UIT2.
- **Old against new:** build both releases once (`node tests/e2e/build.mjs <folder>` in each tree), then switch
  `UITERS_WEB_DIR` (`<folder>/web`).
  The server always comes from the tree the test runs in: for the old server run the test in the old worktree.
- Set `UITERS_REPORT_DIR` to a scratch folder, or your try replaces the browser part of the last report.

## A server to look at
```bash
DIR="$(mktemp -d)"; HOME="$DIR" "$GODOT" --headless --path game --script res://tests/support/probe_server.gd -- --port 19481 --db "$DIR/a.db" --dev-login
```
Run it in the background and take another port when that one is in use. It is the unchanged server scene plus one `PROBE {json}`
line per event: `started`, `joined`, `room`, `left`, and `state` with everyone's room, level and position. `--newer-protocol`
makes every client outdated. Read the database while it runs with `sqlite3 -readonly "$DIR/a.db" '…'`. Stop it with SIGTERM, by
the process id you started.

A desktop client for it (needs a display): `"$GODOT" --path game -- --server ws://127.0.0.1:19481`.

## Two clients in a script
For a server rule this is faster than a browser: a real server and real `NetClient`s in one process. Write it as
`game/tests/zz_try.gd`, run it, delete it with its `.uid`. The same file runs in a worktree of the old code.

```gdscript
extends SceneTreeTest

func run_tests() -> void:
	var server := NetTestSupport.start_server(self)
	var a := NetTestSupport.make_client(self, "A")
	var b := NetTestSupport.make_client(self, "B")
	for who: Array in [[a, "An"], [b, "Binh"]]:
		var net: NetClient = who[0].net
		net.connect_to(NetTestSupport.url(server))
		check(await NetTestSupport.wait_until(self, func() -> bool: return net.is_online()), "connects")
		check(await NetTestSupport.login(self, who[0], who[1]), "logs in")
		net.join(who[1], RoomRules.PUBLIC_CODE)
		check(await NetTestSupport.wait_until(self, func() -> bool: return net.room_code == RoomRules.PUBLIC_CODE), "is in the room")
	var heard := record((b.net as NetClient).chat_received)
	(a.net as NetClient).send_chat("x".repeat(120))
	check(await NetTestSupport.wait_until(self, func() -> bool: return not heard.is_empty()), "the line arrives")
	print("TRY heard ", heard)
	NetTestSupport.cleanup(server, [a, b])
```

```bash
HOME="$(mktemp -d)" "$GODOT" --headless --path game --fixed-fps 60 --script res://tests/zz_try.gd
```

`--fixed-fps` runs frames and scene timers faster than the clock, while the server's rate limits use the clock: pause with
`Time.get_ticks_msec()`, not with a timer. It needs a project that was imported once.

## Players without a browser
```bash
python tests/net/run.py --godot "$GODOT" --list
python tests/net/run.py --godot "$GODOT" --only crowd
```
Real servers and clients as separate processes: SIGKILL and restart, a full room, slow, stalled and cut links, the online
sports, hostile frames. The seed is printed and `--seed` repeats a run.

A try of your own is one file with `scenario(case)`, no need to edit the list: `--file /path/to/try.py`. The template is in
`python tests/net/run.py --help`. These clients try to connect again every second; `case.bots(…, real_delays=True)` gives them the
game's own waits (1, 2, 4 … 30 s), which matter for anything with a time window. Worth keeping? Then make it a scenario.

## Pictures
A picture needs a window, so not `--headless`; without a display the visual claim is BLOCKED.
- One scene: `game/tests/tools/capture_scene.gd` (its header has the command; `--out` is relative to `game/`).
- Every UI sample: `game/tests/tools/capture_ui_gallery.gd`, compared with `docs/art/UI_STYLE.md`.
- A phone: in the browser test, `test.use({ viewport: { width: 844, height: 390 }, hasTouch: true, isMobile: true })`.

What only a real phone shows (frame rate, keyboard, safe area, sound) is in `docs/PLAYTEST.md`: report it as not verified.
