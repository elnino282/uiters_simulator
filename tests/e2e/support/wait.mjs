// Bounded waits on a condition: a browser test never sleeps for "long enough" (this machine may be ten times slower).

// The game draws with a software renderer here and may share the machine with other suites.
export const WAIT_MS = 45_000;

export const sleep = (ms) => new Promise((done) => setTimeout(done, ms));

/** The first truthy answer of `probe`, asked every 50 ms; an error naming `what` after `ms`. */
export async function until(probe, what, ms = WAIT_MS) {
	const end = Date.now() + ms;
	for (;;) {
		const answer = await probe();
		if (answer) return answer;
		if (Date.now() > end) throw new Error(`waited ${ms / 1000} s for ${what}`);
		await sleep(50);
	}
}
