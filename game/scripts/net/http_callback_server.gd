class_name HttpCallbackServer
extends Node
## The game server's only HTTP door (PD-104): Discord's OAuth2 redirect lands here through Caddy
## (`/api/auth/discord/callback`), plus an internal health check that Caddy does not route. A deliberately small
## HTTP/1.1 server on TCPServer, polled each frame without blocking: GET only, one request per connection
## (`Connection: close`), a request head of at most MAX_HEAD bytes, at most MAX_CONNECTIONS open, separate deadlines to
## read the head, to answer and to write the answer. The query is parsed strictly: bad percent-encoding or a repeated
## parameter is a 400. Transport only: what a callback means is decided by whoever handles `callback_received`.

## A callback request: `reply.call(status: int, html: String)` answers it once (later calls are ignored).
signal callback_received(query: Dictionary, client_ip: String, reply: Callable)

const CALLBACK_PATH := "/api/auth/discord/callback"
const HEALTH_PATH := "/internal/health"
const MAX_HEAD := 8192
const MAX_CONNECTIONS := 32
## Seconds to receive the request head, to produce the answer and to send it.
const HEAD_TIMEOUT := 5.0
const ANSWER_TIMEOUT := 25.0
const WRITE_TIMEOUT := 5.0
## The query parameters a callback may carry. Discord adds `iss=https://discord.com` (RFC 9207) to its redirect.
const QUERY_KEYS := ["code", "state", "error", "error_description", "iss"]

enum Phase { READ, ANSWER, WRITE }

const REASONS := {200: "OK", 400: "Bad Request", 404: "Not Found", 405: "Method Not Allowed",
		429: "Too Many Requests", 431: "Request Header Fields Too Large", 503: "Service Unavailable",
		504: "Gateway Timeout"}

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
				var got: Array = peer.get_partial_data(mini(available, MAX_HEAD + 1 - buffer.size()))
				if got[0] == OK:
					# Packed arrays are values: store the grown one back.
					buffer.append_array(got[1])
					c.buffer = buffer
			var head := buffer.get_string_from_ascii()
			if head.contains("\r\n\r\n"):
				_route(id, parse_request(head.substr(0, head.find("\r\n\r\n")), peer.get_connected_host()))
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
	elif request.path == CALLBACK_PATH:
		var c: Dictionary = _connections[id]
		c.phase = Phase.ANSWER
		c.deadline = Time.get_ticks_msec() / 1000.0 + ANSWER_TIMEOUT
		callback_received.emit(request.query, request.client_ip, func(status: int, html: String) -> void:
			if _connections.has(id) and _connections[id].phase == Phase.ANSWER:
				_answer(id, status, html))
	else:
		_answer(id, 404, _error_html(404))


func _answer(id: int, status: int, body: String, content_type: String = "text/html; charset=utf-8") -> void:
	var c: Dictionary = _connections[id]
	c.phase = Phase.WRITE
	c.deadline = Time.get_ticks_msec() / 1000.0 + WRITE_TIMEOUT
	c.out = response(status, body, content_type)
	c.sent = 0


func _error_html(status: int) -> String:
	return error_page.call(status) if error_page.is_valid() else REASONS.get(status, "Error")


## The bytes of a complete answer, with the headers every answer carries: nothing is cached or sent on as a referrer,
## and the page may load no script.
static func response(status: int, body: String, content_type: String = "text/html; charset=utf-8") -> PackedByteArray:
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
		"Content-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; img-src 'self'; frame-ancestors 'none'",
		"Connection: close",
	])
	var out := ("\r\n".join(head) + "\r\n\r\n").to_utf8_buffer()
	out.append_array(data)
	return out


## Reads a request head (without the blank line): {status, method, path, query, client_ip}. `status` is 200 for a
## request to serve, else the error to answer. The client IP is Caddy's X-Real-IP when there is one, else `peer_ip`.
static func parse_request(head: String, peer_ip: String = "") -> Dictionary:
	var out := {"status": 400, "method": "", "path": "", "query": {}, "client_ip": peer_ip}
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
		if lines[i].substr(0, colon).strip_edges().to_lower() == "x-real-ip":
			out.client_ip = lines[i].substr(colon + 1).strip_edges().left(64)
	if out.method != "GET":
		out.status = 405
		return out
	if not out.path.begins_with("/"):
		return out
	var query: Variant = parse_query(target.substr(at + 1) if at >= 0 else "")
	if query == null:
		return out
	out.query = query
	out.status = 200
	return out


## The parameters of a query string, or null when one is badly encoded, repeated, unknown or too long.
static func parse_query(text: String) -> Variant:
	var out := {}
	if text.is_empty():
		return out
	for pair in text.split("&"):
		var eq := pair.find("=")
		if eq <= 0:
			return null
		var key: Variant = decode(pair.substr(0, eq))
		var value: Variant = decode(pair.substr(eq + 1))
		if key == null or value == null or not QUERY_KEYS.has(key) or out.has(key) or (value as String).length() > 512:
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


static func _is_hex(ch: String) -> bool:
	return "0123456789abcdefABCDEF".contains(ch)
