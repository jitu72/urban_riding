extends SceneTree

const PROFILE_DIRECTORY := "user://overhaul_tests"
const PROFILE_PATH := PROFILE_DIRECTORY + "/save_recovery.cfg"
const TEMP_PATH := PROFILE_PATH + ".tmp"
const BACKUP_PATH := PROFILE_PATH + ".bak"
const BACKUP_TEMP_PATH := BACKUP_PATH + ".tmp"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_remove_test_files()
	var manager := SaveManager.new(PROFILE_PATH, TEMP_PATH, BACKUP_PATH)
	var first_position := Vector3(12.0, 0.82, -34.0)
	if not _expect(manager.save_state(_valid_profile(first_position, Vector3(0.0, 0.7, 0.0))) == OK, "A valid profile must save."):
		return
	var loaded := manager.load_state()
	if not _expect(loaded.get("schema") == SaveManager.CURRENT_SCHEMA, "Saved profiles must use the current schema."):
		return

	var second_position := Vector3(-21.0, 0.82, 45.0)
	if not _expect(manager.save_state(_valid_profile(second_position, Vector3.ZERO)) == OK, "A second profile must replace the first."):
		return
	var file := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
	if not _expect(file != null, "The test must be able to corrupt its isolated primary profile."):
		return
	file.store_string("not a valid ConfigFile")
	file.close()

	var recovered := manager.load_state()
	if not _expect(manager.last_load_status == "BACKUP", "An invalid primary must recover from the last valid backup."):
		return
	if not _expect(recovered.get("position") == first_position, "Backup recovery must restore the previous valid vehicle position."):
		return

	var legacy := ConfigFile.new()
	legacy.set_value("profile", "state", {
		"schema": 1,
		"settings": {"metric": false},
	})
	if not _expect(legacy.save(PROFILE_PATH) == OK, "The test must write a legacy schema profile."):
		return
	var migrated := manager.load_state()
	if not _expect(
		migrated.get("schema") == SaveManager.CURRENT_SCHEMA
		and migrated["settings"].get("metric") == false
		and migrated["settings"].has("volume"),
		"Schema 1 profiles must migrate while preserving values and filling defaults."
	):
		return
	if not _expect(manager.save_state({"schema": 2, "position": "invalid"}) == ERR_INVALID_DATA, "Invalid profile types must be rejected."):
		return

	_remove_test_files()
	print("PASS: atomic profile save, backup recovery, schema migration, defaults, and invalid-data rejection.")
	quit(0)

func _valid_profile(position: Vector3, rotation: Vector3) -> Dictionary:
	return {
		"schema": SaveManager.CURRENT_SCHEMA,
		"position": position,
		"rotation": rotation,
		"time": 12.0,
		"weather": "CLEAR",
		"settings": SaveManager.DEFAULT_SETTINGS.duplicate(true),
	}

func _remove_test_files() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PROFILE_DIRECTORY))
	for path in [PROFILE_PATH, TEMP_PATH, BACKUP_PATH, BACKUP_TEMP_PATH]:
		var absolute_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(absolute_path)

func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error("FAIL: " + message)
	quit(1)
	return false
