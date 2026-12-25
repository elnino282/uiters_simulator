// The pages of numbers (PD-128): growth, retention, the new players' journey, the games, people together, the server's
// health. The server answers counts for days (game/scripts/net/server_analytics.gd); the rates are made here, by the
// functions of lib.js, and docs/ANALYTICS.md defines them. Three rules: a part the server could not answer says so and
// is never a zero, fewer than FEW people have no rate and no median, and today is never in a mean or a comparison: it is not over.

import {
	FEW, KEPT_DAYS, MOST_DAYS, ago, byDay, change, cohorts, dateOfDay, dayOfDate, keptAfter, mean, oddDays, rangeOf, rate, sum,
} from './lib.js';
import { bars, numbers, plot, spark } from './charts.js';
import { dateTime, dayText, el, errorBox, game, heading, hourMinute, number, panel, soft, table, tag, time, warning } from './dom.js';

const DAY = 86400;
const ZONE = 7 * 3600;
const PRESETS = [[7, '7 ngày'], [28, '28 ngày'], [90, '90 ngày']];
const LIVE_EVERY = 20_000;
const SOURCES = {
	quest: 'Nhiệm vụ đầu tiên', explore: 'Nơi mới', secret: 'Bí mật UIT', minigame: 'Minigame', daily: 'Thử thách ngày', daily_all: 'Đủ thử thách trong ngày',
	class: 'Lớp học', champion: 'Thủ khoa tuần', checkin: 'Điểm danh', checkin_week: 'Đủ dấu điểm danh', return: 'Ngày trở lại',
};
const LEVELS = { easy: 'Dễ', normal: 'Vừa', hard: 'Khó' };

const today = () => Math.floor((Date.now() / 1000 + ZONE) / DAY);
const short = (day) => `${dateOfDay(day).slice(8)}/${dateOfDay(day).slice(5, 7)}`;
const clock = (seconds) => hourMinute.format(new Date(seconds * 1000));
const one = (value) => value.toLocaleString('vi-VN', { maximumFractionDigits: 1 });
const percent = (share) => `${one(share * 100)}%`;
const minutes = (value) => `${one(value)} phút`;
/** A share of `people`, or of the rounds or matches `whole` of so many people; null when they are too few for one. */
const shareOf = (part, whole, people = whole) => (people >= FEW && whole ? part / whole : null);
/** The same in words: the two counts when it is null. */
const share = (part, whole, people = whole) => (shareOf(part, whole, people) === null ? `${number(part)}/${number(whole)}` : percent(part / whole));
const failed = () => errorBox('Cơ sở dữ liệu đang bận nên chưa có phần này. Bấm Làm mới.');
const known = (rows, draw) => (rows === null || rows === undefined ? failed() : draw(rows));
const note = (...text) => el('p', { class: 'soft small' }, text);

/** What changed since the time before, in words and with a sign that is no colour alone. `good`: 1 when more is better,
 * -1 when less is, 0 when neither. `least`: the smallest `before` that gives a percentage. */
function delta(now, before, words, format = number, good = 1, least = FEW) {
	const by = change(now, before, least);
	if (!by) return null;
	// A few percent up or down is an ordinary week: only more gets a colour.
	const way = by.share !== null && Math.abs(by.share) < 0.05 ? 0 : by.way * good;
	const sign = by.way > 0 ? '▲' : by.way < 0 ? '▼' : '=';
	return el('span', { class: 'delta' }, el('span', { class: way > 0 ? 'up' : way < 0 ? 'down' : '' },
		el('span', { 'aria-hidden': 'true' }, `${sign} `), el('span', { class: 'unseen' }, by.way > 0 ? 'tăng ' : by.way < 0 ? 'giảm ' : 'không đổi '),
		!by.way ? '' : by.share === null ? format(Math.abs(by.by)) : percent(Math.abs(by.share))), ` ${words}: ${format(before)}`);
}

/** One number that matters: {name, value, note, delta, line: values of a small chart, href}. */
const card = ({ name, value, note: text, delta: moved, line, href }) => el(href ? 'a' : 'div', { class: 'kpi', href },
	el('span', { class: 'name' }, name), el('b', {}, value), line ? spark(line) : null, moved, text ? el('span', { class: 'soft small' }, text) : null);
const cards = (...items) => el('div', { class: 'kpis' }, items);

/** How the numbers of a page are made, for who wants to know. */
const how = (rows) => el('details', { class: 'panel' }, el('summary', {}, 'Cách tính'), el('dl', { class: 'how' }, rows.map(([name, text]) => [el('dt', {}, name), el('dd', {}, text)])));

const dayPlot = (name, first, series, more = {}) => plot({ name, xs: series[0].values.map((_, i) => first + i), xText: dayText, xShort: short, xFile: dateOfDay, series, ...more });

/** The days unlike the ones before them, for a chart's marks and as a list. */
const oddMarks = (odd) => odd.map((mark) => ({ at: mark.at, text: `Khác thường: mọi khi ${number(mark.low)} đến ${number(mark.high)}` }));

function sinceNote({ since, today: now }, first) {
	if (!since || first >= since) return null;
	if (since === now - KEPT_DAYS + 1) return warning(`Ai online ngày nào chỉ được giữ ${KEPT_DAYS} ngày, nên số người của các ngày trước ${dayText(since)} không còn và số 30 ngày của những ngày ngay sau đó thấp hơn thực tế.`);
	return warning(`Máy chủ tự ghi ai online trọn ngày từ ${dayText(since)}. Các ngày trước đó chỉ biết người đã tạo tài khoản, chơi, đấu hoặc nhận ĐRL, nên số người thấp hơn thực tế và không có thời gian chơi.`);
}

/** The anonymous visits are kept for fewer days than a range may ask for. */
const measuredNote = (measured, first) => (measured && first < measured.from ? note(`Số đo ẩn danh chỉ còn từ ${dayText(measured.from)}.`) : null);

/** The pages, by their address. `api`, `button`, `go` and `open` are the page's own (admin.js); `alive` tells whether
 * a node is still on screen. */
