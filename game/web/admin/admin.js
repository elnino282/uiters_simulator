// The admin page (PD-125). Its API is game/scripts/net/server_admin.gd: every request is a POST with a JSON body, the
// session token in Authorization. Whatever a player wrote reaches the page through textContent only (el()).
// Loaded as a module, so that none of its names becomes a global: open() would replace window.open, which Google's button
// needs for its popup.

const API = '/api/admin/';
const TOKEN_KEY = 'uiters_admin';
const DAY = 86400;
const ZONE = 7 * 3600;

const GAMES = {
	basketball_shootout: 'Ném bóng', piano: 'Piano', classroom: 'Ghế nóng lớp học',
	versus_npc: 'Bóng rổ với máy', football_npc: 'Bóng đá với máy', pool_npc: 'Bida với máy',
	pingpong_npc: 'Bóng bàn với máy', badminton_npc: 'Cầu lông với máy',
	basketball_versus: 'Bóng rổ', football: 'Bóng đá', pool: 'Bida', pingpong: 'Bóng bàn', badminton: 'Cầu lông',
};
const METRICS = {
	rounds: 'số lượt chơi', makes: 'số quả vào', best_streak: 'chuỗi vào liên tiếp', accuracy: 'độ chính xác (%)',
	score: 'điểm ghi được', completed: 'chơi hết bài', correct: 'số câu đúng',
};
/** How the choice of a metric names its limit, where a round counts 1. */
const MOST = { rounds: ' (tối đa % lượt một ngày)', completed: ' (1 lượt, hoặc cộng dồn vài lượt)' };
const SUBJECTS = {
	prog: 'Lập trình', dsa: 'Cấu trúc dữ liệu và giải thuật', net: 'Mạng máy tính', db: 'Cơ sở dữ liệu', os: 'Hệ điều hành',
	ai: 'Trí tuệ nhân tạo', uit: 'UIT', student: 'Đời sinh viên', science: 'Khoa học', viet: 'Việt Nam', world: 'Thế giới',
};
const CATEGORIES = { tech: 'Công nghệ', student: 'Sinh viên', science: 'Khoa học', viet: 'Việt Nam', world: 'Thế giới' };
const ACTIONS = {
	report_done: 'Xử lý báo cáo', mute: 'Khóa chat', unmute: 'Mở chat', ban: 'Khóa tài khoản', unban: 'Mở tài khoản',
	sign_out: 'Đăng xuất mọi nơi', rename: 'Đặt lại tên', wipe_scores: 'Xóa điểm', question_save: 'Sửa câu hỏi',
	question_hide: 'Ẩn câu hỏi', question_show: 'Hiện câu hỏi', questions_publish: 'Xuất bản câu hỏi',
	questions_discard: 'Bỏ bản nháp câu hỏi', questions_restore: 'Quay lại bộ câu hỏi cũ', daily_save: 'Lưu thử thách ngày',
};
const PAGES = [
	['overview', 'Tổng quan', overviewPage], ['reports', 'Báo cáo', reportsPage], ['players', 'Người chơi', playersPage],
	['questions', 'Câu hỏi', questionsPage], ['quests', 'Nhiệm vụ', questsPage], ['audit', 'Nhật ký', auditPage],
];

const $ = (id) => document.getElementById(id);
let token = '';
/** Whether the page holds something typed and not saved. */
let unsaved = false;
/** Counts the pages opened, so that a slow answer never draws over a newer page. */
let visit = 0;
let shownHash = '';

// --- elements ---

function el(tag, props = {}, ...children) {
	const node = document.createElement(tag);
	for (const [key, value] of Object.entries(props)) {
		if (value === undefined || value === null) continue;
		if (key === 'class') node.className = value;
		else if (key.startsWith('on')) node.addEventListener(key.slice(2), value);
		else if (key.startsWith('aria-') || key.startsWith('data-') || key === 'for') node.setAttribute(key, value);
		else node[key] = value;
	}
	for (const child of children.flat(Infinity)) {
		if (child !== null && child !== undefined && child !== false) node.append(child);
	}
	return node;
}

const button = (text, onclick, kind = '') => {
	const node = el('button', { type: 'button', class: kind }, text);
	node.addEventListener('click', async () => {
		node.disabled = true;
		try {
			await onclick();
		} catch (error) {
			showError(error);
		} finally {
			node.disabled = false;
		}
	});
	return node;
};

const list = (items) => el('ul', {}, items.map((text) => el('li', {}, text)));
const errorBox = (text, items = []) => el('div', { class: 'error', role: 'alert' }, text, items.length ? list(items) : null);

function table(names, rows, stack = false) {
	const numbers = names.map((name) => name.startsWith('#'));
	const titles = names.map((name) => name.replace('#', ''));
	return el('div', { class: 'scroll' }, el('table', { class: stack ? 'stack' : '' },
		el('thead', {}, el('tr', {}, titles.map((title, i) => el('th', { scope: 'col', class: numbers[i] ? 'number' : '' }, title)))),
		el('tbody', {}, rows.map((row) => el('tr', {}, row.map((cell, i) =>
			el('td', { class: numbers[i] ? 'number' : '', 'data-name': titles[i] }, cell)))))));
}

function select(options, value, onchange) {
	const node = el('select', { onchange: () => onchange && onchange(node.value) },
		options.map(([key, text]) => el('option', { value: key }, text)));
	node.value = value;
	return node;
}

let toastTimer = 0;
function toast(text) {
	$('toast').textContent = text;
	clearTimeout(toastTimer);
	toastTimer = setTimeout(() => { $('toast').textContent = ''; }, 6000);
}

function showError(error) {
	if (error.login) return;
	console.error(error);
	toast([error.message, ...(error.errors || [])].join(' · '));
}

