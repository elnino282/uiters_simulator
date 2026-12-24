class_name AdminHttpServer
extends Node
## The HTTP port of the admin page (PD-125), beside HttpCallbackServer: Caddy sends `/api/admin/*` of the admin host here
## and nothing else reaches it (docs/DEPLOYMENT.md). Transport only: every request is a POST with a JSON object, and what
## it means is decided by whoever handles `request_received` (ServerAdmin). A small HTTP/1.1 server on TCPServer, polled
## each frame without blocking: one request per connection, a head of at most MAX_HEAD bytes (Cloudflare Access adds
## about 2 KB of its own), a body of at most MAX_BODY, at most MAX_CONNECTIONS open, and a deadline to read, to answer
## and to write.

## `request` is {path (after PREFIX), body (Dictionary), token (the Authorization header), origin, client_ip};
## `reply.call(status: int, answer: Dictionary)` answers it once (later calls are ignored).
signal request_received(request: Dictionary, reply: Callable)

const PREFIX := "/api/admin/"
const MAX_HEAD := 16384
const MAX_BODY := 65536
const MAX_CONNECTIONS := 8
const READ_TIMEOUT := 10.0
const ANSWER_TIMEOUT := 25.0
## A long answer (the whole question bank) over a slow phone.
const WRITE_TIMEOUT := 20.0

enum Phase { READ, ANSWER, WRITE }

const REASONS := {200: "OK", 400: "Bad Request", 401: "Unauthorized", 403: "Forbidden", 404: "Not Found",
		405: "Method Not Allowed", 409: "Conflict", 413: "Content Too Large", 415: "Unsupported Media Type",
		422: "Unprocessable Content", 429: "Too Many Requests", 431: "Request Header Fields Too Large",
		503: "Service Unavailable", 504: "Gateway Timeout"}

var _server := TCPServer.new()
## id → {peer, buffer, phase, deadline, head (Dictionary once read), body_at, out, sent}.
var _connections: Dictionary[int, Dictionary] = {}
var _next_id := 0


func listen(port: int, bind_address: String = "*") -> Error:
	return _server.listen(port, bind_address)


func is_listening() -> bool:
	return _server.is_listening()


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
				"deadline": now + READ_TIMEOUT, "head": {}, "body_at": 0, "out": PackedByteArray(), "sent": 0}
	for id: int in _connections.keys():
		_step(id, now)


func _step(id: int, now: float) -> void:
	var c: Dictionary = _connections.get(id, {})
	if c.is_empty():
		return  # an answer to another request stopped the server
	var peer := c.peer as StreamPeerTCP
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_connections.erase(id)
		return
	match c.phase:
		Phase.READ:
			_read(id, c, peer)
			if _connections.has(id) and c.phase == Phase.READ and now > float(c.deadline):
				_drop(id)
		Phase.ANSWER:
			if now > float(c.deadline):
				_answer(id, 504, {"error": "timeout"})
		Phase.WRITE:
			var out := c.out as PackedByteArray
			var sent := int(c.sent)
			if sent < out.size():
				var put: Array = peer.put_partial_data(out.slice(sent, sent + 65536))
				if put[0] == OK:
					c.sent = sent + int(put[1])
			if int(c.sent) >= out.size() or now > float(c.deadline):
				_drop(id)


func _drop(id: int) -> void:
	(_connections[id].peer as StreamPeerTCP).disconnect_from_host()
	_connections.erase(id)


