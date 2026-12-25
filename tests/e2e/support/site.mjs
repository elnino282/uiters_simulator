// The public site on this machine: the release's files with the headers of deploy/Caddyfile, and /ws passed to the game
// server, which is the one address the "Web Hosted" build connects to.
import fs from 'node:fs';
import http from 'node:http';
import net from 'node:net';
import path from 'node:path';

const ROOT = path.resolve(import.meta.dirname, '../../..');
const TYPES = {
	html: 'text/html; charset=utf-8', js: 'text/javascript; charset=utf-8', css: 'text/css; charset=utf-8', wasm: 'application/wasm',
	png: 'image/png', webmanifest: 'application/manifest+json',
};
const RELEASE_FILE = /^\/index\.[^/]+\.(wasm|pck|js)$/;

/** The headers Caddy gives every file of the site `name` (":80", ":8081"). */
function caddyHeaders(name) {
	const caddyfile = fs.readFileSync(path.join(ROOT, 'deploy/Caddyfile'), 'utf8');
	const site = caddyfile.split(`\n${name} {\n`)[1]?.split('\n}\n')[0];
	if (!site) throw new Error(`deploy/Caddyfile has no site ${name}`);
	const headers = Object.fromEntries([...site.matchAll(/^\t+header ([\w-]+) "(.*)"$/gm)].map((found) => [found[1], found[2]]));
	delete headers['Strict-Transport-Security'];  // the browser would then refuse http://localhost
	delete headers['Cache-Control'];  // depends on the file, below
	return headers;
}

export class Site {
	/** Paths asked for that the site does not have. */
	missing = [];
	/** Where /ws and /api/admin/ go; 0: nowhere (Caddy then answers 502). */
	gamePort = 0;
	adminPort = 0;
	#sockets = new Set();
	#server;

	/** `folder`: what to serve; `caddy`: the site of deploy/Caddyfile whose headers it gets. */
	constructor(folder, caddy = ':80') {
		this.folder = folder;
		this.headers = caddyHeaders(caddy);
		this.#server = http.createServer((request, response) => this.#answer(request, response));
		this.#server.on('upgrade', (request, socket, head) => this.#upgrade(request, socket, head));
	}

	async listen() {
		await new Promise((done) => this.#server.listen(0, '127.0.0.1', done));
		this.url = `http://localhost:${this.#server.address().port}/`;
	}

	/** Cuts every game connection at once, as a network change does. Returns how many there were. */
	drop() {
		const count = this.#sockets.size;
		for (const socket of this.#sockets) socket.destroy();
		return count;
	}

	async close() {
		this.drop();
		this.#server.closeAllConnections();
		await new Promise((done) => this.#server.close(done));
	}

	#answer(request, response) {
		const { pathname } = new URL(request.url, 'http://localhost');
		if (this.adminPort && pathname.startsWith('/api/admin/')) {
			const { origin, authorization, 'content-type': type, 'content-length': length } = request.headers;
			const passed = Object.fromEntries(Object.entries({ origin, authorization, 'content-type': type, 'content-length': length }).filter(([, value]) => value));
			const upstream = http.request({ port: this.adminPort, host: '127.0.0.1', path: request.url, method: request.method, headers: passed },
				(answer) => { response.writeHead(answer.statusCode, { ...answer.headers, ...this.headers }); answer.pipe(response); });
			upstream.on('error', () => response.writeHead(502).end());
			request.pipe(upstream);
			return;
		}
		if (pathname === '/healthz') {  // Caddy's own answer: the outage notice waits for it
			response.writeHead(200).end('ok');
			return;
		}
		const file = path.join(this.folder, path.normalize(pathname === '/' ? '/index.html' : pathname));
		if (!file.startsWith(this.folder) || !fs.statSync(file, { throwIfNoEntry: false })?.isFile()) {
			this.missing.push(pathname);
			response.writeHead(404).end();
			return;
		}
		// Caddy serves the .gz of the release (`precompressed`): the loading screen counts its bytes from that.
		const zipped = /\bgzip\b/.test(request.headers['accept-encoding'] ?? '') && fs.existsSync(`${file}.gz`);
		const sent = zipped ? `${file}.gz` : file;
		response.writeHead(200, {
			...this.headers,
			'Content-Type': TYPES[path.extname(file).slice(1)] ?? 'application/octet-stream',
			'Content-Length': fs.statSync(sent).size,
			'Cache-Control': RELEASE_FILE.test(pathname) ? 'public, max-age=31536000, immutable' : 'no-cache',
			...(zipped ? { 'Content-Encoding': 'gzip' } : {}),
		});
		fs.createReadStream(sent).pipe(response);
	}

	#upgrade(request, socket, head) {
		socket.on('error', () => socket.destroy());
		if (request.url !== '/ws' || !this.gamePort) {
			socket.end('HTTP/1.1 502 Bad Gateway\r\nConnection: close\r\nContent-Length: 0\r\n\r\n');
			return;
		}
		const upstream = net.connect(this.gamePort, '127.0.0.1', () => {
			const headers = [];
			for (let i = 0; i < request.rawHeaders.length; i += 2) headers.push(`${request.rawHeaders[i]}: ${request.rawHeaders[i + 1]}\r\n`);
			upstream.write(`GET / HTTP/1.1\r\n${headers.join('')}\r\n`);
			upstream.write(head);
			socket.pipe(upstream).pipe(socket);
		});
		this.#sockets.add(socket);
		const end = () => {
			this.#sockets.delete(socket);
			socket.destroy();
			upstream.destroy();
		};
		upstream.on('error', end).on('close', end);
		socket.on('close', end);
	}
}