/** Asks in a dialog. `fields` build the form; resolves to their values, or null when closed. */
function ask({ title, body = [], hours, reason = false, note = false, ok = 'Đồng ý', bad = false }) {
	const dialog = $('dialog');
	const form = el('form', { method: 'dialog' }, el('h2', {}, title), body);
	const fields = {};
	if (hours) {
		fields.hours = select(hours, hours[0][0]);
		form.append(el('label', { class: 'field' }, el('span', {}, 'Trong bao lâu'), fields.hours));
	}
	if (reason) {
		fields.reason = el('input', { type: 'text', maxLength: 200, required: reason === 'required' });
		form.append(el('label', { class: 'field' }, el('span', {}, reason === 'required' ? 'Lý do (bắt buộc)' : 'Lý do'), fields.reason));
	}
	if (note) {
		fields.note = el('input', { type: 'text', maxLength: 120 });
		form.append(el('label', { class: 'field' }, el('span', {}, 'Ghi chú cho lần này'), fields.note));
	}
	form.append(el('div', { class: 'row' },
		el('button', { type: 'button', onclick: () => dialog.close('') }, ok ? 'Hủy' : 'Đóng'),
		ok ? el('button', { type: 'submit', class: bad ? 'bad' : 'main' }, ok) : null));
	return new Promise((resolve) => {
		let answer = null;
		form.addEventListener('submit', (event) => {
			event.preventDefault();
			answer = Object.fromEntries(Object.entries(fields).map(([key, node]) => [key, key === 'hours' ? Number(node.value) : node.value.trim()]));
			dialog.close();
		});
		dialog.replaceChildren(form);
		dialog.addEventListener('close', () => resolve(answer), { once: true });
		dialog.showModal();
	});
}

// --- words ---

