class_name HttpCallbackServer
extends Node
## The game server's only HTTP door (PD-105): Discord's OAuth2 redirect lands here through Caddy
## (`/api/auth/discord/callback`), and so does the start of a link (`/api/auth/discord/start`: GET shows whose account
## is being linked, the page's POST sends the browser on to Discord with a cookie that ties the link to it, SEC-M7),
## plus a health check that Caddy serves to everyone as `/healthz/game`, so its fields must hold nothing private.
## A deliberately small HTTP/1.1 server on TCPServer, polled each frame without blocking: GET only (and a small form POST
## to the start), one request per connection (`Connection: close`), a request head of at most MAX_HEAD bytes,
## at most MAX_CONNECTIONS open, separate deadlines to read the head (and the start's body), to answer and to write the
## answer. The query is parsed strictly: bad percent-encoding or a repeated parameter is a 400. Transport only:
## what a request means is decided by whoever handles `callback_received` and `start_received`.

## A callback request, with the request's cookies (name → value): `reply.call(status: int, html: String,
## headers: PackedStringArray)` answers it once (later calls are ignored); `headers` are added to the answer.
signal callback_received(query: Dictionary, client_ip: String, cookies: Dictionary, reply: Callable)
## A link's start: `request` is {method ("GET" for the page the game opens, "POST" for its Tiếp tục), query (the URL's
## for GET, the form body's for POST), client_ip, origin, fetch_site (the Origin and Sec-Fetch-Site headers)},
## answered like a callback (the POST usually with a 303 and a Set-Cookie header).
signal start_received(request: Dictionary, reply: Callable)

const CALLBACK_PATH := "/api/auth/discord/callback"
const START_PATH := ServerDiscord.START_PATH
const HEALTH_PATH := "/internal/health"
const MAX_HEAD := 8192
const MAX_CONNECTIONS := 32
## Seconds to receive the request head, to produce the answer and to send it.
const HEAD_TIMEOUT := 5.0
const ANSWER_TIMEOUT := 25.0
const WRITE_TIMEOUT := 5.0
## The query parameters a callback may carry. Discord adds `iss=https://discord.com` (RFC 9207) to its redirect.
const QUERY_KEYS := ["code", "state", "error", "error_description", "iss"]
## The start's only parameter: its one-time id.
const START_KEYS := ["t"]
## Bytes the start's form body may have.
const MAX_BODY := 1024
## Cookies read from a request, and the length of a value.
const MAX_COOKIES := 32
const MAX_COOKIE_VALUE := 256

enum Phase { READ, ANSWER, WRITE }

const REASONS := {200: "OK", 303: "See Other", 400: "Bad Request", 403: "Forbidden", 404: "Not Found",
		405: "Method Not Allowed", 429: "Too Many Requests", 431: "Request Header Fields Too Large",
		503: "Service Unavailable", 504: "Gateway Timeout"}

## Returns the health JSON fields ({discord: "on"/"off"}); the server adds http: "ok".
var health: Callable
## The page every refused or timed-out request gets: Callable(status: int) -> String (HTML).
var error_page: Callable
var _server := TCPServer.new()
## id → {peer, buffer, phase, deadline, out, sent}.
var _connections: Dictionary[int, Dictionary] = {}
var _next_id := 0


func listen(port: int, bind_address: String = "*") -> Error:
	return _server.listen(port, bind_address)


func is_listening() -> bool:
	return _server.is_listening()


func connection_count() -> int:
	return _connections.size()


func stop() -> void:
	for id: int in _connections.keys():
		(_connections[id].peer as StreamPeerTCP).disconnect_from_host()
	_connections.clear()
	_server.stop()


func _exit_tree() -> void:
	stop()


func _process(_delta: float) -> void:
	if not _server.is_listening():
		return
	var now := Time.get_ticks_msec() / 1000.0
	while _server.is_connection_available():
		var peer := _server.take_connection()
		if _connections.size() >= MAX_CONNECTIONS:
			peer.disconnect_from_host()
			continue
		_next_id += 1
		_connections[_next_id] = {"peer": peer, "buffer": PackedByteArray(), "phase": Phase.READ,
				"deadline": now + HEAD_TIMEOUT, "out": PackedByteArray(), "sent": 0}
	for id: int in _connections.keys():
		_step(id, now)


