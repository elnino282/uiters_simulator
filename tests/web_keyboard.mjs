// Run by test_web_shell.py: window.uitersKeyboard of game/web/shell.html in a simulated browser. No network.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';

const html = readFileSync(process.argv[2], 'utf8');
const start = html.indexOf('window.uitersKeyboard = (function () {');
const script = html.slice(start, html.indexOf('\n}());\n', start) + 6);
assert.ok(start > 0 && script.endsWith('}());'));

function target() {
	const listeners = {};
	return {
		listeners,
		addEventListener(type, listener) { (listeners[type] ||= []).push(listener); },
		fire(type, event = {}) { for (const listener of listeners[type] || []) listener(event); },
	};
}

const element = (tag) => ({ matches: (selector) => selector.split(', ').includes(tag) });

// A phone's page 800 CSS pixels tall, 3 device pixels to one. `viewport` false is a browser without visualViewport.
function page({ viewport = true } = {}) {
	const body = element('body');
	const document = Object.assign(target(), { activeElement: body });
	const scrolls = [];
	const window = Object.assign(target(), {
		innerHeight: 800,
		devicePixelRatio: 3,
		scrollTo(x, y) { scrolls.push([x, y]); },
	});
	if (viewport) {
		window.visualViewport = Object.assign(target(), { height: 800, offsetTop: 0, scale: 1 });
	}
	runInNewContext(script, { window, document, Math, Boolean });
	const focus = (field) => {
		const left = document.activeElement;
		// The browser tells the field that is left first, while it may still be the active element.
		if (left !== body) document.fire('focusout', { target: left, relatedTarget: field === body ? null : field });
		document.activeElement = field;
		if (field !== body) document.fire('focusin', { target: field });
	};
	const show = (changes, type = 'resize') => {
		Object.assign(window.visualViewport, changes);
		window.visualViewport.fire(type);
	};
	return { api: window.uitersKeyboard, window, document, body, scrolls, focus, show };
}

// No field in use: 0, also when the visible part of the page is shorter (the address bar, a split screen).
{
	const p = page();
	assert.equal(p.api.height, 0);
	p.show({ height: 500 });
	assert.equal(p.api.height, 0);
	p.focus(element('button'));
	assert.equal(p.api.height, 0);
}

// A field in use and the keyboard up: what it covers, in device pixels.
{
	const p = page();
	const field = element('input');
	p.focus(field);
	assert.equal(p.api.height, 0); // The keyboard is not up yet.
	p.show({ height: 480 });
	assert.equal(p.api.height, 960);
	p.show({ height: 480.4 });
	assert.equal(p.api.height, 959); // A whole number.

	// An iPhone moves the page up under the keyboard: what is above the visible part is not covered.
	p.show({ height: 480, offsetTop: 120 }, 'scroll');
	assert.equal(p.api.height, 600);
	p.show({ offsetTop: 400 }, 'scroll');
	assert.equal(p.api.height, 0); // Never below 0.
	p.show({ offsetTop: 0 }, 'scroll');
	assert.equal(p.api.height, 960);

	// Pinch zoom makes the visible part smaller too: not a keyboard.
	p.show({ scale: 1.5, height: 320 });
	assert.equal(p.api.height, 0);
	p.show({ scale: 1, height: 480 });
	assert.equal(p.api.height, 960);

	// The keyboard is put away with the field still in use (Android's Back).
	p.show({ height: 800 });
	assert.equal(p.api.height, 0);
	p.show({ height: 480 });
	assert.equal(p.api.height, 960);

	// From one field to another the keyboard stays, and the page is left where it is.
	const area = element('textarea');
	p.focus(area);
	assert.equal(p.api.height, 960);
	assert.deepEqual(p.scrolls, []);

	// The field is left: 0 at once, before the browser has made the visible part taller, and the page is put back.
	p.focus(p.body);
	assert.equal(p.api.height, 0);
	assert.deepEqual(p.scrolls, [[0, 0]]);
	p.show({ height: 800 });
	assert.equal(p.api.height, 0);
}

// A browser without visualViewport: always 0, and leaving a field still puts the page back.
{
	const p = page({ viewport: false });
	p.focus(element('input'));
	assert.equal(p.api.height, 0);
	p.focus(p.body);
	assert.deepEqual(p.scrolls, [[0, 0]]);
}
