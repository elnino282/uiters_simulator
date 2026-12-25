class_name GoogleIdToken
extends RefCounted
## Checks a Google ID token on the server (G3, PD-048) without calling Google: the JWT must be RS256, signed by one of
## Google's public keys (GoogleKeys, by `kid`), issued by Google for this game's OAuth client (`aud`), not expired, and
## belong to a verified email, and carry the `nonce` the server gave this connection (PD-109: a token taken from
## another login cannot be replayed). Any Google account may play (PD-100); is_uit() tells a UIT one apart. Pure
## functions; the clock, keys and nonce are passed in.

enum Reason { NONE, MALFORMED, BAD_ALGORITHM, UNKNOWN_KEY, BAD_SIGNATURE, BAD_ISSUER, BAD_AUDIENCE, EXPIRED,
		UNVERIFIED_EMAIL, BAD_NONCE }

## The Google Workspace domain of UIT's students.
const DOMAIN := "gm.uit.edu.vn"
const ISSUERS: Array[String] = ["accounts.google.com", "https://accounts.google.com"]
## Allowed clock difference between the server and Google (seconds).
const CLOCK_SKEW := 60.0
## DER of AlgorithmIdentifier { rsaEncryption, NULL }.
const RSA_ALGORITHM := [0x30, 0x0D, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, 0x01, 0x05, 0x00]


## The `kid` in the token's header, or "" if it cannot be read.
static func key_id(token: String) -> String:
	var parts := token.split(".")
	if parts.size() != 3:
		return ""
	var header: Variant = _decode_json(parts[0])
	return str(header.get("kid", "")) if header is Dictionary else ""


## Checks `token` with `keys` (kid → CryptoKey) for `client_id` and `nonce` at unix time `now`. Returns {reason, claims}.
## An empty `nonce` refuses every token.
static func verify(token: String, keys: Dictionary, client_id: String, now: float, nonce: String) -> Dictionary:
	var result := {"reason": Reason.MALFORMED, "claims": {}}
	var parts := token.split(".")
	if parts.size() != 3:
		return result
	var header: Variant = _decode_json(parts[0])
	var claims: Variant = _decode_json(parts[1])
	var signature := base64url_decode(parts[2])
	if not header is Dictionary or not claims is Dictionary or signature.is_empty():
		return result
	result.claims = claims
	if str(header.get("alg", "")) != "RS256":
		return _fail(result, Reason.BAD_ALGORITHM)
	var key: CryptoKey = keys.get(str(header.get("kid", "")))
	if key == null:
		return _fail(result, Reason.UNKNOWN_KEY)
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update((parts[0] + "." + parts[1]).to_ascii_buffer())
	if not Crypto.new().verify(HashingContext.HASH_SHA256, hashing.finish(), signature, key):
		return _fail(result, Reason.BAD_SIGNATURE)
	if not ISSUERS.has(str(claims.get("iss", ""))):
		return _fail(result, Reason.BAD_ISSUER)
	if client_id.is_empty() or str(claims.get("aud", "")) != client_id:
		return _fail(result, Reason.BAD_AUDIENCE)
	if float(claims.get("exp", 0)) + CLOCK_SKEW < now:
		return _fail(result, Reason.EXPIRED)
	if claims.get("email_verified", false) != true:
		return _fail(result, Reason.UNVERIFIED_EMAIL)
	if nonce.is_empty() or str(claims.get("nonce", "")) != nonce:
		return _fail(result, Reason.BAD_NONCE)
	return _fail(result, Reason.NONE)


## Whether a verified token's claims are those of a UIT account: Google's hosted domain (`hd`, which a personal account
## never has) and the email both say so.
static func is_uit(claims: Dictionary) -> bool:
	return str(claims.get("hd", "")) == DOMAIN and str(claims.get("email", "")).to_lower().ends_with("@" + DOMAIN)


## A public key from a JWK's modulus `n` and exponent `e` (base64url), as Google publishes them.
static func key_from_jwk(n: String, e: String) -> CryptoKey:
	var rsa_key := _der(0x30, _der_integer(base64url_decode(n)) + _der_integer(base64url_decode(e)))
	var bit_string := PackedByteArray([0x00]) + rsa_key
	var info := _der(0x30, PackedByteArray(RSA_ALGORITHM) + _der(0x03, bit_string))
	var body := Marshalls.raw_to_base64(info)
	var pem := "-----BEGIN PUBLIC KEY-----\n"
	for i in range(0, body.length(), 64):
		pem += body.substr(i, 64) + "\n"
	pem += "-----END PUBLIC KEY-----\n"
	var key := CryptoKey.new()
	return key if key.load_from_string(pem, true) == OK else null


static func base64url_decode(text: String) -> PackedByteArray:
	var b64 := text.replace("-", "+").replace("_", "/")
	while b64.length() % 4 != 0:
		b64 += "="
	return Marshalls.base64_to_raw(b64)


static func base64url_encode(data: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(data).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")


static func _decode_json(part: String) -> Variant:
	var bytes := base64url_decode(part)
	var json := JSON.new()  # JSON.parse_string logs an engine error for text that is not JSON
	return json.data if not bytes.is_empty() and json.parse(bytes.get_string_from_utf8()) == OK else null


static func _fail(result: Dictionary, reason: Reason) -> Dictionary:
	result.reason = reason
	return result


## An unsigned big-endian INTEGER: a leading 0x00 keeps it positive.
static func _der_integer(value: PackedByteArray) -> PackedByteArray:
	var bytes := value.duplicate()
	while bytes.size() > 1 and bytes[0] == 0 and bytes[1] < 0x80:
		bytes.remove_at(0)
	if not bytes.is_empty() and bytes[0] >= 0x80:
		bytes.insert(0, 0)
	return _der(0x02, bytes)


static func _der(tag: int, content: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray([tag])
	var length := content.size()
	if length < 0x80:
		out.append(length)
	elif length < 0x100:
		out.append_array([0x81, length])
	else:
		out.append_array([0x82, length >> 8, length & 0xFF])
	return out + content
