class_name GoogleKeys
extends Node
## Google's public keys for ID tokens (G3), on the server only: fetched from CERTS_URL (JWKS) with HTTPRequest and
## kept for the `max-age` Google sends. A token with an unknown `kid` makes it fetch again, at most once a minute.
## Tests set the keys directly with set_keys() and never touch the network.

signal refreshed

const CERTS_URL := "https://www.googleapis.com/oauth2/v3/certs"
const MIN_REFETCH_SECONDS := 60.0
## Used when Google's answer has no max-age.
const DEFAULT_MAX_AGE := 3600.0

## kid → CryptoKey.
var keys: Dictionary = {}
## Off in tests: only set_keys() supplies keys.
var fetch_enabled: bool = true
## Where the keys are fetched from (tests set an address that cannot be requested).
var certs_url: String = CERTS_URL
var _expires_at: float = 0.0
var _last_fetch: float = -INF
var _fetching: bool = false
var _http: HTTPRequest


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 10.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


func set_keys(new_keys: Dictionary, max_age: float = DEFAULT_MAX_AGE) -> void:
	keys = new_keys
	_expires_at = _now() + max_age


## The keys to check a token signed with `kid`: fetches them first when the cache is stale or lacks `kid`.
func keys_for(kid: String) -> Dictionary:
	var stale := _now() >= _expires_at
	if fetch_enabled and (stale or not keys.has(kid)) and (_fetching or _now() - _last_fetch >= MIN_REFETCH_SECONDS):
		if not _fetching:
			_fetch()
		await refreshed
	return keys


func _fetch() -> void:
	_fetching = true
	_last_fetch = _now()
	if _http.request(certs_url) != OK:
		# Deferred (SEC-L2): emitted now, `refreshed` would go before keys_for awaits it, and the login would wait forever.
		_finish.call_deferred()


func _on_request_completed(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var data: Variant = JSON.parse_string(body.get_string_from_utf8())
		if data is Dictionary and data.get("keys") is Array:
			var fresh := {}
			for jwk: Variant in data.keys:
				if jwk is Dictionary and jwk.get("kty") == "RSA":
					var key := GoogleIdToken.key_from_jwk(str(jwk.get("n", "")), str(jwk.get("e", "")))
					if key != null:
						fresh[str(jwk.get("kid", ""))] = key
			if not fresh.is_empty():
				set_keys(fresh, max_age(headers))
	else:
		push_warning("GoogleKeys: could not fetch %s (result %d, HTTP %d)" % [certs_url, result, code])
	_finish()


func _finish() -> void:
	_fetching = false
	refreshed.emit()


## The max-age of a Cache-Control header, in seconds.
static func max_age(headers: PackedStringArray) -> float:
	for header in headers:
		if header.to_lower().begins_with("cache-control:"):
			for part in header.substr(14).split(","):
				var item := part.strip_edges().to_lower()
				if item.begins_with("max-age=") and item.substr(8).is_valid_int():
					return float(item.substr(8))
	return DEFAULT_MAX_AGE


static func _now() -> float:
	return Time.get_unix_time_from_system()
