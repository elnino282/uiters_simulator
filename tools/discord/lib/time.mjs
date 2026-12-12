// Local wall-clock time in a named time zone → UTC, with Intl only (Asia/Ho_Chi_Minh is UTC+7 all year, but nothing
// here assumes it).
import { WEEKDAYS } from './config.mjs';

function partsIn(instant, timeZone) {
	const parts = new Intl.DateTimeFormat('en-US', {
		timeZone,
		hourCycle: 'h23',
		year: 'numeric',
		month: '2-digit',
		day: '2-digit',
		hour: '2-digit',
		minute: '2-digit',
		second: '2-digit',
		weekday: 'long',
	}).formatToParts(new Date(instant));
	const get = (type) => parts.find((part) => part.type === type).value;
	return {
		year: Number(get('year')),
		month: Number(get('month')),
		day: Number(get('day')),
		hour: Number(get('hour')),
		minute: Number(get('minute')),
		second: Number(get('second')),
		weekday: get('weekday').toLowerCase(),
	};
}

function offsetMs(instant, timeZone) {
	const p = partsIn(instant, timeZone);
	return Date.UTC(p.year, p.month - 1, p.day, p.hour, p.minute, p.second) - Math.floor(instant / 1000) * 1000;
}

/** The UTC instant (ms) of a local date and time in the zone. */
export function zonedToUtc(year, month, day, hour, minute, timeZone) {
	const guess = Date.UTC(year, month - 1, day, hour, minute);
	let instant = guess - offsetMs(guess, timeZone);
	instant = guess - offsetMs(instant, timeZone);
	return instant;
}

/** The next start on `weekday` at "HH:MM" local time, at least `leadMs` after `now`. */
export function nextWeekly(now, weekday, time, timeZone, leadMs = 60 * 60 * 1000) {
	if (!WEEKDAYS.includes(weekday)) throw new Error(`unknown weekday ${weekday}`);
	const [hour, minute] = time.split(':').map(Number);
	for (let days = 0; days <= 8; days++) {
		const local = partsIn(now + days * 86_400_000, timeZone);
		if (local.weekday !== weekday) continue;
		const start = zonedToUtc(local.year, local.month, local.day, hour, minute, timeZone);
		if (start >= now + leadMs) return start;
	}
	throw new Error('no start found in the next 8 days');
}
