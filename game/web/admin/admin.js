// The admin page (PD-125). Its API is game/scripts/net/server_admin.gd: every request is a POST with a JSON body, the
// session token in Authorization. Whatever a player wrote reaches the page through textContent only (el()).
// Loaded as a module, so that none of its names becomes a global: open() would replace window.open, which Google's button
// needs for its popup. What needs no page is in lib.js.
//
// Three rules keep what the owner typed. Every way out of an editor asks mayLeave() first. A page is drawn from a fresh
// answer, never from rows loaded earlier: the server does not check what a question looked like when it was opened. While
// a request that changes something runs, the page (locked()) or the dialog (ask()) cannot be typed in.

import {
	ago, challengeChanges, changesText, filterQuestions, groupReports, missesTarget, oneLine, questionChanges, reasonsOf,
	sameChallenges, usualCategories,
} from './lib.js';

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
const SUBJECTS = {
	prog: 'Lập trình', dsa: 'Cấu trúc dữ liệu và giải thuật', net: 'Mạng máy tính', db: 'Cơ sở dữ liệu', os: 'Hệ điều hành',
	ai: 'Trí tuệ nhân tạo', uit: 'UIT', student: 'Đời sinh viên', science: 'Khoa học', viet: 'Việt Nam', world: 'Thế giới',
};
const CATEGORIES = { tech: 'Công nghệ', student: 'Sinh viên', science: 'Khoa học', viet: 'Việt Nam', world: 'Thế giới' };
const ACTIONS = {
	report_done: 'Đóng báo cáo', mute: 'Khóa chat', unmute: 'Bỏ khóa chat', ban: 'Khóa tài khoản', unban: 'Bỏ khóa tài khoản',
	sign_out: 'Đăng xuất mọi nơi', rename: 'Đặt lại tên', wipe_scores: 'Xóa điểm', question_save: 'Sửa câu hỏi',
	question_hide: 'Ẩn câu hỏi', question_show: 'Hiện câu hỏi', question_revert: 'Bỏ sửa một câu hỏi', questions_publish: 'Xuất bản câu hỏi',
	questions_discard: 'Bỏ bản nháp câu hỏi', questions_restore: 'Quay lại bộ câu hỏi cũ', daily_save: 'Lưu thử thách ngày',
};
const PAGES = [
	['overview', 'Tổng quan', overviewPage, 'M4 4h7v7H4zM14 4h6v4h-6zM14 11h6v9h-6zM4 14h7v6H4z'],
	['reports', 'Báo cáo', reportsPage, 'M6 21V4h12l-3 4 3 4H6'],
	['players', 'Người chơi', playersPage, 'M12 4a4 4 0 1 1 0 8 4 4 0 0 1 0-8zM4 21c0-4 3.5-6 8-6s8 2 8 6'],
	['questions', 'Câu hỏi', questionsPage, 'M4 4h16v13H11l-5 4v-4H4zM9.8 8.6a2.3 2.3 0 1 1 3.3 2c-.7.4-1.1.7-1.1 1.3M12 14v.1'],
	['quests', 'Thử thách', questsPage, 'M12 3.5l2.6 5.4 5.9.8-4.3 4.1 1 5.9-5.2-2.8-5.2 2.8 1-5.9-4.3-4.1 5.9-.8z'],
	['audit', 'Nhật ký', auditPage, 'M4 6h1M9 6h11M4 12h1M9 12h11M4 18h1M9 18h11'],
];
const GROUPS = [['Vận hành', ['overview', 'reports', 'players']], ['Nội dung', ['questions', 'quests', 'audit']]];
/** Requests that only read: when their answer is lost, nothing is in doubt. */
const READS = ['overview', 'audit', 'reports', 'players', 'player', 'questions', 'questions_check', 'daily', 'daily_revision', 'daily_check', 'quests', 'session', 'nonce', 'login', 'logout'];

const $ = (id) => document.getElementById(id);
let token = '';
/** Whether the page holds something typed and not saved. */
let unsaved = false;
/** Counts the pages asked for, so that a slow answer never draws over a newer page; `drawn` is the one on screen. */
let visit = 0;
let drawn = 0;
/** The address asked for last, and the one on screen. */
let shownHash = '';
let drawnHash = '';
/** Address → how far its page was scrolled when it was left. */
const places = new Map();
/** The `data-focus` of what had the focus last in the page. */
let focusKey = '';

// --- elements ---

function fill(node, props, children) {
	for (const [key, value] of Object.entries(props)) {
		if (value === undefined || value === null) continue;
		if (key.startsWith('on')) node.addEventListener(key.slice(2), value);
		else if (key === 'class' || key.startsWith('aria-') || key.startsWith('data-') || key === 'for' || key === 'role') node.setAttribute(key, value);
		else node[key] = value;
	}
	for (const child of children.flat(Infinity)) {
		if (child !== null && child !== undefined && child !== false) node.append(child);
	}
	return node;
}

const el = (tag, props = {}, ...children) => fill(document.createElement(tag), props, children);

function icon(path) {
	const node = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
	node.setAttribute('viewBox', '0 0 24 24');
	node.setAttribute('aria-hidden', 'true');
	const line = document.createElementNS('http://www.w3.org/2000/svg', 'path');
	line.setAttribute('d', path);
	node.append(line);
	return node;
}

const button = (text, onclick, kind = '', props = {}) => {
	const node = el('button', { type: 'button', class: kind, ...props }, text);
	node.addEventListener('click', async () => {
		const focused = document.activeElement === node;
		node.disabled = true;
		try {
			await onclick();
		} catch (error) {
			showError(error);
		} finally {
			node.disabled = false;
			// A disabled button loses the focus, and a dialog that closes cannot give it back. Not when the page has it by now.
			if (focused && !$('page').contains(document.activeElement)) node.focus({ preventScroll: true });
		}
	});
	return node;
};

const list = (items) => el('ul', {}, items.map((text) => el('li', {}, text)));
const errorBox = (text, items = []) => el('div', { class: 'error', role: 'alert' }, text, items.length ? list(items) : null);
const warning = (...children) => el('div', { class: 'warning' }, children);
const tag = (text, kind = '') => el('span', { class: `tag ${kind}` }, text);
const soft = (...children) => el('p', { class: 'soft' }, children);
const panel = (title, ...children) => el('section', { class: 'panel' }, title ? el('h2', {}, title) : null, children);
const field = (name, node, extra) => el('label', { class: 'field' }, el('span', {}, name, extra ? [' ', extra] : null), node);
/** A page's first line: its name and what can be done with the whole page. */
const heading = (title, ...actions) => el('div', { class: 'heading' }, el('h1', {}, title), actions);
/** A list beside what is chosen in it. In a narrow window only one shows: the list, or with `chosen` the other. */
const split = (chosen, side, pane) => el('div', { class: chosen ? 'split chosen' : 'split' }, el('div', { class: 'side' }, side), el('div', { class: 'pane' }, pane));

const tableRow = (names, cells) => el('tr', {}, cells.map((cell, i) =>
	el('td', { class: names[i].startsWith('#') ? 'number' : '', 'data-name': names[i].replace('#', '') }, cell)));

/** `names`: the columns, "#" before those with numbers. `kind`: "stack" for rows that become blocks on a phone. */
function table(names, rows, kind = '') {
	return el('div', { class: 'scroll' }, el('table', { class: kind },
		el('thead', {}, el('tr', {}, names.map((name) => el('th', { scope: 'col', class: name.startsWith('#') ? 'number' : '' }, name.replace('#', ''))))),
		el('tbody', {}, rows.map((row) => tableRow(names, row)))));
}

