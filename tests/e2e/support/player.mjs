// One player: a browser context of its own (its own saved session, as another device) with the game open in it. The game
// is one canvas, so what happened is read from the WebSocket frames, the server and its database, not from pictures.
import { GOOGLE_SCRIPT, SCRIPT_BODY } from './google.mjs';
import { sleep, until } from './wait.mjs';

const LOCAL = ['127.0.0.1', 'localhost'];
// What a healthy run writes to the console as a warning or an error, and why it is no fault.
const HARMLESS = [
	/GPU stall due to ReadPixels/,  // the software renderer, when Playwright takes a picture
	/WebSocket is closed before the connection is established/,  // BootSplash closes its probe of the server
	// The campus's audio pack is loaded while the game runs (PD-121), so its files are not in the UID list: Godot takes
	// their path instead, which is right.
	/^\[error\] WARNING: 'res:\/\/data\/audio\/campus_audio\.tres': .* invalid UID: .* using text path instead/,
	/^\[error\] {3,}at: /,  // the second line of a message whose first line is judged by itself
];
// Now and then Chromium says this once or twice while the intro starts. The game asks for no such copy: 25 starts with
// every blitFramebuffer of the page watched had none from a framebuffer to itself. Every frame of it would be a fault.
const RARE = /GL_INVALID_OPERATION: glBlitFramebuffer: Blit feedback loop/;
const RARE_LINES = 4;
// What losing the server writes: only the tests that cut or stop it may see these.
export const LOST_SERVER = [/WebSocket connection to 'ws:\/\/localhost:\d+\/ws' failed/];

/** Godot 4.7.2's canvas renderer updates the index buffer of a polygon that is drawn again (the pointer to the quest)
 * through ARRAY_BUFFER, which WebGL does not allow: it refuses the bind and then the bufferSubData, with nothing bound. The
 * indices do not change, so the picture is right. Chromium stops reporting a page's WebGL errors after 256 of them, which
 * these reach in the first second on the campus, so these two calls alone, which do nothing, are left out here: every other
 * error is then seen for as long as the test runs, and so is the message of that limit. Runs in the page. */
function withoutKnownWebglError() {
	const { ARRAY_BUFFER, ELEMENT_ARRAY_BUFFER, prototype } = WebGL2RenderingContext;
	const { bindBuffer, bufferSubData } = prototype;
	const first = new WeakMap();  // each buffer's first target: WebGL keeps one for indices to that
	let bound = null;  // to ARRAY_BUFFER
	let refused = false;  // the last bind to it was the known one
	prototype.bindBuffer = function (target, buffer) {
		if (buffer && !first.has(buffer)) first.set(buffer, target);
		if (target === ARRAY_BUFFER) {
			refused = bound === null && first.get(buffer) === ELEMENT_ARRAY_BUFFER;
			if (refused) return;
			bound = buffer;
		}
		bindBuffer.call(this, target, buffer);
	};
	prototype.bufferSubData = function (target, ...rest) {
		if (target === ARRAY_BUFFER && refused) return;
		bufferSubData.call(this, target, ...rest);
	};
}

export class Player {
	/** Websocket frames, oldest first: {sent, data}. */
	frames = [];
	/** How many sockets the page opened: the splash's one or more probes of the server, then the game's. */
	sockets = 0;
	/** How often the game itself started, after the splash: it then asks for its second pack (scripts/main/web_pack.gd). */
	games = 0;
	/** What the page did wrong: exceptions, dialogs, error lines and requests that would have left this machine. */
	faults = [];
	console = [];

	constructor(context, server, name) {
		this.context = context;
		this.server = server;
		this.name = name;
	}

	/** Opens the player's browser. `options`: Playwright's context options; `credential`: (clientId, nonce) => ID token. */
	static async create(browser, server, name, { credential, ...options } = {}) {
		const player = new Player(await browser.newContext(options), server, name);
		await player.context.route((url) => !LOCAL.includes(url.hostname), (route) => {
			const url = route.request().url();
			if (url === GOOGLE_SCRIPT) return route.fulfill({ contentType: 'text/javascript', body: SCRIPT_BODY });
			player.faults.push(`request to another host: ${url}`);
			return route.abort();
		});
		await player.context.addInitScript(withoutKnownWebglError);
		player.google = credential !== undefined;
		if (credential) await player.context.exposeFunction('e2eCredential', credential);
		player.page = await player.newPage();
		return player;
	}

