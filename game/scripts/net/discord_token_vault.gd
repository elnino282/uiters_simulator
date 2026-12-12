class_name DiscordTokenVault
extends RefCounted
## Seals the Discord refresh tokens of PD-107 before they reach the database, on the server only. The key is 32 random
## bytes from DISCORD_TOKEN_KEY (base64); two keys are derived from it with HMAC-SHA256, one for AES-256-CBC and one
## for an HMAC-SHA256 over the IV and the ciphertext (encrypt-then-MAC, a fresh IV each time). `key_id` names the key
## without revealing it, so a token sealed under another key reads as gone instead of as garbage. Nothing here logs.

const KEY_BYTES := 32
const IV_BYTES := 16
const MAC_BYTES := 32

var key_id: String = ""
var _enc_key := PackedByteArray()
var _mac_key := PackedByteArray()


## The vault of a base64 key, or null when it is not 32 bytes.
static func from_base64(key_b64: String) -> DiscordTokenVault:
	var text := key_b64.strip_edges()
	if text.is_empty():
		return null
	var key := Marshalls.base64_to_raw(text)
	if key.size() != KEY_BYTES:
		return null
	var vault := DiscordTokenVault.new()
	vault._enc_key = _hmac(key, "uiters-discord-token-enc".to_utf8_buffer())
	vault._mac_key = _hmac(key, "uiters-discord-token-mac".to_utf8_buffer())
	vault.key_id = _hmac(key, "uiters-discord-token-id".to_utf8_buffer()).slice(0, 8).hex_encode()
	return vault


## "iv.ciphertext.mac", each part base64.
func seal(plain: String) -> String:
	var iv := Crypto.new().generate_random_bytes(IV_BYTES)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _enc_key, iv)
	var ct := aes.update(_pad(plain.to_utf8_buffer()))
	aes.finish()
	var mac := _hmac(_mac_key, iv + ct)
	return ".".join([Marshalls.raw_to_base64(iv), Marshalls.raw_to_base64(ct), Marshalls.raw_to_base64(mac)])


## The token sealed in `sealed`, or "" when it was changed, cut or sealed under another key.
func open(sealed: String) -> String:
	var parts := sealed.split(".")
	if parts.size() != 3:
		return ""
	var iv := Marshalls.base64_to_raw(parts[0])
	var ct := Marshalls.base64_to_raw(parts[1])
	var mac := Marshalls.base64_to_raw(parts[2])
	if iv.size() != IV_BYTES or ct.is_empty() or ct.size() % 16 != 0 or mac.size() != MAC_BYTES:
		return ""
	if not Crypto.new().constant_time_compare(mac, _hmac(_mac_key, iv + ct)):
		return ""
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _enc_key, iv)
	var padded := aes.update(ct)
	aes.finish()
	return _unpad(padded).get_string_from_utf8()


static func _hmac(key: PackedByteArray, message: PackedByteArray) -> PackedByteArray:
	var ctx := HMACContext.new()
	ctx.start(HashingContext.HASH_SHA256, key)
	ctx.update(message)
	return ctx.finish()


## PKCS#7 to a whole number of 16-byte blocks (AESContext takes only those).
static func _pad(data: PackedByteArray) -> PackedByteArray:
	var n := 16 - data.size() % 16
	var out := data.duplicate()
	for i in n:
		out.append(n)
	return out


static func _unpad(data: PackedByteArray) -> PackedByteArray:
	if data.is_empty():
		return PackedByteArray()
	var n := data[data.size() - 1]
	if n < 1 or n > 16 or n > data.size():
		return PackedByteArray()
	return data.slice(0, data.size() - n)
