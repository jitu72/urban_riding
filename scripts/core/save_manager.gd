extends RefCounted
class_name SaveManager

const SAVE_PATH := "user://urban_riding_profile.cfg"
const TEMP_PATH := "user://urban_riding_profile.tmp"
const BACKUP_PATH := "user://urban_riding_profile.bak"
const BACKUP_TEMP_SUFFIX := ".tmp"
const CURRENT_SCHEMA := 2
const VALID_WEATHER := ["CLEAR", "OVERCAST", "RAIN", "FOG"]
const DEFAULT_SETTINGS := {
	"metric": true,
	"cycle": true,
	"shake": true,
	"fullscreen": false,
	"resolution": "1600 x 900",
	"volume": 0.8,
}

var save_path: String
var temp_path: String
var backup_path: String
var last_load_status := "DEFAULTS"

func _init(
	profile_path: String = SAVE_PATH,
	temporary_path: String = "",
	profile_backup_path: String = ""
) -> void:
	save_path = profile_path
	temp_path = temporary_path if not temporary_path.is_empty() else profile_path + ".tmp"
	backup_path = profile_backup_path if not profile_backup_path.is_empty() else profile_path + ".bak"

func load_state() -> Dictionary:
	var primary := _read_state(save_path)
	if primary.has("state"):
		last_load_status = "PRIMARY"
		return _migrate_state(primary["state"])
	if FileAccess.file_exists(save_path):
		push_warning("Primary urban_riding profile is invalid; trying its backup.")

	var backup := _read_state(backup_path)
	if backup.has("state"):
		last_load_status = "BACKUP"
		push_warning("Recovered urban_riding profile from backup.")
		return _migrate_state(backup["state"])

	last_load_status = "DEFAULTS"
	return {}

func save_state(state: Dictionary) -> Error:
	var versioned_state := state.duplicate(true)
	versioned_state["schema"] = CURRENT_SCHEMA
	if not _is_valid_state(versioned_state):
		push_warning("Refusing to save an invalid urban_riding profile.")
		return ERR_INVALID_DATA

	var temp_absolute := ProjectSettings.globalize_path(temp_path)
	var save_absolute := ProjectSettings.globalize_path(save_path)
	var backup_absolute := ProjectSettings.globalize_path(backup_path)
	var directory_error := DirAccess.make_dir_recursive_absolute(temp_absolute.get_base_dir())
	if directory_error != OK:
		push_error("Could not create urban_riding profile directory: %s" % error_string(directory_error))
		return directory_error

	var config := ConfigFile.new()
	config.set_value("profile", "state", versioned_state)
	var error := config.save(temp_path)
	if error != OK:
		push_error("Could not write temporary urban_riding profile: %s" % error_string(error))
		return error
	if not _read_state(temp_path).has("state"):
		push_error("Temporary urban_riding profile failed validation.")
		return ERR_INVALID_DATA

	if FileAccess.file_exists(save_path) and _read_state(save_path).has("state"):
		error = _replace_backup(save_absolute, backup_absolute)
		if error != OK:
			push_error("Could not preserve the previous urban_riding profile: %s" % error_string(error))
			return error

	if FileAccess.file_exists(save_path):
		error = DirAccess.remove_absolute(save_absolute)
		if error != OK:
			push_error("Could not replace the previous urban_riding profile: %s" % error_string(error))
			return error

	error = DirAccess.rename_absolute(temp_absolute, save_absolute)
	if error != OK:
		if not FileAccess.file_exists(save_path) and FileAccess.file_exists(backup_path):
			var restore_error := DirAccess.copy_absolute(backup_absolute, save_absolute)
			if restore_error != OK:
				push_error("Could not restore the previous urban_riding profile: %s" % error_string(restore_error))
		push_error("Could not finalize urban_riding profile: %s" % error_string(error))
		return error
	return OK

func _replace_backup(source_absolute: String, destination_absolute: String) -> Error:
	var temporary_backup := destination_absolute + BACKUP_TEMP_SUFFIX
	if FileAccess.file_exists(temporary_backup):
		var remove_error := DirAccess.remove_absolute(temporary_backup)
		if remove_error != OK:
			return remove_error
	var error := DirAccess.copy_absolute(source_absolute, temporary_backup)
	if error != OK:
		return error
	if not _read_state(temporary_backup).has("state"):
		DirAccess.remove_absolute(temporary_backup)
		return ERR_INVALID_DATA
	if FileAccess.file_exists(destination_absolute):
		error = DirAccess.remove_absolute(destination_absolute)
		if error != OK:
			DirAccess.remove_absolute(temporary_backup)
			return error
	return DirAccess.rename_absolute(temporary_backup, destination_absolute)

func _read_state(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return {}
	if not config.has_section_key("profile", "state"):
		return {}
	var raw_state: Variant = config.get_value("profile", "state", null)
	if not raw_state is Dictionary or not _is_valid_state(raw_state):
		return {}
	return {"state": raw_state}

func _is_valid_state(state: Dictionary) -> bool:
	var schema: Variant = state.get("schema", null)
	if typeof(schema) != TYPE_INT or int(schema) not in [1, CURRENT_SCHEMA]:
		return false
	if state.has("paint") and typeof(state["paint"]) != TYPE_STRING:
		return false
	if state.has("position"):
		var position: Variant = state["position"]
		if not position is Vector3 or not position.is_finite():
			return false
	if state.has("rotation"):
		var rotation: Variant = state["rotation"]
		if not rotation is Vector3 or not rotation.is_finite():
			return false
	if state.has("time"):
		var time_value: Variant = state["time"]
		if typeof(time_value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(time_value)):
			return false
	if state.has("weather"):
		if typeof(state["weather"]) != TYPE_STRING or not VALID_WEATHER.has(state["weather"]):
			return false
	if state.has("settings"):
		var settings: Variant = state["settings"]
		if not settings is Dictionary:
			return false
		for key in DEFAULT_SETTINGS:
			if not settings.has(key):
				continue
			if typeof(settings[key]) != typeof(DEFAULT_SETTINGS[key]):
				return false
		if settings.has("resolution") and settings["resolution"] not in ["1280 x 720", "1366 x 768", "1600 x 900", "1920 x 1080"]:
			return false
		if settings.has("volume") and not (float(settings["volume"]) >= 0.0 and float(settings["volume"]) <= 1.0):
			return false
	return true

func _migrate_state(state: Dictionary) -> Dictionary:
	var migrated := state.duplicate(true)
	var schema := int(migrated.get("schema", 1))
	if schema == 1:
		migrated["schema"] = CURRENT_SCHEMA
		var settings: Dictionary = migrated.get("settings", {}).duplicate(true)
		for key in DEFAULT_SETTINGS:
			if not settings.has(key):
				settings[key] = DEFAULT_SETTINGS[key]
		migrated["settings"] = settings
	return migrated
