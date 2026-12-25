// Run by test_web_size.py: window.uitersDownload of game/web/shell.html with a simulated server. No network.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';

const html = readFileSync(process.argv[2], 'utf8');
const start = html.indexOf('window.uitersDownload = (function () {');
const script = html.slice(start, html.indexOf('\n}());\n', start) + 6);
assert.ok(start > 0 && script.endsWith('}());'));

const WASM = 'index.v1.wasm';
const PCK = 'index.v1.pck';
// The proportions of the real release: the engine is most of the unpacked bytes and little of the traffic.
const SIZES = { [WASM]: 40_000, [PCK]: 20_000 };
// Half of the pack's content is music: it is most of the download.
const SENT = {
	[WASM]: { br: 7_000_000, gzip: 10_000_000, curve: [0.25, 0.5, 0.75, 1] },
	[PCK]: { br: 15_000_000, gzip: 17_000_000, curve: [0.4, 0.8, 0.9, 1] },
};

// A page whose fetch answers with bodies the test fills by hand, as a slow network would.
function page(sent, encoding) {
	const bodies = {};
	const asked = [];
	const failures = [];
	let silent = false;
	// The page's timers: they run when the test says so.
	const timers = new Set();
	const clock = {
		setTimeout(run, ms) { const timer = { run, ms }; timers.add(timer); return timer; },
		clearTimeout(timer) { timers.delete(timer); },
	};
	const window = {
		fetch(resource, options) {
			assert.equal(this, window);
			asked.push([resource, options]);
			if (resource === 'missing') return Promise.resolve(new Response('', { status: 404 }));
			if (silent) return new Promise(() => {});
			const body = new ReadableStream({ start(controller) { bodies[resource] = controller; } });
			const headers = { 'content-type': 'application/wasm' };
			if (encoding) headers['content-encoding'] = encoding;
			return Promise.resolve(new Response(body, { headers }));
		},
	};
	runInNewContext(script, { window, Response, ReadableStream, AbortController, ...clock });
	window.uitersDownload.watch(SIZES, sent, (error) => failures.push(error.message));
	// Sends `bytes` of a file and reads them as the engine does.
	const reading = {};
	const open = async (name) => { reading[name] = (await window.fetch(name)).body.getReader(); };
	const send = async (name, bytes) => {
		bodies[name].enqueue(new Uint8Array(bytes));
		assert.equal((await reading[name].read()).value.length, bytes);
	};
	// Runs the waiting timer of `ms`, once the page has set it.
	const settled = () => new Promise((resolve) => setImmediate(resolve));
	const wait = async (ms) => {
		await settled();
		const timer = [...timers].find((one) => one.ms === ms);
		assert.ok(timer, `a timer of ${ms} ms`);
		timers.delete(timer);
		timer.run();
		await settled();
	};
	const hush = () => { silent = true; };
	return { window, bodies, reading, asked, failures, timers, open, send, wait, hush, now: () => window.uitersDownload.now() };
}

// Brotli: a file weighs what it costs on the network, not what it unpacks to.
{
	const p = page(SENT, 'br');
	assert.deepEqual({ ...p.now() }, { share: 0, line: 'Đang tải… 0%' }, 'no size is claimed before the server answers');
	await p.open(WASM);
	assert.equal(p.now().line, 'Đang tải… 0% · 0,0 trên 22,0 MB', 'the pack is taken to come as the engine does');
	await p.send(WASM, 40_000);
	assert.equal(p.now().line, 'Đang tải… 31% · 7,0 trên 22,0 MB', 'the whole engine is a third of the wait, not two');
	await p.open(PCK);
	await p.send(PCK, 2_500);
	assert.equal(p.now().line, 'Đang tải… 45% · 10,0 trên 22,0 MB', 'between two points of the curve');
	await p.send(PCK, 7_500);
	assert.equal(p.now().line, 'Đang tải… 86% · 19,0 trên 22,0 MB', 'half unpacked, four fifths downloaded');
	await p.send(PCK, 9_999);
	assert.ok(p.now().line.startsWith('Đang tải… 99%'), 'never 100% while a byte is missing');
	await p.send(PCK, 1);
	assert.deepEqual({ ...p.now() }, { share: 1, line: 'Đang khởi động…' });
	p.bodies[PCK].close();
	assert.equal((await p.reading[PCK].read()).done, true, 'the end of the file reaches the engine');
}

