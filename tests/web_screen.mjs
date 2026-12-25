// Run by test_web_shell.py: window.uitersScreen of game/web/shell.html in a simulated browser. No network.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';

const html = readFileSync(process.argv[2], 'utf8');
// window.uitersBack and window.uitersScreen, which follows it.
const start = html.indexOf('window.uitersBack = (function () {');
const script = html.slice(start, html.indexOf('\n}());\n', html.indexOf('window.uitersScreen = (function () {')) + 6);
assert.ok(start > 0 && script.endsWith('}());'));

const ANDROID = 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 Chrome/126.0 Mobile Safari/537.36';
const IPHONE = 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 Version/17.5 Mobile/15E148 Safari/604.1';
const IPAD = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 Version/17.5 Safari/605.1.15';
const DESKTOP = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/126.0 Safari/537.36';

function target() {
	const listeners = {};
	return {
		listeners,
		style: {},
		addEventListener(type, listener) { (listeners[type] ||= []).push(listener); },
		fire(type, event = {}) { for (const listener of listeners[type] || []) listener(event); },
	};
}

// A page as the script sees it. `fullscreen` false is a browser without the Fullscreen API (an iPhone's Safari).
function page({ ua, touchPoints = 5, fullscreen = true, standalone = false, stored = null, wakeLock = true, keyboard = false }) {
	const canvas = target();
	const button = target();
	const hint = target();
	const root = {};
	const document = Object.assign(target(), {
		documentElement: root,
		fullscreenElement: null,
		fullscreenEnabled: fullscreen,
		visibilityState: 'visible',
		focused: true,
		hasFocus() { return this.focused; },
		getElementById: (id) => ({ canvas, 'uiters-rotate-fullscreen': button, 'uiters-rotate-locked': hint })[id],
	});
	const calls = { enter: [], exit: 0, lock: [], wake: [], keys: [] };
	if (fullscreen) {
		root.requestFullscreen = function (options) {
			calls.enter.push([this, options]);
			return Promise.resolve();
		};
		document.exitFullscreen = () => { calls.exit += 1; };
	}
	const history = [];
	const window = Object.assign(target(), {
		uitersOpeningDone: false,
		matchMedia: (query) => ({ matches: standalone && query.includes('display-mode: fullscreen') }),
	});
	const navigator = { userAgent: ua, maxTouchPoints: touchPoints };
	if (wakeLock) {
		navigator.wakeLock = {
			request(type) {
				calls.wake.push(type);
				return Promise.resolve(target());
			},
		};
	}
	if (keyboard) {
		navigator.keyboard = {
			lock(keys) { calls.keys.push(...keys); return Promise.reject(new Error('refused')); },
			unlock() { calls.keys.push('unlock'); },
		};
	}
	const clock = { now: 10000 };
	runInNewContext(script, {
		window, document, navigator, Promise,
		history: { pushState(state) { history.push(state.uiters); } },
		screen: { orientation: { lock(side) { calls.lock.push(side); return Promise.resolve(); } } },
		localStorage: { getItem: () => stored, setItem(key, value) { stored = value; calls.stored = [key, value]; } },
		performance: { now: () => clock.now },
	});
	// What the browser does once the request is granted, or the page leaves fullscreen.
	const set = (on) => {
		document.fullscreenElement = on ? root : null;
		document.fire('fullscreenchange');
	};
	const touch = (on = canvas) => document.fire('touchend', { target: on });
	return { api: window.uitersScreen, back: window.uitersBack, history, window, document, canvas, button, hint, root, calls, clock, set, touch };
}

// An Android phone: the first touch on the running game enters fullscreen and turns the page.
{
	const p = page({ ua: ANDROID });
	assert.equal(p.api.isMobile(), true);
	assert.equal(p.api.isIOS(), false);
	assert.equal(p.api.canFullscreen(), true);
	assert.equal(p.button.style.display, 'inline-block');
	assert.equal(p.hint.style.display, undefined);
	const seen = [];
	p.api.onChange((on) => seen.push(on));

	p.touch(); // The loading screen is still up.
	assert.equal(p.calls.enter.length, 0);
	assert.deepEqual(p.calls.wake, []);

	p.window.uitersOpeningDone = true;
	p.touch(p.button); // Not the game: Google's button, a link.
	assert.equal(p.calls.enter.length, 0);
	p.touch();
	assert.equal(p.calls.enter.length, 1);
	assert.equal(p.calls.enter[0][0], p.root); // The whole page, so the HTML over the canvas stays visible.
	assert.equal(p.calls.enter[0][1].navigationUI, 'hide');
	assert.deepEqual(p.calls.wake, ['screen']);

	p.set(true);
	assert.equal(p.api.isFullscreen(), true);
	assert.deepEqual(p.calls.lock, ['landscape']);
	assert.deepEqual(seen, [true]);
	assert.equal(p.api.enter(), false); // Already fullscreen.
	p.touch();
	assert.equal(p.calls.enter.length, 1);

	// The player leaves (Back, a swipe): theirs until the page is opened again.
	p.set(false);
	assert.deepEqual(seen, [true, false]);
	p.touch();
	p.touch();
	assert.equal(p.calls.enter.length, 1);

	// Asked for again (the card's button, later Cài đặt), then taken by another window: the next touch takes it back.
	p.button.fire('click');
	assert.equal(p.calls.enter.length, 2);
	p.set(true);
	p.window.fire('blur');
	p.clock.now += 200;
	p.set(false);
	p.touch();
	assert.equal(p.calls.enter.length, 3);
	p.set(true);
	p.document.focused = false;
	p.clock.now += 5000;
	p.set(false);
	p.document.focused = true;
	p.touch();
	assert.equal(p.calls.enter.length, 4);

	p.set(true);
	p.api.exit();
	assert.equal(p.calls.exit, 1);
}

