class_name DeletedAccounts
extends RefCounted
## The deleted accounts, written beside the database (SEC-L6): a backup made before a deletion would bring the account
## back if it were restored, though the privacy page promises a deletion cannot be undone. Each deletion appends a line
## `<account id>\t<SHA-256 of its google_sub>\t<Unix seconds>` to FILE_NAME in the database's folder; the backups copy
## only the database, so a restore keeps this file, and NetServer applies it again at every start (reapply). The hash
## lets a line match only the account it was written for: an id handed out again after a restore belongs to another
## google_sub and is left alone. Static, no state.

const FILE_NAME := "deleted_accounts.txt"


## Appends the deletion of account `account_id` (whose google_sub was `google_sub`) to `path`. False if it cannot write.
static func record(path: String, account_id: int, google_sub: String, at: int) -> bool:
	if path.is_empty():
		return false
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		return false
	file.seek_end()
	file.store_line("%d\t%s\t%d" % [account_id, google_sub.sha256_text(), at])
	file.close()
	return true


## Deletes again, at Unix time `now`, every account of `path` that is still there with the google_sub it was deleted
## with (a restored backup brought it back). Returns how many it deleted.
static func reapply(path: String, accounts: AccountStore, now: int) -> int:
	if path.is_empty() or not FileAccess.file_exists(path):
		return 0
	var done := 0
	for line in FileAccess.get_file_as_string(path).split("\n", false):
		var fields := line.split("\t")
		if fields.size() < 2 or not fields[0].is_valid_int():
			continue
		var id := fields[0].to_int()
		var row := accounts.player(id)
		if row.is_empty() or accounts.is_deleted(id) or str(row.name) == AccountStore.DELETED_NAME:
			continue  # gone, or deleted already (a muted or banned account keeps its google_sub when deleted)
		if str(row.google_sub).sha256_text() == fields[1] and accounts.delete_account(id, now):
			done += 1
	return done