func _step(id: int, now: float) -> void:
	var c: Dictionary = _connections[id]
	var peer := c.peer as StreamPeerTCP
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_connections.erase(id)
		return
	match c.phase:
		Phase.READ:
			var buffer: PackedByteArray = c.buffer
			var available := peer.get_available_bytes()
			if available > 0:
				var got: Array = peer.get_partial_data(mini(available, MAX_HEAD + MAX_BODY + 1 - buffer.size()))
				if got[0] == OK:
					# Packed arrays are values: store the grown one back.
					buffer.append_array(got[1])
					c.buffer = buffer
			var head := buffer.get_string_from_ascii()
			var head_end := head.find("\r\n\r\n")
			if head_end >= 0 and head_end < MAX_HEAD:
				var request := parse_request(head.substr(0, head_end), peer.get_connected_host())
				if int(request.status) == 200 and request.method == "POST":
					var body := buffer.slice(head_end + 4)
					if body.size() < int(request.content_length):
						# The body is still coming: wait for it until the head's deadline.
						if now > float(c.deadline):
							_connections.erase(id)
							peer.disconnect_from_host()
						return
					request = with_body(request, body.slice(0, int(request.content_length)))
				_route(id, request)
			elif buffer.size() > MAX_HEAD:
				_answer(id, 431, _error_html(431))
			elif now > float(c.deadline):
				_connections.erase(id)
				peer.disconnect_from_host()
		Phase.ANSWER:
			if now > float(c.deadline):
				_answer(id, 504, _error_html(504))
		Phase.WRITE:
			var out := c.out as PackedByteArray
			var sent := int(c.sent)
			if sent < out.size():
				var put: Array = peer.put_partial_data(out.slice(sent))
				if put[0] == OK:
					c.sent = sent + int(put[1])
			if int(c.sent) >= out.size() or now > float(c.deadline):
				_connections.erase(id)
				peer.disconnect_from_host()


func _route(id: int, request: Dictionary) -> void:
	if int(request.status) != 200:
		_answer(id, int(request.status), _error_html(int(request.status)))
	elif request.path == HEALTH_PATH:
		var fields: Dictionary = health.call() if health.is_valid() else {}
		fields["http"] = "ok"
		_answer(id, 200, JSON.stringify(fields), "application/json")
	elif request.path == CALLBACK_PATH or request.path == START_PATH:
		var c: Dictionary = _connections[id]
		c.phase = Phase.ANSWER
		c.deadline = Time.get_ticks_msec() / 1000.0 + ANSWER_TIMEOUT
		var reply := func(status: int, html: String, headers: PackedStringArray) -> void:
			if _connections.has(id) and _connections[id].phase == Phase.ANSWER:
				_answer(id, status, html, "text/html; charset=utf-8", headers)
		if request.path == START_PATH:
			start_received.emit({"method": request.method, "query": request.query, "client_ip": request.client_ip,
					"origin": request.origin, "fetch_site": request.fetch_site}, reply)
		else:
			callback_received.emit(request.query, request.client_ip, request.cookies, reply)
	else:
		_answer(id, 404, _error_html(404))


func _answer(id: int, status: int, body: String, content_type: String = "text/html; charset=utf-8",
		headers: PackedStringArray = PackedStringArray()) -> void:
	var c: Dictionary = _connections[id]
	c.phase = Phase.WRITE
	c.deadline = Time.get_ticks_msec() / 1000.0 + WRITE_TIMEOUT
	c.out = response(status, body, content_type, headers)
	c.sent = 0


func _error_html(status: int) -> String:
	return error_page.call(status) if error_page.is_valid() else REASONS.get(status, "Error")


## The bytes of a complete answer, with the headers every answer carries: nothing is cached or sent on as a referrer,
## and the page may load no script. `extra` adds headers (Location, Set-Cookie); one with a line break is dropped.
static func response(status: int, body: String, content_type: String = "text/html; charset=utf-8",
		extra: PackedStringArray = PackedStringArray()) -> PackedByteArray:
	var data := body.to_utf8_buffer()
	var head := PackedStringArray([
		"HTTP/1.1 %d %s" % [status, REASONS.get(status, "Error")],
		"Content-Type: " + content_type,
		"Content-Length: %d" % data.size(),
		"Cache-Control: no-store",
		"Pragma: no-cache",
		"Referrer-Policy: no-referrer",
		"X-Content-Type-Options: nosniff",
		"X-Frame-Options: DENY",
		"Content-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'",
		"Connection: close",
	])
	for header in extra:
		if not header.contains("\r") and not header.contains("\n"):
			head.append(header)
	var out := ("\r\n".join(head) + "\r\n\r\n").to_utf8_buffer()
	out.append_array(data)
	return out