// The player turned it off, or the game runs from the home screen: the page does not ask by itself.
for (const options of [{ stored: 'off' }, { standalone: true }]) {
	const p = page({ ua: ANDROID, ...options });
	p.window.uitersOpeningDone = true;
	p.touch();
	p.touch();
	assert.equal(p.calls.enter.length, 0);
	assert.deepEqual(p.calls.wake, ['screen']); // The screen still stays on.
	assert.equal(p.api.isStandalone(), options.standalone === true);
	assert.equal(p.api.enter(), true); // Cài đặt can still ask.
}

// An iPhone has no fullscreen for a page: the card explains the rotation lock instead of offering a button.
{
	const p = page({ ua: IPHONE, fullscreen: false, wakeLock: false });
	assert.equal(p.api.isIOS(), true);
	assert.equal(p.api.isMobile(), true);
	assert.equal(p.api.canFullscreen(), false);
	assert.equal(p.button.style.display, undefined);
	assert.equal(p.hint.style.display, 'block');
	p.window.uitersOpeningDone = true;
	p.touch();
	assert.equal(p.api.enter(), false);
	assert.equal(p.api.isFullscreen(), false);
}

// An iPad says it is a Mac; a Mac has no touch screen.
assert.equal(page({ ua: IPAD, touchPoints: 5 }).api.isIOS(), true);
assert.equal(page({ ua: IPAD, touchPoints: 0 }).api.isMobile(), false);

// A computer: nothing happens by itself, the API still works for Cài đặt, and the canvas keeps the browser's gestures off.
{
	const p = page({ ua: DESKTOP, touchPoints: 0 });
	assert.equal(p.api.isMobile(), false);
	assert.equal(p.document.listeners.touchend, undefined);
	assert.equal(p.button.style.display, undefined);
	for (const type of ['contextmenu', 'gesturestart', 'gesturechange', 'dblclick']) {
		let prevented = 0;
		p.canvas.fire(type, { preventDefault() { prevented += 1; } });
		assert.equal(prevented, 1, type);
	}
	assert.equal(p.api.enter(), true);
	assert.equal(p.calls.enter.length, 1);
	p.set(true); // A browser without the keyboard lock (Firefox, Safari) keeps Esc to itself.
	p.set(false);
}

// Chrome and Edge give Esc, the game's Menu, to a fullscreen page that asks for it.
{
	const p = page({ ua: DESKTOP, touchPoints: 0, keyboard: true });
	p.api.enter();
	assert.deepEqual(p.calls.keys, []);
	p.set(true);
	assert.deepEqual(p.calls.keys, ['Escape']);
	p.set(false);
	assert.deepEqual(p.calls.keys, ['Escape', 'unlock']);
}

// Back on a phone: one history entry of the page's own, added at a touch once the game listens, and asked for again
// by the game after each Back it used.
{
	const p = page({ ua: ANDROID });
	p.window.uitersOpeningDone = true;
	p.touch();
	assert.deepEqual(p.history, []); // The game does not listen yet.
	let backs = 0;
	p.back.listen(() => { backs += 1; });
	p.touch();
	p.touch();
	assert.deepEqual(p.history, ['back']);
	assert.equal(p.back.isArmed(), true);
	p.window.fire('popstate');
	assert.equal(backs, 1);
	assert.equal(p.back.isArmed(), false);
	p.window.fire('popstate'); // Not the page's entry: the browser is leaving.
	assert.equal(backs, 1);
	p.back.arm(); // The game used the press.
	assert.deepEqual(p.history, ['back', 'back']);
}

// Cài đặt: the choice is applied and kept; "off" also stops the page from entering by itself.
{
	const p = page({ ua: ANDROID });
	p.window.uitersOpeningDone = true;
	p.touch();
	p.set(true);
	p.api.choose(false);
	assert.equal(p.calls.exit, 1);
	assert.deepEqual(p.calls.stored, ['uiters.fullscreen', 'off']);
	p.set(false);
	p.touch();
	assert.equal(p.calls.enter.length, 1);
	assert.equal(p.api.choose(true), true);
	assert.equal(p.calls.enter.length, 2);
	assert.deepEqual(p.calls.stored, ['uiters.fullscreen', 'on']);
}
