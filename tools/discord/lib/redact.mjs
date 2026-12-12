// Keeps secrets out of every log line, report and snapshot.
// A Redactor knows the secret strings of this run (the bot token, webhook tokens and URLs) and replaces them wherever
// they appear; redactObject() also drops fields that hold secrets by name, whatever their value.

const SECRET_FIELDS = new Set(['token', 'url', 'access_token', 'refresh_token', 'client_secret', 'webhook_url']);
// A Discord webhook URL carries its token in the path.
const WEBHOOK_URL = /https:\/\/(?:(?:ptb|canary)\.)?discord(?:app)?\.com\/api\/(?:v\d+\/)?webhooks\/\d+\/[\w-]+/g;
// Bot tokens: three base64url parts separated by dots.
const BOT_TOKEN = /\b[\w-]{23,28}\.[\w-]{6,7}\.[\w-]{27,40}\b/g;

export class Redactor {
	constructor() {
		this.secrets = new Set();
	}

	/** Registers a secret string (ignored when empty or too short to be one). */
	add(secret) {
		if (typeof secret === 'string' && secret.length >= 8) this.secrets.add(secret);
		return this;
	}

	/** Returns the text with every known secret, webhook URL and token-shaped string replaced. */
	text(value) {
		let out = String(value);
		for (const secret of this.secrets) out = out.split(secret).join('[redacted]');
		return out.replace(WEBHOOK_URL, '[redacted webhook URL]').replace(BOT_TOKEN, '[redacted token]');
	}

	/** Deep copy without secret fields, with secret strings replaced. */
	object(value) {
		if (Array.isArray(value)) return value.map((item) => this.object(item));
		if (value && typeof value === 'object') {
			const out = {};
			for (const [key, item] of Object.entries(value)) {
				if (SECRET_FIELDS.has(key)) {
					if (item !== null && item !== undefined) out[key] = '[redacted]';
					continue;
				}
				out[key] = this.object(item);
			}
			return out;
		}
		if (typeof value === 'string') return this.text(value);
		return value;
	}

	/** True when the text still holds a registered secret (a last check before a file is written). */
	leaks(text) {
		for (const secret of this.secrets) if (text.includes(secret)) return true;
		return false;
	}
}
