extends RefCounted
class_name SaveManager

const SAVE_PATH := "user://urban_riding_profile.cfg"
const TEMP_PATH := "user://urban_riding_profile.tmp"
const BACKUP_PATH := "user://urban_riding_profile.bak"

func load_state() -> Dictionary:
	var config := ConfigFile.new()
	var error := config.load(SAVE_PATH)
	if error != OK:
		if error != ERR_FILE_NOT_FOUND:
			push_warning("Could not read urban_riding profile; using defaults: %s" % error_string(error))
		return {}
	var state: Dictionary = config.get_value("profile", "state", {})
	if not state is Dictionary or int(state.get("schema", 0)) != 1:
		push_warning("urban_riding save has an unsupported or invalid schema; using defaults.")
		return {}
	return state

func save_state(state: Dictionary) -> Error:
	var config := ConfigFile.new()
	var versioned_state := state.duplicate(true)
	versioned_state["schema"] = 1
	config.set_value("profile", "state", versioned_state)
	var error := config.save(TEMP_PATH)
	if error != OK:
		push_error("Could not write temporary urban_riding profile: %s" % error_string(error))
		return error

	var save_absolute := ProjectSettings.globalize_path(SAVE_PATH)
	var temp_absolute := ProjectSettings.globalize_path(TEMP_PATH)
	var backup_absolute := ProjectSettings.globalize_path(BACKUP_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(BACKUP_PATH):
			DirAccess.remove_absolute(backup_absolute)
		error = DirAccess.rename_absolute(save_absolute, backup_absolute)
		if error != OK:
			push_error("Could not preserve urban_riding profile backup: %s" % error_string(error))
			return error
	error = DirAccess.rename_absolute(temp_absolute, save_absolute)
	if error != OK:
		push_error("Could not finalize urban_riding profile: %s" % error_string(error))
		return error
	return OK