function select(options, value, onchange, name) {
	const node = el('select', { onchange: () => onchange && onchange(node.value), 'aria-label': name },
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

/** Shows an error until it is closed: in the open dialog, else beside the page. */
function showError(error) {
	if (error.login) return;
	console.error(error);
	if (asking) {
		asking.fail(error);
		return;
	}
	$('toast').textContent = '';
	const box = $('toast-error');
	box.replaceChildren(el('div', {}, error.message, (error.errors || []).length ? list(error.errors) : null),
		el('button', { type: 'button', onclick: () => box.replaceChildren() }, 'Đóng'));
}

// --- the dialog ---

/** The dialog in use: {busy, parked, done(value), fail(error), run(work)}. It outlives a session that ends: entered() shows
 * it again with what was typed. */
let asking = null;

/** Asks in the dialog and resolves to `send`'s answer, or to null when it was closed. `fields`: [key, label, node], put
 * after `body`; `send` gets their values, and the dialog stays open, locked, until it is over: what it throws is shown
 * there and nothing typed is lost. A button in `body` can end it with asking.done(value), or with what asking.run(work)
 * gives, locked meanwhile like `send`. */
function ask({ title, body = [], fields = [], ok = 'Đồng ý', bad = false, wide = false, send = async (values) => values }) {
	const dialog = $('dialog');
	const errors = el('div');
	const inside = el('fieldset', {}, el('h2', {}, title), body, fields.map(([, name, node]) =>
		(node.type === 'checkbox' ? el('label', { class: 'check' }, node, name) : field(name, node))), errors,
		el('div', { class: 'row end' }, el('button', { type: 'button', onclick: () => asking.done(null) }, ok ? 'Hủy' : 'Đóng'),
			ok ? el('button', { type: 'submit', class: bad ? 'bad' : 'main' }, ok) : null));
	const form = el('form', { method: 'dialog', noValidate: true }, inside);
	return new Promise((resolve) => {
		const mine = { busy: false, parked: false,
			done: (value) => {
				if (asking === mine) {
					asking = null;
					if (dialog.open) dialog.close();
				}
				resolve(value);
			},
			fail: (error) => {
				errors.replaceChildren(errorBox(error.message, error.errors || []));
				errors.scrollIntoView({ block: 'nearest' });
			},
			run: async (work) => {
				if (mine.busy) return;
				errors.replaceChildren();
				mine.busy = inside.disabled = true;
				try {
					mine.done(await work());
				} catch (error) {
					mine.busy = inside.disabled = false;
					if (error.login) return;
					if (asking === mine && dialog.open) mine.fail(error);
					else {
						mine.done(null);
						showError(error);
					}
				}
			} };
		form.addEventListener('submit', (event) => {
			event.preventDefault();
			if (mine.busy) return;
			const values = Object.fromEntries(fields.map(([key, , node]) => [key, node.type === 'checkbox' ? node.checked : node.value.trim()]));
			const missing = fields.find(([key, , node]) => node.required && !values[key]);
			if (missing) {
				mine.fail(new Error(`Cần điền: ${missing[1]}.`));
				missing[2].focus();
				return;
			}
			mine.run(() => send(values));
		});
		dialog.className = wide ? 'wide' : '';
		dialog.setAttribute('aria-label', title);
		dialog.replaceChildren(form);
		asking = mine;
		dialog.showModal();
	});
}

$('dialog').addEventListener('cancel', (event) => { if (asking && asking.busy) event.preventDefault(); });
$('dialog').addEventListener('close', () => {
	if (!asking || asking.parked || $('dialog').open) return;
	// A second Esc closes it whatever `cancel` says; its request is still under way.
	if (asking.busy) $('dialog').showModal();
	else asking.done(null);
});

const line = (props) => el('input', { type: 'text', ...props });

// --- words ---

const dateTime = new Intl.DateTimeFormat('vi-VN', { timeZone: 'Asia/Ho_Chi_Minh', day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' });
const hourMinute = new Intl.DateTimeFormat('vi-VN', { timeZone: 'Asia/Ho_Chi_Minh', hour: '2-digit', minute: '2-digit' });
const dayName = new Intl.DateTimeFormat('vi-VN', { timeZone: 'Asia/Ho_Chi_Minh', weekday: 'short', day: '2-digit', month: '2-digit' });
const time = (seconds) => (seconds ? dateTime.format(new Date(seconds * 1000)) : 'chưa có');
const dayText = (day) => dayName.format(new Date((day * DAY - ZONE) * 1000));
const game = (id) => GAMES[id] || id;
const number = (value) => Number(value || 0).toLocaleString('vi-VN');
const bankName = (id) => (id ? `bản xuất bản số ${id}` : 'bộ đóng gói theo game');
const mutedUntil = (row) => row.muted_until || row.chat_muted_until || 0;
const playerLink = (id, name) => el('a', { href: `#players/${id}` }, name || `Tài khoản ${id}`);

const holds = (row, now) => [
	row.banned_until > now ? tag(`Khóa tài khoản đến ${time(row.banned_until)}`, 'bad') : null,
	mutedUntil(row) > now ? tag(`Khóa chat đến ${time(mutedUntil(row))}`, 'bad') : null,
].filter(Boolean);

// --- requests ---

async function api(path, body = {}) {
	const headers = { 'Content-Type': 'application/json' };
	const sent = token;
	if (sent) headers.Authorization = sent;
	let response = null;
	let answer = null;
	try {
		response = await fetch(API + path, { method: 'POST', headers, body: JSON.stringify(body), cache: 'no-store' });
		if ((response.headers.get('Content-Type') || '').startsWith('application/json')) answer = await response.json();
	} catch {
		answer = null;
	}
	if (answer === null) {
		// Cloudflare answers a device without the client certificate itself, with a page of its own.
		if (response && response.status === 403) {
			throw new Error('Cloudflare chặn thiết bị này: thiếu hoặc hết hạn chứng chỉ. Chép lại nội dung đang soạn rồi mở lại trình duyệt.');
		}
		const why = response ? `Máy chủ game không trả lời (mã ${response.status}).` : 'Không gọi được máy chủ. Kiểm tra mạng rồi thử lại.';
		if (READS.includes(path)) throw new Error(why);
		throw Object.assign(new Error(`${why} Không rõ đã lưu chưa: xem lại trước khi làm lần nữa.`), { unknown: true });
	}
	if (response.ok) {
		if (answer.waiting) showWaiting(answer.waiting);
		return answer;
	}
	const error = Object.assign(new Error(answer.error || `Lỗi ${response.status}`), { status: response.status, errors: answer.errors || [], hash: answer.hash });
	if (response.status === 401 && path !== 'login') {
		error.login = true;
		if (!token || token !== sent) throw error;
		setToken('');
		showLogin(drawn ? 'Phiên đã hết. Đăng nhập lại để tiếp tục; nội dung đang soạn vẫn còn.' : 'Phiên trước đã hết. Đăng nhập lại.');
	}
	throw error;
}

/** The numbers in the menu. */
function showWaiting(waiting) {
	const show = (page, text, words) => {
		const node = document.querySelector(`nav a[data-page=${page}] .badge`);
		node.hidden = !text;
		node.replaceChildren(text, el('span', { class: 'unseen' }, words));
	};
	show('reports', waiting.reports === null ? '?' : waiting.reports ? String(waiting.reports) : '', ' báo cáo đang chờ');
	show('questions', waiting.draft === null ? '?' : waiting.draft ? 'nháp' : '', ' chưa xuất bản');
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
	if (asking) {
		asking.parked = true;
		if ($('dialog').open) $('dialog').close();
	}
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
	// After a session that ended, the page and the dialog are still there with what was typed; one that was only half
	// loaded is opened again.
	if (!drawn || drawn !== visit) open();
	else if (asking) {
		asking.parked = false;
		$('dialog').showModal();
	}
}

// --- pages ---

/** Loads the page of the address and draws it. The one on screen stays, locked, until then. The same address again keeps its
 * place, and so does one that Back returns to; a link opens at the top (go() forgets the place). */
async function open() {
	const hash = location.hash || '#overview';
	const [name, ...rest] = hash.slice(1).split('/');
	const page = PAGES.find(([id]) => id === name) || PAGES[0];
	const mine = ++visit;
	shownHash = hash;
	if (asking && !asking.busy) asking.done(null);
	const root = $('page');
	root.inert = true;
	root.setAttribute('aria-busy', 'true');
	if (!root.hasChildNodes()) root.replaceChildren(soft('Đang tải…'));
	for (const link of document.querySelectorAll('nav a')) {
		if (link.dataset.page === page[0]) link.setAttribute('aria-current', 'page');
		else link.removeAttribute('aria-current');
	}
	document.title = `${page[1]} · Quản trị UITERS SIMULATOR`;
	let content;
	try {
		content = await page[2](decodeURIComponent(rest.join('/')));
	} catch (error) {
		if (error.login) return;
		content = [heading(page[1]), errorBox(error.message, error.errors), button('Thử lại', open)];
	}
	if (mine !== visit) return;
	const lists = new Map([...root.querySelectorAll('[data-scroll]')].map((node) => [node.dataset.scroll, node.scrollTop]));
	const place = window.scrollY;
	places.set(drawnHash, place);
	const same = drawnHash === hash;
	root.replaceChildren(...[content].flat(Infinity).filter(Boolean));
	root.inert = false;
	root.removeAttribute('aria-busy');
	drawn = mine;
	drawnHash = hash;
	for (const node of root.querySelectorAll('[data-scroll]')) node.scrollTop = lists.get(node.dataset.scroll) || 0;
	for (const node of root.querySelectorAll('.chat')) node.scrollTop = node.scrollHeight;
	const chosen = root.querySelector('.side [aria-current]');
	if (chosen) showIn(chosen.closest('[data-scroll]'), chosen);
	const first = root.querySelector('[data-first]');
	const wanted = first || (focusKey && root.querySelector(`[data-focus="${CSS.escape(focusKey)}"]`)) || root;
	wanted.focus({ preventScroll: true });
	if (document.activeElement !== wanted) root.focus({ preventScroll: true });
	window.scrollTo(0, first ? 0 : same ? place : places.get(hash) || 0);
}

/** Scrolls `box` (and nothing else) so far that `node` shows. */
function showIn(box, node) {
	if (!box || box.scrollHeight <= box.clientHeight) return;
	const outer = box.getBoundingClientRect();
	const inner = node.getBoundingClientRect();
	if (inner.top < outer.top || inner.bottom > outer.bottom) box.scrollTop += inner.top - outer.top - outer.height / 3;
}

const LEAVE = 'Nội dung đang soạn chưa lưu. Rời trang này?';
const mayLeave = (question = LEAVE) => !unsaved || confirm(question);

/** Opens an address after asking about what is not saved. */
function go(hash) {
	if (!mayLeave()) return;
	unsaved = false;
	if ((location.hash || '#overview') === hash) {
		open();
		return;
	}
	// From an entry back to its list, the list keeps its place.
	if (!shownHash.startsWith(`${hash}/`)) places.delete(hash);
	location.hash = hash;
}

/** After a saved action: draws the page again, unless another was opened since visit `mine` or something was typed. */
function after(mine) {
	if (mine === visit && !unsaved) open();
}

/** Runs `work` with the page locked, so that nothing typed meanwhile is lost when the page is drawn again. */
async function locked(work) {
	const mine = visit;
	$('page').inert = true;
	try {
		return await work();
	} finally {
		if (mine === visit) {
			$('page').inert = false;
			const wanted = focusKey && $('page').querySelector(`[data-focus="${CSS.escape(focusKey)}"]`);
			if (wanted && document.activeElement === document.body) wanted.focus({ preventScroll: true });
		}
	}
}

history.scrollRestoration = 'manual';
window.addEventListener('hashchange', () => {
	if ((location.hash || '#overview') === shownHash) return;
	const stay = () => history.replaceState(null, '', shownHash || '#overview');
	if ($('app').hidden) {
		// Logged out: the page waits behind the login with what was typed; without one, the login opens the new address.
		if (drawn && drawn === visit) stay();
		return;
	}
	if ((asking && asking.busy) || !mayLeave()) {
		stay();
		return;
	}
	unsaved = false;
	open();
});
window.addEventListener('beforeunload', (event) => { if (unsaved || asking) event.preventDefault(); });
$('page').addEventListener('focusin', (event) => { focusKey = event.target.dataset.focus || ''; });
/** Ctrl+S or Cmd+S presses the page's save button, never the browser's own save. */
document.addEventListener('keydown', (event) => {
	if (!(event.ctrlKey || event.metaKey) || event.altKey || event.shiftKey || event.key.toLowerCase() !== 's') return;
	event.preventDefault();
	if (event.repeat || $('app').hidden || $('dialog').open || $('page').inert) return;
	const save = $('page').querySelector('[data-save]:not(:disabled)');
	if (save) save.click();
});

// --- overview ---

/** `days` columns, one a day: [{day, count}] of the days that have any. The same numbers are in a table below. */
function dayChart(name, rows, first, days) {
	const counts = Array.from({ length: days }, (_, i) => ({ day: first + i, count: (rows.find((row) => row.day === first + i) || {}).count || 0 }));
	const most = Math.max(1, ...counts.map((one) => one.count));
	const peak = counts.findLastIndex((one) => one.count === most);
	return [
		el('div', { class: 'days', role: 'img', 'aria-label': `${name}, ${days} ngày: nhiều nhất ${most === 1 && peak < 0 ? 0 : most} (${dayText(counts[Math.max(0, peak)].day)}), hôm nay ${counts.at(-1).count}` },
			counts.map((one, i) => {
				const bar = el('span', { class: 'bar' }, (i === peak || i === days - 1) && one.count ? el('span', { class: 'cap' }, number(one.count)) : null);
				bar.style.height = `${(one.count / most) * 100}%`;
				return el('span', { class: 'day' }, el('span', { class: 'plot' }, bar), el('span', { class: 'tip' }, el('b', {}, number(one.count)), ` ${dayText(one.day)}`));
			})),
		el('div', { class: 'ends' }, el('span', {}, dayText(first)), el('span', {}, 'Hôm nay')),
		el('details', {}, el('summary', {}, 'Bảng số'), table(['Ngày', '#Số'], counts.toReversed().map((one) => [dayText(one.day), number(one.count)]), 'tight')),
	];
}

/** One bar a row: [{name, count, note}]. */
function bars(rows) {
	const most = Math.max(1, ...rows.map((row) => row.count));
	return el('ul', { class: 'bars' }, rows.map((row) => {
		const bar = el('span', { class: 'bar' });
		bar.style.width = `${(row.count / most) * 100}%`;
		return el('li', {}, el('span', {}, row.name), el('span', { class: 'line' }, bar, el('b', {}, number(row.count)), row.note ? el('span', { class: 'soft' }, row.note) : null));
	}));
}

async function overviewPage() {
	const [data, quest] = await Promise.all([api('overview'), api('quests')]);
	const activity = data.activity;
	const days = activity.days;
	const sum = (rows) => (rows || []).reduce((total, row) => total + row.count, 0);
	const stat = (value, name, note, href) => el(href ? 'a' : 'div', { href }, el('b', {}, value), name, note ? el('span', { class: 'soft small' }, note) : null);
	const todo = [
		data.reports.count === undefined ? el('li', {}, 'Chưa đọc được số báo cáo. Bấm Làm mới.') : null,
		data.reports.count ? el('li', {}, el('a', { href: '#reports' }, `${data.reports.count} báo cáo đang chờ`), ` · cũ nhất ${ago(data.reports.oldest, data.now)} trước`) : null,
		data.changes ? el('li', {}, el('a', { href: '#questions' }, 'Bản nháp câu hỏi chưa xuất bản'), ` · ${changesText(data.changes)}`) : null,
	].filter(Boolean);
	const games = (rows) => (rows && rows.length ? bars(rows.map((row) => ({ name: game(row.game), count: row.count }))) : soft('Chưa có.'));
	return [
		heading('Tổng quan', el('span', { class: 'soft small' }, `Cập nhật lúc ${hourMinute.format(new Date(data.now * 1000))}`), button('Làm mới', open, '', { 'data-focus': 'refresh' })),
		el('section', { class: todo.length ? 'panel todo' : 'panel' }, el('h2', {}, 'Cần xử lý'), todo.length ? el('ul', {}, todo) : el('p', {}, 'Không có việc nào đang chờ.')),
		el('div', { class: 'stats' },
			stat(number(data.online.length), 'đang online'), stat(number(data.playing.matches), 'trận đang đấu'), stat(number(data.playing.lessons), 'lớp đang chơi'),
			activity.players === undefined ? stat('?', 'tài khoản') : [
				stat(number(activity.active_week), 'người chơi 7 ngày qua', `7 ngày trước đó: ${number(activity.active_week_before)}`),
				stat(number(activity.players), 'tài khoản', `${number(sum(activity.new_players))} mới trong ${days} ngày`, '#players')]),
		activity.players === undefined ? errorBox('Cơ sở dữ liệu đang bận nên chưa có số liệu. Bấm Làm mới.') : el('div', { class: 'columns' },
			panel(`Người chơi mỗi ngày, ${days} ngày`, dayChart('Người chơi mỗi ngày', activity.active_players, activity.first_day, days),
				el('p', { class: 'soft small' }, 'Tính người có chơi, đấu, điểm danh hoặc nhận ĐRL. Người chỉ đi dạo và chat không được lưu lại nên không tính.')),
			panel(`Tài khoản mới, ${days} ngày`, dayChart('Tài khoản mới', activity.new_players, activity.first_day, days)),
			panel(`Lượt chơi, ${days} ngày: ${number(sum(activity.rounds))}`, games(activity.rounds)),
			panel(`Trận đấu online, ${days} ngày: ${number(sum(activity.matches))}`, games(activity.matches))),
		el('div', { class: 'columns' },
			panel('Đang online', data.online.length ? table(['Người chơi', 'Phòng'], data.online.map((row) => [playerLink(row.id, row.name), row.room || 'chưa vào phòng'])) : soft('Không có ai.')),
			funnel(quest)),
		soft('Câu hỏi đang dùng: ', el('a', { href: '#questions/bank' }, bankName(data.questions)), '. Thử thách ngày: ',
			el('a', { href: '#quests' }, data.daily ? `bản lưu số ${data.daily}` : 'bộ đóng gói theo game'), '.'),
	];
}

function funnel(quest) {
	const everyone = quest.not_started + quest.done + quest.steps.reduce((sum, step) => sum + step.count, 0);
	const row = (name, count) => ({ name, count, note: everyone ? `${Math.round((count / everyone) * 100)}%` : '' });
	return panel(`Nhiệm vụ đầu: ${quest.title}`, el('p', { class: 'soft small' }, 'Mỗi người chơi đang dừng ở đâu.'),
		bars([row('Chưa bắt đầu', quest.not_started), ...quest.steps.map((step, i) => row(`Bước ${i + 1}: ${step.text}`, step.count)), row('Đã xong', quest.done)]));
}

// --- reports ---

/** The room of a report about a private message (ModerationRules.WHISPER_ROOM). */
const WHISPER = 'nhắn riêng';

const chat = (row) => (row.lines.length ? el('ul', { class: 'chat', tabIndex: 0, 'aria-label': 'Các dòng chat đính kèm' }, row.lines.map((said) =>
	el('li', { class: said.name === row.target_name ? 'said' : '' }, el('span', { class: 'soft small' }, `${time(said.at)} `), el('b', {}, `${said.name}: `), String(said.text))))
	: soft('Không có dòng chat đính kèm.'));

const reportLine = (row, reason = true) => el('p', {}, reason ? [el('strong', {}, row.reason), ' · '] : null, playerLink(row.reporter, row.reporter_name), ' báo cáo ',
	el('span', { class: 'soft small' }, `#${row.id} · ${time(row.at)} · ${row.room === WHISPER ? 'tin nhắn riêng' : `phòng ${row.room || 'không rõ'}`}`));

async function closeReports(ids) {
	const mine = visit;
	const result = await locked(() => api('report_done', { ids }));
	toast(result.closed === 1 ? 'Đã đóng báo cáo.' : `Đã đóng ${result.closed} báo cáo.`);
	after(mine);
}

async function reportsPage(which) {
	const done = which === 'done';
	const data = await api('reports', { handled: done });
	const now = data.now;
	const tab = (href, text, on) => el('a', { href, 'aria-current': on ? 'page' : null }, text);
	const head = [heading('Báo cáo'),
		el('nav', { class: 'tabs', 'aria-label': 'Loại báo cáo' }, tab('#reports', done ? 'Đang chờ' : `Đang chờ (${data.total})`, !done), tab('#reports/done', 'Đã xử lý', done)),
		data.total > data.rows.length ? soft(`Hiện ${data.rows.length} trên ${data.total} báo cáo.`) : null];
	if (done) {
		return [head, data.rows.length ? null : soft('Chưa xử lý báo cáo nào.'), data.rows.map((row) => el('article', { class: 'card off' },
			el('div', { class: 'row' }, el('h2', {}, playerLink(row.target, row.target_name)), tag('Đã xử lý', 'good'), holds(row, now)), reportLine(row), chat(row)))];
	}
	return [head, data.rows.length ? null : el('p', {}, 'Không còn báo cáo nào đang chờ.'), groupReports(data.rows).map(({ rows }) => {
		const player = rows[0];
		const ids = rows.map((row) => row.id);
		return el('article', { class: 'card' },
			el('div', { class: 'row' }, el('h2', {}, playerLink(player.target, player.target_name)),
				el('span', { class: 'soft small' }, `bị báo cáo ${player.times} lần`), holds(player, now)),
			rows.map((row) => el('div', { class: 'report' }, reportLine(row), chat(row), rows.length > 1 ? button('Chỉ đánh dấu báo cáo này', () => closeReports([row.id]), 'link') : null)),
			el('div', { class: 'row' }, button(rows.length > 1 ? `Đánh dấu đã xử lý cả ${rows.length}` : 'Đánh dấu đã xử lý', () => closeReports(ids), 'main'),
				holdButtons({ id: player.target, name: player.target_name, muted_until: player.muted_until, banned_until: player.banned_until, admin: player.admin, deleted: player.deleted }, rows, now)));
	})];
}

// --- players ---

const HOURS = [[1, '1 giờ'], [24, '1 ngày'], [72, '3 ngày'], [168, '7 ngày'], [720, '30 ngày'], [8760, '1 năm']];

/** The two holds of `player`, or how to change one that runs. `open`: the open reports about the player. */
function holdButtons(player, open, now) {
	if (player.deleted) return [];
	return [
		button(mutedUntil(player) > now ? 'Đổi thời hạn khóa chat' : 'Khóa chat', () => hold('mute', player, open)),
		player.admin ? null : button(player.banned_until > now ? 'Đổi thời hạn khóa tài khoản' : 'Khóa tài khoản', () => hold('ban', player, open), 'bad'),
	];
}

async function hold(action, player, open) {
	const mine = visit;
	const ban = action === 'ban';
	const old = ban ? player.banned_until : mutedUntil(player);
	const what = ban ? 'Khóa tài khoản' : 'Khóa chat';
	const running = old > Date.now() / 1000;
	const until = el('div', { 'aria-live': 'polite' });
	const hours = select(HOURS, ban ? 72 : 24, showUntil);
	function showUntil() {
		const end = Date.now() / 1000 + Number(hours.value) * 3600;
		until.replaceChildren(el('p', { class: 'soft small' }, running ? `Đang khóa đến ${time(old)}. ` : '', `Hạn mới: ${time(end)}.`),
			running && end < old ? warning('Hạn mới sớm hơn hạn đang có.') : '');
	}
	showUntil();
	const last = running && (player.audit || []).find((one) => one.action === action);
	const reason = line({ maxLength: 200, required: ban, value: reasonsOf(open) || (last ? last.reason : '') });
	const close = open.length ? el('input', { type: 'checkbox', checked: true }) : null;
	const result = await ask({ title: `${running ? 'Đổi thời hạn: ' : ''}${what}: ${player.name}`,
		body: [el('p', {}, ban ? 'Người này bị ngắt kết nối ngay và không vào được game đến khi hết hạn.' : 'Người này vẫn chơi được nhưng không gửi được tin nhắn đến khi hết hạn.'),
			field('Trong bao lâu', hours), until],
		fields: [['reason', `Lý do${ban ? ' (bắt buộc)' : ''}, người chơi không thấy`, reason],
			...(close ? [['close', open.length > 1 ? `Đánh dấu đã xử lý ${open.length} báo cáo về người này` : 'Đánh dấu đã xử lý báo cáo về người này', close]] : [])],
		ok: running ? 'Đổi thời hạn' : what, bad: ban,
		send: (values) => api(action, { id: player.id, hours: Number(hours.value), reason: values.reason, reports: values.close ? open.map((row) => row.id) : [] }) });
	if (!result) return;
	toast(`Đã khóa đến ${time(result.until)}${result.closed ? `, đóng ${result.closed} báo cáo` : ''}.`);
	after(mine);
}

let playerSearch = '';

async function playersPage(id) {
	const [data, person] = await Promise.all([api('players', { text: playerSearch }), id ? api('player', { id: Number(id) }).catch((error) => { if (error.login) throw error; return error; }) : null]);
	const results = el('div', { class: 'items', 'data-scroll': 'players' });
	const item = (row, now) => el('a', { class: 'item', href: `#players/${row.id}`, 'data-focus': `player-${row.id}`, 'aria-current': String(row.id) === id ? 'true' : null },
		el('span', { class: 'title' }, row.name), el('span', { class: 'soft small' }, `mã ${row.id} · vào lần cuối ${time(row.last_login)}`),
		row.online || holds(row, now).length ? el('span', { class: 'tags' }, row.online ? tag('Đang online', 'good') : null, holds(row, now)) : null);
	const draw = (found) => {
		const held = playerSearch ? [] : found.held;
		const rest = found.rows.filter((row) => !held.some((one) => one.id === row.id));
		results.replaceChildren(...[
			held.length ? [el('h2', {}, `Đang bị khóa (${held.length})`), held.map((row) => item(row, found.now))] : null,
			el('h2', {}, playerSearch ? `${rest.length}${rest.length >= found.page ? '+' : ''} kết quả` : `Vào game gần đây${found.rows.length >= found.page ? ` (${found.page} người đầu)` : ''}`),
			rest.length ? rest.map((row) => item(row, found.now)) : soft(playerSearch ? 'Không tìm thấy ai.' : 'Chưa có ai.'),
		].flat(Infinity).filter(Boolean));
	};
	draw(data);
	let timer = 0;
	const find = async () => {
		clearTimeout(timer);
		const text = playerSearch = input.value.trim();
		const found = await api('players', { text });
		if (text === playerSearch) draw(found);  // else a newer search is on its way
	};
	const input = el('input', { type: 'search', placeholder: 'Tên hoặc mã tài khoản', value: playerSearch, 'aria-label': 'Tìm người chơi, không cần gõ dấu', 'data-focus': 'player-search',
		oninput: () => { clearTimeout(timer); timer = setTimeout(() => find().catch(showError), 300); } });
	const form = el('form', { class: 'filters', onsubmit: (event) => { event.preventDefault(); find().catch(showError); } }, input);
	return [heading('Người chơi'), split(id, [form, results],
		!id ? el('div', { class: 'panel empty' }, 'Chọn một người ở danh sách để xem và xử lý.')
			: [el('p', { class: 'back' }, el('a', { href: '#players' }, '← Người chơi')), person instanceof Error ? errorBox(person.message) : playerCard(person)])];
}

function playerCard(row) {
	const id = row.id;
	const now = row.now;
	const open = row.reports.filter((one) => !one.handled);
	const act = async (path, body, text) => {
		const mine = visit;
		await locked(() => api(path, { id, ...body }));
		toast(text);
		after(mine);
	};
	const confirmed = async (path, body, words, text) => {
		const mine = visit;
		const result = await ask({ ...words, fields: words.free ? [] : [['reason', 'Lý do (bắt buộc)', line({ maxLength: 200, required: true })]],
			send: (values) => api(path, { id, ...body, ...values }) });
		if (!result) return;
		toast(text(result));
		after(mine);
	};
	const signOut = () => confirmed('sign_out', {}, { free: true, title: `Đăng xuất ${row.name}?`, body: [el('p', {}, 'Mọi thiết bị của người này phải đăng nhập lại.')], ok: 'Đăng xuất' }, () => 'Đã đăng xuất mọi nơi.');
	const rename = () => confirmed('rename', {}, { title: `Đặt lại tên: ${row.name}`, body: [el('p', {}, `Tên sẽ thành "Sinh viên ${id}" và người này bị đăng xuất. Họ đăng nhập lại được và tự đổi tên khác.`)],
		ok: 'Đặt lại tên', bad: true }, () => 'Đã đặt lại tên.');
	const wipe = (gameId) => confirmed('wipe_scores', { game: gameId }, { title: `Xóa điểm: ${gameId ? game(gameId) : 'mọi trò chơi'}`,
		body: [el('p', {}, `Lượt chơi và hạng đấu của ${row.name} bị xóa khỏi bảng xếp hạng. Không lấy lại được.`)], ok: 'Xóa điểm', bad: true }, (result) => `Đã xóa ${result.scores} lượt chơi và ${result.ratings} hạng đấu.`);
	const notice = (action, name, until, lift) => {
		if (until <= now) return null;
		const last = row.audit.find((one) => one.action === action);
		return el('div', { class: 'error' }, el('strong', {}, `${name} đến ${time(until)}`),
			el('p', {}, last && last.reason ? `Lý do: ${last.reason}` : 'Không ghi lý do.', last ? el('span', { class: 'soft small' }, ` (khóa lúc ${time(last.at)})`) : null),
			button(lift, () => act(action, { hours: 0 }, 'Đã bỏ khóa.'), 'main'));
	};
	const played = new Map();
	for (const one of row.rounds) played.set(one.game, { count: one.count, best: one.best });
	for (const one of row.ratings) played.set(one.game, { ...played.get(one.game), rating: one.rating, record: `${one.wins} thắng, ${one.losses} thua` });
	const optional = (value) => (value === undefined ? '' : number(value));
	const facts = [['Mã tài khoản', row.id], ['MSSV', row.mssv || 'chưa có'], ['Ngành', row.major || 'chưa chọn'], ['ĐRL', `${number(row.drl)} (năm ${row.year})`],
		['Tạo tài khoản', time(Date.parse(`${row.created_at}Z`) / 1000)], ['Vào lần cuối', time(row.last_login)]];
	return [
		el('section', { class: 'panel' },
			el('div', { class: 'row' }, el('h2', { class: 'big' }, row.name), row.deleted ? tag('Đã xóa tài khoản', 'bad') : null,
				row.online ? tag(`Đang online${row.room ? `, phòng ${row.room}` : ''}`, 'good') : tag('Không online'), row.admin ? tag('Tài khoản quản trị') : null),
			notice('ban', 'Khóa tài khoản', row.banned_until, 'Bỏ khóa tài khoản'), notice('mute', 'Khóa chat', row.muted_until, 'Bỏ khóa chat'),
			el('dl', {}, facts.map(([name, value]) => el('div', {}, el('dt', {}, name), el('dd', {}, String(value))))),
			row.deleted ? null : el('div', { class: 'row' }, holdButtons(row, open, now), button('Đăng xuất mọi nơi', signOut))),
		row.reports.length ? panel(`Bị báo cáo ${row.reported} lần${open.length ? `, ${open.length} đang chờ` : ''}`,
			open.length > 1 ? el('div', { class: 'row' }, button(`Đánh dấu đã xử lý cả ${open.length}`, () => closeReports(open.map((one) => one.id)))) : null,
			row.reports.map((one) => el('details', { open: !one.handled }, el('summary', {}, `${one.reason} · ${time(one.at)} `, one.handled ? tag('Đã xử lý', 'good') : tag('Đang chờ', 'bad')),
				reportLine(one, false), chat(one), one.handled ? null : button('Đánh dấu đã xử lý', () => closeReports([one.id]))))) : null,
		panel('Đã chơi', played.size ? table(['Trò chơi', '#Lượt', '#Điểm cao', '#Hạng đấu', 'Thắng thua', ''], [...played].map(([key, one]) =>
			[game(key), optional(one.count), optional(one.best), optional(one.rating), one.record || '', button('Xóa điểm', () => wipe(key), 'link')]), 'stack') : soft('Chưa chơi trò nào.')),
		panel('Đã làm gì với người này', auditTable(row.audit, true)),
		row.deleted ? null : panel('Khó hoàn lại', el('div', { class: 'row' }, button('Đặt lại tên', rename, 'bad'), played.size ? button('Xóa điểm mọi trò chơi', () => wipe(''), 'bad') : null)),
	];
}

// --- audit ---

function auditDetail(row) {
	const detail = row.detail || {};
	const parts = [];
	if (detail.until) parts.push(`đến ${time(detail.until)}`);
	const reports = detail.reports || (detail.report ? [detail.report] : []);
	if (reports.length) parts.push(`đóng báo cáo ${reports.map((id) => `#${id}`).join(', ')}`);
	if (row.action === 'wipe_scores' && 'game' in detail) parts.push(detail.game ? game(detail.game) : 'mọi trò chơi');
	if ('from' in detail) parts.push(bankName(detail.from));
	if ('added' in detail) parts.push(changesText(detail));
	if ('on' in detail) parts.push(`bật ${detail.on} trên ${detail.all} thử thách`);
	return parts.join(' · ');
}

function auditTarget(row) {
	const [kind, id] = row.target.split(':');
	if (kind === 'player') return id === '0' ? 'không rõ' : [playerLink(id, row.target_name), el('span', { class: 'soft small' }, ` mã ${id}`)];
	if (kind === 'question') return id === 'new' ? 'câu mới' : el('a', { href: `#questions/${id}` }, id);
	return { questions: 'Bộ câu hỏi', daily: 'Thử thách ngày' }[kind] || row.target;
}

const AUDIT = ['Lúc', 'Việc', 'Với', 'Chi tiết', 'Lý do', 'Ai làm'];
const auditCells = (row) => [time(row.at), ACTIONS[row.action] || row.action, auditTarget(row), auditDetail(row), row.reason, row.actor === 'cli' ? 'dòng lệnh' : row.actor];
/** `one`: the rows are all about one player, who needs no column. */
const auditTable = (rows, one = false) => {
	const kept = (cells) => cells.filter((_, i) => !one || AUDIT[i] !== 'Với');
	return rows.length ? table(kept(AUDIT), rows.map((row) => kept(auditCells(row))), 'stack') : soft('Chưa có gì.');
};

let auditPlayers = false;

async function auditPage() {
	const data = await api('audit', { players: auditPlayers });
	const shown = auditTable(data.rows);
	let last = data.rows.at(-1);
	const more = button('Xem cũ hơn', async () => {
		const older = await api('audit', { players: auditPlayers, before: last.id });
		shown.querySelector('tbody').append(...older.rows.map((row) => tableRow(AUDIT, auditCells(row))));
		last = older.rows.at(-1) || last;
		if (older.rows.length < older.page) more.replaceWith(soft('Hết.'));
	});
	const only = el('input', { type: 'checkbox', checked: auditPlayers, 'data-focus': 'audit-players', onchange: () => { auditPlayers = only.checked; open(); } });
	return [heading('Nhật ký'), soft('Mọi thay đổi từ trang này và từ dòng lệnh. Dòng cũ hơn 180 ngày tự xóa.'),
		el('label', { class: 'check' }, only, 'Chỉ thao tác với người chơi'), el('section', { class: 'panel' }, shown, data.rows.length >= data.page ? more : null)];
}

// --- questions ---

const FILTER = { text: '', subject: '', category: '', level: '', state: '' };
const filter = { ...FILTER };
let listed = 40;
/** The IDs one goes through with "Câu trước" and "Câu kế": the list as it was when the first of them was opened, or as
 * filtered since. */
let walk = [];
/** What "Lưu và thêm câu nữa" keeps for the next question. */
let again = null;
const LEVELS = Array.from({ length: 15 }, (_, i) => [String(i + 1), `Độ khó ${i + 1}`]);
const cellName = (level, category) => `độ khó ${level}, ${CATEGORIES[category]}`;

async function questionsPage(id) {
	const data = await api('questions');
	const changed = new Map(data.differences.map((row) => [row.id, row]));
	const found = () => filterQuestions(data.rows, filter, changed);
	const isQuestion = id && id !== 'new' && id !== 'bank';
	walk = walk.filter((one) => data.rows.some((row) => row.id === one));
	if (isQuestion && !walk.includes(id)) walk = found().map((row) => row.id);
	/** The editor sets `draw` to show its place in `walk`. */
	const steps = { draw: () => {} };
	const results = el('div', { class: 'items', 'data-scroll': 'questions' });
	const kinds = (row) => (changed.has(row.id) ? changed.get(row.id).kinds : []);
	const draw = () => {
		const rows = found();
		const at = rows.findIndex((row) => row.id === id);
		const count = Math.max(listed, at + 1);
		results.replaceChildren(...[el('h2', {}, `${rows.length} câu`, Object.values(filter).some(Boolean) ? [' ', button('Xóa bộ lọc', () => { Object.assign(filter, FILTER); reset(); }, 'link')] : null),
			rows.slice(0, count).map((row) => el('a', { class: `item${row.hidden ? ' off' : ''}`, href: `#questions/${row.id}`, 'data-focus': `item-${row.id}`, 'aria-current': row.id === id ? 'true' : null },
				el('span', { class: 'title' }, row.text), el('span', { class: 'right' }, `✓ ${row.choices[row.answer]}`),
				el('span', { class: 'tags' }, el('span', { class: 'soft small' }, `${SUBJECTS[row.subject]} · độ khó ${row.difficulty}`),
					kinds(row).includes('added') ? tag('Mới', 'info') : null, kinds(row).includes('changed') ? tag('Đã sửa', 'info') : null, row.hidden ? tag('Đang ẩn') : null))),
			rows.length > count ? button('Hiện thêm', () => { listed = count + 40; draw(); }) : null].flat(Infinity).filter(Boolean));
	};
	const inputs = {
		text: el('input', { type: 'search', placeholder: 'Tìm trong câu hỏi, đáp án, mã câu', 'aria-label': 'Tìm câu hỏi', 'data-focus': 'question-search', oninput: () => change('text', inputs.text.value) }),
		subject: select([['', 'Mọi môn'], ...Object.entries(SUBJECTS)], '', (value) => change('subject', value), 'Lọc theo môn'),
		category: select([['', 'Mọi chủ đề'], ...Object.entries(CATEGORIES)], '', (value) => change('category', value), 'Lọc theo chủ đề'),
		level: select([['', 'Mọi độ khó'], ...LEVELS], '', (value) => change('level', value), 'Lọc theo độ khó'),
		state: select([['', 'Mọi câu'], ['draft', 'Trong bản nháp'], ['shown', 'Đang hiện'], ['hidden', 'Đang ẩn']], '', (value) => change('state', value), 'Lọc theo trạng thái'),
	};
	/** Draws the list anew from `filter`. */
	const reset = () => {
		for (const [key, node] of Object.entries(inputs)) if (node.value !== filter[key]) node.value = filter[key];
		listed = 40;
		walk = found().map((row) => row.id);
		steps.draw();
		draw();
		results.scrollTop = 0;
	};
	const change = (key, value) => { filter[key] = value; reset(); };
	for (const [key, node] of Object.entries(inputs)) node.value = filter[key];
	draw();
	const pickCell = (level, category) => {
		Object.assign(filter, FILTER, { level, category });
		reset();
		if (!results.offsetParent) go('#questions');
	};
	const row = isQuestion ? data.rows.find((one) => one.id === id) : null;
	const right = !id || id === 'bank' ? bankPane(data, pickCell) : isQuestion && !row ? errorBox(`Không có câu ${id}.`)
		: questionEditor(row, data, changed.get(id), steps);
	return [
		heading('Câu hỏi', button('Thêm câu hỏi', () => go('#questions/new'), data.draft ? '' : 'main')),
		data.draft ? el('div', { class: 'warning draft' }, el('span', {}, el('strong', {}, 'Bản nháp: '), `${changesText(data.changes)}. Người chơi chưa thấy.`),
			button('Xem và xuất bản', publishQuestions, 'main'), button('Bỏ bản nháp', () => discardQuestions(data), 'bad')) : null,
		split(id, [el('div', { class: 'filters' }, inputs.text, inputs.subject, inputs.category, inputs.level, inputs.state),
			el('p', { class: 'only-narrow' }, el('a', { href: '#questions/bank' }, 'Bảng số câu và các bản đã xuất bản')), results],
			[id ? el('p', { class: 'back' }, el('a', { href: '#questions' }, '← Danh sách câu hỏi')) : null, right]),
	];
}

function bankPane(data, pick) {
	const cell = (level, category) => {
		const count = data.slots[`${level}/${category}`];
		return el('td', {}, button(String(count), () => pick(String(level), category), count === 0 ? 'none' : count < 3 ? 'few' : '', { 'aria-label': `Lọc ${cellName(level, category)}: ${count} câu` }));
	};
	return [
		panel('Số câu theo độ khó và chủ đề', el('p', { class: 'soft small' }, 'Mỗi ô cần ít nhất 1 câu mới xuất bản được, nên có từ 3 câu (ô vàng là còn ít). Bấm một ô để lọc danh sách.'),
			el('div', { class: 'scroll' }, el('table', { class: 'grid' },
				el('thead', {}, el('tr', {}, el('th', { scope: 'col', 'aria-label': 'Độ khó' }, 'Mức'), Object.values(CATEGORIES).map((name) => el('th', { scope: 'col' }, name)))),
				el('tbody', {}, LEVELS.map(([level]) => el('tr', {}, el('th', { scope: 'row' }, level), Object.keys(CATEGORIES).map((category) => cell(Number(level), category)))))))),
		panel('Các bản đã xuất bản', el('p', {}, 'Lớp học đang dùng ', el('strong', {}, bankName(data.active)), '.'),
			table(['#Bản', 'Lúc', 'Ghi chú', ''], [
				...data.revisions.map((row) => [row.id, time(row.published_at), row.note, row.id === data.active ? tag('Đang dùng', 'good') : button('Dùng lại bản này', () => restoreQuestions(row.id, data.draft), 'link')]),
				['', 'Đóng gói theo game', '', data.active ? button('Dùng lại bản này', () => restoreQuestions(0, data.draft), 'link') : tag('Đang dùng', 'good')]], 'stack')),
	];
}

const NOT_IN_DRAFT = 'Câu đang soạn chưa lưu nên chưa có trong bản nháp. Bỏ phần đang soạn và tiếp tục?';
const KINDS = { added: ['Mới', 'info'], changed: ['Đã sửa', 'info'], hidden: ['Ẩn đi', ''], shown: ['Hiện lại', ''], removed: ['Không còn trong bản nháp', 'bad'] };

const beforeAfter = (one) => el('div', { class: 'change' }, el('span', { class: 'soft small' }, one.name),
	el('del', {}, one.before || 'trống'), el('span', { 'aria-hidden': 'true' }, '→'), el('ins', {}, one.after || 'trống'));

/** Opens a question named in that dialog. What was typed was given up before it opened (NOT_IN_DRAFT). */
function openFromDialog(id) {
	asking.done(null);
	unsaved = false;
	go(`#questions/${id}`);
}

/** One difference between the bank in use and the draft, in the dialog before publishing. */
function differenceRow(row) {
	const words = row.kinds.includes('added') || row.kinds.includes('removed')
		? (([one]) => el('p', {}, one.text, el('span', { class: 'right' }, ` ✓ ${one.choices[one.answer]}`)))([row.kinds.includes('added') ? row.after : row.before])
		: [row.kinds.includes('changed') ? null : el('p', {}, row.after.text), questionChanges(row.before, row.after, CATEGORIES).map(beforeAfter)];
	return el('li', {}, el('div', { class: 'row' }, row.kinds.includes('removed') ? el('strong', {}, row.id) : button(row.id, () => { openFromDialog(row.id); }, 'link'),
		row.kinds.map((kind) => tag(...KINDS[kind])), button('Bỏ sửa câu này', () => asking.run(async () => {
			await api('question_revert', { id: row.id });
			return 'again';
		}), 'link')), words);
}

/** Shows what the draft changes and publishes it. Taking one question out of it comes back here with the rest. */
async function publishQuestions() {
	if (!mayLeave(NOT_IN_DRAFT)) return;
	const mine = visit;
	let reverted = false;
	for (;;) {
		let check;
		try {
			check = await locked(() => api('questions_check'));
		} catch (error) {
			if (reverted && mine === visit) {
				// The page still shows the question as it was before: draw it again, after the login if that is what ended.
				unsaved = false;
				if (error.login) drawn = 0;
				else await open();
			}
			throw error;
		}
		if (mine !== visit) return;
		if (!check.draft) {
			toast('Bản nháp không còn khác bộ đang dùng.');
			reverted = true;
			break;
		}
		const errors = check.errors.map((text) => {
			const id = (text.match(/^q_\w+/) || [''])[0];
			return id ? [button(id, () => { openFromDialog(id); }, 'link'), text.slice(id.length)] : text;
		});
		const count = check.differences.length;
		const result = await ask({ title: errors.length ? 'Chưa xuất bản được' : 'Xem và xuất bản', wide: true, ok: errors.length ? '' : `Xuất bản ${count} câu`,
			body: [errors.length ? el('div', { class: 'error' }, 'Cần sửa trước:', list(errors)) : el('p', {}, 'Lượt chơi kế tiếp dùng ngay; lượt đang chơi giữ câu cũ.'),
				check.warnings.length ? warning('Ít câu, dễ lặp lại:', list(check.warnings)) : null, el('ul', { class: 'changes', 'aria-label': 'Các câu thay đổi' }, check.differences.map(differenceRow))],
			fields: errors.length ? [] : [['note', 'Ghi chú cho lần này (không bắt buộc)', line({ maxLength: 120 })]],
			send: (values) => api('questions_publish', values) });
		if (result === 'again') {
			reverted = true;
			continue;
		}
		if (result) toast(`Đã xuất bản, bản số ${result.id}.`);
		else if (!reverted) return;
		break;
	}
	// One of the IDs in the dialog may just have been opened: its page is not drawn yet.
	if (mine !== visit || (location.hash || '#overview') !== shownHash) return;
	unsaved = false;
	await leaveGone();
}

/** Draws the page again; when it shows a question that the draft alone had, the list. */
async function leaveGone() {
	const mine = visit;
	const id = shownHash.split('/')[1];
	const gone = id && id.startsWith('q_') && !(await locked(() => api('questions'))).rows.some((row) => row.id === id);
	if (mine !== visit) return;
	if (gone) go('#questions');
	else open();
}

async function discardQuestions(data) {
	if (!mayLeave(NOT_IN_DRAFT)) return;
	const mine = visit;
	if (!await ask({ title: 'Bỏ bản nháp?', body: [el('p', {}, `Mất: ${changesText(data.changes)}. Không lấy lại được.`)], ok: 'Bỏ bản nháp', bad: true, send: () => api('questions_discard') })) return;
	toast('Đã bỏ bản nháp.');
	if (mine !== visit) return;
	unsaved = false;
	await leaveGone();
}

async function restoreQuestions(id, draft) {
	const mine = visit;
	if (!await ask({ title: `Dùng ${bankName(id)}?`, body: [el('p', {}, 'Có hiệu lực từ lượt chơi kế tiếp.'), draft ? warning('Bản nháp đang có sẽ bị bỏ.') : null],
		fields: [['note', 'Ghi chú cho lần này (không bắt buộc)', line({ maxLength: 120 })]], ok: 'Dùng bản này', send: (values) => api('questions_restore', { id, ...values }) })) return;
	toast('Đã đổi bộ câu hỏi.');
	after(mine);
}

/** A text field with how much of its limit is used: [field, count]. */
function counted(kind, value, max, name, key) {
	const count = el('span', { class: 'count' });
	const node = el(kind, { value, 'aria-label': name, 'data-focus': key, oninput: () => { unsaved = true; show(); } });
	const show = () => {
		// Counted as the server counts: by character, not by UTF-16 unit.
		const length = [...node.value.trim()].length;
		count.textContent = `${length}/${max}`;
		count.classList.toggle('over', length > max);
	};
	show();
	return [node, count];
}

/** The editor of `row`, or of a new question (null). `difference`: how it differs from the bank in use, if it does.
 * `steps.draw` is called when `walk` changes. */
function questionEditor(row, data, difference, steps) {
	const isNew = !row;
	const id = isNew ? '' : row.id;
	const usual = usualCategories(data.rows);
	if (isNew) {
		row = { subject: filter.subject, category: filter.category || usual[filter.subject] || '', difficulty: filter.level, ...again, text: '', choices: ['', '', '', ''], answer: -1, why: '', note: '' };
		again = null;
	}
	/** The ID `by` places from this question in `walk`, or undefined. */
	const beside = (by) => (walk.includes(id) ? walk[walk.indexOf(id) + by] : undefined);
	const step = (text, by, key) => {
		const target = beside(by);
		const node = button(text, () => go(`#questions/${target}`), '', { 'data-focus': key });
		node.disabled = !target;
		return node;
	};
	const place = el('span', { class: 'walk' });
	const saveNext = button('Lưu và câu kế', () => save('next'), '', { 'data-focus': 'save-next' });
	steps.draw = () => {
		saveNext.hidden = !beside(1);
		place.replaceChildren(...(walk.includes(id) ? [el('span', { class: 'soft small' }, `câu ${walk.indexOf(id) + 1}/${walk.length}`), step('‹ Câu trước', -1, 'previous'), step('Câu kế ›', 1, 'next')] : []));
	};
	steps.draw();
	const title = el('div', { class: 'row' }, el('h2', { class: 'big' }, isNew ? 'Câu hỏi mới' : id), row.hidden ? tag('Đang ẩn') : null, difference ? difference.kinds.map((kind) => tag(...KINDS[kind])) : null,
		place);
	const change = async (path, body, text) => {
		if (!mayLeave('Nội dung đang sửa chưa lưu. Bỏ phần đó?')) return;
		const mine = visit;
		const result = await locked(() => api(path, { id, ...body }));
		toast(text);
		if (mine !== visit) return;
		unsaved = false;
		if (result.exists === false) go('#questions');
		else open();
	};
	const others = isNew ? [] : [button(row.hidden ? 'Hiện lại câu này' : 'Ẩn câu này', () => change('question_hide', { hidden: !row.hidden }, row.hidden ? 'Đã hiện lại trong bản nháp.' : 'Đã ẩn trong bản nháp.')),
		difference ? button('Bỏ sửa câu này', () => change('question_revert', {}, difference.kinds.includes('added') ? 'Đã bỏ câu mới.' : 'Đã trả câu này về bản đang dùng.'), 'bad') : null];
	const used = difference && difference.kinds.includes('changed') ? el('div', { class: 'warning' }, el('strong', {}, 'Bản đang dùng khác ở:'), questionChanges(difference.before, row, CATEGORIES).map(beforeAfter)) : null;
	if (!isNew && row.kind !== 'text') {
		return el('section', { class: 'panel' }, title, el('p', {}, row.text), el('ol', { class: 'answers' }, row.choices.map((text, i) => el('li', { class: i === row.answer ? 'right' : '' }, text, i === row.answer ? ' ✓' : ''))),
			el('p', {}, row.why), soft('Câu này có hình minh họa nên chỉ sửa được trong mã nguồn.'), el('div', { class: 'row' }, others));
	}
	const touch = () => { unsaved = true; };
	const [text, textCount] = counted('textarea', row.text, data.limits.text, 'Câu hỏi', 'question-text');
	text.rows = 3;
	if (isNew) text.setAttribute('data-first', '');
	const choices = row.choices.map((value, i) => counted('input', value, data.limits.choice, `Đáp án ${'ABCD'[i]}`, `choice-${i}`));
	const [why, whyCount] = counted('textarea', row.why, data.limits.why, 'Giải thích', 'why');
	why.rows = 2;
	const right = choices.map((_, i) => el('input', { type: 'radio', name: 'answer', checked: row.answer === i, onchange: touch, 'aria-label': `Đáp án ${'ABCD'[i]} đúng`, 'data-focus': `right-${i}` }));
	// With a category filtered, its subjects come first, and the only one is chosen.
	const own = Object.keys(SUBJECTS).filter((key) => usual[key] === row.category);
	const subjects = [...own, ...Object.keys(SUBJECTS).filter((key) => !own.includes(key))];
	const subject = select([['', 'Chọn môn'], ...subjects.map((key) => [key, SUBJECTS[key]])], row.subject || (isNew && own.length === 1 ? own[0] : ''), () => {
		touch();
		if (!category.value) category.value = usual[subject.value] || '';
		showCell();
	});
	subject.disabled = !isNew;
	const category = select([['', 'Chọn chủ đề'], ...Object.entries(CATEGORIES)], row.category, () => { touch(); showCell(); });
	const difficulty = select([['', 'Chọn độ khó'], ...LEVELS], String(row.difficulty || ''), () => { touch(); showCell(); });
	const cell = el('p', { class: 'soft small', 'aria-live': 'polite' });
	const showCell = () => {
		const count = data.slots[`${difficulty.value}/${category.value}`];
		cell.textContent = count === undefined ? '' : `Ô ${cellName(difficulty.value, category.value)} đang có ${count} câu.`;
	};
	showCell();
	const note = el('input', { type: 'text', value: row.note || '', maxLength: 300, oninput: touch, 'data-focus': 'note' });
	const errors = el('div');
	/** The text of a new question that was sent and got no answer: it may be saved already. `savedId`: it is, as this. */
	let sent = null;
	let savedId = id;
	/** `then`: 'stay', 'next' or 'more'. */
	const save = async (then) => {
		const target = beside(1);
		const next = target ? () => go(`#questions/${target}`) : null;
		if (!isNew && !unsaved) {
			if (then === 'next' && next) next();
			else toast('Chưa có gì thay đổi.');
			return;
		}
		const mine = visit;
		errors.replaceChildren();
		let saved;
		try {
			saved = await locked(async () => {
				if (sent !== null && !savedId) {
					const had = new Set(data.rows.map((one) => one.id));
					const same = (await api('questions')).rows.find((one) => !had.has(one.id) && oneLine(one.text) === sent);
					if (same) {
						savedId = same.id;
						subject.disabled = true;
						if (same.subject !== subject.value) {
							subject.value = same.subject;
							throw new Error(`Câu này đã lưu thành ${same.id} nên không đổi môn được nữa. Bấm Lưu để giữ môn này; muốn môn khác thì mở câu đó, bấm "Bỏ sửa câu này" rồi tạo lại.`);
						}
					}
				}
				sent = oneLine(text.value);
				return api('question_save', { id: savedId, subject: subject.value, text: text.value, choices: choices.map(([node]) => node.value), answer: right.findIndex((node) => node.checked),
					why: why.value, note: note.value, category: category.value, difficulty: Number(difficulty.value) });
			});
		} catch (error) {
			if (error.login) return;
			errors.replaceChildren(errorBox(isNew && error.unknown ? 'Mất kết nối, không rõ câu này đã lưu chưa. Bấm Lưu lần nữa: trang sẽ kiểm tra trước, không tạo câu trùng.' : error.message, error.errors));
			errors.scrollIntoView({ block: 'nearest' });
			return;
		}
		toast(saved.unchanged && !isNew ? 'Câu này không khác bản đã lưu.' : `Đã lưu ${saved.id} vào bản nháp.`);
		if (mine !== visit) return;
		unsaved = false;
		if (then === 'more') {
			again = { subject: subject.value, category: category.value, difficulty: difficulty.value };
			open();
		} else if (then === 'next' && next) next();
		else {
			if (isNew) history.replaceState(null, '', `#questions/${saved.id}`);
			open();
		}
	};
	return el('section', { class: 'panel' }, title, used,
		field('Câu hỏi', text, textCount),
		el('div', { role: 'group', 'aria-label': 'Bốn đáp án' }, el('p', { class: 'soft small' }, 'Đáp án: chọn ô tròn ở đáp án đúng. Game tự xáo thứ tự.'),
			choices.map(([node, count], i) => el('div', { class: 'choice' }, right[i], node, count))),
		field('Giải thích sau khi trả lời', why, whyCount),
		el('div', { class: 'three' }, field('Môn', subject), field('Chủ đề', category), field('Độ khó', difficulty)), cell,
		field('Ghi chú riêng, người chơi không thấy (ví dụ nguồn)', note),
		errors, el('div', { class: 'actions' }, button('Lưu', () => save('stay'), 'main', { 'data-save': '', title: 'Ctrl+S hoặc ⌘S', 'data-focus': 'save' }),
			isNew ? button('Lưu và thêm câu nữa', () => save('more'), '', { 'data-focus': 'save-more' }) : saveNext, others));
}

// --- daily challenges ---

function previewTable(days) {
	return table(['Ngày', 'Ba thử thách'], days.map((day) => [[dayText(day.day), day.event ? el('div', {}, tag(day.event)) : null], day.challenges.map((one) => el('div', {}, `${one.text} (+${one.reward})`))]), 'stack ahead');
}

async function questsPage() {
	const asked = visit;
	const data = await api('daily');
	if (asked !== visit) return [];  // `unsaved` belongs to the newer page
	let rows = data.rows;
	const loaded = new Map(data.rows.map((row) => [row.id, { ...row }]));
	const box = el('div');
	const message = el('div');
	const preview = el('div', {}, previewTable(data.preview));
	const state = el('span', { 'aria-live': 'polite' });
	/** The server's highest target of what `row` counts. */
	const most = (row) => ((data.metrics[row.game] || {})[row.metric] || [1, 1])[row.total ? 1 : 0];
	const changes = () => rows.map((row) => [row, challengeChanges(row, loaded.get(row.id))]).filter(([, words]) => words.length);
	/** Game → the text beside its name. */
	const counters = new Map();
	const refresh = () => {
		for (const [id, node] of counters) {
			const own = rows.filter((row) => row.game === id);
			node.textContent = `bật ${own.filter((row) => row.enabled).length}/${own.length}`;
		}
		const count = changes().length;
		unsaved = count > 0;
		state.textContent = count ? `${count} thay đổi chưa lưu` : 'Chưa có thay đổi';
		save.disabled = undo.disabled = !count;
	};
	const card = (row) => {
		// In data-focus; a new challenge has no ID yet.
		const key = row.id || rows.indexOf(row);
		const mark = el('span', { class: 'mark' });
		const hint = el('div', { 'aria-live': 'polite' });
		const show = () => {
			const words = challengeChanges(row, loaded.get(row.id));
			mark.replaceChildren(words.length ? tag(loaded.has(row.id) ? 'Đã sửa' : 'Mới', 'info') : '', row.enabled ? '' : tag('Đang tắt'));
			hint.replaceChildren(row.enabled && row.text && missesTarget(row) ? el('p', { class: 'note' }, `Câu chữ chưa nhắc số ${Number.isFinite(row.target) ? row.target : 'mục tiêu'}.`) : '');
			node.classList.toggle('off', !row.enabled);
			refresh();
		};
		const input = (name, props) => el('input', { value: row[name], oninput: (event) => { row[name] = props.type === 'number' ? event.target.valueAsNumber : event.target.value; show(); }, 'data-focus': `${name}-${key}`, ...props });
		const node = el('div', { class: 'challenge' },
			el('label', { class: 'on', title: 'Bật hoặc tắt' }, el('input', { type: 'checkbox', checked: row.enabled, 'aria-label': `Bật: ${row.text || 'thử thách mới'}`, 'data-focus': `on-${key}`, onchange: (event) => { row.enabled = event.target.checked; show(); } })),
			el('label', { class: 'text' }, el('span', {}, 'Nội dung'), input('text', { type: 'text', maxLength: data.limits.text })),
			el('label', {}, el('span', {}, `Mục tiêu (1–${most(row)})`), input('target', { type: 'number', min: 1, max: most(row), step: 1 })),
			el('label', {}, el('span', {}, `ĐRL (${data.limits.reward_min}–${data.limits.reward_max})`), input('reward', { type: 'number', min: data.limits.reward_min, max: data.limits.reward_max, step: 1 })),
			el('div', { class: 'what soft small' }, mark, ` ${[METRICS[row.metric] + (row.total ? ', cộng dồn cả ngày' : ''), row.min_accuracy ? `chính xác từ ${row.min_accuracy}%` : ''].filter(Boolean).join(' · ')} `,
				row.id ? null : button('Bỏ thử thách này', () => { rows = rows.filter((one) => one !== row); draw(); }, 'link')), hint);
		show();
		return node;
	};
	/** Shown by game; `rows` keeps its order, which the day's draw depends on. */
	const draw = () => {
		counters.clear();
		box.replaceChildren(...[...new Set(rows.map((row) => row.game))].map((id) => {
			counters.set(id, el('span', { class: 'soft small' }));
			return el('section', { class: 'panel' }, el('h2', {}, game(id), ' ', counters.get(id)), rows.filter((row) => row.game === id).map(card));
		}));
		refresh();
	};
	const problems = (error) => {
		message.replaceChildren(errorBox(error.message, error.errors));
		message.scrollIntoView({ block: 'nearest' });
	};
	/** The server's check of the list, or null when it has errors, which are then shown. */
	const checked = async () => {
		message.replaceChildren();
		const result = await locked(() => api('daily_check', { rows }));
		if (!result.errors.length) return result;
		problems({ message: 'Cần sửa trước khi lưu:', errors: result.errors });
		return null;
	};
	const save = button('Lưu', async () => {
		const mine = visit;
		const result = await checked();
		if (!result || mine !== visit) return;
		const words_ = changes().map(([row, words]) => el('li', {}, el('strong', {}, loaded.has(row.id) ? loaded.get(row.id).text : `${game(row.game)}: ${row.text}`), `: ${words.join('; ')}`));
		let doubt = false;
		const saved = await ask({ title: 'Lưu thử thách ngày', body: [el('p', {}, `Áp dụng từ 0 giờ ${dayText(result.preview[0].day)}. Ba thử thách hôm nay giữ nguyên.`), el('ul', {}, words_),
			result.warnings.length ? warning('Xem lại câu chữ:', list(result.warnings)) : null], fields: [['note', 'Ghi chú cho lần này (không bắt buộc)', line({ maxLength: 120 })]], ok: 'Lưu',
		send: async (values) => {
			if (doubt) {
				// The last answer was lost: is this list there already?
				const now = await api('daily');
				if (now.id !== data.id && sameChallenges(now.rows, rows)) return now;
			}
			try {
				return await api('daily_save', { rows, base: data.id, note: values.note });
			} catch (error) {
				doubt = doubt || error.unknown === true;
				throw error;
			}
		} });
		if (!saved) return;
		toast(`Đã lưu, áp dụng từ ${dayText(saved.starts)}.`);
		if (mine !== visit) return;
		unsaved = false;
		open();
	}, 'main', { 'data-save': '', title: 'Ctrl+S hoặc ⌘S' });
	const undo = button('Bỏ thay đổi', () => {
		if (!mayLeave('Bỏ mọi thay đổi chưa lưu?')) return;
		unsaved = false;
		open();
	});
	const check = button('Kiểm tra', async () => {
		const result = await checked();
		if (!result) return;
		preview.replaceChildren(previewTable(result.preview));
		if (!result.warnings.length) {
			toast('Hợp lệ. Lịch 14 ngày đã tính theo phần đang sửa.');
			return;
		}
		message.replaceChildren(warning('Lưu được. Xem lại câu chữ:', list(result.warnings)));
		message.scrollIntoView({ block: 'nearest' });
	});
	const copy = async (id) => {
		if (!mayLeave('Phần đang sửa chưa lưu sẽ mất. Tiếp tục?')) return;
		const mine = visit;
		const older = (await locked(() => api('daily_revision', { id }))).rows;
		if (mine !== visit) return;
		// A challenge made since stays in the list, switched off: its ID and what it counts are kept.
		rows = [...older, ...data.rows.filter((row) => !older.some((one) => one.id === row.id)).map((row) => ({ ...loaded.get(row.id), enabled: false }))];
		draw();
		toast('Đã chép vào phần sửa. Bấm Lưu để áp dụng.');
	};
	draw();
	const today = panel('Hôm nay (đã chốt)', list(data.now.map((one) => `${one.text} (+${one.reward})`)), el('p', { class: 'soft small' }, 'Mỗi ngày game rút ba thử thách của ba trò khác nhau trong số đang bật.'),
		data.starts > data.today ? el('p', { class: 'soft small' }, `Danh sách bên cạnh bắt đầu từ ${dayText(data.starts)}.`) : null);
	return [heading('Thử thách ngày'),
		el('div', { class: 'beside' }, el('div', {}, box, newChallenge(data, (row) => {
			rows = [...rows, row];
			draw();
			box.querySelector(`[data-focus="text-${rows.length - 1}"]`).focus();
		}), message), el('div', {}, today, panel('14 ngày tới, từ 0 giờ ngày mai', preview),
			panel('Các bản đã lưu', table(['Bản', 'Áp dụng từ', 'Ghi chú', ''], [
				...data.revisions.map((row) => [`Số ${row.id}`, dayText(row.effective_day), row.note, button('Chép vào phần sửa', () => copy(row.id), 'link')]),
				['Đóng gói theo game', '', '', button('Chép vào phần sửa', () => copy(0), 'link')]], 'stack')))),
		el('div', { class: 'actions wide' }, state, undo, check, save)];
}

function newChallenge(data, add) {
	const games = Object.keys(GAMES).filter((id) => id in data.metrics);
	const metric = el('select', { onchange: () => showMost() });
	const which = select(games.map((id) => [id, game(id)]), games[0], () => fillMetrics());
	const total = el('input', { type: 'checkbox', onchange: () => showMost() });
	const limit = el('p', { class: 'soft small', 'aria-live': 'polite' });
	const showMost = () => { limit.textContent = `Mục tiêu từ 1 đến ${data.metrics[which.value][metric.value][total.checked ? 1 : 0]}.`; };
	const fillMetrics = () => {
		metric.replaceChildren(...Object.keys(data.metrics[which.value]).map((key) => el('option', { value: key }, METRICS[key])));
		showMost();
	};
	fillMetrics();
	return el('details', { class: 'panel' }, el('summary', {}, 'Thêm thử thách'),
		el('p', { class: 'soft small' }, 'Trò chơi và cách tính cố định sau khi lưu. Muốn đổi thì tạo thử thách khác rồi tắt cái cũ.'),
		el('div', { class: 'three' }, field('Trò chơi', which), field('Tính theo', metric)),
		el('label', { class: 'check' }, total, 'Cộng dồn mọi lượt trong ngày'), limit,
		el('div', { class: 'row' }, button('Thêm vào danh sách', () => add({ id: '', text: '', game: which.value, metric: metric.value, target: 1, total: total.checked, min_accuracy: 0, reward: 5, enabled: true }))));
}

// --- start ---

document.querySelector('header nav').append(...GROUPS.flatMap(([title, ids]) => [el('span', { class: 'group' }, title), ...ids.map((id) => {
	const [, name, , path] = PAGES.find((page) => page[0] === id);
	return el('a', { href: `#${id}`, 'data-page': id }, icon(path), el('span', {}, name), el('span', { class: 'badge', hidden: true }));
})]));
// Links go through go(): it asks before the address changes, and a link to the address on screen loads it again.
document.addEventListener('click', (event) => {
	const link = event.target instanceof Element && event.target.closest('#app a[href^="#"]');
	if (!link || event.ctrlKey || event.metaKey || event.shiftKey) return;
	event.preventDefault();
	go(link.getAttribute('href'));
});
$('logout').addEventListener('click', async () => {
	if (!mayLeave('Nội dung đang soạn chưa lưu. Đăng xuất?')) return;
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
