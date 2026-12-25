// Run by test_web_shell.py: the two scripts of game/web/shell.html together in a simulated page: the canvas size, the
// "Tải lại" card, the scissor answer and the start of the engine. No network.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createContext, runInContext } from 'node:vm';

const html = readFileSync(process.argv[2], 'utf8');
const scripts = [...html.matchAll(/<script>\n([\s\S]*?)\t\t<\/script>/g)].map((match) => match[1]);
assert.equal(scripts.length, 2);
const [pageScript, startScript] = scripts;
assert.ok(html.indexOf(pageScript) < html.indexOf('<script src="$GODOT_URL">'), 'the page listens before the engine does');
const WASM = 'index.v1.wasm';
const settled = async () => { for (let i = 0; i < 20; i++) await null; };

function element() {
	const listeners = [];
	const attributes = new Set();
	return {
		style: {}, textContent: '', attributes, content: {},
		addEventListener(type, listener, capture) { listeners.push({ type, listener, capture }); },
		removeEventListener() {},
		fire(type, event = {}) { for (const entry of listeners.filter((one) => one.type === type)) entry.listener(event); },
		toggleAttribute(name, on) { attributes[on ? 'add' : 'delete'](name); },
		getContext: () => new Proxy({}, { get: () => () => {} }),
		focus() { this.focused = true; },
		remove() {},
		listeners,
	};
}

// `without` names what this browser lacks. The box is the body's, in CSS pixels.
function page({ box = [1280, 720], ratio = 1, without = [], assembly = WebAssembly } = {}) {
	const elements = {};
	const frames = [];
	const calls = { reload: 0, asked: [], resized: 0, load: 0, start: 0 };
	const canvas = element();
	for (const side of ['width', 'height']) {
		let value = side === 'width' ? 300 : 150;
		Object.defineProperty(canvas, side, { get: () => value, set(now) { value = now; calls.resized += 1; } });
	}
	elements.canvas = canvas;
	class WebGL2RenderingContext {
		enable(capability) { calls.asked.push(['enable', capability]); }
		disable(capability) { calls.asked.push(['disable', capability]); }
		getParameter(name) { calls.asked.push(['getParameter', name]); return 'asked'; }
	}
	const view = { box, ratio };
	const window = Object.assign(element(), {
		WebGL2RenderingContext, WebAssembly: assembly, location: { reload() { calls.reload += 1; } }, fetch() {},
		scrollX: 0, scrollY: 0, matchMedia: () => ({ matches: false }), requestAnimationFrame(callback) { frames.push(callback); },
	});
	for (const name of without) delete window[name];
	Object.defineProperties(window, {
		devicePixelRatio: { get: () => view.ratio },
		// As a browser reports them: whole CSS pixels.
		innerWidth: { get: () => Math.floor(view.box[0]) },
		innerHeight: { get: () => Math.floor(view.box[1]) },
	});
	const document = Object.assign(element(), {
		body: { getBoundingClientRect: () => ({ width: view.box[0], height: view.box[1] }) },
		documentElement: {},
		getElementById: (id) => elements[id] ||= element(),
		createElement: element,
	});
	const context = createContext({
		window, document, navigator: { userAgent: 'Chrome', maxTouchPoints: 0 }, Image: class {}, history: {}, setTimeout, clearTimeout,
		Response, ReadableStream, AbortController, console: { error() {} }, ...(window.WebAssembly ? { WebAssembly: assembly } : {}),
	});
	runInContext(pageScript, context);
	const frame = () => { for (const callback of frames.splice(0)) callback(); };
	return { window, document, canvas, context, calls, view, frame, elements, broken: () => (elements['uiters-broken'].style.display === 'flex' ? elements['uiters-broken-text'].textContent : null) };
}

