// The charts of the admin page (PD-128): SVG without a library. Each one draws at its real width, so that its text keeps
// its size on a phone; shows its values under the pointer and with the arrow keys; and has the same numbers in a table
// below that can be saved as CSV. A value of null is a gap, never a zero.

import { csv, ticks } from './lib.js';
import { el, number, table } from './dom.js';

const SVG = 'http://www.w3.org/2000/svg';
const svg = (tag, attributes = {}, ...children) => {
	const node = document.createElementNS(SVG, tag);
	for (const [key, value] of Object.entries(attributes)) node.setAttribute(key, value);
	node.append(...children.flat(Infinity).filter(Boolean));
	return node;
};

const HEIGHT = 200;
const TOP = 14;
const BOTTOM = 24;

/** Saves `text` as a file of the browser's own. */
function download(name, text) {
	const url = URL.createObjectURL(new Blob([text], { type: 'text/csv;charset=utf-8' }));
	el('a', { href: url, download: name }).click();
	setTimeout(() => URL.revokeObjectURL(url), 1000);
}

/** The numbers behind a chart: closed until they are wanted. `names` as in table(); a cell is a text or a number. */
export function numbers(name, names, rows, format = number, first = null) {
	const shown = (cell) => (typeof cell === 'number' ? format(cell) : cell === null ? 'không có' : cell);
	const file = `${name.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replaceAll('đ', 'd').replace(/[^a-z0-9]+/g, '-')}.csv`;
	const box = el('details', { class: 'numbers' }, el('summary', {}, 'Bảng số'));
	// Built only when it is opened: a page has many charts.
	box.addEventListener('toggle', () => {
		if (box.childElementCount > 1) return;
		box.append(el('button', { type: 'button', onclick: () => download(file, csv(names.map((one) => one.replace('#', '')), first ? rows.map((row, i) => [first(i), ...row.slice(1)]) : rows)) }, 'Tải CSV'),
			el('div', { class: 'tall' }, table(names, rows.toReversed().map((row) => row.map(shown)), 'tight')));
	});
	return box;
}

/** What `values` say in a sentence, for who cannot see the chart. */
function inWords(name, series, xs, xText, format) {
	const parts = series.map((one) => {
		const known = one.values.map((value, i) => [value, i]).filter(([value]) => value !== null);
		if (!known.length) return `${one.name}: chưa có số liệu`;
		const top = known.reduce((best, now) => (now[0] > best[0] ? now : best));
		const last = known.at(-1);
		return `${one.name}: cao nhất ${format(top[0])} (${xText(xs[top[1]])}), gần nhất ${format(last[0])} (${xText(xs[last[1]])})`;
	});
	return `Biểu đồ ${name}. ${parts.join('. ')}. Phím mũi tên trái, phải để xem từng điểm.`;
}

/** A chart over time.
 * `xs`: where each value stands, rising; `xText`: one in words, `xShort`: under the axis, `xFile`: in the CSV file.
 * `series`: [{name, values, colour: 1 | 2 | 3}] of one unit; `kind`: 'line', or 'columns', stacked when there are several.
 * `odd`: [{at, text}] marks points of the first series. `open`: the last point is not over yet. `limit`: {value, name}.
 * `gap`: the distance between two xs from which nothing joins them. */