## Reads a request head (without the blank line): {status, method, path, query, client_ip, cookies, origin,
## fetch_site, content_length}. `status` is 200 for a request to serve, else the error to answer. The client IP is
## Caddy's X-Real-IP when there is one, else `peer_ip`. `cookies` maps a name to its first value (the browser sends the
## most specific path first). Only the start takes a POST: a form body (with_body reads it) of 1…MAX_BODY bytes with a
## Content-Length, no query in the URL and no Transfer-Encoding.
static func parse_request(head: String, peer_ip: String = "") -> Dictionary:
	var out := {"status": 400, "method": "", "path": "", "query": {}, "client_ip": peer_ip, "cookies": {}, "origin": "",
			"fetch_site": "", "content_length": 0}
	var length := ""
	var form := false
	var chunked := false
	var lines := head.split("\r\n")
	var first := lines[0].split(" ")
	if first.size() != 3 or not first[2].begins_with("HTTP/1."):
		return out
	out.method = first[0]
	var target := first[1]
	var at := target.find("?")
	out.path = target if at < 0 else target.substr(0, at)
	for i in range(1, lines.size()):
		var colon := lines[i].find(":")
		if colon <= 0:
			return out
		var header := lines[i].substr(0, colon).strip_edges().to_lower()
		if header == "x-real-ip":
			out.client_ip = lines[i].substr(colon + 1).strip_edges().left(64)
		elif header == "cookie":
			_read_cookies(lines[i].substr(colon + 1), out.cookies)
		elif header == "origin":
			out.origin = lines[i].substr(colon + 1).strip_edges().left(256)
		elif header == "sec-fetch-site":
			out.fetch_site = lines[i].substr(colon + 1).strip_edges().to_lower().left(32)
		elif header == "content-length":
			length = lines[i].substr(colon + 1).strip_edges()
		elif header == "content-type":
			form = lines[i].substr(colon + 1).strip_edges().to_lower().begins_with("application/x-www-form-urlencoded")
		elif header == "transfer-encoding":
			chunked = true
	if out.method == "POST" and out.path == START_PATH:
		if at >= 0 or chunked or not form or not length.is_valid_int() or int(length) < 1 or int(length) > MAX_BODY:
			return out
		out.content_length = int(length)
		out.status = 200
		return out
	if out.method != "GET":
		out.status = 405
		return out
	if not out.path.begins_with("/"):
		return out
	var keys := START_KEYS if out.path == START_PATH else QUERY_KEYS
	var query: Variant = parse_query(target.substr(at + 1) if at >= 0 else "", keys)
	if query == null:
		return out
	out.query = query
	out.status = 200
	return out


## A start POST with its form body read into `query` (status 400 when the body is not a good form with `t`).
static func with_body(request: Dictionary, body: PackedByteArray) -> Dictionary:
	var out := request.duplicate()
	var query: Variant = parse_query(body.get_string_from_utf8(), START_KEYS) if is_utf8(body) else null
	if query == null:
		out.status = 400
	else:
		out.query = query
	return out


## The parameters of a query string, or null when one is badly encoded, repeated, not in `keys` or too long.
static func parse_query(text: String, keys: Array = QUERY_KEYS) -> Variant:
	var out := {}
	if text.is_empty():
		return out
	for pair in text.split("&"):
		var eq := pair.find("=")
		if eq <= 0:
			return null
		var key: Variant = decode(pair.substr(0, eq))
		var value: Variant = decode(pair.substr(eq + 1))
		if key == null or value == null or not keys.has(key) or out.has(key) or (value as String).length() > 512:
			return null
		out[key] = value
	return out


## Strict application/x-www-form-urlencoded decoding: `%` must be followed by two hex digits and the bytes must be
## UTF-8; null otherwise.
static func decode(text: String) -> Variant:
	var bytes := PackedByteArray()
	var i := 0
	while i < text.length():
		var ch := text[i]
		if ch == "%":
			if i + 2 >= text.length() or not _is_hex(text[i + 1]) or not _is_hex(text[i + 2]):
				return null
			bytes.append(text.substr(i + 1, 2).hex_to_int())
			i += 3
			continue
		if ch == "+":
			bytes.append(0x20)
		elif ch.unicode_at(0) > 0x20 and ch.unicode_at(0) < 0x7f:
			bytes.append(ch.unicode_at(0))
		else:
			return null
		i += 1
	# Checked first: decoding bad UTF-8 would print an error for every bad request.
	return bytes.get_string_from_utf8() if is_utf8(bytes) else null


## Whether `bytes` is well-formed UTF-8 (no overlong forms, surrogates or code points past U+10FFFF).
static func is_utf8(bytes: PackedByteArray) -> bool:
	var i := 0
	while i < bytes.size():
		var b := bytes[i]
		var extra := 0
		var low := 0x80
		var high := 0xbf
		if b < 0x80:
			i += 1
			continue
		elif b >= 0xc2 and b <= 0xdf:
			extra = 1
		elif b >= 0xe0 and b <= 0xef:
			extra = 2
			low = 0xa0 if b == 0xe0 else 0x80
			high = 0x9f if b == 0xed else 0xbf
		elif b >= 0xf0 and b <= 0xf4:
			extra = 3
			low = 0x90 if b == 0xf0 else 0x80
			high = 0x8f if b == 0xf4 else 0xbf
		else:
			return false
		if i + extra >= bytes.size():
			return false
		for k in range(1, extra + 1):
			var next := bytes[i + k]
			if next < (low if k == 1 else 0x80) or next > (high if k == 1 else 0xbf):
				return false
		i += extra + 1
	return true


## Adds the pairs of a Cookie header (`a=1; b=2`) to `cookies`, keeping the first value of a name.
static func _read_cookies(text: String, cookies: Dictionary) -> void:
	for part in text.split(";"):
		var eq := part.find("=")
		if eq <= 0 or cookies.size() >= MAX_COOKIES:
			continue
		var name := part.substr(0, eq).strip_edges()
		if not name.is_empty() and not cookies.has(name):
			cookies[name] = part.substr(eq + 1).strip_edges().left(MAX_COOKIE_VALUE)


static func _is_hex(ch: String) -> bool:
	return "0123456789abcdefABCDEF".contains(ch)