	/** A tab of this player's browser, watched like the first. */
	async newPage() {
		const page = await this.context.newPage();
		page.on('pageerror', (error) => this.faults.push(`page error: ${error.stack ?? error.message}`));
		page.on('crash', () => this.faults.push('the page crashed'));
		// Godot calls alert() when the WebGL context is lost or the game cannot start; Playwright would close it unseen.
		page.on('dialog', (dialog) => {
			this.faults.push(`dialog: ${dialog.message()}`);
			dialog.dismiss().catch(() => {});
		});
		page.on('console', (message) => {
			const line = `[${message.type()}] ${message.text()}`;
			this.console.push(line);
			if (['error', 'warning'].includes(message.type()) || /^\[\w+\] (SCRIPT |USER )?ERROR:/.test(line)) this.faults.push(line);
		});
		page.on('request', (request) => {
			if (request.url().endsWith('.campus_audio.pck')) this.games += 1;
		});
		page.on('websocket', (socket) => {
			this.sockets += 1;
			if (!LOCAL.includes(new URL(socket.url()).hostname)) this.faults.push(`socket to another host: ${socket.url()}`);
			socket.on('framesent', ({ payload }) => this.frames.push({ sent: true, data: Buffer.from(payload) }));
			socket.on('framereceived', ({ payload }) => this.frames.push({ sent: false, data: Buffer.from(payload) }));
		});
		return page;
	}

	/** What went wrong and `allowed` does not explain. */
	unexplained(allowed = []) {
		const rare = this.faults.filter((line) => RARE.test(line)).length <= RARE_LINES ? [RARE] : [];
		return this.faults.filter((line) => ![...HARMLESS, ...rare, ...allowed].some((one) => one.test(line)));
	}

	// --- input ---

	/** Presses `key` for long enough to span a drawn frame. */
	async press(key, ms = 80, page = this.page) {
		await page.keyboard.down(key);
		await sleep(ms);
		await page.keyboard.up(key);
	}

	/** Presses `key` until `probe` answers, again every `every` ms: a screen that is not open yet takes no key. */
	async pressUntil(key, probe, what, { every = 5000, page = this.page } = {}) {
		let next = 0;
		return until(async () => {
			if (Date.now() >= next) {
				await this.press(key, 80, page);
				next = Date.now() + every;
			}
			return probe();
		}, what);
	}

	type(text) {
		return this.page.keyboard.type(text, { delay: 60 });
	}

	/** The page's position of (x, y) of the game's 640x360 screen. */
	at(x, y) {
		return this.page.evaluate(([gameX, gameY]) => {
			const canvas = document.getElementById('canvas');
			const box = canvas.getBoundingClientRect();
			const fit = window.uitersFit(canvas.width, canvas.height, 640, 360);
			const css = box.width / canvas.width;
			return [box.left + (fit.left + gameX * fit.scaleX) * css, box.top + (fit.top + gameY * fit.scaleY) * css];
		}, [x, y]);
	}

	/** Clicks (x, y) of the game's screen, with the pauses a hand makes: a press and its release in one frame is lost. */
	async click(x, y) {
		await this.page.mouse.move(...await this.at(x, y));
		await sleep(80);
		await this.page.mouse.down();
		await sleep(80);
		await this.page.mouse.up();
	}

	/** Taps (x, y) of the game's screen with a finger. */
	async tap(x, y) {
		await this.page.touchscreen.tap(...await this.at(x, y));
	}

	/** Drags from one place of the game's screen to another and holds there for `ms` before letting go. */
	async drag(from, to, ms) {
		await this.page.mouse.move(...await this.at(...from));
		await this.page.mouse.down();
		await sleep(80);
		await this.page.mouse.move(...await this.at(...to), { steps: 6 });
		await sleep(ms);
		await this.page.mouse.up();
	}

	// --- what the page shows ---

	/** Now, for received() and sent(). */
	mark() {
		return this.frames.length;
	}

	/** Whether a frame from the server (or to it) since `after` holds `text`: the game's strings travel as plain UTF-8. */
	received(text, after = 0, sent = false) {
		return this.frames.slice(after).some((frame) => frame.sent === sent && frame.data.includes(text));
	}

