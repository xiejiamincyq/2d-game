extends RefCounted
## Load-before-save journal with optimistic concurrency and no silent recovery.
const Journey = preload("res://scripts/systems/CampaignJourney.gd")
const DEFAULT_PATH := "user://five_minute_overdrive_journey_v1.json"
const MAX_BYTES := 4096
# Slightly oversized corrupt files can still be quarantined. Never hash an
# arbitrary-sized file during synchronous menu inspection.
const MAX_INSPECTION_BYTES := 1024 * 1024
const UNKNOWN_LOCK := "unknown"
enum LoadResult { MISSING, LOADED, RECOVERED, CORRUPT, IO_ERROR, UNSUPPORTED_VERSION, CONFLICT, BUSY }
const FILES := {"primary": "", "backup": ".bak", "temporary": ".tmp"}
const MISSING_HASH := "-"
var save_path: String
var _loaded := false
var _baseline: Dictionary = {}
var _baseline_files: Dictionary = {}
var _recovery: Dictionary = {}
var _owned_temporary_sha := ""

func _init(path := DEFAULT_PATH) -> void:
	save_path = path

func load_journey(journey: Journey) -> LoadResult:
	_loaded = false
	_recovery.clear()
	if journey == null:
		return LoadResult.IO_ERROR
	var writer := _writer_marker()
	if writer == UNKNOWN_LOCK or (not writer.is_empty() and OS.get_name() != "Windows"):
		return LoadResult.BUSY
	var files := file_hashes(save_path)
	if files.is_empty():
		return LoadResult.IO_ERROR
	var primary := _read(save_path)
	var backup := _read(save_path + ".bak")
	var temporary := _read(save_path + ".tmp")
	for record in [primary, backup, temporary]:
		if record.status in [LoadResult.UNSUPPORTED_VERSION, LoadResult.IO_ERROR]:
			return record.status
	if files != file_hashes(save_path) or _writer_marker() != writer:
		return LoadResult.CONFLICT
	if primary.status == LoadResult.LOADED and backup.status == LoadResult.LOADED and _conflicts(primary.state, backup.state):
		return LoadResult.CONFLICT
	var clean: bool = writer.is_empty() and temporary.status == LoadResult.MISSING and backup.status != LoadResult.CORRUPT
	if clean and (primary.status == LoadResult.LOADED or (primary.status == LoadResult.MISSING and backup.status == LoadResult.MISSING)):
		_baseline = primary.get("state", {}).duplicate(true)
		_baseline_files = files
		_loaded = true
		if primary.status == LoadResult.LOADED:
			journey.restore_state(primary.state)
		return primary.status
	# Only committed files have authority. A valid primary cannot be rolled back
	# to an older backup, even when the orphaned temporary parses successfully.
	if primary.status != LoadResult.LOADED and backup.status != LoadResult.LOADED:
		return LoadResult.CORRUPT if writer.is_empty() else LoadResult.BUSY
	var id := "primary" if primary.status == LoadResult.LOADED else "backup"
	journey.restore_state(primary.state if id == "primary" else backup.state)
	_recovery = {
		"id": id, "modified_unix": FileAccess.get_modified_time(save_path + FILES[id]),
		"files": files, "bad_backup": backup.status == LoadResult.CORRUPT,
	}
	return LoadResult.RECOVERED if writer.is_empty() else LoadResult.BUSY

func _conflicts(primary: Dictionary, backup: Dictionary) -> bool:
	if backup.cleared_stage > primary.cleared_stage:
		return true
	for id in backup.inherited_counts:
		if int(backup.inherited_counts[id]) > int(primary.inherited_counts.get(id, 0)):
			return true
	if backup.cleared_stage == primary.cleared_stage:
		if backup.inherited_counts != primary.inherited_counts:
			return true
		if not backup.pending_clear.is_empty() and primary.pending_clear != backup.pending_clear:
			return true
	return false

func recovery_source() -> Dictionary:
	if _recovery.is_empty():
		return {}
	return {"id": _recovery.id, "modified_unix": _recovery.modified_unix}

func confirm_recovery(id: String) -> bool:
	if _recovery.is_empty() or id != _recovery.id:
		return false
	var lease := _acquire_writer()
	if lease == null:
		return false
	var restored := _recover_locked(id)
	_release_writer(lease)
	if restored:
		_recovery.clear()
	# Even a successful recovery must reload before normal writes are allowed.
	return restored