// A browser without brotli downloads the gzip files.
{
	const p = page(SENT, 'gzip');
	await p.open(WASM);
	assert.equal(p.now().line, 'Đang tải… 0% · 0,0 trên 27,0 MB');
}

// A server that compresses nothing (a local export): the unpacked sizes are the truth.
{
	const p = page({}, '');
	await p.open(WASM);
	await p.send(WASM, 20_000);
	assert.equal(p.now().line, 'Đang tải… 33% · 0,0 trên 0,1 MB');
}

// Compressed in a way the build did not measure: a percent, and no MB that would be a guess.
{
	const p = page(SENT, 'zstd');
	await p.open(WASM);
	await p.send(WASM, 20_000);
	assert.equal(p.now().line, 'Đang tải… 33%');
}

// The engine's loader does not see a body that breaks, so the page goes on with it: the file is asked for again, and the
// engine gets each byte once. Silence, and an end that comes too early, count as broken.
{
	const p = page(SENT, 'br');
	const file = Uint8Array.from({ length: 40_000 }, (_, index) => index % 251);
	await p.open(WASM);
	p.bodies[WASM].enqueue(file.slice(0, 10_000));
	const got = [...(await p.reading[WASM].read()).value];
	for (const [stop, delay] of [
		[() => p.bodies[WASM].error(new Error('connection lost')), 1000],
		[() => p.wait(20_000), 2000],
		[() => p.bodies[WASM].close(), 3000],
	]) {
		const next = p.reading[WASM].read();
		const { share } = p.now();
		await stop();
		await p.wait(delay);
		assert.equal(p.now().share, share, 'the percent stays where it was');
		// The new body starts at the first byte and comes in pieces of its own.
		const from = got.length;
		p.bodies[WASM].enqueue(file.slice(0, from - 1000));
		p.bodies[WASM].enqueue(file.slice(from - 1000, from + 5000));
		const { value } = await next;
		assert.equal(value.length, 5000, 'only what the engine does not have');
		got.push(...value);
	}
	assert.equal(p.asked.filter(([name]) => name === WASM).length, 4);
	p.bodies[WASM].enqueue(file.slice(got.length));
	got.push(...(await p.reading[WASM].read()).value);
	assert.deepEqual(got, [...file]);
	p.bodies[WASM].close();
	assert.equal((await p.reading[WASM].read()).done, true);
	assert.deepEqual(p.failures, []);
	assert.equal(p.timers.size, 0, 'nothing is left waiting');
}

// After five tries it is over, and the page is told.
{
	const p = page(SENT, 'br');
	await p.open(WASM);
	await p.send(WASM, 10_000);
	const next = p.reading[WASM].read();
	const over = assert.rejects(next, /connection lost/);
	for (const delay of [1000, 2000, 3000, 4000]) {
		p.bodies[WASM].error(new Error('connection lost'));
		assert.deepEqual(p.failures, []);
		await p.wait(delay);
	}
	p.bodies[WASM].error(new Error('connection lost'));
	await over;
	assert.deepEqual(p.failures, ['connection lost']);
	assert.ok(p.now().line.startsWith('Đang tải… 7%'), 'the percent never went back');
}

// No answer at all: that request is ended (the browser keeps the next one for the same file behind it) and fails, so
// the engine asks again. Other requests pass untouched.
{
	const p = page(SENT, 'br');
	const options = { method: 'HEAD' };
	assert.equal((await p.window.fetch('missing', options)).status, 404);
	assert.deepEqual(p.asked.at(-1), ['missing', options]);
	p.hush();
	const answer = assert.rejects(p.window.fetch(PCK), /went silent/);
	await p.wait(20_000);
	await answer;
	assert.equal(p.asked.at(-1)[1].signal.aborted, true);
}
