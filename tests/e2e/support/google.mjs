// A stand-in for Google sign-in: the script the page loads, a key of our own that signs the ID tokens, and the address
// the server fetches that key from (probe_server.gd --certs-url). Nothing here talks to Google.
import crypto from 'node:crypto';
import http from 'node:http';
import { CLIENT_ID } from './server.mjs';

export const GOOGLE_SCRIPT = 'https://accounts.google.com/gsi/client';
const KEY_ID = 'e2e';

// The parts of google.accounts.id that game/web/shell.html calls. The button asks the test for the token
// (window.e2eCredential) with what the page gave initialize().
export const SCRIPT_BODY = `window.google = { accounts: { id: {
	initialize(options) { this.options = options; },
	renderButton(slot) {
		const button = document.createElement('button');
		button.textContent = 'Fake Google';
		button.onclick = async () => this.options.callback({ credential: await window.e2eCredential(this.options.client_id, this.options.nonce) });
		slot.append(button);
	},
	prompt() {},
	disableAutoSelect() {},
} } };`;

const encode = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');

export class FakeGoogle {
	/** How often the server asked for the keys. */
	asked = 0;
	#keys = crypto.generateKeyPairSync('rsa', { modulusLength: 2048 });
	#server;

	async listen() {
		const key = { ...this.#keys.publicKey.export({ format: 'jwk' }), kid: KEY_ID, alg: 'RS256', use: 'sig' };
		this.#server = http.createServer((_request, response) => {
			this.asked += 1;
			response.writeHead(200, { 'Content-Type': 'application/json', 'Cache-Control': 'public, max-age=3600' }).end(JSON.stringify({ keys: [key] }));
		});
		await new Promise((done) => this.#server.listen(0, '127.0.0.1', done));
		this.certsUrl = `http://127.0.0.1:${this.#server.address().port}/certs`;
	}

	/** A signed ID token: right for this game unless `claims` says otherwise. */
	token(claims) {
		const now = Math.floor(Date.now() / 1000);
		const body = `${encode({ alg: 'RS256', kid: KEY_ID, typ: 'JWT' })}.${encode({
			iss: 'https://accounts.google.com', aud: CLIENT_ID, iat: now, exp: now + 3600, email_verified: true, ...claims,
		})}`;
		return `${body}.${crypto.sign('sha256', Buffer.from(body), this.#keys.privateKey).toString('base64url')}`;
	}

	async close() {
		this.#server.closeAllConnections();
		await new Promise((done) => this.#server.close(done));
	}
}
