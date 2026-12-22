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
	const window = {
		fetch(resource, options) {
			assert.equal(this, window);
			asked.push([resource, options]);
			if (resource === 'missing') return Promise.resolve(new Response('', { status: 404 }));
			const body = new ReadableStream({ start(controller) { bodies[resource] = controller; } });
			const headers = { 'content-type': 'application/wasm' };
			if (encoding) headers['content-encoding'] = encoding;
			return Promise.resolve(new Response(body, { headers }));
		},
	};
	runInNewContext(script, { window, Response, ReadableStream, Map, Array, Object, Math });
	window.uitersDownload.watch(SIZES, sent);
	// Sends `bytes` of a file and reads them as the engine does.
	const reading = {};
	const open = async (name) => { reading[name] = (await window.fetch(name)).body.getReader(); };
	const send = async (name, bytes) => {
		bodies[name].enqueue(new Uint8Array(bytes));
		assert.equal((await reading[name].read()).value.length, bytes);
	};
	return { window, bodies, reading, asked, open, send, now: () => window.uitersDownload.now() };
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

// The engine asks again after a broken download: that file starts over. Other requests pass untouched.
{
	const p = page(SENT, 'br');
	await p.open(WASM);
	await p.send(WASM, 40_000);
	p.bodies[WASM].error(new Error('connection lost'));
	await assert.rejects(p.reading[WASM].read(), /connection lost/);
	await p.open(WASM);
	assert.equal(p.now().line, 'Đang tải… 0% · 0,0 trên 22,0 MB');
	const options = { method: 'HEAD' };
	assert.equal((await p.window.fetch('missing', options)).status, 404);
	assert.deepEqual(p.asked.at(-1), ['missing', options]);
}