func _recover_locked(id: String) -> bool:
	var expected: Dictionary = _recovery.files
	if file_hashes(save_path) != expected or FileAccess.get_modified_time(save_path + FILES[id]) != _recovery.modified_unix:
		return false
	var archive := save_path + ".recovery-" + Crypto.new().generate_random_bytes(8).hex_encode()
	if DirAccess.make_dir_absolute(archive) != OK:
		return false
	# Copy the healthy files first. Keep the original backup in place throughout
	# restoration so an interruption never removes the final committed copy.
	var displace: Array[String] = []
	for role in FILES:
		if expected[role] == MISSING_HASH:
			continue
		if role == "temporary" or (role == "primary" and id == "backup") or (role == "backup" and _recovery.bad_backup):
			displace.append(role)
		elif not _verified_copy(save_path + FILES[role], archive.path_join(role + ".json"), expected[role]):
			return false
	var staged := archive.path_join("restore.part")
	if id == "backup" and not _verified_copy(archive.path_join("backup.json"), staged, expected.backup):
		return false
	if file_hashes(save_path) != expected:
		return false
	var moved: Array[String] = []
	for role in displace:
		if not _move_verified(save_path + FILES[role], archive.path_join(role + ".json"), expected[role]):
			_restore_displaced(archive, moved, expected)
			return false
		moved.append(role)
	if id == "backup" and not _move_verified(staged, save_path, expected.backup):
		_restore_displaced(archive, moved, expected)
		return false
	return _hash(save_path) == expected[id]

func _restore_displaced(archive: String, moved: Array[String], expected: Dictionary) -> void:
	# Never overwrite a concurrent replacement during rollback. If a move fails,
	# that original still exists byte-for-byte in its own recovery directory.
	for role in moved:
		_move_verified(archive.path_join(role + ".json"), save_path + FILES[role], expected[role])

func _verified_copy(source: String, destination: String, digest: String) -> bool:
	if _hash(source) != digest or _hash(destination) != MISSING_HASH:
		return false
	return DirAccess.copy_absolute(source, destination) == OK and _hash(destination) == digest

func _move_verified(source: String, destination: String, digest: String) -> bool:
	if _hash(source) != digest or _hash(destination) != MISSING_HASH:
		return false
	return DirAccess.rename_absolute(source, destination) == OK and _hash(destination) == digest

static func _hash(path: String) -> String:
	if path.is_empty() or DirAccess.dir_exists_absolute(path):
		return ""
	if not FileAccess.file_exists(path):
		return MISSING_HASH
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var length := file.get_length()
	if length > MAX_INSPECTION_BYTES:
		return ""
	var bytes := file.get_buffer(length)
	if file.get_error() != OK or bytes.size() != length or file.get_length() != length:
		return ""
	var sha := HashingContext.new()
	if sha.start(HashingContext.HASH_SHA256) != OK or (length > 0 and sha.update(bytes) != OK):
		return ""
	return sha.finish().hex_encode()

static func file_hashes(base: String) -> Dictionary:
	var result := {}
	for role in FILES:
		var sha := _hash(base + FILES[role])
		if sha.is_empty():
			return {}
		result[role] = sha
	return result

# Hold the marker open during rotation. On Windows another process cannot
# rename this nonempty directory until that handle closes. A crash closes the
# handle; an unknown lock or another platform never permits automatic takeover.
func _writer_marker() -> String:
	var path := save_path + ".lock"
	if not DirAccess.dir_exists_absolute(path):
		return UNKNOWN_LOCK if FileAccess.file_exists(path) else ""
	var directory := DirAccess.open(path)
	if directory == null:
		return UNKNOWN_LOCK
	directory.include_hidden = true
	var names := directory.get_files()
	if names.size() != 1 or not directory.get_directories().is_empty():
		return UNKNOWN_LOCK
	var marker := names[0]
	if not marker.begins_with("writer-") or marker.length() != 23 or not marker.substr(7).is_valid_hex_number(false):
		return UNKNOWN_LOCK
	return marker if _hash(path.path_join(marker)) == marker.sha256_text() else UNKNOWN_LOCK

func _acquire_writer() -> FileAccess:
	var previous := _writer_marker()
	if not previous.is_empty():
		if previous == UNKNOWN_LOCK or OS.get_name() != "Windows" or not _retire_writer(previous):
			return null
	var path := save_path + ".lock"
	var nonce := Crypto.new().generate_random_bytes(8).hex_encode()
	var stage := save_path + ".claim-" + nonce
	var marker := "writer-" + nonce
	if DirAccess.make_dir_absolute(stage) != OK:
		return null
	var created := FileAccess.open(stage.path_join(marker), FileAccess.WRITE)
	if created == null:
		DirAccess.remove_absolute(stage)
		return null
	created.store_string(marker)
	created.close()
	# Publish a fully marked directory in one operation. If a contender moved
	# it before our read handle opened, the unique marker cannot be reopened.
	if _hash(stage.path_join(marker)) != marker.sha256_text() or not _writer_marker().is_empty() or DirAccess.rename_absolute(stage, path) != OK:
		DirAccess.remove_absolute(stage.path_join(marker))
		DirAccess.remove_absolute(stage)
		return null
	var lease := FileAccess.open(path.path_join(marker), FileAccess.READ)
	if lease == null or _writer_marker() != marker:
		return null
	return lease

