class_name ServerCleanup
extends RefCounted
## Hourly upkeep of the accounts database (DATA-04): drops the melody letters older than PianoLetter.LIFE_SECONDS,
## the login sessions that have expired and the handled reports older than ModerationRules.HANDLED_REPORT_KEEP_SECONDS
## (SEC-L7), and the admin audit older than AUDIT_KEEP_SECONDS (PD-125) and its words about deleted accounts, also when nobody sends a letter, logs in or reports; the old
## measurements (ServerMeasure, PX-49), and the online days and health files past their time (PD-128). NetServer ticks it on
## `physics_frame`; the first tick after a start runs it at once.

## Seconds between two runs.
const INTERVAL_SECONDS := 3600

var accounts: AccountStore
var measure: ServerMeasure
var health: ServerHealth
## Unix seconds (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Unix seconds of the last run; 0 before the first.
var _last_run := 0


func _init(store: AccountStore) -> void:
	accounts = store


func tick() -> void:
	var now := int(clock.call())
	if now - _last_run >= INTERVAL_SECONDS:
		run(now)


func run(now: int) -> void:
	_last_run = now
	if accounts != null and accounts.is_open():
		accounts.drop_letters_before(now - PianoLetter.LIFE_SECONDS)
		accounts.drop_expired_sessions(now)
		accounts.drop_handled_reports_before(now - ModerationRules.HANDLED_REPORT_KEEP_SECONDS)
		accounts.drop_audit_before(now - ModerationRules.AUDIT_KEEP_SECONDS)
		accounts.drop_audit_words_of_deleted(now)
		accounts.drop_days_before(DailyRules.day_of(now) - ServerActivity.KEEP_DAYS + 1)
	if measure != null:
		measure.prune(now)
	if health != null:
		health.prune(now)
