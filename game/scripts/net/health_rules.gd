class_name HealthRules
extends RefCounted
## When the game server is not well (PD-128): the alerts ServerHealth raises from its samples (one a minute), shown on the
## admin page and posted to #admin-log. Pure. Each alert looks at several minutes and needs a least amount of traffic, so
## that one bad minute or one player's bad network raises none; it ends after CLEAR_SAMPLES good minutes.

const CLEAR_SAMPLES := 10
## Seconds between two posts about the same alert.
const POST_SECONDS := 3600
## The container's limit is 768 MB (deploy/compose.yaml).
const MEMORY_MB := 600
const DISK_MB := 1024
## Late frames in a minute: players feel a step that comes this late.
const LATE_USEC := 50_000
const LATE_FRAMES := 30
## Connections whose login was refused, in ten minutes.
const REFUSED := 10
## Fewer people than this say nothing about the others.
const PEOPLE := 5

## Alert → [name, what to look at].
const TEXTS := {
	"lag": ["Máy chủ bị khựng", "Nhiều khung xử lý đến trễ hơn 50 ms, 3 phút liền. Xem CPU của VPS và số người đang chơi."],
	"drops": ["Nhiều người rớt mạng", "Nhiều kết nối đứt rồi vào lại trong 10 phút. Xem đường truyền của VPS và Cloudflare."],
	"refused": ["Đăng nhập bị từ chối nhiều", "Số kết nối bị từ chối nhiều hơn số lần vào được trong 10 phút. Xem đăng nhập Google và log của máy chủ."],
	"errors": ["Máy chủ báo lỗi", "Có lỗi mới trong 10 phút. Xem danh sách lỗi ở trang Sức khỏe."],
	"memory": ["Bộ nhớ sắp đầy", "Máy chủ game dùng trên 600 MB trong khi giới hạn là 768 MB."],
	"disk": ["Ổ đĩa sắp đầy", "VPS còn dưới 1 GB. Xóa bớt bản sao lưu hoặc bản phát hành cũ."],
	"database": ["Cơ sở dữ liệu không trả lời", "Không đọc được 3 phút liền: điểm và tiến trình có thể không lưu được."],
	"restart": ["Máy chủ khởi động lại ngoài kế hoạch", "Lần chạy trước không dừng theo một bản cập nhật. Xem `docker logs`."],
}


## What is wrong now: alert → the value that says so. `samples`: ServerHealth's, oldest first.
static func bad(samples: Array[Dictionary]) -> Dictionary:
	var out := {}
	if samples.is_empty():
		return out
	var last := samples[-1]
	if _all(samples, 3, func(one: Dictionary) -> bool: return int(one.late) >= LATE_FRAMES):
		out["lag"] = int(last.late)
	if _all(samples, 3, func(one: Dictionary) -> bool: return bool(one.get("db_down", false))):
		out["database"] = 3
	if _all(samples, 5, func(one: Dictionary) -> bool: return int(one.get("mem", 0)) >= MEMORY_MB):
		out["memory"] = int(last.mem)
	if last.has("disk") and int(last.disk) < DISK_MB:
		out["disk"] = int(last.disk)
	var ten := samples.slice(-10)
	var back := _sum(ten, "back")
	if back >= PEOPLE and back * 5 >= float(_sum(ten, "online")) / ten.size():
		out["drops"] = back
	var refused := _sum(ten, "refused")
	if refused >= REFUSED and refused > _sum(ten, "logins"):
		out["refused"] = refused
	var errors := _sum(ten, "errors")
	if errors >= 5:
		out["errors"] = errors
	return out


## Moves the alerts on by one sample. `running`: alert → {since, value, good: good samples in a row}, changed in place.
## Returns what began or ended: [{key, on, value}].
static func step(running: Dictionary, now_bad: Dictionary, now: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in now_bad:
		if running.has(key):
			running[key].value = now_bad[key]
			running[key].good = 0
		else:
			running[key] = {"since": now, "value": now_bad[key], "good": 0}
			out.append({"key": key, "on": true, "value": now_bad[key]})
	for key: String in running.keys():
		if now_bad.has(key):
			continue
		running[key].good += 1
		if running[key].good >= CLEAR_SAMPLES:
			out.append({"key": key, "on": false, "value": running[key].value})
			running.erase(key)
	return out


## The post to #admin-log: numbers of the server only.
static func post_text(key: String, on: bool, value: int) -> String:
	if not on:
		return "✅ %s: đã trở lại bình thường." % TEXTS[key][0]
	var units := {"lag": "%d khung trễ mỗi phút", "drops": "%d người vào lại", "refused": "%d kết nối bị từ chối", "errors": "%d lỗi",
			"memory": "%d MB", "disk": "còn %d MB"}
	return "⚠️ %s%s. %s" % [TEXTS[key][0], " (%s)" % (units[key] % value) if units.has(key) else "", TEXTS[key][1]]


static func median(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	var middle := sorted.size() / 2
	return float(sorted[middle]) if sorted.size() % 2 == 1 else (float(sorted[middle - 1]) + float(sorted[middle])) / 2.0


static func _all(samples: Array[Dictionary], count: int, is_bad: Callable) -> bool:
	return samples.size() >= count and samples.slice(-count).all(is_bad)


static func _sum(samples: Array[Dictionary], key: String) -> int:
	return samples.reduce(func(total: int, one: Dictionary) -> int: return total + int(one.get(key, 0)), 0)