export function plot({ name, xs, xText, xShort = xText, xFile = xText, series, kind = 'line', format = number, odd = [], open = false, limit = null, gap = Infinity }) {
	const stacked = kind === 'columns';
	const count = xs.length;
	const known = series.flatMap((one) => one.values).filter((value) => value !== null);
	if (!known.length) return el('p', { class: 'soft none' }, 'Chưa có số liệu trong khoảng này.');
	const totals = xs.map((_, i) => series.reduce((all, one) => all + (one.values[i] || 0), 0));
	const steps = ticks(Math.max(...(stacked ? totals : known), limit ? limit.value : 0) || 1);
	const most = steps.at(-1);
	const tip = el('div', { class: 'tip', role: 'status', hidden: true });
	const area = el('div', { class: 'area', tabIndex: 0, role: 'img', 'aria-label': inWords(name, series, xs, xText, format) });
	let place = () => 0;
	let show = () => {};
	let at = -1;

	const draw = (width) => {
		const left = 10 + 7.5 * Math.max(...steps.map((step) => format(step).length));
		const right = width - 14;
		const bottom = HEIGHT - BOTTOM;
		const span = xs.at(-1) - xs[0];
		const slot = (right - left) / count;
		const x = (i) => (stacked ? left + slot * (i + 0.5) : span ? left + ((xs[i] - xs[0]) / span) * (right - left) : (left + right) / 2);
		const y = (value) => bottom - (value / most) * (bottom - TOP);
		place = x;
		const root = svg('svg', { width, height: HEIGHT, 'aria-hidden': 'true' });
		for (const step of steps) {
			root.append(svg('line', { class: step ? 'rule' : 'base', x1: left, x2: right, y1: y(step), y2: y(step) }),
				svg('text', { x: left - 6, y: y(step) + 4, 'text-anchor': 'end' }, format(step)));
		}
		const wide = 7 * Math.max(...[0, count - 1].map((i) => xShort(xs[i]).length)) + 14;
		const every = Math.max(1, Math.ceil(count / Math.max(1, Math.floor((right - left) / wide))));
		let word = '';
		for (let i = count - 1; i >= 0; i -= every) {
			if (xShort(xs[i]) === word) continue;
			word = xShort(xs[i]);
			const half = wide / 2 - 7;
			root.append(svg('text', { x: Math.min(Math.max(x(i), left + half - 10), width - half), y: HEIGHT - 6, 'text-anchor': 'middle' }, word));
		}
		const cross = svg('line', { class: 'cross', y1: TOP, y2: bottom });
		cross.style.display = 'none';
		if (stacked) {
			const thick = Math.max(1, Math.min(24, slot - 2));
			for (let i = 0; i < count; i++) {
				let from = 0;
				const tops = series.map((one) => one.values[i] || 0);
				tops.forEach((value, k) => {
					if (!value) return;
					const last = tops.slice(k + 1).every((other) => !other);
					const high = Math.max(1, y(from) - y(from + value) - (from ? 2 : 0));
					const round = last ? Math.min(4, thick / 2, high) : 0;
					const up = y(from + value);
					const x0 = x(i) - thick / 2;
					root.append(svg('path', { class: `column c${series[k].colour}${open && i === count - 1 ? ' open' : ''}`,
						d: `M${x0} ${up + high}V${up + round}q0 ${-round} ${round} ${-round}h${thick - 2 * round}q${round} 0 ${round} ${round}V${up + high}z` }));
					from += value;
				});
			}
		} else {
			for (const one of series) {
				const parts = [];
				one.values.forEach((value, i) => {
					if (value === null) return;
					const joined = i > 0 && one.values[i - 1] !== null && xs[i] - xs[i - 1] <= gap;
					if (joined) parts.at(-1).push(i);
					else parts.push([i]);
				});
				for (const part of parts) {
					const points = part.map((i) => `${x(i).toFixed(1)} ${y(one.values[i]).toFixed(1)}`);
					if (series.length === 1 && part.length > 1) root.append(svg('path', { class: `wash c${one.colour}`, d: `M${x(part[0])} ${bottom}L${points.join('L')}L${x(part.at(-1))} ${bottom}z` }));
					const unfinished = open && part.at(-1) === count - 1 && part.length > 1;
					if (part.length > 1) root.append(svg('path', { class: `line c${one.colour}`, d: `M${(unfinished ? points.slice(0, -1) : points).join('L')}` }));
					if (unfinished) root.append(svg('path', { class: `line open c${one.colour}`, d: `M${points.slice(-2).join('L')}` }));
					if (part.length === 1 || part.at(-1) === count - 1) root.append(svg('circle', { class: `dot c${one.colour}`, cx: x(part.at(-1)), cy: y(one.values[part.at(-1)]), r: 4 }));
				}
			}
		}
		if (limit) {
			root.append(svg('line', { class: 'limit', x1: left, x2: right, y1: y(limit.value), y2: y(limit.value) }),
				svg('text', { x: right, y: y(limit.value) - 5, 'text-anchor': 'end' }, `${limit.name} ${format(limit.value)}`));
		}
		for (const mark of odd) {
			const top = y(stacked ? totals[mark.at] : series[0].values[mark.at] || 0) - 9;
			root.append(svg('path', { class: 'odd', d: `M${x(mark.at)} ${top + 4}l-5 -8h10z` }));
		}
		const dots = stacked ? [] : series.map((one) => svg('circle', { class: `dot c${one.colour}`, r: 4 }));
		for (const dot of dots) dot.style.display = 'none';
		root.append(cross, ...dots);
		show = (i) => {
			cross.style.display = i < 0 ? 'none' : '';
			dots.forEach((dot, k) => {
				const value = i < 0 ? null : series[k].values[i];
				dot.style.display = value === null ? 'none' : '';
				if (value === null) return;
				dot.setAttribute('cx', x(i));
				dot.setAttribute('cy', y(value));
			});
			if (i < 0) return;
			cross.setAttribute('x1', x(i));
			cross.setAttribute('x2', x(i));
		};
		area.replaceChildren(root);
		if (at >= 0) point(at);
	};

	const point = (i) => {
		at = i;
		show(i);
		tip.hidden = i < 0;
		if (i < 0) return;
		const mark = odd.find((one) => one.at === i);
		tip.replaceChildren(el('div', { class: 'when' }, xText(xs[i]), open && i === count - 1 ? ' (chưa hết ngày)' : ''),
			...series.map((one) => el('div', {}, series.length > 1 ? el('i', { class: `key c${one.colour}` }) : null,
				el('b', {}, one.values[i] === null ? 'không có' : format(one.values[i])), ` ${one.name}`)),
			mark ? el('div', {}, mark.text) : '');
		const width = area.clientWidth;
		const x = place(i);
		tip.style.left = `${Math.max(0, Math.min(x > width / 2 ? x - tip.offsetWidth - 10 : x + 10, width - tip.offsetWidth))}px`;
	};
	const nearest = (event) => {
		const x = event.clientX - area.getBoundingClientRect().left;
		let best = 0;
		for (let i = 1; i < count; i++) if (Math.abs(place(i) - x) < Math.abs(place(best) - x)) best = i;
		point(best);
	};
	area.addEventListener('pointermove', nearest);
	area.addEventListener('pointerdown', nearest);
	// A finger that lifts leaves the chart before its tap gives focus: the click after both shows the value again.
	area.addEventListener('click', nearest);
	area.addEventListener('pointerleave', () => { if (document.activeElement !== area) point(-1); });
	area.addEventListener('blur', () => point(-1));
	area.addEventListener('keydown', (event) => {
		const to = { ArrowLeft: Math.max(0, (at < 0 ? count : at) - 1), ArrowRight: Math.min(count - 1, at + 1), Home: 0, End: count - 1, Escape: -1 }[event.key];
		if (to === undefined) return;
		event.preventDefault();
		point(to);
	});
	new ResizeObserver(([entry]) => { if (entry.contentRect.width > 0) draw(Math.floor(entry.contentRect.width)); }).observe(area);

	return el('div', { class: 'chart' },
		series.length > 1 ? el('ul', { class: 'legend' }, series.map((one) => el('li', {}, el('i', { class: `${stacked ? 'box' : 'key'} c${one.colour}` }), one.name))) : null,
		el('div', { class: 'frame' }, area, tip),
		numbers(name, ['Thời điểm', ...series.map((one) => `#${one.name}`)], xs.map((x, i) => [xText(x), ...series.map((one) => one.values[i])]), format, (i) => xFile(xs[i])));
}

