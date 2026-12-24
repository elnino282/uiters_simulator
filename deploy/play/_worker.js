// PD-126: the game server's second address, a Cloudflare Pages project (docs/DEPLOYMENT.md §12). It hands the game
// socket to the site's own /ws, through Cloudflare's network instead of the player's route to the site's addresses.
// Only /ws gets here (_routes.json). A client that cannot open it uses the site's /ws (NetClient).
const GAME = 'https://uiters.vinci-048.tech';

export default {
	async fetch(request) {
		if (new URL(request.url).pathname !== '/ws') return new Response(null, { status: 404 });
		if (request.headers.get('Upgrade')?.toLowerCase() !== 'websocket') return new Response(null, { status: 426 });
		// The Caddyfile's rule for /ws: the game's page, or no Origin (the Android app).
		const origin = request.headers.get('Origin');
		if (origin !== null && origin !== GAME) return new Response(null, { status: 403 });
		return fetch(new Request(GAME + '/ws', request));
	},
};