// The canvas has every device pixel of the page, so the game keeps the whole step of its scale.
for (const [box, ratio, size, scale] of [
	[[914.2857, 411.4286], 2.625, [2400, 1080], 3], // A 1080p Android phone.
	[[872.7273, 392.7273], 2.75, [2400, 1080], 3],
	[[914.2857, 411.4286], 1.75, [1600, 720], 2],
	[[844, 390], 3, [2532, 1170], 3],
	[[1163.6364, 654.5455], 1.1, [1280, 720], 2], // A desktop page zoomed in.
	[[1280, 720], 1, [1280, 720], 2],
]) {
	const p = page({ box, ratio });
	const label = `${box} at ${ratio}`;
	assert.deepEqual([p.canvas.width, p.canvas.height], size, label);
	assert.equal(p.window.uitersFit(p.canvas.width, p.canvas.height, 640, 360).scaleX, scale, label);
	assert.ok(Math.abs(parseFloat(p.canvas.style.width) - size[0] / ratio) < 0.001, label);
	const stage = p.elements['uiters-opening-stage'].style;
	assert.ok(Math.abs(parseFloat(stage.width) - (640 * scale) / ratio) < 0.001, `${label}: the loading screen has the game's size`);
	assert.equal(p.elements['uiters-small'].attributes.has('data-small'), false, label);
}

// It follows the page before each frame, and is left alone (setting its size empties it) while nothing changes.
{
	const p = page({ box: [1280, 720] });
	const resized = p.calls.resized;
	p.frame();
	p.frame();
	assert.equal(p.calls.resized, resized);
	p.view.box = [640, 360];
	p.view.ratio = 2; // Zoomed in: the same device pixels.
	p.frame();
	assert.deepEqual([p.canvas.width, p.canvas.height, p.canvas.style.width], [1280, 720, '640px']);
	p.view.box = [300, 200];
	p.frame();
	assert.deepEqual([p.canvas.width, p.canvas.height], [600, 400]);
	p.window.fire('resize');
	assert.equal(p.elements['uiters-small'].attributes.has('data-small'), true);
}

// A page zoom that keeps the canvas's pixels tells the game nothing: the page moves Google's button by itself.
{
	const p = page({ box: [1280, 720] });
	p.canvas.getBoundingClientRect = () => ({ left: 0, top: 0, width: parseFloat(p.canvas.style.width) });
	const box = p.document.getElementById('uiters-google');
	box.contains = () => false;
	const zoom = (ratio) => {
		p.view.box = [1280 / ratio, 720 / ratio];
		p.view.ratio = ratio;
		p.window.fire('resize');
		p.frame();
	};
	zoom(2);
	assert.equal(box.style.left, undefined, 'no button, nothing to move');
	p.window.uitersGoogle.show('client', 'nonce', 160, 200, 320, 32, 640, 360, () => {});
	assert.deepEqual([box.style.left, box.style.width], ['160px', '320px']);
	zoom(1.25);
	assert.deepEqual([box.style.left, box.style.width], ['256px', '512px']);
	p.window.uitersGoogle.hide();
	zoom(1);
	assert.equal(box.style.display, 'none');
}

// The browser takes the graphics away: the page's card instead of the engine's English alert, and a way back.
{
	const p = page();
	p.window.uitersOpeningDone = true;
	const lost = p.canvas.listeners.filter((one) => one.type === 'webglcontextlost');
	assert.equal(lost.length, 1);
	assert.equal(lost[0].capture, true);
	const stopped = [];
	p.canvas.fire('webglcontextlost', { preventDefault: () => stopped.push('default'), stopImmediatePropagation: () => stopped.push('alert') });
	assert.deepEqual(stopped, ['default', 'alert']);
	assert.match(p.broken(), /phần đồ họa/);
	assert.equal(p.elements['uiters-broken-reload'].focused, true);
	assert.equal(p.calls.reload, 0);
	p.elements['uiters-broken-reload'].fire('click');
	assert.equal(p.calls.reload, 1);
}