export function numberPages({ api, button, go, open, badge }) {
	/** The days chosen last: the other pages open with them. */
	let chosen = '';

	/** {range, head} of a page whose address ends in `rest`, "<days>" or "<days>/<more>". `online`: the page is about who was
	 * online, which is not known for ever. */
	function period(page, title, rest, { usual = '28', back = null, online = false } = {}) {
		const [text, ...more] = rest.split('/');
		const wanted = text || chosen || usual;
		const least = online ? today() - KEPT_DAYS + 1 : 1;
		const old = `Ai online ngày nào chỉ được giữ ${KEPT_DAYS} ngày. Hãy chọn từ ${dayText(least)}.`;
		const asked = rangeOf(wanted, today());
		const range = asked && asked.first >= least ? asked : null;
		if (range && text) chosen = text;
		const tail = more.length ? `/${more.join('/')}` : '';
		const address = (value) => `#${page}/${value}${tail}`;
		const from = el('input', { type: 'date', value: dateOfDay(range ? range.first : today() - 28), min: online ? dateOfDay(least) : null, max: dateOfDay(today()), 'aria-label': 'Từ ngày' });
		const to = el('input', { type: 'date', value: dateOfDay(range ? range.last : today() - 1), max: dateOfDay(today()), 'aria-label': 'Đến ngày' });
		const wrong = el('p', { class: 'bad', role: 'alert' });
		const custom = el('details', { class: 'custom' }, el('summary', {}, range && !PRESETS.some(([days]) => String(days) === wanted) ? `${short(range.first)} đến ${short(range.last)}` : 'Chọn ngày'),
			el('div', { class: 'box' }, el('div', { class: 'row' }, from, 'đến', to, button('Xem', () => {
				const value = `${from.value}_${to.value}`;
				if (dayOfDate(from.value) < least) wrong.textContent = old;
				else if (rangeOf(value, today())) go(address(value));
				else wrong.textContent = dayOfDate(to.value) - dayOfDate(from.value) >= MOST_DAYS ? `Mỗi lần xem tối đa ${MOST_DAYS} ngày.` : 'Ngày đầu phải trước ngày cuối, và không sau hôm nay.';
			}, 'main')), wrong));
		if (range && !PRESETS.some(([days]) => String(days) === wanted)) custom.classList.add('on');
		custom.addEventListener('keydown', (event) => {
			if (event.key === 'Escape') {
				custom.open = false;
				custom.querySelector('summary').focus();
			}
		});
		const head = [back, heading(title, el('div', { class: 'period', role: 'group', 'aria-label': 'Khoảng ngày' },
			PRESETS.map(([days, name]) => el('a', { href: address(days), 'aria-current': wanted === String(days) ? 'true' : null, 'data-focus': `days-${days}` }, name)), custom),
			button('Làm mới', open, '', { 'data-focus': 'refresh' }))];
		if (!range) return { head: [head, errorBox(asked ? old : 'Khoảng ngày trong địa chỉ không hợp lệ.'), el('p', {}, el('a', { href: address(usual) }, 'Xem khoảng mặc định'))], range: null };
		return { head, range, address, body: { first: range.first, last: range.last } };
	}

	/** The line under a page's name: which days, and how fresh. */
	const about = (data, range) => note(`${dayText(range.first)} đến ${dayText(range.last)}, giờ Việt Nam. Số liệu lúc ${clock(data.now)}, tính lại sau mỗi 2 phút.`,
		range.last === data.today ? ' Hôm nay chưa hết nên không tính vào số trung bình và so sánh.' : '');

	// --- growth ---

	async function growth(rest) {
		const { head, range, body } = period('growth', 'Tăng trưởng', rest, { online: true });
		if (!range) return head;
		const data = await api('growth', body);
		const { days } = range;
		const open_ = range.last === data.today;
		// Places in the arrays, which begin `lead` before the first day: the days that are over, and as many before them.
		const lead = range.first - data.from;
		const whole = days - (open_ ? 1 : 0);
		const now = (values) => values.slice(lead, lead + whole);
		const before = (values) => values.slice(lead - whole, lead);
		const active = byDay(data.days, data.from, range.last, 'active');
		const played = byDay(data.days, data.from, range.last, 'minutes');
		const visits = byDay(data.days, data.from, range.last, 'visits');
		const born = byDay(data.born, data.from, range.last);
		const everyone = data.born ? (data.born.find((row) => row.day === null) || {}).count : null;
		const recorded = (i) => data.from + i >= data.since;
		const fair = range.first - whole >= data.since;
		const end = lead + whole - 1;
		const words = `${whole} ngày trước đó`;
		const inTime = (values, i0) => sum(values.filter((_, i) => recorded(i + i0)));
		const time_ = active && whole ? { minutes: inTime(now(played), lead), people: inTime(now(active), lead), visits: inTime(now(visits), lead) } : null;
		const past = active && whole && fair ? { minutes: sum(before(played)), people: sum(before(active)), visits: sum(before(visits)) } : null;
		const each = (of, part, by) => (of && of[by] ? of[part] / of[by] : null);
		// An average in minutes says nothing about how many people are behind it: only the difference, no percentage.
		const compared = (value, old) => (value === null || old === null ? null : delta(value, old, words, minutes, 1, Infinity));
		const dau = active && whole ? mean(now(active)) : null;
		const mau = data.month && whole ? data.month[end] : null;
		const unlike = (values) => oddDays(open_ ? values.slice(0, -1) : values, lead).map((mark) => ({ ...mark, at: mark.at - lead }));
		// Days the server did not record itself hold fewer people: they are not what is usual.
		const odd = active ? unlike(active.map((value, i) => (recorded(i) ? value : null))) : [];
		const oddBorn = born ? unlike(born) : [];
		const window_ = (values, back) => (values && !whole ? { value: 'chưa có' } : values ? { value: number(values[end]), delta: range.first - 1 - back >= data.since ? delta(values[end], values[end - whole], words) : null } : { value: '?' });
		const shown = (values) => values.slice(lead);
		const groups = [[1, 1, '1 ngày'], [2, 2, '2 ngày'], [3, 3, '3 ngày'], [4, 6, '4 đến 6 ngày'], [7, 13, '7 đến 13 ngày'], [14, 90, '14 ngày trở lên']].filter(([least]) => least <= days);
		const lengths = [[5, 'dưới 5 phút'], [15, '5 đến 15 phút'], [30, '15 đến 30 phút'], [60, '30 đến 60 phút'], [180, '1 đến 3 giờ'], [600, '3 đến 10 giờ'], [0, 'từ 10 giờ']];
		return [head, about(data, range), sinceNote(data, range.first - 29),
			cards(
				card({ name: 'Người chơi mỗi ngày (DAU)', value: dau === null ? (active ? 'chưa có' : '?') : one(dau), delta: dau !== null && fair ? delta(dau, mean(before(active)), words, one) : null, line: active ? shown(active) : null }),
				card({ name: 'Người chơi trong 7 ngày (WAU)', ...window_(data.week, 6), line: data.week ? shown(data.week) : null }),
				card({ name: 'Người chơi trong 30 ngày (MAU)', ...window_(data.month, 29), line: data.month ? shown(data.month) : null }),
				card({ name: 'Độ gắn bó (DAU/MAU)', value: dau === null || mau === null ? (active && data.month ? 'chưa có' : '?') : rate(dau, mau) === null ? 'chưa đủ người' : percent(dau / mau), note: 'phần người của tháng có mặt trong một ngày' }),
				card({ name: 'Tài khoản mới', value: born ? number(sum(shown(born))) : '?', delta: born && whole ? delta(sum(now(born)), sum(before(born)), words) : null, line: born ? shown(born) : null, note: everyone === null ? null : `${number(everyone)} tài khoản tất cả` }),
				card({ name: 'Thời gian chơi mỗi người mỗi ngày', value: each(time_, 'minutes', 'people') === null ? 'chưa có' : minutes(each(time_, 'minutes', 'people')), delta: compared(each(time_, 'minutes', 'people'), each(past, 'minutes', 'people')) }),
				card({ name: 'Độ dài một lần vào', value: each(time_, 'minutes', 'visits') === null ? 'chưa có' : minutes(each(time_, 'minutes', 'visits')), delta: compared(each(time_, 'minutes', 'visits'), each(past, 'minutes', 'visits')) })),
			panel('Người chơi', known(active && data.week && data.month ? active : null, () => dayPlot('Người chơi', range.first, [
				{ name: 'mỗi ngày', values: shown(active), colour: 1 }, { name: 'trong 7 ngày', values: shown(data.week), colour: 2 }, { name: 'trong 30 ngày', values: shown(data.month), colour: 3 }],
			{ odd: oddMarks(odd), open: open_ }))),
			odd.length || oddBorn.length ? panel('Ngày khác thường', el('ul', {},
				odd.map((mark) => el('li', {}, `${dayText(range.first + mark.at)}: ${number(mark.value)} người chơi, mọi khi ${number(mark.low)} đến ${number(mark.high)}`)),
				oddBorn.map((mark) => el('li', {}, `${dayText(range.first + mark.at)}: ${number(mark.value)} tài khoản mới, mọi khi ${number(mark.low)} đến ${number(mark.high)}`)))) : null,
			el('div', { class: 'columns' },
				panel('Người mới và người quay lại', known(active && born ? active : null, () => dayPlot('Người mới và người quay lại', range.first, [
					{ name: 'quay lại', values: shown(active).map((value, i) => Math.max(0, value - shown(born)[i])), colour: 1 }, { name: 'mới', values: shown(born), colour: 2 }],
				{ kind: 'columns', open: open_ }))),
				panel('Phút chơi mỗi người mỗi ngày', known(active, () => dayPlot('Phút chơi mỗi người mỗi ngày', range.first,
					[{ name: 'phút', values: shown(active).map((value, i) => (value && recorded(i + lead) ? shown(played)[i] / value : null)), colour: 1 }], { format: one, open: open_ }))),
				panel('Mỗi người vào bao nhiêu ngày', known(data.days_each, (rows) => (rows.length ? bars(groups.map(([least, most, name]) => ({ name, count: sum(rows.filter((row) => row.days >= least && row.days <= most).map((row) => row.people)) }))) : soft('Chưa có ai.')))),
				panel('Tổng thời gian chơi của mỗi người', known(data.playtime, (rows) => (rows.length ? bars(lengths.map(([upto, name]) => ({ name, count: sum(rows.filter((row) => row.upto === upto).map((row) => row.people)) }))) : soft('Chưa ghi thời gian chơi trong khoảng này.'))))),
			how([['Người chơi mỗi ngày (DAU)', 'Số tài khoản khác nhau đã đăng nhập trong ngày, từ 0 giờ đến 24 giờ Việt Nam. Thẻ trên cùng là trung bình các ngày đã hết.'],
				['WAU, MAU', 'Số tài khoản khác nhau trong 7 hoặc 30 ngày, tính đến hết ngày đó. Một người vào nhiều ngày chỉ tính một lần.'],
				['Độ gắn bó', 'DAU trung bình chia cho MAU của ngày cuối đã hết.'],
				['Người mới, người quay lại', 'Mới là tài khoản tạo đúng ngày đó; quay lại là những người còn lại của ngày.'],
				['Thời gian chơi, lần vào', 'Tính từ lúc đăng nhập đến lúc rời, làm tròn theo phút. Mất kết nối rồi vào lại trong 30 phút vẫn là một lần vào; khoảng mất kết nối không tính. Lần vào qua nửa đêm được chia cho hai ngày.'],
				['Ngày khác thường', 'So với trung vị của 28 ngày trước đó. Đánh dấu khi lệch hơn ba lần độ dao động thường ngày và ít nhất 5 người. Số người chơi chỉ được so khi đã có 14 ngày máy chủ tự ghi.'],
				['Tài khoản đã xóa', 'Bị bỏ khỏi mọi số liệu, kể cả các ngày đã qua.']])];
	}

	// --- retention ---

	async function retention(rest) {
		const { head, range, body } = period('retention', 'Giữ chân', rest, { usual: '90', online: true });
		if (!range) return head;
		const data = await api('retention', body);
		if (!data.born || !data.kept) return [head, failed()];
		const of = (after, first = range.first, last = range.last) => keptAfter(data.born, data.kept, first, last, after, data.today);
		const kept = (after, name) => {
			const { kept: back, of: all } = of(after);
			return card({ name, value: all ? share(back, all) : 'chưa có', note: all ? (all < FEW ? `dưới ${FEW} tài khoản nên không tính phần trăm` : `${number(back)} trong ${number(all)} tài khoản`) : `chưa tài khoản nào đủ ${after} ngày` });
		};
		const afters = [1, 2, 3, 4, 5, 6, 7, 14, 30];
		const groups = cohorts(data.born, data.kept, range.first, range.last, afters, data.today);
		const all = Array.from({ length: 30 }, (_, i) => of(i + 1));
		const heat = (cell) => {
			if (!cell.of) return el('td', { class: 'none' }, el('span', { class: 'unseen' }, 'chưa đến ngày'));
			const part = rate(cell.kept, cell.of);
			const step = part === null ? 0 : [0.05, 0.1, 0.2, 0.35].filter((least) => part >= least).length + 1;
			return el('td', { class: `h${step}`, title: `${number(cell.kept)} trong ${number(cell.of)} tài khoản` }, share(cell.kept, cell.of));
		};
		const groupName = (group) => (group.first === group.last ? dayText(group.first) : `${short(group.first)} đến ${short(group.last)}`);
		return [head, about(data, range), sinceNote(data, range.first),
			cards(kept(1, 'Quay lại sau 1 ngày (D1)'), kept(7, 'Quay lại sau 7 ngày (D7)'), kept(30, 'Quay lại sau 30 ngày (D30)')),
			panel('Còn bao nhiêu người sau mỗi ngày', all.some((cell) => cell.of >= FEW)
				? plot({ name: 'Tỷ lệ quay lại', xs: all.map((_, i) => i + 1), xText: (day) => `Sau ${day} ngày`, xShort: String, format: percent,
					series: [{ name: 'quay lại', values: all.map((cell) => rate(cell.kept, cell.of)), colour: 1 }] })
				: soft(`Cần ít nhất ${FEW} tài khoản mới trong khoảng này để vẽ đường giữ chân. Hãy chọn khoảng dài hơn.`)),
			panel(`Theo ${range.days <= 14 ? 'ngày' : 'tuần'} tạo tài khoản`, groups.length ? [
				el('div', { class: 'scroll', tabIndex: 0, role: 'group', 'aria-label': 'Bảng giữ chân theo nhóm' }, el('table', { class: 'heat' }, el('thead', {}, el('tr', {}, el('th', { scope: 'col' }, 'Tạo tài khoản'), el('th', { scope: 'col', class: 'number' }, 'Số người'), afters.map((after) => el('th', { scope: 'col' }, `D${after}`)))),
					el('tbody', {}, groups.map((group) => el('tr', {}, el('th', { scope: 'row' }, groupName(group)), el('td', { class: 'number' }, number(group.size)), group.cells.map(heat)))))),
				note(`Ô có dưới ${FEW} tài khoản ghi số người thay cho phần trăm và không tô màu. Ô trống là chưa đến ngày.`),
				numbers('Giữ chân theo nhóm', ['Tạo tài khoản', '#Số người', ...afters.flatMap((after) => [`#D${after} quay lại`, `#D${after} đủ ngày`])], groups.map((group) => [groupName(group), group.size, ...group.cells.flatMap((cell) => [cell.kept, cell.of])]))]
				: soft('Không có tài khoản mới trong khoảng này.')),
			how([['D1, D7, D30', 'Trong các tài khoản tạo ở những ngày đã chọn, phần có đăng nhập đúng 1, 7 hoặc 30 ngày sau ngày tạo. Không phải "trong vòng" từng ấy ngày.'],
				['Mẫu số', 'Chỉ gồm tài khoản mà ngày thứ n đã qua hết. Vì vậy D30 cần khoảng ngày dài hơn 30 ngày.'],
				['Nhóm tuần', 'Tuần bắt đầu từ thứ Hai; tuần đầu và tuần cuối có thể thiếu ngày.']])];
	}

	// --- the journey ---

	async function journey(rest) {
		const { head, range, body } = period('journey', 'Hành trình người mới', rest);
		if (!range) return head;
		const [data, quest] = await Promise.all([api('journey', body), api('quests')]);
		const did = data.accounts;
		const seen = data.measured;
		const steps = (whole, rows) => bars(rows.map(([name, count], i) => ({ name, count, note: [i && rate(count, whole) !== null ? percent(count / whole) : '',
			i && rows[i - 1][1] > count ? `-${number(rows[i - 1][1] - count)}` : ''].filter(Boolean).join(' · ') })));
		const some = (value, format) => (value.value === null || value.people < FEW ? `chưa đủ ${FEW} người` : `${format(value.value)}`);
		const stock = (at) => quest.not_started + quest.done + sum(at.map((step) => step.count));
		return [head, about(data, range), measuredNote(seen, range.first),
			el('div', { class: 'columns' },
				panel('Nhiệm vụ đầu của tài khoản mới', known(did, () => (did.created ? [note('Tài khoản tạo trong khoảng ngày này, đến nay đã qua bước nào.'),
					steps(did.created, [['Tạo tài khoản', did.created], ...data.steps.map((text, i) => [`Bước ${i + 1}: ${text}`, did[`step${i + 1}`]])])] : soft('Không có tài khoản mới trong khoảng này.')))),
				panel('Tài khoản mới đã làm gì', known(did, () => (did.created ? [note('Các việc này không theo thứ tự.'),
					bars([['Lưu ngoại hình', did.look, did.created], ['Chơi ít nhất một trò', did.played, did.created], ['Kết bạn', did.friend, did.created], ['Vào lại vào một ngày khác', did.back, did.until_today]]
						.map(([name, count, all]) => ({ name, count, note: rate(count, all) === null ? `trong ${number(all)}` : percent(count / all) })))] : soft('Không có tài khoản mới trong khoảng này.')))),
				panel('Từ lúc mở trang đến lúc chơi', seen ? (seen.visits ? [note('Số đo ẩn danh, mọi người chơi. Một người vào hai ngày được đếm hai lần.'),
					steps(seen.reached.opened, [['Mở trang hoặc ứng dụng', seen.reached.opened], ['Bấm đăng nhập', seen.reached.asked], ['Vào khuôn viên', seen.reached.campus], ['Bắt đầu một trò', seen.reached.first_play], ['Chơi xong một trò', seen.reached.finished]]),
					el('dl', {}, [['Thời gian tải game', some(seen.load, (value) => `${one(value / 1000)} giây`)], ['Đến trò đầu tiên', some(seen.first_play, (value) => `${one(value / 60)} phút`)], ['Một kết nối kéo dài', some(seen.len, (value) => `${one(value / 60)} phút`)]]
						.map(([name, value]) => el('div', {}, el('dt', {}, `${name} (trung vị)`), el('dd', {}, value))))] : soft('Chưa có số đo trong khoảng này.')) : soft('Máy chủ này không bật số đo ẩn danh.')),
				panel('Nhiệm vụ đầu trong một lần chơi mới', seen && seen.new ? [note(`${number(seen.new)} người bắt đầu nhiệm vụ từ đầu trong ngày.`),
					table(['Bước', '#Đến bước', '#Xong', '#Tỷ lệ', '#Mất bao lâu'], seen.steps.map((step, i) => [`${i + 1}. ${data.steps[i] || ''}`, number(step.started), number(step.done), share(step.done, step.started),
						step.seconds === null || step.done < FEW ? 'chưa đủ' : step.seconds < 90 ? `${one(step.seconds)} giây` : `${one(step.seconds / 60)} phút`]), 'stack')] : soft('Chưa có số đo của người mới trong khoảng này.'))),
			panel('Mọi tài khoản đang dừng ở đâu', note('Tính trên tất cả tài khoản, không theo khoảng ngày.'),
				known(quest.steps, (at) => bars([['Chưa bắt đầu', quest.not_started], ...at.map((step, i) => [`Bước ${i + 1}: ${step.text}`, step.count]), ['Đã xong', quest.done]].map(([name, count]) => ({ name, count, note: rate(count, stock(at)) === null ? '' : percent(count / stock(at)) }))))),
			how([['Đã qua bước', 'Theo tiến trình lưu trong tài khoản lúc này, không phải lúc hết khoảng ngày.'],
				['Vào lại', 'Chỉ tính trên tài khoản tạo trước hôm nay.'],
				['Số đo ẩn danh', 'Mỗi lần kết nối ghi một dòng không có tài khoản, tên hay giờ. Mã của một người đổi mỗi ngày, và chúng tôi không ghép số đo với tài khoản ở hai bảng trên. Tệp được giữ 90 ngày.'],
				['Mất bao lâu', 'Trung vị thời gian từ khi xong bước trước đến khi xong bước này.']])];
	}

	// --- games ---

	/** A table whose columns sort: `rows` are [{cells, values}], `by` the column it opens with, largest first. */
	function sortable(names, rows, by) {
		const body = el('tbody');
		const heads = names.map((name, i) => {
			const press = el('button', { type: 'button', class: 'sort', onclick: () => sort(i, heads[i].getAttribute('aria-sort') === 'descending') }, name.replace('#', ''));
			return el('th', { scope: 'col', class: name.startsWith('#') ? 'number' : '' }, press);
		});
		const sort = (column, rising) => {
			const value = (row) => row.values[column];
			const order = [...rows].sort((a, b) => {
				if (value(a) === null || value(b) === null) return (value(a) === null) - (value(b) === null);
				const way = typeof value(a) === 'string' ? value(a).localeCompare(value(b), 'vi') : value(a) - value(b);
				return rising ? way : -way;
			});
			heads.forEach((head, i) => (i === column ? head.setAttribute('aria-sort', rising ? 'ascending' : 'descending') : head.removeAttribute('aria-sort')));
			body.replaceChildren(...order.map((row) => el('tr', {}, row.cells.map((cell, i) => el('td', { class: names[i].startsWith('#') ? 'number' : '', 'data-name': names[i].replace('#', '') }, cell)))));
		};
		sort(by, false);
		return el('div', { class: 'scroll' }, el('table', { class: 'stack' }, el('thead', {}, el('tr', {}, heads)), body));
	}

	async function games(rest) {
		if (rest.split('/')[1]) return oneGame(rest);
		const { head, range, body, address } = period('games', 'Trò chơi', rest);
		if (!range) return head;
		const data = await api('games', body);
		const whole = range.days - (range.last === data.today ? 1 : 0);
		const until = range.first + whole - 1;
		const words = `${whole} ngày trước đó`;
		const inDays = (rows, id, first, last, key = 'count') => sum(rows.filter((row) => (!id || row.game === id) && row.day >= first && row.day <= last).map((row) => row[key]));
		const now = (rows, id, key) => inDays(rows, id, range.first, range.last, key);
		const fair = (rows, id) => [inDays(rows, id, range.first, until), inDays(rows, id, range.first - whole, range.first - 1)];
		const people = (rows, id) => (rows && rows.find((row) => row.game === id) || {}).people ?? (rows ? 0 : null);
		const line = (rows, id, who, last) => {
			const count = now(rows, id);
			const players = people(who, id);
			const [current, before] = fair(rows, id);
			return { values: [game(id), players, count, players ? count / players : null, before >= FEW ? (current - before) / before : null, last.value],
				cells: [el('a', { href: `${address(range.text)}/${id}` }, game(id)), players === null ? '?' : number(players), number(count), players ? one(count / players) : '',
					whole ? delta(current, before, 'trước') : '', last.cell] };
		};
		const ids = (rows) => [...new Set(rows.filter((row) => row.day >= range.first).map((row) => row.game))];
		const finished = (id) => {
			const row = data.measured && data.measured.games.find((one_) => one_.game === id);
			if (!row || !row.started) return { value: null, cell: el('span', { class: 'soft' }, 'không đo') };
			return { value: shareOf(row.finished, row.started, row.people), cell: share(row.finished, row.started, row.people) };
		};
		const quit = (id) => {
			const all = now(data.matches, id);
			const left = now(data.matches, id, 'quit');
			const players = people(data.match_people, id);
			return { value: shareOf(left, all, players), cell: share(left, all, players) };
		};
		const perDay = (rows) => byDay(Object.entries(rows.reduce((all, row) => ({ ...all, [row.day]: (all[row.day] || 0) + row.count }), {})).map(([day, count]) => ({ day: Number(day), count })), range.first, range.last);
		return [head, about(data, range), measuredNote(data.measured, range.first),
			cards(known(data.rounds, (rows) => card({ name: 'Lượt chơi một mình', value: number(now(rows)), delta: whole ? delta(...fair(rows), words) : null, line: perDay(rows) })),
				known(data.matches, (rows) => card({ name: 'Trận đấu online', value: number(now(rows)), delta: whole ? delta(...fair(rows), words) : null, line: perDay(rows) }))),
			panel('Mỗi ngày', known(data.rounds && data.matches ? data.rounds : null, () => dayPlot('Lượt chơi và trận đấu', range.first,
				[{ name: 'lượt chơi một mình', values: perDay(data.rounds), colour: 1 }, { name: 'trận đấu online', values: perDay(data.matches), colour: 2 }], { open: range.last === data.today }))),
			panel('Chơi một mình và lớp học', known(data.rounds, (rows) => (ids(rows).length ? sortable(['Trò chơi', '#Người', '#Lượt', '#Lượt mỗi người', '#Thay đổi', '#Chơi xong'], ids(rows).map((id) => line(rows, id, data.round_people, finished(id))), 1) : soft('Chưa có lượt nào.')))),
			panel('Đấu online', known(data.matches, (rows) => (ids(rows).length ? sortable(['Trò chơi', '#Người', '#Trận', '#Trận mỗi người', '#Thay đổi', '#Có người bỏ'], ids(rows).map((id) => line(rows, id, data.match_people, quit(id))), 1) : soft('Chưa có trận nào.')))),
			how([['Lượt chơi', 'Lượt đã chơi xong và được lưu điểm. Lượt bỏ giữa chừng không có ở đây.'],
				['Trận đấu', 'Trận có ít nhất hai người thật, tính một lần. Trận một người với máy không tính.'],
				['Chơi xong', 'Số lượt chơi xong chia cho số lượt đã bắt đầu, theo số đo ẩn danh. Lượt bị ngắt vì mất mạng tính là chưa xong. Ghế nóng không đo được vì chỉ được ghi khi lớp kết thúc.'],
				['Có người bỏ', 'Phần trận có người rời đi trước khi hết trận.'],
				['Xóa điểm', 'Khi xóa điểm của một người, lượt chơi cũ của họ cũng mất khỏi đây.']])];
	}

	async function oneGame(rest) {
		const id = rest.split('/')[1];
		const text = rest.split('/')[0];
		const { head, range, body } = period('games', game(id), rest, { back: el('p', {}, el('a', { href: `#games/${text}` }, '‹ Mọi trò chơi')) });
		if (!range) return head;
		const data = await api('game', { ...body, game: id });
		const whole = (data.people || []).find((row) => row.day === null) || { people: 0, again: 0 };
		const count = data.variants && sum(data.variants.map((row) => row.count));
		const npc = id.endsWith('_npc');
		const variant = (key) => {
			const [name, level] = key.split(':');
			const title = (data.titles || {})[name] || LEVELS[name] || (name === 'hotseat_v1' ? 'Ghế nóng' : name) || 'Chung';
			return level ? `${title} · ${LEVELS[level] || level}` : title;
		};
		return [head, about(data, range),
			cards(card({ name: 'Người đã chơi', value: data.people ? number(whole.people) : '?' }),
				card({ name: 'Chơi lại vào ngày khác', value: data.people ? (whole.people ? share(whole.again, whole.people) : '0') : '?', note: 'có mặt ở trò này từ hai ngày trở lên' }),
				count ? card({ name: 'Lượt đã lưu', value: number(count) }) : null),
			panel('Người chơi mỗi ngày', known(data.people, (rows) => dayPlot('Người chơi mỗi ngày', range.first, [{ name: 'người', values: byDay(rows, range.first, range.last, 'people'), colour: 1 }], { kind: 'columns', open: range.last === data.today }))),
			known(data.variants, (rows) => (rows.length ? panel(npc ? 'Theo độ khó' : id === 'piano' ? 'Theo bài' : 'Lượt chơi', sortable(['Loại', '#Lượt', '#Người', '#Điểm trung bình', ...(npc ? ['#Thắng'] : [])], rows.map((row) => ({
				values: [variant(row.variant), row.count, row.people, row.score, shareOf(row.won, row.count, row.people)],
				cells: [variant(row.variant), number(row.count), number(row.people), one(row.score), ...(npc ? [share(row.won, row.count, row.people)] : [])] })), 1),
			rows.length >= 40 ? note('Chỉ hiện 40 loại có nhiều lượt nhất.') : null) : null))];
	}

	// --- people together ---

	async function community(rest) {
		const { head, range, body } = period('community', 'Cộng đồng', rest, { online: true });
		if (!range) return head;
		const data = await api('community', body);
		const { current: now, before } = data;
		const words = `${range.days} ngày trước đó`;
		const equal = range.last < data.today;
		const part = (key) => ({ value: now.active ? share(now[key], now.active) : '0', note: `${number(now[key])} trong ${number(now.active)} người` });
		const moved = (key, good = 1) => (before && equal ? delta(now[key], before[key], words, number, good) : null);
		return [head, about(data, range), sinceNote(data, range.first),
			known(now, () => cards(card({ name: 'Người chơi có bạn trong game', ...part('with_friend') }),
				card({ name: 'Người chơi có đấu online', ...part('online_players') }),
				card({ name: 'Trận có hai người là bạn', value: now.matches ? share(now.friend_matches, now.matches, now.online_players) : '0', note: `${number(now.friend_matches)} trong ${number(now.matches)} trận` }),
				card({ name: 'Trận đấu online', value: number(now.matches), delta: moved('matches'), href: `#games/${range.text}` }),
				card({ name: 'Báo cáo', value: number(now.reports), delta: moved('reports', -1), href: '#reports' }),
				card({ name: 'Lượt chặn', value: number(now.blocks), delta: moved('blocks', -1) }))),
			el('div', { class: 'columns' },
				panel('Kết bạn mới', known(data.friends, (rows) => dayPlot('Kết bạn mới', range.first, [{ name: 'lần kết bạn', values: byDay(rows, range.first, range.last), colour: 1 }], { kind: 'columns', open: !equal }))),
				panel('Người nhận ĐRL, theo nguồn', known(data.earned, (rows) => (rows.length ? bars(rows.map((row) => ({ name: SOURCES[row.source] || row.source, count: row.people, note: `${number(row.count)} lần` }))) : soft('Chưa có ai.'))))),
			how([['Có bạn trong game', 'Trong những người online ở khoảng này, phần đang có ít nhất một bạn. Tình bạn tính theo lúc này.'],
				['Kết bạn mới', 'Tính vào ngày gửi lời mời, chỉ khi lời mời đã được nhận. Hủy kết bạn thì mất khỏi đây.'],
				['Trận có hai người là bạn', 'Trong trận có ít nhất hai người đang là bạn của nhau.'],
				['Lượt chặn', 'Chỉ các lượt chặn còn hiệu lực. Nội dung chat không được lưu nên không có số liệu chat.']])];
	}

	// --- the server's health ---

	const alertList = (alerts, now) => el('ul', { class: 'alerts' }, alerts.map((alert) => el('li', {}, el('strong', {}, alert.name), ` · từ ${ago(alert.since, now)} trước`, el('br'), alert.text)));

	/** Numbers that follow the server: asks every LIVE_EVERY while the page is seen. `data`: the first answer. */
	function live(data) {
		const box = el('div', { class: 'live' });
		const draw = (now, lost) => {
			badge(now.alerts.length);
			const held = box.contains(document.activeElement);
			box.replaceChildren(
				cards(card({ name: 'Đang online', value: number(now.online), line: now.recent.map((sample) => sample.online), note: now.recent.length ? `cao nhất ${number(Math.max(now.online, ...now.recent.map((sample) => sample.online)))} trong ${now.recent.length} phút qua` : null }),
					card({ name: 'Trận đang đấu', value: number(now.matches) }), card({ name: 'Lớp đang chơi', value: number(now.lessons) }),
					card({ name: 'Cảnh báo', value: number(now.alerts.length), note: now.alerts.length ? now.alerts.map((alert) => alert.name).join(', ') : 'máy chủ bình thường', href: '#health' })),
				el('p', { class: lost ? 'bad small' : 'soft small' }, lost ? `Mất liên lạc với máy chủ. Số liệu lúc ${clock(now.now)}.` : `Tự cập nhật mỗi ${LIVE_EVERY / 1000} giây. Lúc ${clock(now.now)}.`));
			if (held) box.querySelector('a').focus({ preventScroll: true });
		};
		let last = data;
		draw(last, false);
		const timer = setInterval(async () => {
			if (!box.isConnected) {
				clearInterval(timer);
				return;
			}
			// The page waits behind the login: it goes on after it.
			if (document.hidden || box.closest('[hidden]')) return;
			try {
				last = await api('live');
				if (box.isConnected) draw(last, false);
			} catch (error) {
				if (!error.login) draw(last, true);
			}
		}, LIVE_EVERY);
		return box;
	}

	const HEALTH_RANGES = [[1, 'Hôm nay'], [7, '7 ngày'], [30, '30 ngày']];

	async function health(rest) {
		const days = HEALTH_RANGES.some(([value]) => String(value) === rest) ? Number(rest) : 1;
		const data = await api('health', { days });
		const rows = data.recorded ? data.lines : data.samples;
		const latest = data.samples.at(-1) || rows.at(-1) || {};
		const gap = days === 1 ? 900 : days === 7 ? 2 * 3600 : 8 * 3600;
		const when = (at) => dateTime.format(new Date(at * 1000));
		const chart = (name, key, text, more = {}) => panel(name, rows.length ? plot({ name, xs: rows.map((row) => row.at), xText: when, xShort: days === 1 ? clock : (at) => short(Math.floor((at + ZONE) / DAY)), gap,
			series: [{ name: text, values: rows.map((row) => row[key] ?? null), colour: 1 }], ...more }) : soft('Chưa có số liệu.'), more.about ? note(more.about) : null);
		const total = (key) => sum(rows.map((row) => row[key] || 0));
		const span = HEALTH_RANGES.find(([value]) => value === days)[1].toLowerCase();
		const up = data.now - data.started_at;
		return [heading('Sức khỏe máy chủ', el('div', { class: 'period', role: 'group', 'aria-label': 'Khoảng ngày' }, HEALTH_RANGES.map(([value, name]) => el('a', { href: `#health/${value}`, 'aria-current': value === days ? 'true' : null, 'data-focus': `days-${value}` }, name))),
			button('Làm mới', open, '', { 'data-focus': 'refresh' })),
		data.recorded ? null : warning('Máy chủ không ghi được tệp sức khỏe, nên chỉ có số liệu 3 giờ gần nhất trong bộ nhớ.'),
		data.alerts.length ? el('section', { class: 'panel todo' }, el('h2', {}, 'Đang có cảnh báo'), alertList(data.alerts, data.now)) : null,
		live(data),
		cards(card({ name: 'Chạy liên tục', value: ago(data.started_at, data.now), note: `từ ${time(data.started_at)}` }),
			card({ name: 'Rớt mạng rồi vào lại', value: total('logins') ? share(total('back'), total('logins')) : '0', note: `${number(total('back'))} lần trong ${number(total('logins'))} lượt đăng nhập, ${span}` }),
			card({ name: 'Kết nối bị từ chối đăng nhập', value: number(total('refused')), note: span }),
			card({ name: 'Độ trễ mạng (ping)', value: latest.ping === undefined ? 'chưa đủ người' : `${number(latest.ping)} ms`, note: 'trung vị người đang online' }),
			card({ name: 'FPS của người chơi', value: latest.fps === undefined ? 'chưa đủ người' : number(latest.fps), note: 'trung vị người đang online' }),
			card({ name: 'Bộ nhớ', value: latest.mem ? `${number(latest.mem)} MB` : 'không đo được', note: 'cảnh báo từ 600 MB, tối đa 768 MB' }),
			card({ name: 'Ổ đĩa còn trống', value: latest.disk ? `${one(latest.disk / 1024)} GB` : 'không đo được' })),
		el('div', { class: 'columns' },
			chart('Người online', 'online', 'người, cao nhất'),
			chart('Khung hình trễ của máy chủ', 'late', 'khung trễ', { about: 'Số lần máy chủ mất hơn 50 ms cho một nhịp; bình thường là 16,7 ms. Người chơi thấy giật khi con số này cao.' }),
			chart('Nhịp chậm nhất', 'gap', 'ms', { format: (value) => `${number(value)} ms` }),
			chart('Thời gian xử lý một nhịp', 'work', 'ms, cao nhất', { format: (value) => `${one(value)} ms`, limit: { value: 16.7, name: 'giới hạn' } }),
			chart('Rớt mạng rồi vào lại', 'back', 'lần'),
			chart('Độ trễ mạng', 'ping', 'ms, trung vị', { format: (value) => `${number(value)} ms`, about: 'Chỉ có khi ít nhất 5 người đang online gửi số đo. Mỗi người gửi trung vị từ lúc họ mở trang, nên số này đổi chậm hơn thực tế.' }),
			chart('FPS của người chơi', 'fps', 'FPS, trung vị', { about: 'Chỉ có khi ít nhất 5 người đang online gửi số đo. Mỗi người gửi trung vị từ lúc họ mở trang, nên số này đổi chậm hơn thực tế.' }),
			chart('Bộ nhớ', 'mem', 'MB', { format: (value) => `${number(value)} MB` })),
		panel('Lỗi của máy chủ', data.errors.length ? table(['Lỗi', 'Nơi', '#Số lần', 'Gần nhất', 'Lần đầu'], data.errors.map((row) => [[tag(row.warning ? 'Cảnh báo' : 'Lỗi', row.warning ? '' : 'bad'), ' ', row.text], row.place, number(row.count), when(row.last), when(row.first)]), 'stack') : soft('Chưa ghi nhận lỗi nào.'),
			note('Lỗi giống nhau được gộp lại; số, tên trong ngoặc và mã được thay bằng dấu …. Bản phát hành của Godot không báo lỗi lúc chạy của GDScript, ví dụ gọi vào một giá trị rỗng, nên danh sách trống chưa chắc là không có lỗi.')),
		panel('Cảnh báo và khởi động lại', data.history.length ? table(['Lúc', 'Việc'], data.history.toReversed().map((row) => [when(row.at), row.start ? `Máy chủ khởi động${row.planned ? '' : ' ngoài kế hoạch'}`
			: `${row.on ? 'Bắt đầu' : 'Hết'}: ${(data.names[row.alert] || [row.alert])[0]}`]), 'tight') : soft('Không có gì trong khoảng này.')),
		how([['Người online', 'Số tài khoản đang đăng nhập, xem mỗi phút. Mỗi điểm là mức cao nhất của 5 phút, một giờ hoặc bốn giờ, tùy khoảng ngày.'],
			['Rớt mạng rồi vào lại', 'Tài khoản đăng nhập lại trong 2 phút rưỡi sau khi kết nối đứt, mỗi tài khoản tối đa một lần trong 10 phút. Chuyển sang máy hoặc tab khác cũng bị tính, vì máy chủ không phân biệt được. Đăng xuất, tải lại trang hay ẩn tab không tính, vì khi đó trình duyệt tự đóng kết nối.'],
			['Khởi động ngoài kế hoạch', 'Máy chủ khởi động mà không phải do cập nhật, quay lại bản cũ hay phục hồi dữ liệu. Thường là máy chủ sập hoặc VPS khởi động lại.'],
			['Cảnh báo', 'Mỗi phút xem một lần. Cảnh báo tắt sau 10 phút bình thường, và được gửi vào kênh #admin-log của Discord, tối đa một lần mỗi giờ cho mỗi loại.'],
			['Giữ bao lâu', 'Tệp sức khỏe được giữ 30 ngày.']])];
	}

	/** The numbers of the overview: the last seven whole days beside the seven before, each a way into its page. */
	function summary(numbers_, kept, played) {
		const lost = (name, href) => card({ name, value: '?', note: 'chưa tải được, bấm Làm mới', href });
		const out = [];
		const g = numbers_.failed ? null : numbers_;
		const words = '7 ngày trước đó';
		const end = g && g.today - 1;
		const last = (values, back = 0, count = 7) => values.slice(values.length - 1 - back - count, values.length - 1 - back);
		const fair = g && end - 13 >= g.since;
		if (g && g.days) {
			const active = byDay(g.days, g.from, g.last, 'active');
			out.push(card({ name: 'Hôm nay đến giờ', value: number(active.at(-1)), note: `cả ngày hôm qua: ${number(active.at(-2))} người`, href: '#growth' }),
				card({ name: 'Người chơi mỗi ngày (DAU)', value: one(mean(last(active))), delta: fair ? delta(mean(last(active)), mean(last(active, 7)), words, one) : null, line: last(active, 0, 28), href: '#growth' }));
		} else out.push(lost('Người chơi mỗi ngày (DAU)', '#growth'));
		if (g && g.week) out.push(card({ name: 'Người chơi trong 7 ngày (WAU)', value: number(g.week.at(-2)), delta: fair ? delta(g.week.at(-2), g.week.at(-9), words) : null, line: last(g.week, 0, 28), href: '#growth' }));
		else out.push(lost('Người chơi trong 7 ngày (WAU)', '#growth'));
		if (g && g.born) {
			const born = byDay(g.born, g.from, g.last);
			out.push(card({ name: 'Tài khoản mới, 7 ngày', value: number(sum(last(born))), delta: delta(sum(last(born)), sum(last(born, 7)), words), line: last(born, 0, 28), href: '#growth' }));
		} else out.push(lost('Tài khoản mới, 7 ngày', '#growth'));
		if (!kept.failed && kept.born && kept.kept) {
			const { kept: back, of } = keptAfter(kept.born, kept.kept, kept.first, kept.last, 1, kept.today);
			out.push(card({ name: 'Quay lại sau 1 ngày (D1)', value: of ? share(back, of) : 'chưa có', note: `tài khoản tạo trong 28 ngày: ${number(of)}`, href: '#retention/28' }));
		} else out.push(lost('Quay lại sau 1 ngày (D1)', '#retention/28'));
		if (!played.failed && played.rounds && played.matches) {
			const count = (rows, first, until) => sum(rows.filter((row) => row.day >= first && row.day <= until).map((row) => row.count));
			const both = (first, until) => count(played.rounds, first, until) + count(played.matches, first, until);
			out.push(card({ name: 'Lượt chơi và trận đấu, 7 ngày', value: number(both(played.first, played.last)), delta: delta(both(played.first, played.last), both(played.from, played.first - 1), words), href: '#games/7' }));
		} else out.push(lost('Lượt chơi và trận đấu, 7 ngày', '#games/7'));
		return cards(out);
	}

	/** What the overview asks for; a part that fails does not take the page with it. */
	async function summaryData() {
		const day = today();
		const part = async (work) => {
			try {
				return await work;
			} catch (error) {
				if (error.login) throw error;
				return { failed: true };
			}
		};
		return Promise.all([part(api('growth', { first: day - 28, last: day })), part(api('retention', { first: day - 28, last: day - 1 })), part(api('games', { first: day - 7, last: day - 1 })), part(api('live'))]);
	}

	return { growth, retention, journey, games, community, health, live, summary, summaryData, alertList };
}
