extends RefCounted
## Google's side of a login, for the account_* suites: signing keys, ID tokens, and a key server on this machine that
## GoogleKeys fetches from (certs_url).

const CLIENT_ID := "test-client.apps.googleusercontent.com"


## A key pair with its `kid`.
class SigningKey extends RefCounted:
	var kid: String
	var key: CryptoKey

	func _init(name: String) -> void:
		kid = name
		key = Crypto.new().generate_rsa(2048)

	## The public half as Google publishes it: n and e from the DER of its SubjectPublicKeyInfo.
	func jwk() -> Dictionary:
		var body := "".join(Array(key.save_to_string(true).split("\n")).filter(func(line: String) -> bool: return not line.begins_with("-----")))
		var der := Marshalls.base64_to_raw(body)
		var algorithm := _element(der, _element(der, 0)[0])
		var numbers := _element(der, _element(der, algorithm[1])[0] + 1)  # after the BIT STRING's count of unused bits
		var n := _element(der, numbers[0])
		var e := _element(der, n[1])
		return {"kty": "RSA", "alg": "RS256", "use": "sig", "kid": kid, "n": GoogleIdToken.base64url_encode(der.slice(n[0], n[1])),
				"e": GoogleIdToken.base64url_encode(der.slice(e[0], e[1]))}

	## An ID token of a UIT account for `nonce`, signed with this key; `claims` replaces what it says.
	func token(nonce: String, claims: Dictionary = {}) -> String:
		var now := int(Time.get_unix_time_from_system())
		var all := {"iss": "https://accounts.google.com", "aud": CLIENT_ID, "sub": "700000000001", "hd": GoogleIdToken.DOMAIN,
				"email": "23990001@gm.uit.edu.vn", "email_verified": true, "name": "Nguyễn Văn Thử", "iat": now, "exp": now + 3600, "nonce": nonce}
		all.merge(claims, true)
		var text := GoogleIdToken.base64url_encode(JSON.stringify({"alg": "RS256", "kid": kid, "typ": "JWT"}).to_utf8_buffer()) + "." \
				+ GoogleIdToken.base64url_encode(JSON.stringify(all).to_utf8_buffer())
		return text + "." + GoogleIdToken.base64url_encode(Crypto.new().sign(HashingContext.HASH_SHA256, text.sha256_buffer(), key))

	## Where the content of the DER element at `at` starts and where the element ends.
	func _element(der: PackedByteArray, at: int) -> Array[int]:
		var length := der[at + 1]
		var start := at + 2
		if length & 0x80:
			var count := length & 0x7F
			length = 0
			for i in count:
				length = (length << 8) | der[start + i]
			start += count
		return [start, start + length]


## Answers every GET with `status`, `headers` and `body`; polled each frame while it is in the tree.
class KeyServer extends Node:
	var status: String = "200 OK"
	var headers: PackedStringArray = []
	var body: String = "{}"
	## While true, requests are read and counted, and answered once it is false.
	var hold: bool = false
	var requests: int = 0
	var _server := TCPServer.new()
	var _waiting: Array[StreamPeerTCP] = []
	var _open: Dictionary[StreamPeerTCP, String] = {}

	func _init() -> void:
		_server.listen(0, "127.0.0.1")

	func url() -> String:
		return "http://127.0.0.1:%d/certs" % _server.get_local_port()

	## Publishes `keys` (SigningKey or a raw entry).
	func publish(keys: Array, cache: String = "public, max-age=7200, must-revalidate") -> void:
		status = "200 OK"
		headers = ["Content-Type: application/json; charset=UTF-8"]
		if not cache.is_empty():
			headers.append("Cache-Control: " + cache)
		body = JSON.stringify({"keys": keys.map(func(each: Variant) -> Variant: return each.jwk() if each is SigningKey else each)})

	func _process(_delta: float) -> void:
		while _server.is_connection_available():
			_open[_server.take_connection()] = ""
		for peer: StreamPeerTCP in _open.keys():
			peer.poll()
			var available := peer.get_available_bytes()
			if available > 0:
				_open[peer] += (peer.get_data(available)[1] as PackedByteArray).get_string_from_utf8()
			if _open[peer].contains("\r\n\r\n"):
				_open.erase(peer)
				requests += 1
				_waiting.append(peer)
			elif peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				_open.erase(peer)
		while not hold and not _waiting.is_empty():
			var peer: StreamPeerTCP = _waiting.pop_front()
			if not status.is_empty():
				var bytes := body.to_utf8_buffer()
				var head := "HTTP/1.1 %s\r\n%sContent-Length: %d\r\nConnection: close\r\n\r\n" % [status,
						"".join(Array(headers).map(func(line: String) -> String: return line + "\r\n")), bytes.size()]
				peer.put_data(head.to_utf8_buffer() + bytes)
			peer.disconnect_from_host()
