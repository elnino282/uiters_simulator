// A small PNG reader/writer for the Đậu Đậu avatar: 8-bit RGB, RGBA or palette images, not interlaced.
// Upscaling is nearest-neighbour by a whole factor, so every source pixel becomes a solid block of the same colour
// (the pixel art is kept exactly; no smoothing, no new colours). Node's zlib only: no image library.
import { deflateSync, inflateSync } from 'node:zlib';

const SIGNATURE = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
const CHANNELS = { 2: 3, 6: 4, 3: 1 };

const CRC_TABLE = (() => {
	const table = new Uint32Array(256);
	for (let n = 0; n < 256; n++) {
		let c = n;
		for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
		table[n] = c >>> 0;
	}
	return table;
})();

function crc32(buffer) {
	let c = 0xffffffff;
	for (const byte of buffer) c = CRC_TABLE[(c ^ byte) & 0xff] ^ (c >>> 8);
	return (c ^ 0xffffffff) >>> 0;
}

function paeth(a, b, c) {
	const p = a + b - c;
	const pa = Math.abs(p - a);
	const pb = Math.abs(p - b);
	const pc = Math.abs(p - c);
	if (pa <= pb && pa <= pc) return a;
	return pb <= pc ? b : c;
}

/** Decodes a PNG into { width, height, rgba } (rgba: Uint8Array, 4 bytes a pixel). */
export function decodePng(buffer) {
	if (!buffer.subarray(0, 8).equals(SIGNATURE)) throw new Error('not a PNG file');
	let offset = 8;
	let header = null;
	let palette = null;
	let transparency = null;
	const data = [];
	while (offset < buffer.length) {
		const length = buffer.readUInt32BE(offset);
		const type = buffer.toString('latin1', offset + 4, offset + 8);
		const body = buffer.subarray(offset + 8, offset + 8 + length);
		if (type === 'IHDR') {
			header = {
				width: body.readUInt32BE(0),
				height: body.readUInt32BE(4),
				depth: body[8],
				colorType: body[9],
				interlace: body[12],
			};
		} else if (type === 'PLTE') palette = body;
		else if (type === 'tRNS') transparency = body;
		else if (type === 'IDAT') data.push(body);
		else if (type === 'IEND') break;
		offset += 12 + length;
	}
	if (!header) throw new Error('PNG without IHDR');
	const { width, height, depth, colorType, interlace } = header;
	if (depth !== 8 || !(colorType in CHANNELS) || interlace !== 0) {
		throw new Error(`unsupported PNG (depth ${depth}, colour type ${colorType}, interlace ${interlace})`);
	}
	if (colorType === 3 && !palette) throw new Error('palette PNG without PLTE');
	const channels = CHANNELS[colorType];
	const stride = width * channels;
	const raw = inflateSync(Buffer.concat(data));
	if (raw.length < (stride + 1) * height) throw new Error('truncated PNG data');
	const pixels = new Uint8Array(stride * height);
	for (let y = 0; y < height; y++) {
		const filter = raw[y * (stride + 1)];
		const line = raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1));
		const row = y * stride;
		for (let x = 0; x < stride; x++) {
			const left = x >= channels ? pixels[row + x - channels] : 0;
			const up = y > 0 ? pixels[row - stride + x] : 0;
			const upLeft = y > 0 && x >= channels ? pixels[row - stride + x - channels] : 0;
			let value = line[x];
			if (filter === 1) value += left;
			else if (filter === 2) value += up;
			else if (filter === 3) value += (left + up) >> 1;
			else if (filter === 4) value += paeth(left, up, upLeft);
			else if (filter !== 0) throw new Error(`bad PNG filter ${filter}`);
			pixels[row + x] = value & 0xff;
		}
	}
	const rgba = new Uint8Array(width * height * 4);
	for (let i = 0; i < width * height; i++) {
		if (colorType === 3) {
			const index = pixels[i];
			rgba.set(palette.subarray(index * 3, index * 3 + 3), i * 4);
			rgba[i * 4 + 3] = transparency && index < transparency.length ? transparency[index] : 255;
		} else {
			rgba[i * 4] = pixels[i * channels];
			rgba[i * 4 + 1] = pixels[i * channels + 1];
			rgba[i * 4 + 2] = pixels[i * channels + 2];
			rgba[i * 4 + 3] = channels === 4 ? pixels[i * channels + 3] : 255;
		}
	}
	return { width, height, rgba };
}

function chunk(type, body) {
	const out = Buffer.alloc(12 + body.length);
	out.writeUInt32BE(body.length, 0);
	out.write(type, 4, 'latin1');
	body.copy(out, 8);
	out.writeUInt32BE(crc32(out.subarray(4, 8 + body.length)), 8 + body.length);
	return out;
}

/** Encodes { width, height, rgba } as an 8-bit RGBA PNG. */
export function encodePng({ width, height, rgba }) {
	const header = Buffer.alloc(13);
	header.writeUInt32BE(width, 0);
	header.writeUInt32BE(height, 4);
	header[8] = 8;
	header[9] = 6;
	const stride = width * 4;
	const raw = Buffer.alloc((stride + 1) * height);
	for (let y = 0; y < height; y++) {
		raw[y * (stride + 1)] = 0;
		Buffer.from(rgba.buffer, rgba.byteOffset + y * stride, stride).copy(raw, y * (stride + 1) + 1);
	}
	return Buffer.concat([
		SIGNATURE,
		chunk('IHDR', header),
		chunk('IDAT', deflateSync(raw, { level: 9 })),
		chunk('IEND', Buffer.alloc(0)),
	]);
}

/** Nearest-neighbour upscale by a whole factor. */
export function scaleNearest(image, factor) {
	if (!Number.isInteger(factor) || factor < 1) throw new Error('scale factor must be a whole number ≥ 1');
	const width = image.width * factor;
	const height = image.height * factor;
	const rgba = new Uint8Array(width * height * 4);
	for (let y = 0; y < height; y++) {
		for (let x = 0; x < width; x++) {
			const source = (Math.floor(y / factor) * image.width + Math.floor(x / factor)) * 4;
			rgba.set(image.rgba.subarray(source, source + 4), (y * width + x) * 4);
		}
	}
	return { width, height, rgba };
}

/** The bot avatar: the square portrait scaled up, as a data URI for the API. */
export function avatarDataUri(pngBuffer, factor) {
	const image = decodePng(pngBuffer);
	if (image.width !== image.height) throw new Error(`avatar source must be square (${image.width}×${image.height})`);
	return `data:image/png;base64,${encodePng(scaleNearest(image, factor)).toString('base64')}`;
}
