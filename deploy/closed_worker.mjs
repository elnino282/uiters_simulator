// The Web build is closed to the public (docs/DEPLOYMENT.md §13). This Worker answers every page and file of the site
// with a notice. Routes without a Worker keep what the Android app needs on the tunnel: /ws, Discord linking, the
// health checks, the privacy page and the credits.
const PAGE = `<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>UITERS SIMULATOR</title>
<style>
body { margin: 0; min-height: 100vh; display: grid; place-items: center; background: #0b2a5b; color: #fff; font: 18px/1.6 system-ui, sans-serif; }
main { max-width: 32rem; padding: 2rem; text-align: center; }
h1 { font-size: 1.6rem; }
a { color: #9cc9ff; }
</style>
</head>
<body>
<main>
<h1>UITERS SIMULATOR</h1>
<p>Bản web đang tạm đóng. Cảm ơn bạn đã ghé chơi!</p>
<p><a href="/privacy.html">Quyền riêng tư</a></p>
</main>
</body>
</html>
`;

export default {
	async fetch() {
		return new Response(PAGE, {
			status: 503,
			headers: {
				'Content-Type': 'text/html; charset=utf-8',
				'Cache-Control': 'no-store',
				'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'",
				'X-Content-Type-Options': 'nosniff',
				'Referrer-Policy': 'no-referrer',
			},
		});
	},
};