/** A small line without axes, beside a number that says what matters. */
export function spark(values) {
	const known = values.filter((value) => value !== null);
	if (known.length < 2) return null;
	const most = Math.max(...known, 1);
	const points = values.map((value, i) => (value === null ? null : `${((i / (values.length - 1)) * 116 + 2).toFixed(1)} ${(26 - (value / most) * 22).toFixed(1)}`)).filter(Boolean);
	return svg('svg', { class: 'spark', viewBox: '0 0 120 28', preserveAspectRatio: 'xMinYMid', 'aria-hidden': 'true' }, svg('path', { class: 'line c1', d: `M${points.join('L')}` }));
}

/** One bar a row: [{name, count, note, href}]; `format` words the number. */
export function bars(rows, format = number) {
	const most = Math.max(...rows.map((row) => row.count), 1e-9);
	return el('ul', { class: rows.some((row) => row.note) ? 'bars noted' : 'bars' }, rows.map((row) => {
		const bar = el('span', { class: 'bar' });
		bar.style.width = `${(row.count / most) * 100}%`;
		return el('li', {}, row.href ? el('a', { href: row.href }, row.name) : el('span', {}, row.name),
			el('span', { class: 'line' }, el('span', { class: 'track' }, bar), el('span', { class: 'value' }, el('b', {}, format(row.count)), row.note ? el('span', { class: 'soft' }, ` ${row.note}`) : null)));
	}));
}
