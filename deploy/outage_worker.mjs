// PD-117. build_outage.py appends OUTAGE_HTML to this module for Cloudflare.
export default {
	async fetch(request) {
		const { pathname } = new URL(request.url);
		if (request.method !== 'GET' || (pathname !== '/' && pathname !== '/index.html')
				|| request.headers.has('Upgrade')) {
			return fetch(request);
		}

		const controller = new AbortController();
		const timeout = setTimeout(() => controller.abort(), 10000);
		try {
			const response = await fetch(request, { signal: controller.signal });
			if (response.status < 500 || response.headers.get('cf-mitigated') === 'challenge') {
				return response;
			}
		} catch {
			// A tunnel failure can also reject the request before any headers arrive.
		} finally {
			clearTimeout(timeout);
		}

		return new Response(OUTAGE_HTML, {
			status: 503,
			headers: {
				'Content-Type': 'text/html; charset=utf-8',
				'Cache-Control': 'no-store',
				'Retry-After': '10',
				'Content-Security-Policy': "default-src 'none'; connect-src 'self'; img-src data:; style-src 'unsafe-inline'; script-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'",
				'X-Content-Type-Options': 'nosniff',
				'Referrer-Policy': 'no-referrer',
			},
		});
	},
};
