extends "res://tools/import_local_maps.gd"

# Backwards-compatible single-package entry point.
func find_source(filename: String, preferred: String) -> String:
	if filename != "liberty.json":
		return ""
	return super.find_source(filename, preferred)