const dateTime = new Intl.DateTimeFormat('vi-VN', { timeZone: 'Asia/Ho_Chi_Minh', day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' });
const dayName = new Intl.DateTimeFormat('vi-VN', { timeZone: 'Asia/Ho_Chi_Minh', weekday: 'short', day: '2-digit', month: '2-digit' });
const time = (seconds) => (seconds ? dateTime.format(new Date(seconds * 1000)) : 'chưa có');
const dayText = (day) => dayName.format(new Date((day * DAY - ZONE) * 1000));
const game = (id) => GAMES[id] || id;
const number = (value) => Number(value || 0).toLocaleString('vi-VN');

function ago(seconds, now) {
	const minutes = Math.max(0, Math.floor((now - seconds) / 60));
	if (minutes < 60) return `${minutes} phút`;
	return minutes < 48 * 60 ? `${Math.floor(minutes / 60)} giờ` : `${Math.floor(minutes / 1440)} ngày`;
}

function changesText(changes) {
	const parts = [[changes.added, 'câu thêm'], [changes.changed, 'câu sửa'], [changes.hidden, 'câu ẩn'], [changes.shown, 'câu hiện lại'], [changes.removed, 'câu không còn trong bộ']]
		.filter(([count]) => count > 0).map(([count, text]) => `${count} ${text}`);
	return parts.length ? parts.join(', ') : 'không khác bộ đang dùng';
}

const bankName = (id) => (id ? `bản xuất bản số ${id}` : 'bộ đóng gói theo game');

function holds(row, now) {
	return [
		row.banned_until > now ? el('span', { class: 'tag bad' }, `Khóa tài khoản đến ${time(row.banned_until)}`) : null,
		(row.muted_until || row.chat_muted_until) > now ? el('span', { class: 'tag bad' }, `Khóa chat đến ${time(row.muted_until || row.chat_muted_until)}`) : null,
	].filter(Boolean);
}

// --- requests ---

async function api(path, body = {}) {
	// With this header Cloudflare Access answers an ended session with a 401 instead of a redirect to its login page.
	const headers = { 'Content-Type': 'application/json', 'X-Requested-With': 'XMLHttpRequest' };
	const sent = token;
	if (sent) headers.Authorization = sent;
	let response;
	let answer = null;
	try {
		response = await fetch(API + path, { method: 'POST', headers, body: JSON.stringify(body), cache: 'no-store' });
		if ((response.headers.get('Content-Type') || '').startsWith('application/json')) answer = await response.json();
	} catch {
		throw new Error('Không gọi được máy chủ. Kiểm tra mạng rồi thử lại; nếu vẫn lỗi thì tải lại trang.');
	}
	if (answer === null) {
		throw new Error(response.status === 401 || response.status === 403
			? 'Phiên Cloudflare Access đã hết. Chép lại nội dung đang soạn rồi tải lại trang.'
			: `Máy chủ game không trả lời (mã ${response.status}).`);
	}
	if (response.ok) return answer;
	const error = Object.assign(new Error(answer.error || `Lỗi ${response.status}`), { status: response.status, errors: answer.errors || [], hash: answer.hash });
	if (response.status === 401 && path !== 'login') {
		error.login = true;
		if (!token || token !== sent) throw error;
		setToken('');
		showLogin($('page').hasChildNodes() ? 'Phiên đã hết. Đăng nhập lại để tiếp tục; nội dung đang soạn vẫn còn.' : 'Phiên trước đã hết. Đăng nhập lại.');
	}
	throw error;
}

function setToken(value) {
	token = value;
	if (value) sessionStorage.setItem(TOKEN_KEY, value);
	else sessionStorage.removeItem(TOKEN_KEY);
}

// --- login ---

let nonceTimer = 0;

function loginError(error) {
	$('login-error').replaceChildren(errorBox(error.message));
	if (error.hash) {
		$('login-error').append(el('p', {}, 'Mã của tài khoản này, để thêm vào ADMIN_GOOGLE_SUB_HASHES:'), el('p', {}, el('code', {}, error.hash)));
	}
}

function googleLibrary() {
	if (window.google && google.accounts) return Promise.resolve();
	return new Promise((resolve, reject) => {
		document.head.append(el('script', { src: 'https://accounts.google.com/gsi/client', onload: resolve,
			onerror: () => reject(new Error('Không tải được nút đăng nhập của Google.')) }));
	});
}

async function showLogin(text) {
	if ($('dialog').open) $('dialog').close();
	$('app').hidden = true;
	$('login').hidden = false;
	$('login-text').textContent = text;
	await newLogin();
}

/** A fresh one-time value and a button made with it: one is good for five minutes and one try. */
async function newLogin() {
	clearTimeout(nonceTimer);
	try {
		// The session may still be good: only the first request after a reload failed.
		if (token) {
			entered(await api('session'));
			return;
		}
		const start = await api('nonce');
		if (start.dev) {
			$('login-button').replaceChildren(button('Vào thử ở máy (không qua Google)', async () => entered(await api('login'))));
			return;
		}
		await googleLibrary();
		google.accounts.id.initialize({ client_id: start.client_id, nonce: start.nonce, ux_mode: 'popup', auto_select: false,
			callback: async (response) => {
				$('login-error').replaceChildren();
				try {
					entered(await api('login', { credential: response.credential, nonce: start.nonce }));
				} catch (error) {
					loginError(error);
					newLogin();
				}
			} });
		$('login-button').replaceChildren();
		google.accounts.id.renderButton($('login-button'), { type: 'standard', theme: 'outline', size: 'large', text: 'signin_with', locale: 'vi', width: 300 });
		nonceTimer = setTimeout(newLogin, 4 * 60 * 1000);
	} catch (error) {
		if (error.login) return;
		loginError(error);
		$('login-button').replaceChildren(button('Thử lại', async () => {
			$('login-error').replaceChildren();
			await newLogin();
		}));
	}
}

function entered(answer) {
	clearTimeout(nonceTimer);
	if (answer.token) setToken(answer.token);
	$('login').hidden = true;
	$('login-error').replaceChildren();
	$('app').hidden = false;
	$('me-name').textContent = answer.name || '';
	// After a session that ended, the page is still there with what was typed.
	if (!$('page').hasChildNodes()) open();
}

// --- pages ---

async function open() {
	const [name, ...rest] = location.hash.slice(1).split('/');
	const page = PAGES.find(([id]) => id === name) || PAGES[0];
	const mine = ++visit;
	unsaved = false;
	$('page').inert = false;
	shownHash = location.hash;
	for (const link of document.querySelectorAll('nav a')) {
		if (link.dataset.page === page[0]) {
			link.setAttribute('aria-current', 'page');
			link.scrollIntoView({ block: 'nearest', inline: 'center' });
		} else {
			link.removeAttribute('aria-current');
		}
	}
	document.title = `${page[1]} · Quản trị UITERS SIMULATOR`;
	const root = $('page');
	root.replaceChildren(el('p', { class: 'soft' }, 'Đang tải…'));
	let content;
	try {
		content = await page[2](decodeURIComponent(rest.join('/')));
	} catch (error) {
		if (error.login) {
			if (mine === visit) root.replaceChildren();
			return;
		}
		content = [el('h1', {}, page[1]), errorBox(error.message, error.errors), button('Thử lại', open)];
	}
	if (mine !== visit) return;
	root.replaceChildren(...[content].flat(Infinity).filter(Boolean));
	root.focus({ preventScroll: true });
	window.scrollTo(0, 0);
}

const go = (hash) => {
	unsaved = false;
	if (location.hash === hash) open();
	else location.hash = hash;
};

/** After a saved action: opens the page again, or `hash`, unless another page was opened since visit `mine`. That one
 * may hold something typed. */
function after(mine, hash) {
	if (mine !== visit) return;
	if (hash) go(hash);
	else open();
}

/** Runs `work` with the page locked, so that nothing typed meanwhile is lost when the page opens again. */
async function locked(work) {
	const mine = visit;
	$('page').inert = true;
	try {
		return await work();
	} finally {
		if (mine === visit) $('page').inert = false;
	}
}

window.addEventListener('hashchange', () => {
	if (location.hash === shownHash) return;
	if ($('app').hidden) {
		// Logged out: the page waits behind the login with what was typed; without one, the login opens the new address.
		if ($('page').hasChildNodes()) history.replaceState(null, '', shownHash || '#overview');
		return;
	}
	if (unsaved && !confirm('Nội dung đang soạn chưa lưu. Rời trang này?')) {
		history.replaceState(null, '', shownHash || '#overview');
		return;
	}
	open();
});
window.addEventListener('beforeunload', (event) => { if (unsaved) event.preventDefault(); });

async function overviewPage() {
	const data = await api('overview');
	const activity = data.activity;
	const added = (activity.new_players || []).reduce((sum, row) => sum + row.count, 0);
	const stat = (value, text, href) => el(href ? 'a' : 'div', { href }, el('b', {}, value), text);
	const reports = data.reports.count;
	const counts = (rows) => (rows && rows.length ? table(['Trò chơi', '#Lượt'], rows.map((row) => [game(row.game), number(row.count)])) : el('p', { class: 'soft' }, 'Chưa có.'));
	return [
		el('h1', {}, 'Tổng quan'),
		el('div', { class: 'stats' },
			stat(number(data.online.length), 'đang online'),
			stat(number(data.playing.matches), 'trận đang đấu'),
			stat(number(data.playing.lessons), 'lớp đang chơi'),
			stat(reports === undefined ? '?' : number(reports), reports ? `báo cáo chờ, cũ nhất ${ago(data.reports.oldest, data.now)}` : 'báo cáo chờ', '#reports'),
			stat(activity.players === undefined ? '?' : number(activity.players), `tài khoản, ${number(added)} mới trong ${activity.days} ngày`, '#players')),
		el('p', {}, 'Câu hỏi đang dùng: ', el('a', { href: '#questions' }, bankName(data.questions)), '. Thử thách ngày: ',
			el('a', { href: '#quests' }, data.daily ? `bản lưu số ${data.daily}` : 'bộ đóng gói theo game'), '.'),
		el('div', { class: 'row' }, button('Làm mới', open)),
		el('h2', {}, 'Đang online'),
		data.online.length ? table(['Người chơi', 'Phòng'], data.online.map((row) => [playerLink(row.id, row.name), row.room || 'chưa vào phòng']))
			: el('p', { class: 'soft' }, 'Không có ai.'),
		el('div', { class: 'columns' },
			el('section', {}, el('h2', {}, `Lượt chơi, ${activity.days} ngày`), counts(activity.rounds)),
			el('section', {}, el('h2', {}, `Trận đấu online, ${activity.days} ngày`), counts(activity.matches)),
			el('section', {}, el('h2', {}, 'Tài khoản mới theo ngày'),
				table(['Ngày', '#Mới'], Array.from({ length: activity.days || 0 }, (_, i) => activity.first_day + activity.days - 1 - i)
					.map((day) => [dayText(day), number(((activity.new_players || []).find((row) => row.day === day) || {}).count)])))),
	];
}

const playerLink = (id, name) => el('a', { href: `#players/${id}` }, name || `Tài khoản ${id}`);

async function reportsPage(which) {
	const all = which === 'all';
	const data = await api('reports', { all });
	const now = Date.now() / 1000;
	return [
		el('h1', {}, 'Báo cáo'),
		el('div', { class: 'row' }, el('a', { href: all ? '#reports' : '#reports/all' }, all ? 'Chỉ xem báo cáo đang chờ' : 'Xem cả báo cáo đã xử lý')),
		data.rows.length ? null : el('p', {}, all ? 'Chưa có báo cáo nào.' : 'Không còn báo cáo nào đang chờ.'),
		data.total > data.rows.length ? el('p', { class: 'soft' }, `Hiện ${data.rows.length} trên ${data.total} báo cáo.`) : null,
		data.rows.map((row) => el('article', { class: `card${row.handled ? ' off' : ''}` },
			el('div', {}, el('strong', {}, row.reason), ' · ', playerLink(row.target, row.target_name), ' bị ', playerLink(row.reporter, row.reporter_name), ' báo cáo'),
			el('div', { class: 'soft small' }, `#${row.id} · ${time(row.at)} · phòng ${row.room || 'không rõ'} · người này bị báo cáo ${row.times} lần`),
			el('div', { class: 'row' }, row.handled ? el('span', { class: 'tag good' }, 'Đã xử lý') : null, holds(row, now)),
			row.lines.length ? el('ul', { class: 'chat', tabIndex: 0, 'aria-label': 'Các dòng chat đính kèm' }, row.lines.map((line) =>
				el('li', {}, el('span', { class: 'soft small' }, `${time(line.at)} `), el('b', {}, `${line.name}: `), String(line.text)))) : el('p', { class: 'soft' }, 'Không có dòng chat đính kèm.'),
			el('div', { class: 'row' },
				row.handled ? null : button('Đã xử lý', async () => { const mine = visit; await api('report_done', { id: row.id }); toast('Đã đóng báo cáo.'); after(mine); }, 'main'),
				button('Khóa chat', () => hold('mute', { id: row.target, name: row.target_name })),
				button('Khóa tài khoản', () => hold('ban', { id: row.target, name: row.target_name }), 'bad')))),
	];
}

const MUTE_HOURS = [[24, '1 ngày'], [1, '1 giờ'], [72, '3 ngày'], [168, '7 ngày'], [720, '30 ngày']];
const BAN_HOURS = [[72, '3 ngày'], [24, '1 ngày'], [168, '7 ngày'], [720, '30 ngày'], [8760, '1 năm']];

async function hold(action, player) {
	const mine = visit;
	const ban = action === 'ban';
	const answer = await ask({ title: `${ban ? 'Khóa tài khoản' : 'Khóa chat'}: ${player.name}`,
		body: [el('p', {}, ban ? 'Người này bị ngắt kết nối ngay và không vào được game đến khi hết hạn.' : 'Người này vẫn chơi được nhưng không gửi được tin nhắn đến khi hết hạn.')],
		hours: ban ? BAN_HOURS : MUTE_HOURS, reason: ban ? 'required' : true, ok: ban ? 'Khóa tài khoản' : 'Khóa chat', bad: ban });
	if (!answer) return;
	const result = await api(action, { id: player.id, hours: answer.hours, reason: answer.reason });
	toast(`Đã khóa đến ${time(result.until)}.`);
	after(mine);
}

let playerSearch = '';

async function playersPage(id) {
	if (id) return playerPage(Number(id));
	const results = el('div');
	const input = el('input', { type: 'search', placeholder: 'Tên (không cần dấu) hoặc mã tài khoản', value: playerSearch, 'aria-label': 'Tìm người chơi' });
	const find = async () => {
		const text = playerSearch = input.value.trim();
		const data = await api('players', { text });
		if (text !== playerSearch) return;  // a newer search is on its way
		results.replaceChildren(
			el('p', { class: 'soft' }, playerSearch ? `${data.rows.length}${data.rows.length >= data.page ? '+' : ''} kết quả` : 'Những người vào game gần đây nhất'),
			data.rows.length ? table(['Tên', '#Mã', 'Vào lần cuối', 'Trạng thái'], data.rows.map((row) => [playerLink(row.id, row.name), row.id, time(row.last_login),
				[row.online ? el('span', { class: 'tag good' }, 'Đang online') : null, ...holds(row, data.now)].filter(Boolean).flatMap((tag) => [tag, ' '])]), true) : '');
	};
	await find();
	const form = el('form', { class: 'row', onsubmit: (event) => { event.preventDefault(); find().catch(showError); } }, input, el('button', { type: 'submit' }, 'Tìm'));
	return [el('h1', {}, 'Người chơi'), form, results];
}

async function playerPage(id) {
	const row = await api('player', { id });
	const facts = [
		['Mã tài khoản', row.id], ['MSSV', row.mssv || 'chưa có'], ['Ngành', row.major || 'chưa chọn'],
		['ĐRL', `${number(row.drl)} (năm ${row.year})`], ['Tạo tài khoản', time(Date.parse(`${row.created_at}Z`) / 1000)], ['Vào lần cuối', time(row.last_login)],
		['Bị báo cáo', `${row.reported} lần`],
	];
	const act = async (path, body, text) => {
		const mine = visit;
		const result = await api(path, { id, ...body });
		toast(typeof text === 'function' ? text(result) : text);
		after(mine);
	};
	const rename = async () => {
		const answer = await ask({ title: `Đặt lại tên: ${row.name}`, body: [el('p', {}, `Tên sẽ thành "Sinh viên ${id}" và người này bị đăng xuất. Họ đăng nhập lại được và tự đổi tên khác.`)], reason: 'required', ok: 'Đặt lại tên', bad: true });
		if (answer) await act('rename', answer, 'Đã đặt lại tên.');
	};
	const wipe = async (gameId) => {
		const answer = await ask({ title: `Xóa điểm: ${gameId ? game(gameId) : 'mọi trò chơi'}`, body: [el('p', {}, `Lượt chơi và hạng đấu của ${row.name} bị xóa khỏi bảng xếp hạng. Không lấy lại được.`)], reason: 'required', ok: 'Xóa điểm', bad: true });
		if (answer) await act('wipe_scores', { game: gameId, reason: answer.reason }, (result) => `Đã xóa ${result.scores} lượt chơi và ${result.ratings} hạng đấu.`);
	};
	const signOut = async () => {
		if (await ask({ title: `Đăng xuất ${row.name}?`, body: [el('p', {}, 'Mọi thiết bị của người này phải đăng nhập lại.')], ok: 'Đăng xuất' })) await act('sign_out', {}, 'Đã đăng xuất mọi nơi.');
	};
	const played = new Map();
	for (const one of row.rounds) played.set(one.game, { count: one.count, best: one.best });
	for (const one of row.ratings) played.set(one.game, { ...played.get(one.game), rating: one.rating, record: `${one.wins} thắng, ${one.losses} thua` });
	return [
		el('p', {}, el('a', { href: '#players' }, '← Người chơi')),
		el('h1', {}, row.name),
		el('div', { class: 'row' },
			row.deleted ? el('span', { class: 'tag bad' }, 'Đã xóa tài khoản') : null,
			el('span', { class: row.online ? 'tag good' : 'tag' }, row.online ? `Đang online${row.room ? `, phòng ${row.room}` : ''}` : 'Không online'),
			row.admin ? el('span', { class: 'tag' }, 'Tài khoản quản trị') : null, holds(row, row.now)),
		table(['Thông tin', ''], facts),
		el('div', { class: 'row' },
			row.muted_until > row.now ? button('Mở chat', () => act('mute', { hours: 0 }, 'Đã mở chat.')) : (row.deleted ? null : button('Khóa chat', () => hold('mute', row))),
			row.banned_until > row.now ? button('Mở tài khoản', () => act('ban', { hours: 0 }, 'Đã mở tài khoản.')) : (row.deleted || row.admin ? null : button('Khóa tài khoản', () => hold('ban', row), 'bad')),
			row.deleted ? null : [button('Đăng xuất mọi nơi', signOut), button('Đặt lại tên', rename, 'bad')]),
		el('h2', {}, 'Đã chơi'),
		played.size ? [table(['Trò chơi', '#Lượt', '#Điểm cao', '#Hạng đấu', 'Thắng thua', ''], [...played].map(([key, one]) =>
			[game(key), one.count === undefined ? '' : number(one.count), one.best === undefined ? '' : number(one.best), one.rating === undefined ? '' : number(one.rating), one.record || '', button('Xóa điểm', () => wipe(key), 'link')]), true),
			el('div', { class: 'row' }, button('Xóa điểm mọi trò chơi', () => wipe(''), 'bad'))] : el('p', { class: 'soft' }, 'Chưa chơi trò nào.'),
		el('h2', {}, 'Thao tác với người này'), auditTable(row.audit),
	].flat();
}

function auditDetail(row) {
	const detail = row.detail || {};
	const parts = [];
	if (detail.until) parts.push(`đến ${time(detail.until)}`);
	if (detail.report) parts.push(`báo cáo #${detail.report}`);
	if (row.action === 'wipe_scores' && 'game' in detail) parts.push(detail.game ? game(detail.game) : 'mọi trò chơi');
	if ('from' in detail) parts.push(bankName(detail.from));
	if ('added' in detail) parts.push(changesText(detail));
	if ('on' in detail) parts.push(`bật ${detail.on} trên ${detail.all} thử thách`);
	return parts.join(' · ');
}

function auditTarget(target) {
	const [kind, id] = target.split(':');
	if (kind === 'player') return id === '0' ? 'không rõ' : playerLink(id, `Tài khoản ${id}`);
	if (kind === 'question') return id === 'new' ? 'câu mới' : el('a', { href: `#questions/${id}` }, id);
	return { questions: 'Bộ câu hỏi', daily: 'Thử thách ngày' }[kind] || target;
}

const auditTable = (rows) => (rows.length ? table(['Lúc', 'Ai', 'Việc', 'Với', 'Chi tiết', 'Lý do'], rows.map((row) =>
	[time(row.at), row.actor === 'cli' ? 'dòng lệnh' : row.actor, ACTIONS[row.action] || row.action, auditTarget(row.target), auditDetail(row), row.reason]), true)
	: el('p', { class: 'soft' }, 'Chưa có gì.'));

async function auditPage() {
	const box = el('div');
	const more = async (before) => {
		const data = await api('audit', { before });
		box.append(before && !data.rows.length ? el('p', { class: 'soft' }, 'Hết.') : auditTable(data.rows));
		if (data.rows.length >= data.page) {
			const next = button('Xem cũ hơn', async () => { await more(data.rows.at(-1).id); next.remove(); });
			box.append(next);
		}
	};
	await more(0);
	return [el('h1', {}, 'Nhật ký'), el('p', { class: 'soft' }, 'Mọi thay đổi từ trang này và từ dòng lệnh. Dòng cũ hơn 180 ngày tự xóa.'), box];
}

// --- questions ---

const filter = { text: '', subject: '', slot: '', shown: 'all', count: 40 };
const plain = (text) => text.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replaceAll('đ', 'd');

async function questionsPage(id) {
	const data = await api('questions');
	if (id) return questionPage(id, data);
	const results = el('div');
	const draw = () => {
		const words = plain(filter.text);
		const rows = data.rows.filter((row) => (!filter.subject || row.subject === filter.subject)
			&& (!filter.slot || filter.slot === `${row.difficulty}/${row.category}`)
			&& (filter.shown === 'all' || (filter.shown === 'hidden') === Boolean(row.hidden))
			&& (!words || plain([row.id, row.text, ...row.choices].join(' ')).includes(words)));
		const [level, category] = filter.slot.split('/');
		results.replaceChildren(
			el('p', { class: 'soft' }, `${rows.length} câu`, filter.slot ? [` ở độ khó ${level}, ${CATEGORIES[category]} `, button('Bỏ lọc ô này', () => { filter.slot = ''; draw(); }, 'link')] : null),
			...rows.slice(0, filter.count).map((row) => el('article', { class: `card${row.hidden ? ' off' : ''}` },
				el('a', { href: `#questions/${row.id}` }, row.text), row.hidden ? [' ', el('span', { class: 'tag' }, 'Đang ẩn')] : null,
				el('ol', { class: 'answers' }, row.choices.map((text, i) => el('li', { class: i === row.answer ? 'right' : '' }, text, i === row.answer ? ' ✓' : ''))),
				el('div', { class: 'soft small' }, `${row.id} · ${SUBJECTS[row.subject]} · ${CATEGORIES[row.category]} · độ khó ${row.difficulty}`))),
			rows.length > filter.count ? button('Hiện thêm', () => { filter.count += 40; draw(); }) : '');
	};
	const change = (key) => (value) => { filter[key] = value; filter.count = 40; draw(); };
	const search = el('input', { type: 'search', value: filter.text, placeholder: 'Tìm trong câu hỏi, đáp án, mã câu', 'aria-label': 'Tìm câu hỏi', oninput: () => change('text')(search.value) });
	const subject = select([['', 'Mọi môn'], ...Object.entries(SUBJECTS)], filter.subject, change('subject'));
	subject.setAttribute('aria-label', 'Môn');
	const shown = select([['all', 'Mọi câu'], ['shown', 'Đang hiện'], ['hidden', 'Đang ẩn']], filter.shown, change('shown'));
	shown.setAttribute('aria-label', 'Ẩn hay hiện');
	const cell = (level, category) => {
		const count = data.slots[`${level}/${category}`];
		return el('td', {}, el('button', { type: 'button', class: count === 0 ? 'none' : count < 3 ? 'few' : '', 'aria-label': `Độ khó ${level}, ${CATEGORIES[category]}: ${count} câu`,
			onclick: () => { change('slot')(`${level}/${category}`); results.scrollIntoView(); } }, String(count)));
	};
	draw();
	return [
		el('h1', {}, 'Câu hỏi'),
		el('p', {}, 'Lớp học đang dùng ', el('strong', {}, bankName(data.active)), '.'),
		data.draft ? el('div', { class: 'warning' }, `Bản nháp: ${changesText(data.changes)}. Người chơi chưa thấy cho đến khi xuất bản.`,
			el('div', { class: 'row' }, button('Kiểm tra và xuất bản', publishQuestions, 'main'), button('Bỏ bản nháp', async () => {
				if (!await ask({ title: 'Bỏ bản nháp?', body: [el('p', {}, `Mất: ${changesText(data.changes)}. Không lấy lại được.`)], ok: 'Bỏ bản nháp', bad: true })) return;
				const mine = visit;
				await api('questions_discard');
				toast('Đã bỏ bản nháp.');
				after(mine);
			}, 'bad'))) : null,
		el('div', { class: 'row' }, button('Thêm câu hỏi', () => go('#questions/new'))),
		el('details', {}, el('summary', {}, 'Số câu theo độ khó và chủ đề'), el('p', { class: 'soft small' }, 'Mỗi ô cần ít nhất 1 câu mới xuất bản được, nên có từ 3 câu. Bấm một ô để lọc.'),
			el('div', { class: 'scroll' }, el('table', { class: 'grid' },
				el('thead', {}, el('tr', {}, el('th', { scope: 'col', 'aria-label': 'Độ khó' }, 'Mức'), Object.values(CATEGORIES).map((name) => el('th', { scope: 'col' }, name)))),
				el('tbody', {}, Array.from({ length: 15 }, (_, i) => el('tr', {}, el('th', { scope: 'row' }, String(i + 1)), Object.keys(CATEGORIES).map((category) => cell(i + 1, category)))))))),
		el('details', {}, el('summary', {}, 'Các bản đã xuất bản'),
			data.active ? el('div', { class: 'row' }, button('Về bộ đóng gói theo game', () => restoreQuestions(0, data.draft))) : null,
			data.revisions.length ? table(['#Bản', 'Lúc', 'Ghi chú', ''], data.revisions.map((row) => [row.id, time(row.published_at), row.note,
				row.id === data.active ? 'đang dùng' : button('Dùng lại bản này', () => restoreQuestions(row.id, data.draft), 'link')]), true) : el('p', { class: 'soft' }, 'Chưa xuất bản lần nào.')),
		el('div', { class: 'row' }, search, subject, shown), results,
	];
}

async function publishQuestions() {
	const mine = visit;
	const check = await api('questions_check');
	if (mine !== visit) return;
	if (check.errors.length) {
		await ask({ title: 'Chưa xuất bản được', body: [errorBox('Cần sửa trước:', check.errors)], ok: '' });
		return;
	}
	const answer = await ask({ title: 'Xuất bản câu hỏi', body: [el('p', {}, `Thay đổi: ${changesText(check.changes)}. Lượt chơi kế tiếp dùng ngay; lượt đang chơi giữ câu cũ.`),
		check.warnings.length ? el('div', { class: 'warning' }, 'Ít câu, dễ lặp lại:', list(check.warnings)) : null].filter(Boolean), note: true, ok: 'Xuất bản' });
	if (!answer) return;
	const result = await api('questions_publish', answer);
	toast(`Đã xuất bản bản số ${result.id}.`);
	after(mine);
}

async function restoreQuestions(id, draft) {
	const mine = visit;
	const answer = await ask({ title: `Dùng ${bankName(id)}?`, body: [el('p', {}, 'Có hiệu lực từ lượt chơi kế tiếp.'), draft ? el('div', { class: 'warning' }, 'Bản nháp đang có sẽ bị bỏ.') : ''], note: true, ok: 'Dùng bản này' });
	if (!answer) return;
	await api('questions_restore', { id, ...answer });
	toast('Đã đổi bộ câu hỏi.');
	after(mine);
}

function counted(tag, value, max, name) {
	const count = el('span', { class: 'count' });
	const node = el(tag, { value, 'aria-label': name, oninput: () => { unsaved = true; show(); } });
	const show = () => {
		// Counted as the server counts: by character, not by UTF-16 unit.
		const length = [...node.value.trim()].length;
		count.textContent = `${length}/${max}`;
		count.classList.toggle('over', length > max);
	};
	show();
	return [node, count];
}

function questionPage(id, data) {
	const isNew = id === 'new';
	const row = isNew ? { subject: filter.subject || '', text: '', choices: ['', '', '', ''], answer: -1, why: '', note: '', category: '', difficulty: 1 } : data.rows.find((one) => one.id === id);
	const back = el('p', {}, el('a', { href: '#questions' }, '← Câu hỏi'));
	if (!row) return [back, el('h1', {}, id), errorBox('Không có câu hỏi này.')];
	const hide = isNew ? null : button(row.hidden ? 'Hiện lại câu này' : 'Ẩn câu này', async () => {
		if (unsaved && !confirm('Nội dung đang sửa chưa lưu. Bỏ phần đó?')) return;
		const mine = visit;
		await locked(() => api('question_hide', { id, hidden: !row.hidden }));
		toast(row.hidden ? 'Đã hiện lại trong bản nháp.' : 'Đã ẩn trong bản nháp.');
		after(mine);
	});
	if (!isNew && row.kind !== 'text') {
		return [back, el('h1', {}, id), el('p', {}, row.text), el('ol', { class: 'answers' }, row.choices.map((text, i) => el('li', { class: i === row.answer ? 'right' : '' }, text))), el('p', {}, row.why),
			el('p', { class: 'soft' }, 'Câu này có hình minh họa nên chỉ sửa được trong mã nguồn.'), el('div', { class: 'row' }, hide)];
	}
	const [text, textCount] = counted('textarea', row.text, data.limits.text, 'Câu hỏi');
	text.rows = 3;
	const choices = row.choices.map((value, i) => counted('input', value, data.limits.choice, `Đáp án ${'ABCD'[i]}`));
	const [why, whyCount] = counted('input', row.why, data.limits.why, 'Giải thích');
	const touch = () => { unsaved = true; };
	const right = choices.map((_, i) => el('input', { type: 'radio', name: 'answer', checked: row.answer === i, onchange: touch, 'aria-label': `Đáp án ${'ABCD'[i]} đúng` }));
	const subject = select([['', 'Chọn môn'], ...Object.entries(SUBJECTS)], row.subject, touch);
	subject.disabled = !isNew;
	const category = select([['', 'Chọn chủ đề'], ...Object.entries(CATEGORIES)], row.category, touch);
	const difficulty = select(Array.from({ length: 15 }, (_, i) => [String(i + 1), `Độ khó ${i + 1}`]), String(row.difficulty), touch);
	const note = el('input', { type: 'text', value: row.note || '', maxLength: 300, oninput: touch });
	const errors = el('div');
	const save = async () => {
		const mine = visit;
		errors.replaceChildren();
		try {
			const saved = await locked(() => api('question_save', { id: isNew ? '' : id, subject: subject.value, text: text.value, choices: choices.map(([node]) => node.value), answer: right.findIndex((node) => node.checked),
				why: why.value, note: note.value, category: category.value, difficulty: Number(difficulty.value) }));
			toast(`Đã lưu ${saved.id} vào bản nháp.`);
			after(mine, '#questions');
		} catch (error) {
			if (!error.login) errors.replaceChildren(errorBox(error.message, error.errors));
		}
	};
	const field = (name, node, extra) => el('label', { class: 'field' }, el('span', {}, name, extra ? [' ', extra] : null), node);
	return [back, el('h1', {}, isNew ? 'Câu hỏi mới' : id),
		row.hidden ? el('p', {}, el('span', { class: 'tag' }, 'Đang ẩn')) : null,
		field('Câu hỏi', text, textCount),
		el('div', { role: 'group', 'aria-label': 'Bốn đáp án' }, el('p', { class: 'soft small' }, 'Đáp án (chọn ô tròn ở đáp án đúng; game tự xáo thứ tự)'),
			choices.map(([node, count], i) => el('div', { class: 'choice' }, right[i], node, count))),
		field('Giải thích sau khi trả lời', why, whyCount),
		el('div', { class: 'columns' }, field('Môn', subject), field('Chủ đề', category), field('Độ khó', difficulty)),
		field('Ghi chú riêng (người chơi không thấy), ví dụ nguồn', note),
		errors, el('div', { class: 'row' }, button('Lưu vào bản nháp', save, 'main'), hide)];
}

// --- daily challenges and the first quest ---

async function questsPage() {
	const [daily, quest] = await Promise.all([api('daily'), api('quests')]);
	return [el('h1', {}, 'Nhiệm vụ'), ...dailyEditor(daily), ...funnel(quest)];
}

function previewTable(days) {
	return table(['Ngày', 'Ba thử thách', 'Sự kiện'], days.map((day) => [dayText(day.day), el('div', {}, day.challenges.map((one) => el('div', {}, `${one.text} (+${one.reward})`))), day.event]), true);
}

function dailyEditor(data) {
	let rows = data.rows;
	const box = el('div');
	const errors = el('div');
	const preview = el('div', {}, previewTable(data.preview));
	const touch = () => { unsaved = true; };
	const draw = () => box.replaceChildren(...rows.map((row) => {
		const input = (key, props) => el('input', { value: row[key], oninput: (event) => { row[key] = props.type === 'number' ? event.target.valueAsNumber : event.target.value; touch(); }, ...props });
		const card = el('div', { class: `card challenge${row.enabled ? '' : ' off'}` },
			el('input', { type: 'checkbox', checked: row.enabled, 'aria-label': `Bật: ${row.text || 'thử thách mới'}`, onchange: (event) => { row.enabled = event.target.checked; card.classList.toggle('off', !row.enabled); touch(); } }),
			el('label', { class: 'text' }, el('span', {}, 'Nội dung'), input('text', { type: 'text', maxLength: data.limits.text })),
			el('label', { class: 'target' }, el('span', {}, 'Mục tiêu'), input('target', { type: 'number', min: 1, step: 1 })),
			el('label', {}, el('span', {}, 'Thưởng ĐRL'), input('reward', { type: 'number', min: data.limits.reward_min, max: data.limits.reward_max, step: 1 })),
			row.id ? el('span') : button('Bỏ', () => { rows = rows.filter((one) => one !== row); draw(); }),
			el('div', { class: 'what soft small' }, [game(row.game), METRICS[row.metric] + (row.total ? ', cộng dồn cả ngày' : ''), row.min_accuracy ? `chính xác từ ${row.min_accuracy}%` : '', row.id].filter(Boolean).join(' · ')));
		return card;
	}));
	const run = async (path, body, done) => {
		const mine = visit;
		errors.replaceChildren();
		try {
			const result = await locked(() => api(path, body));
			if (mine === visit) await done(result);
		} catch (error) {
			if (!error.login) {
				errors.replaceChildren(errorBox(error.message, error.errors));
				errors.scrollIntoView({ block: 'center' });
			}
		}
	};
	const check = () => run('daily_check', { rows }, (result) => {
		if (result.errors.length) errors.replaceChildren(errorBox('Cần sửa trước khi lưu:', result.errors));
		else {
			preview.replaceChildren(previewTable(result.preview));
			errors.replaceChildren(el('div', { class: 'warning' }, result.warnings.length ? ['Xem lại câu chữ:', list(result.warnings)] : 'Hợp lệ. Lịch 14 ngày bên dưới đã tính theo bản đang sửa.'));
		}
		return result;
	});
	const save = () => run('daily_check', { rows }, async (result) => {
		const mine = visit;
		if (result.errors.length) {
			errors.replaceChildren(errorBox('Cần sửa trước khi lưu:', result.errors));
			return;
		}
		const answer = await ask({ title: 'Lưu thử thách ngày', body: [el('p', {}, `Áp dụng từ 0 giờ ${dayText(result.preview[0].day)}. Ba thử thách hôm nay giữ nguyên.`),
			result.warnings.length ? el('div', { class: 'warning' }, 'Xem lại câu chữ:', list(result.warnings)) : ''], note: true, ok: 'Lưu' });
		if (!answer) return;
		const saved = await locked(() => api('daily_save', { rows, base: data.id, note: answer.note }));
		toast(`Đã lưu, áp dụng từ ${dayText(saved.starts)}.`);
		after(mine, '#quests');
	});
	const copy = async (id) => {
		if (unsaved && !confirm('Phần đang sửa chưa lưu sẽ mất. Tiếp tục?')) return;
		const mine = visit;
		const older = (await locked(() => api('daily_revision', { id }))).rows;
		if (mine !== visit) return;
		// A challenge made since stays in the list, switched off: its ID and what it counts are kept.
		rows = [...older, ...rows.filter((row) => row.id && !older.some((one) => one.id === row.id)).map((row) => ({ ...row, enabled: false }))];
		unsaved = true;
		draw();
		toast('Đã chép vào phần sửa. Bấm Lưu để áp dụng.');
	};
	draw();
	return [
		el('h2', {}, 'Thử thách ngày'),
		el('p', {}, `Hôm nay: ${data.now.map((one) => `${one.text} (+${one.reward})`).join('; ')}.`),
		el('p', { class: 'soft' }, `Mỗi ngày game rút ba thử thách của ba trò khác nhau trong các thử thách đang bật. ${data.starts > data.today ? `Danh sách dưới đây bắt đầu từ ${dayText(data.starts)}.` : ''}`),
		box, newChallenge(data, (row) => { rows = [...rows, row]; unsaved = true; draw(); }), errors,
		el('div', { class: 'row' }, button('Lưu, áp dụng từ ngày mai', save, 'main'), button('Kiểm tra và xem trước', check)),
		el('details', {}, el('summary', {}, 'Lịch 14 ngày tới'), preview),
		el('details', {}, el('summary', {}, 'Các bản đã lưu'), table(['Bản', 'Áp dụng từ', 'Ghi chú', ''], [
			...data.revisions.map((row) => [`Số ${row.id}`, dayText(row.effective_day), row.note, button('Chép vào phần sửa', () => copy(row.id), 'link')]),
			['Đóng gói theo game', '', '', button('Chép vào phần sửa', () => copy(0), 'link')]], true)),
	];
}

function newChallenge(data, add) {
	const metric = el('select');
	const fill = (id) => metric.replaceChildren(...Object.entries(data.metrics[id]).map(([key, most]) => el('option', { value: key }, METRICS[key] + (MOST[key] || ' (tối đa % một lượt)').replace('%', most))));
	const games = Object.keys(data.metrics);
	const which = select(games.map((id) => [id, game(id)]), games[0], fill);
	fill(games[0]);
	const total = el('input', { type: 'checkbox' });
	return el('details', {}, el('summary', {}, 'Thêm thử thách'),
		el('p', { class: 'soft small' }, 'Trò chơi và cách tính cố định sau khi lưu. Muốn đổi thì tạo thử thách khác rồi tắt cái cũ.'),
		el('div', { class: 'columns' }, el('label', { class: 'field' }, el('span', {}, 'Trò chơi'), which), el('label', { class: 'field' }, el('span', {}, 'Tính theo'), metric)),
		el('label', { class: 'check' }, total, 'Cộng dồn mọi lượt trong ngày'),
		el('div', { class: 'row' }, button('Thêm vào danh sách', () => {
			add({ id: '', text: '', game: which.value, metric: metric.value, target: 1, total: total.checked, min_accuracy: 0, reward: 5, enabled: true });
			toast('Đã thêm vào cuối danh sách. Điền nội dung và mục tiêu.');
		})));
}

function funnel(quest) {
	const everyone = quest.not_started + quest.done + quest.steps.reduce((sum, step) => sum + step.count, 0);
	const share = (count) => (everyone ? `${Math.round((count / everyone) * 100)}%` : '');
	return [
		el('h2', {}, `Nhiệm vụ đầu: ${quest.title}`),
		el('p', { class: 'soft' }, 'Mỗi người chơi đang dừng ở đâu. Chỉ xem: nội dung nhiệm vụ nằm trong bản game.'),
		table(['Đang ở', '#Người', '#Tỷ lệ'], [
			['Chưa bắt đầu', number(quest.not_started), share(quest.not_started)],
			...quest.steps.map((step, i) => [`Bước ${i + 1}: ${step.text}`, number(step.count), share(step.count)]),
			['Đã xong', number(quest.done), share(quest.done)]]),
	];
}

// --- start ---

document.querySelector('nav').append(...PAGES.map(([id, name]) => el('a', { href: `#${id}`, 'data-page': id }, name)));
$('logout').addEventListener('click', async () => {
	if (unsaved && !confirm('Nội dung đang soạn chưa lưu. Đăng xuất?')) return;
	await api('logout').catch(() => {});
	unsaved = false;
	setToken('');
	location.reload();
});

(async () => {
	token = sessionStorage.getItem(TOKEN_KEY) || '';
	if (token) {
		try {
			entered(await api('session'));
			return;
		} catch (error) {
			if (error.login) return;
			showLogin('Chưa mở được trang quản trị.');
			return;
		}
	}
	showLogin('Đăng nhập bằng tài khoản Google có quyền quản trị.');
})();
