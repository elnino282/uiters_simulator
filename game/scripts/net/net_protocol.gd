class_name NetProtocol
extends RefCounted
## The version of the client/server protocol (PD-082). Both sides send hello() while a connection authenticates
## (SceneMultiplayer.auth_callback), before any RPC: a client built for another version never reaches the RPCs, whose
## IDs depend on each script's whole RPC list. Raise VERSION whenever an @rpc is added, removed or changes its
## arguments, and set RPC_FINGERPRINT to the value net_protocol_test prints. Also raised when the server stops accepting
## something old clients still send: 7 renamed the piano's Ode chart (song_ode_to_joy_v2, docs/PIANO.md §2);
## 16 changed the badminton scores it takes (11 points, cap 15). And when a client needs a node the older server lacks:
## 17 added the room's `Badminton` NetMatch (PD-101); 18 its `Pool` NetMatch (PD-103).
## 19 added the Discord link RPCs on NetLobby (PD-105).
## 20 added `_discord_visibility` (Thẻ SV Hiện/Ẩn, PD-105 PR 2).
## 21 added the server's `_keepalive` (NET-13) and `_taken_over` (NET-07) on NetLobby; RemotePlayer.net_position is
## replicated on change (NET-11).
## 22 added `_discord_roles` (Huy hiệu Discord, PD-107).
## 23 added `_logout_everywhere` (session rotation, SEC-L2); the server recounts Ném bóng from the summary's `throws`
## and refuses a summary without them (SEC-H2), and a Discord link starts on the server's confirmation page (SEC-M7,
## PD-108).
## 24 added the nonce to `_auth_info`; the server refuses a Google ID token without this connection's nonce (PD-109).
## 25 added `_report_whispers` on NetFriends (reporting a friend's private messages, SEC-L7, PD-110).

## 26 replaces the classroom round RPCs with hot-seat actions (PD-111).
## 27 identifies free seats and acknowledges claims in the room (PD-087).
## 28 adds private table-tennis matches across rooms (PD-114).
## 29 shares 1v1 lobbies and per-sport ratings (PD-115).
## 30 changes badminton's flight and rules: a client playing ahead by the old ones is wrong about every stroke.
## 31 moves Ném bóng's hoop and retunes its throw: the server replays every throw by its own rules.
## 32 adds the Football NetMatch to every room. Both endpoints need the new path.
## 33 sends when the player was at each position (`_submit_position`) and replicates it (RemotePlayer.net_stamp); the
## football snapshot says how many ticks were played on held keys; `_ping` and `_pong` time the connection.
## 34 adds five-a-side to the Football NetMatch and four-seat football lobbies: an older client can take a seat by a
## code, but reads the start of the match as a 1v1.
## 35 removes the obsolete `_discord_roles` RPC (PD-107) and caps basketball versus overtime at 3 periods (draw after).
const VERSION := 35
## fingerprint() of the scripts in res://scripts/net at VERSION.
const RPC_FINGERPRINT := "2344c77ae7aeaa0e"
const PREFIX := "upl:"
const NET_SCRIPTS := "res://scripts/net"


static func hello(version: int = VERSION) -> PackedByteArray:
	return (PREFIX + str(version)).to_utf8_buffer()


## The version a hello() carries; -1 for anything else.
static func version_of(data: PackedByteArray) -> int:
	var text := data.get_string_from_utf8()
	return int(text.trim_prefix(PREFIX)) if text.begins_with(PREFIX) and text.trim_prefix(PREFIX).is_valid_int() else -1


static func matches(data: PackedByteArray, version: int = VERSION) -> bool:
	return version_of(data) == version


## A hash of every @rpc declaration (annotation and function signature) of the net scripts, in file order.
static func fingerprint() -> String:
	var lines := PackedStringArray()
	var files := Array(DirAccess.get_files_at(NET_SCRIPTS)).filter(func(f: String) -> bool: return f.ends_with(".gd"))
	files.sort()
	for file: String in files:
		var source := FileAccess.get_file_as_string(NET_SCRIPTS.path_join(file)).split("\n")
		for index in source.size() - 1:
			if source[index].begins_with("@rpc"):
				lines.append("%s %s %s" % [file, source[index].strip_edges(), source[index + 1].strip_edges()])
	return "\n".join(lines).sha256_text().substr(0, 16)
