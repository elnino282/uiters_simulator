// The Đậu Đậu embeds seeded in channels (config.json "messages"). Pure helpers: a `{#channel_key}` in the text becomes
// a clickable channel mention, and an embed read back from Discord is compared with what config wants.

export const PLACEHOLDER = /\{#([a-z][a-z0-9_]*)\}/g;

/** The channel keys a text mentions with `{#key}`. */
export function mentionedKeys(text) {
	return [...String(text ?? '').matchAll(PLACEHOLDER)].map((match) => match[1]);
}

/**
 * Replaces each `{#key}` with `<#id>` when `idOf(key)` knows the channel, else with `#name` (plain text).
 * @param idOf    key → channel ID, or a falsy value when the channel does not exist (yet)
 * @param nameOf  key → the channel's name in config
 */
export function renderText(text, idOf, nameOf) {
	return String(text ?? '').replace(PLACEHOLDER, (_, key) => {
		const id = idOf(key);
		return id ? `<#${id}>` : `#${nameOf(key)}`;
	});
}

/** The embed of one config message, with its channel mentions resolved. */
export function embedOf(message, branding, idOf, nameOf) {
	return {
		title: message.title,
		description: renderText(message.description, idOf, nameOf),
		color: parseInt(branding.color.slice(1), 16),
		footer: { text: branding.footer },
	};
}

/** Whether an embed read from Discord shows what `wanted` (from embedOf) says. */
export function sameEmbed(existing, wanted) {
	if (!existing) return false;
	const text = (value) => String(value ?? '').trim();
	return text(existing.title) === text(wanted.title)
		&& text(existing.description) === text(wanted.description)
		&& (existing.color ?? null) === wanted.color
		&& text(existing.footer?.text) === text(wanted.footer.text);
}