// The engine crashes in play. Other errors, and those of Google's script (no error object), are not the game's end.
{
	const p = page();
	p.window.uitersOpeningDone = true;
	p.window.fire('error', { error: new TypeError('x') });
	p.window.fire('error', { error: null });
	p.window.fire('error', { error: runInContext('new RangeError("Invalid array length")', p.context) });
	p.window.fire('unhandledrejection', { reason: undefined });
	assert.equal(p.broken(), null);
	p.window.fire('error', { error: new WebAssembly.RuntimeError('memory access out of bounds') });
	assert.match(p.broken(), /gặp lỗi và phải dừng/);
	const deep = page();
	deep.window.uitersOpeningDone = true;
	deep.window.fire('error', { error: runInContext('new RangeError("Maximum call stack size exceeded")', deep.context) });
	assert.match(deep.broken(), /gặp lỗi và phải dừng/);
}

// The engine cannot be compiled, or gets no memory: the loader leaves these to nobody.
for (const error of ['new WebAssembly.CompileError("invalid opcode")', 'new RangeError("Out of memory")']) {
	const p = page();
	p.window.fire('unhandledrejection', { reason: runInContext(error, p.context) });
	assert.match(p.broken(), /Không mở được game/, error);
}

// WebGL is not asked for the scissor test: the page knows it, for each context by itself.
{
	const p = page();
	const [gl, other] = [new p.window.WebGL2RenderingContext(), new p.window.WebGL2RenderingContext()];
	assert.equal(gl.getParameter(0x0C11), false);
	gl.enable(0x0C11);
	assert.equal(gl.getParameter(0x0C11), true);
	assert.equal(other.getParameter(0x0C11), false);
	gl.enable(0x0BE2); // Blending changes nothing here.
	gl.disable(0x0BE2);
	assert.equal(gl.getParameter(0x0C11), true);
	gl.disable(0x0C11);
	assert.equal(gl.getParameter(0x0C11), false);
	assert.deepEqual(p.calls.asked, [['enable', 0x0C11], ['enable', 0x0BE2], ['disable', 0x0BE2], ['disable', 0x0C11]], 'WebGL gets every change');
	assert.equal(gl.getParameter(0x8CA6), 'asked');
	gl.enable(0x0C11);
	p.canvas.fire('webglcontextrestored');
	assert.equal(gl.getParameter(0x0C11), false, 'a context that comes back starts over');
}

// The start of the engine. `load` and `start` are what its loader answers.
async function start(options, { load = () => Promise.resolve(), start: run = () => Promise.resolve() } = {}) {
	const p = page(options);
	class Engine {
		static getMissingFeatures() { return []; }
		static load() { p.calls.load += 1; return load(p); }
		startGame() { p.calls.start += 1; return run(p); }
	}
	p.context.Engine = Engine;
	p.failed = [];
	p.window.uitersOpening.fail = (message, screen) => p.failed.push([message, Boolean(screen)]);
	const config = { executable: 'index.v1', fileSizes: { [WASM]: 4 } };
	runInContext(startScript.replace('$GODOT_CONFIG', JSON.stringify(config)).replace('$GODOT_THREADS_ENABLED', 'false'), p.context);
	await settled();
	return p;
}
const arrived = (p) => { p.window.uitersDownload.now = () => ({ share: 1, line: '' }); };

{
	const p = await start();
	assert.deepEqual([p.calls.load, p.calls.start, p.window.uitersOpeningDone, p.broken()], [1, 1, true, null]);
}
// No answer from the server: the outage screen, which waits for it.
{
	const p = await start({}, { load: () => Promise.reject(new Error('503')) });
	assert.deepEqual(p.failed, [['Không tải được trò chơi.', true]]);
	assert.equal(p.broken(), null);
}
// Everything arrived and the engine does not start: waiting for the server would reload the page without end.
{
	const p = await start({}, { start: (one) => { arrived(one); return Promise.reject(new Error('no memory')); } });
	assert.deepEqual(p.failed, []);
	assert.match(p.broken(), /Không mở được game/);
}
// A browser without SIMD, or without WebAssembly, is told so before it downloads anything.
for (const options of [{ assembly: { validate: () => false } }, { without: ['WebAssembly', 'WebGL2RenderingContext'] }]) {
	const p = await start(options);
	assert.equal(p.calls.load, 0);
	assert.equal(p.failed.length, 1);
	assert.match(p.failed[0][0], /WebAssembly SIMD/);
}
