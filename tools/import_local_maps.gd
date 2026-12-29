extends SceneTree

# Run after the initial editor scan. Copy data only, never standalone scripts or UIDs.
const PACKAGES := {
	"tideway_keys": "urban_riding_Tideway_Keys",
	"liberty_city": "urban_riding_Liberty_City",
}

func _initialize() -> void:
	var installed := 0
	for id in PACKAGES:
		var definition := load("res://resources/maps/%s.tres" % id) as MapDefinition
		var source := find_source(definition.map_data_path.get_file(), PACKAGES[id])
		if source.is_empty():
			print("No source package found for ", id)
			continue
		var files := {
			definition.map_data_path: definition.data_sha256,
			definition.atlas_path: definition.atlas_sha256,
			definition.water_mask_path: definition.water_sha256,
		}
		for path: String in files:
			var src := source.path_join(path.get_file())
			if not FileAccess.file_exists(src) or FileAccess.get_sha256(src) != files[path]:
				push_error("Unexpected or missing source " + src)
				quit(1)
				return
			if FileAccess.file_exists(path) and FileAccess.get_sha256(path) != files[path]:
				push_error("Preserving modified local file " + path)
				quit(1)
				return
		var err := DirAccess.make_dir_recursive_absolute(definition.map_data_path.get_base_dir())
		if err == OK:
			for path: String in files:
				if not FileAccess.file_exists(path):
					err = DirAccess.copy_absolute(source.path_join(path.get_file()), path)
					if err != OK:
						break
		if err != OK or not definition.validate_files():
			push_error("Import failed for %s (%s)" % [id, error_string(err)])
			quit(1)
			return
		print("Verified local data for ", id)
		installed += 1
	quit(0 if installed > 0 else 1)

func find_source(filename: String, preferred: String) -> String:
	var dirs := DirAccess.get_directories_at("res://")
	dirs.insert(0, preferred)
	for dir in dirs:
		var folder := "res://".path_join(dir).path_join("map")
		if FileAccess.file_exists(folder.path_join(filename)):
			return folder
	return ""