func _read(id: int, c: Dictionary, peer: StreamPeerTCP) -> void:
	var buffer: PackedByteArray = c.buffer
	var available := peer.get_available_bytes()
	if available > 0:
		var got: Array = peer.get_partial_data(mini(available, MAX_HEAD + MAX_BODY - buffer.size()))
		if got[0] == OK:
			# Packed arrays are values: store the grown one back.
			buffer.append_array(got[1])
			c.buffer = buffer
	if (c.head as Dictionary).is_empty():
		var text := buffer.slice(0, MAX_HEAD).get_string_from_ascii()
		var end := text.find("\r\n\r\n")
		if end < 0:
			if buffer.size() >= MAX_HEAD:
				_answer(id, 431, {"error": "head"})
			return
		c.head = parse_head(text.substr(0, end), peer.get_connected_host())
		c.body_at = end + 4
	var head: Dictionary = c.head
	if int(head.status) != 200:
		_answer(id, int(head.status), {"error": "request"})
		return
	if buffer.size() - int(c.body_at) < int(head.content_length):
		return
	var bytes := buffer.slice(int(c.body_at), int(c.body_at) + int(head.content_length))
	# Checked first: decoding bad UTF-8 prints an error, and so does JSON.parse_string for text that is not JSON.
	var json := JSON.new()
	if not HttpCallbackServer.is_utf8(bytes) or json.parse(bytes.get_string_from_utf8()) != OK or not json.data is Dictionary:
		_answer(id, 400, {"error": "json"})
		return
	c.phase = Phase.ANSWER
	c.deadline = Time.get_ticks_msec() / 1000.0 + ANSWER_TIMEOUT
	var reply := func(status: int, answer: Dictionary) -> void:
		if _connections.has(id) and _connections[id].phase == Phase.ANSWER:
			_answer(id, status, answer)
	request_received.emit({"path": head.path, "body": json.data, "token": head.token, "origin": head.origin,
			"client_ip": head.client_ip}, reply)


func _answer(id: int, status: int, answer: Dictionary) -> void:
	var c: Dictionary = _connections[id]
	var data := JSON.stringify(answer).to_utf8_buffer()
	var out := ("\r\n".join(PackedStringArray([
		"HTTP/1.1 %d %s" % [status, REASONS.get(status, "Error")],
		"Content-Type: application/json; charset=utf-8",
		"Content-Length: %d" % data.size(),
		"Cache-Control: no-store",
		"X-Content-Type-Options: nosniff",
		"Connection: close",
	])) + "\r\n\r\n").to_utf8_buffer()
	out.append_array(data)
	c.phase = Phase.WRITE
	c.deadline = Time.get_ticks_msec() / 1000.0 + WRITE_TIMEOUT
	c.out = out
	c.sent = 0


## Reads a request head (without the blank line): {status, path, token, origin, client_ip, content_length}. `status` is
## 200 for a request to go on with, else the error to answer. The client IP is Caddy's X-Real-IP when there is one.
static func parse_head(head: String, peer_ip: String = "") -> Dictionary:
	var out := {"status": 400, "path": "", "token": "", "origin": "", "client_ip": peer_ip, "content_length": 0}
	var lines := head.split("\r\n")
	var first := lines[0].split(" ")
	if first.size() != 3 or not first[2].begins_with("HTTP/1."):
		return out
	var json := false
	var length := ""
	for i in range(1, lines.size()):
		var colon := lines[i].find(":")
		if colon <= 0:
			return out
		var value := lines[i].substr(colon + 1).strip_edges()
		match lines[i].substr(0, colon).to_lower():
			"x-real-ip":
				out.client_ip = value.left(64)
			"origin":
				out.origin = value.left(256)
			"authorization":
				out.token = value.left(256)
			"content-type":
				json = value.to_lower().get_slice(";", 0).strip_edges() == "application/json"
			"content-length":
				if not length.is_empty():
					return out
				length = value
			"transfer-encoding":
				return out
	if not first[1].begins_with(PREFIX):
		out.status = 404
	elif first[0] != "POST":
		out.status = 405
	elif not json:
		out.status = 415
	elif length.length() > 9 or not length.is_valid_int() or int(length) < 0:
		out.status = 400
	elif int(length) > MAX_BODY:
		out.status = 413
	else:
		out.path = first[1].substr(PREFIX.length())
		out.content_length = int(length)
		out.status = 200
	return out