func _retire_writer(marker: String) -> bool:
	if _writer_marker() != marker:
		return false
	var retired := save_path + ".retired-" + Crypto.new().generate_random_bytes(8).hex_encode()
	if DirAccess.rename_absolute(save_path + ".lock", retired) != OK:
		return false
	var file := retired.path_join(marker)
	return _hash(file) == marker.sha256_text() and DirAccess.remove_absolute(file) == OK and DirAccess.remove_absolute(retired) == OK

func _release_writer(lease: FileAccess) -> void:
	var marker := lease.get_path().get_file()
	lease.close()
	_retire_writer(marker)

func save_journey(journey: Journey) -> bool:
	if journey == null or not _loaded:
		return false
	var lease := _acquire_writer()
	if lease == null:
		return false
	var saved := _save_locked(journey)
	_release_writer(lease)
	return saved

func _save_locked(journey: Journey) -> bool:
	var files := file_hashes(save_path)
	if files.is_empty() or files.primary != _baseline_files.primary or files.backup != _baseline_files.backup:
		return false
	if files.temporary != MISSING_HASH and files.temporary != _owned_temporary_sha:
		return false
	var state := journey.to_state()
	var validated := Journey.new()
	if not validated.restore_state(state):
		return false
	var primary := _read(save_path)
	var backup := _read(save_path + ".bak")
	for file_state in [primary, backup]:
		if file_state.status not in [LoadResult.MISSING, LoadResult.LOADED]:
			return false
		if file_state.status == LoadResult.LOADED and int(file_state.state.cleared_stage) > int(state.cleared_stage):
			return false
	if primary.get("state", {}) != _baseline:
		return false
	if primary.get("state", {}) == state:
		return true
	var temporary := save_path + ".tmp"
	if DirAccess.dir_exists_absolute(temporary):
		return false
	if FileAccess.file_exists(temporary) and (_owned_temporary_sha.is_empty() or _hash(temporary) != _owned_temporary_sha):
		return false
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	var payload := JSON.stringify(state)
	file.store_string(payload)
	file.flush()
	var wrote_ok := file.get_error() == OK
	file.close()
	# Retain ownership only for exactly the bytes this instance prepared. Retry
	# may rewrite its own interrupted candidate, never an unknown/replaced temp.
	_owned_temporary_sha = payload.sha256_text()
	if not wrote_ok or _hash(temporary) != _owned_temporary_sha:
		return false
	var prepared := _read(temporary)
	if prepared.status != LoadResult.LOADED or prepared.state != state:
		return false
	var prepared_files := file_hashes(save_path)
	if prepared_files.is_empty() or prepared_files.primary != files.primary or prepared_files.backup != files.backup or prepared_files.temporary != _owned_temporary_sha:
		return false
	# Keep the old backup until the new primary is verified. A Windows reader
	# may hold the current primary open and deny even the first rotation.
	var backup_path := save_path + ".bak"
	var previous := ""
	if backup.status == LoadResult.LOADED:
		previous = save_path + ".previous-" + Crypto.new().generate_random_bytes(8).hex_encode()
		if not _move_verified(backup_path, previous, files.backup):
			return false
	if primary.status == LoadResult.LOADED and not _move_verified(save_path, backup_path, files.primary):
		if not previous.is_empty():
			_move_verified(previous, backup_path, files.backup)
		return false
	if not _move_verified(temporary, save_path, _owned_temporary_sha):
		if primary.status == LoadResult.LOADED:
			_move_verified(backup_path, save_path, files.primary)
		if not previous.is_empty():
			_move_verified(previous, backup_path, files.backup)
		return false
	if not previous.is_empty() and _hash(previous) == files.backup:
		DirAccess.remove_absolute(previous)
	_baseline_files = {"primary": _owned_temporary_sha, "backup": files.primary}
	_baseline = state.duplicate(true)
	_owned_temporary_sha = ""
	return true

func _read(path: String) -> Dictionary:
	if path.is_empty() or DirAccess.dir_exists_absolute(path):
		return {"status": LoadResult.IO_ERROR}
	if not FileAccess.file_exists(path):
		return {"status": LoadResult.MISSING}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"status": LoadResult.IO_ERROR}
	var length := file.get_length()
	if length > MAX_BYTES:
		return {"status": LoadResult.CORRUPT}
	var bytes := file.get_buffer(length)
	if file.get_error() != OK or bytes.size() != length or file.get_length() != length:
		return {"status": LoadResult.IO_ERROR}
	if bytes.has(0):
		return {"status": LoadResult.CORRUPT}
	var content := bytes.get_string_from_utf8()
	var json := JSON.new()
	if json.parse(content) != OK or not json.data is Dictionary:
		return {"status": LoadResult.CORRUPT}
	var state: Dictionary = json.data
	if state.has("version") and (not (state.version is int or state.version is float) or state.version != Journey.VERSION):
		return {"status": LoadResult.UNSUPPORTED_VERSION}
	var validated := Journey.new()
	if not validated.restore_state(state):
		return {"status": LoadResult.CORRUPT}
	return {"status": LoadResult.LOADED, "state": validated.to_state()}
