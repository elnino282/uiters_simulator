// The admin page's elements and words, for admin.js, charts.js and numbers.js. Whatever a player wrote reaches the page
// through textContent only: el() appends strings as text.

const DAY = 86400;
const ZONE = 7 * 3600;

export const GAMES = {
	basketball_shootout: 'Ném bóng', piano: 'Piano', classroom: 'Ghế nóng lớp học',
	versus_npc: 'Bóng rổ với máy', football_npc: 'Bóng đá với máy', pool_npc: 'Bida với máy',
	pingpong_npc: 'Bóng bàn với máy', badminton_npc: 'Cầu lông với máy',
	basketball_versus: 'Bóng rổ', football: 'Bóng đá', pool: 'Bida', pingpong: 'Bóng bàn', badminton: 'Cầu lông',
};

export function fill(node, props, children) {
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

export const el = (tag, props = {}, ...children) => fill(document.createElement(tag), props, children);

export function icon(path) {
	const node = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
	node.setAttribute('viewBox', '0 0 24 24');
	node.setAttribute('aria-hidden', 'true');
	const line = document.createElementNS('http://www.w3.org/2000/svg', 'path');
	line.setAttribute('d', path);
	node.append(line);
	return node;
}

export const list = (items) => el('ul', {}, items.map((text) => el('li', {}, text)));
export const errorBox = (text, items = []) => el('div', { class: 'error', role: 'alert' }, text, items.length ? list(items) : null);
export const warning = (...children) => el('div', { class: 'warning' }, children);
export const tag = (text, kind = '') => el('span', { class: `tag ${kind}` }, text);
export const soft = (...children) => el('p', { class: 'soft' }, children);
export const panel = (title, ...children) => el('section', { class: 'panel' }, title ? el('h2', {}, title) : null, children);
export const field = (name, node, extra) => el('label', { class: 'field' }, el('span', {}, name, extra ? [' ', extra] : null), node);
/** A page's first line: its name and what can be done with the whole page. */
export const heading = (title, ...actions) => el('div', { class: 'heading' }, el('h1', {}, title), actions);
/** A list beside what is chosen in it. In a narrow window only one shows: the list, or with `chosen` the other. */
export const split = (chosen, side, pane) => el('div', { class: chosen ? 'split chosen' : 'split' }, el('div', { class: 'side' }, side), el('div', { class: 'pane' }, pane));

export const tableRow = (names, cells) => el('tr', {}, cells.map((cell, i) =>
	el('td', { class: names[i].startsWith('#') ? 'number' : '', 'data-name': names[i].replace('#', '') }, cell)));

/** `names`: the columns, "#" before those with numbers. `kind`: "stack" for rows that become blocks on a phone. */
export function table(names, rows, kind = '') {
	return el('div', { class: 'scroll' }, el('table', { class: kind },
		el('thead', {}, el('tr', {}, names.map((name) => el('th', { scope: 'col', class: name.startsWith('#') ? 'number' : '' }, name.replace('#', ''))))),
		el('tbody', {}, rows.map((row) => tableRow(names, row)))));
}

export function select(options, value, onchange, name) {
	const node = el('select', { onchange: () => onchange && onchange(node.value), 'aria-label': name },
		options.map(([key, text]) => el('option', { value: key }, text)));
	node.value = value;
	return node;
}

// --- words ---

export const dateTime = new Intl.DateTimeFormat('vi-VN', { timeZone: 'Asia/Ho_Chi_Minh', day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' });
export const hourMinute = new Intl.DateTimeFormat('vi-VN', { timeZone: 'Asia/Ho_Chi_Minh', hour: '2-digit', minute: '2-digit' });
export const dayName = new Intl.DateTimeFormat('vi-VN', { timeZone: 'Asia/Ho_Chi_Minh', weekday: 'short', day: '2-digit', month: '2-digit' });
export const time = (seconds) => (seconds ? dateTime.format(new Date(seconds * 1000)) : 'chưa có');
export const dayText = (day) => dayName.format(new Date((day * DAY - ZONE) * 1000));
export const game = (id) => GAMES[id] || id;
export const number = (value) => Number(value || 0).toLocaleString('vi-VN');
