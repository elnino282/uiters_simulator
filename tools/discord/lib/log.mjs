// One line per decision, a summary, and the exit code. Every line passes through the Redactor.
//   CREATE    something that does not exist yet and will be (or was) created
//   UPDATE    the bot's own seed message differs from config and will be (or was) edited (--apply-messages)
//   SKIP      already there, or left alone on purpose
//   CONFLICT  cannot decide safely (wrong type, other category, ambiguous name, unsafe permissions): nothing is done
//   PROPOSE   a change to something that exists; never applied, listed for an admin to review
//   WARNING   a limitation (missing Community feature, unreadable section) that does not stop the run
//   ERROR     a failure: missing permission, a bad config, an API error
//   MANUAL    a step only an admin can do in the Discord app
//   DONE      an action that was applied

export const LEVELS = ['CREATE', 'UPDATE', 'SKIP', 'CONFLICT', 'PROPOSE', 'WARNING', 'ERROR', 'MANUAL', 'DONE', 'INFO'];

export class Logger {
	constructor(redactor, write = (line) => process.stdout.write(`${line}\n`)) {
		this.redactor = redactor;
		this.write = write;
		this.entries = [];
	}

	log(level, text) {
		if (!LEVELS.includes(level)) throw new Error(`unknown log level ${level}`);
		const safe = this.redactor.text(text);
		this.entries.push({ level, text: safe });
		this.write(`${level.padEnd(8)} ${safe}`);
	}

	count(level) {
		return this.entries.filter((entry) => entry.level === level).length;
	}

	/** Prints the counts and the manual steps; returns the exit code (1 errors, 2 conflicts or proposals, else 0). */
	summary(title = 'Summary') {
		const counts = ['CREATE', 'UPDATE', 'DONE', 'SKIP', 'CONFLICT', 'PROPOSE', 'WARNING', 'ERROR', 'MANUAL']
			.map((level) => `${level} ${this.count(level)}`)
			.join(', ');
		this.write('');
		this.write(`${title}: ${counts}`);
		if (this.count('ERROR')) return 1;
		if (this.count('CONFLICT') || this.count('PROPOSE')) return 2;
		return 0;
	}
}

/** A Discord API error as one line: status, Discord's code and message; never headers or request bodies. */
export function describeError(error) {
	if (!error) return 'unknown error';
	const parts = [];
	if (error.status) parts.push(`HTTP ${error.status}`);
	if (error.code !== undefined && typeof error.code === 'number') parts.push(`code ${error.code}`);
	parts.push(error.rawError?.message ?? error.message ?? String(error));
	return parts.join(' ');
}