	/** Whether a frame from the server since `after` holds the position (x, y), as Godot packs a Vector2 (two floats). */
	receivedPosition(x, y, after = 0) {
		const near = (value, wanted) => Math.abs(value - wanted) < 0.06;  // the probe rounds to 0.1
		return this.frames.slice(after).some(({ sent, data }) => {
			for (let i = 0; !sent && i + 8 <= data.length; i++) {
				if (near(data.readFloatLE(i), x) && near(data.readFloatLE(i + 4), y)) return true;
			}
			return false;
		});
	}

	/** Whether the login screen is open: Google's button is the one part of the game's screens that is a page element. */
	loginOpen(page = this.page) {
		return page.evaluate(() => document.getElementById('uiters-google')?.style.display === 'flex'
			&& document.querySelector('#uiters-google button') !== null);
	}

	/** The game's settings file as the browser keeps it (IndexedDB), "" before the first save. */
	settings() {
		return this.page.evaluate(async () => {
			const wait = (request) => new Promise((resolve, reject) => {
				request.onsuccess = () => resolve(request.result);
				request.onerror = () => reject(request.error);
			});
			const database = await wait(indexedDB.open('/userfs'));
			try {
				if (!database.objectStoreNames.contains('FILE_DATA')) return '';
				const files = database.transaction('FILE_DATA').objectStore('FILE_DATA');
				const key = (await wait(files.getAllKeys())).find((path) => String(path).endsWith('/settings.cfg'));
				return key ? new TextDecoder().decode((await wait(files.get(key))).contents) : '';
			} finally {
				database.close();
			}
		});
	}

	/** The session token the browser keeps, "" for none. */
	async savedToken() {
		return (await this.settings()).match(/^token="(\w*)"$/m)?.[1] ?? '';
	}

	// --- ways through the game ---

	/** Loads the page until the game waits for its first press. */
	async open(url, page = this.page) {
		await page.goto(url);
		await this.booted(page);
	}

	booted(page = this.page) {
		return until(() => page.evaluate(() => window.uitersOpeningDone === true).catch(() => false), 'the loading screen to go');
	}

	/** From the splash's "press to start" into the game, whose first connection to the server is then made. `seen`: this
	 * browser has seen the intro, so there is none to skip. */
	async start({ seen = false, page = this.page } = {}) {
		const before = this.games;
		if (!seen) {
			await this.press('Enter', 80, page);
			await sleep(700);  // the intro has to run before Enter skips it
		}
		// Rarely again: an Enter too many would open the chat. A first press the splash did not take makes this one start the
		// intro, which then ends in the game by itself.
		await this.pressUntil('Enter', () => this.games > before, 'the game to start', { every: 15_000, page });
	}

	/** Opens the game and waits for its login screen. */
	async toLogin(url) {
		await this.open(url);
		await this.start();
		await until(() => this.loginOpen(), 'the login screen');
	}

	/** Logs in: with the player's Google account, else with the server's test login (--dev-login) and the player's name. */
	async login() {
		const mark = this.mark();
		if (this.google) {
			await this.page.click('#uiters-google button');
		} else {
			await this.type(this.name);
			await this.press('Enter');
		}
		await until(() => this.received(this.name, mark), `${this.name} to be logged in`);
	}

	/** Presses Enter on the screen after the login (the character creator, or the room screen of an account with a look)
	 * until the server has the player in a room; its `room` event. */
	async enterRoom() {
		const mark = this.server.mark();
		return this.pressUntil('Enter', () => this.server.events.slice(mark).find((event) => event.event === 'room'),
			`${this.name} to be in a room`);
	}

	/** A new player from the page to the campus. */
	async join(url) {
		await this.toLogin(url);
		await this.login();
		const room = await this.enterRoom();
		await this.standing();
		return room;
	}

	/** Waits until the server has the player's figure in a room; who it is. */
	standing(name = this.name) {
		return until(() => this.server.member(name), `${name} to stand in a room`);
	}

	/** Holds `key` until the server's copy of the player `arrived`. There is none while a slow page connects again. */
	async walk(key, arrived, what) {
		await this.page.keyboard.down(key);
		try {
			return await until(() => {
				const now = this.server.member(this.name);
				return now && arrived(now);
			}, `${this.name} ${what}`);
		} finally {
			await this.page.keyboard.up(key);
		}
	}
}
