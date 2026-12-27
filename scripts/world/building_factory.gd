extends RefCounted
class_name BuildingFactory

const SHELL_COLORS: Array[Color] = [
	Color("6e7980"), Color("b19c80"), Color("8b6c61"),
	Color("68838a"), Color("a5a9a2"), Color("887b70"),
]
const GLASS_COLORS: Array[Color] = [
	Color("294651"), Color("3c6370"), Color("6c898b"),
	Color("273844"), Color("b4915c"), Color("87928d"),
]

static func create_building(width: float, depth: float, floors: int, style: int, seed: int) -> StaticBody3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var floor_height := 3.45 if floors > 4 else 3.05
	var height := float(floors) * floor_height + 1.0
	var shell := SHELL_COLORS[style % SHELL_COLORS.size()]
	var glass := GLASS_COLORS[(style * 3 + seed % 5) % GLASS_COLORS.size()]
	var mesh_builder := SurfaceTool.new()
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(mesh_builder, Vector3(0, height * 0.5, 0), Vector3(width, height, depth), shell)
	_add_box(mesh_builder, Vector3(0, 0.48, 0), Vector3(width + 0.35, 0.34, depth + 0.32), shell.darkened(0.27))
	_add_box(mesh_builder, Vector3(0, height - 0.25, 0), Vector3(width + 0.22, 0.42, depth + 0.22), shell.lightened(0.13))

	var windows_across: int = maxi(2, int(width / 3.2))
	var window_width := minf(1.7, width / float(windows_across + 1) * 0.68)
	var window_height := 1.28 if floor_height > 3.2 else 1.08
	for floor_index in range(1, floors):
		var y := 0.95 + float(floor_index) * floor_height
		for column in range(windows_across):
			var x := -width * 0.5 + width * (float(column) + 1.0) / float(windows_across + 1)
			var window_color := glass.lightened(0.12) if rng.randf() < 0.14 else glass
			_add_window(mesh_builder, Vector3(x, y, -depth * 0.5 - 0.035), window_width, window_height, window_color, false)
			_add_window(mesh_builder, Vector3(x, y, depth * 0.5 + 0.035), window_width, window_height, window_color, false)

		var side_windows: int = maxi(2, int(depth / 3.5))
		for column in range(side_windows):
			var z := -depth * 0.5 + depth * (float(column) + 1.0) / float(side_windows + 1)
			_add_window(mesh_builder, Vector3(-width * 0.5 - 0.035, y, z), window_width * 0.86, window_height, glass, true)
			_add_window(mesh_builder, Vector3(width * 0.5 + 0.035, y, z), window_width * 0.86, window_height, glass, true)

		_add_box(mesh_builder, Vector3(0, y - floor_height * 0.47, -depth * 0.5 - 0.10), Vector3(width, 0.12, 0.18), shell.lightened(0.22))
		if style % 3 == 0:
			for balcony_column in range(0, windows_across, 2):
				var balcony_x := -width * 0.5 + width * (float(balcony_column) + 1.0) / float(windows_across + 1)
				_add_box(mesh_builder, Vector3(balcony_x, y - 0.7, -depth * 0.5 - 0.38), Vector3(window_width * 1.25, 0.10, 0.68), shell.lightened(0.24))
				_add_box(mesh_builder, Vector3(balcony_x, y - 0.32, -depth * 0.5 - 0.66), Vector3(window_width * 1.15, 0.08, 0.06), Color("929c9b"))

	# Ground-floor glazing, masonry piers, and a visible entrance.
	var storefront_color := Color("244953")
	var shop_count: int = maxi(1, int(width / 5.2))
	for shop in range(shop_count):
		var shop_x := -width * 0.5 + width * (float(shop) + 0.5) / float(shop_count)
		var shop_width := width / float(shop_count) * 0.74
		_add_box(mesh_builder, Vector3(shop_x, 1.45, -depth * 0.5 - 0.055), Vector3(shop_width, 1.95, 0.07), storefront_color)
		_add_box(mesh_builder, Vector3(shop_x, 2.48, -depth * 0.5 - 0.12), Vector3(shop_width + 0.32, 0.28, 0.18), Color("38c8b5") if style % 2 == 0 else Color("e6ad58"))
		_add_box(mesh_builder, Vector3(shop_x, 0.54, -depth * 0.5 - 0.10), Vector3(shop_width + 0.12, 0.12, 0.18), Color("c2b9a2"))
	_add_box(mesh_builder, Vector3(0, 1.25, -depth * 0.5 - 0.16), Vector3(0.22, 2.2, 0.34), shell.darkened(0.24))

	# Roof parapet, vents, and a restrained rooftop utility cluster.
	_add_box(mesh_builder, Vector3(0, height - 0.02, -depth * 0.5), Vector3(width + 0.32, 0.35, 0.30), shell.lightened(0.18))
	_add_box(mesh_builder, Vector3(width * 0.24, height + 0.62, depth * 0.14), Vector3(width * 0.30, 1.20, depth * 0.28), shell.darkened(0.13))
	_add_box(mesh_builder, Vector3(-width * 0.28, height + 0.22, depth * 0.18), Vector3(1.25, 0.34, 1.15), Color("69767a"))

	mesh_builder.generate_normals()
	var building_mesh := mesh_builder.commit()
	var facade_material := StandardMaterial3D.new()
	facade_material.vertex_color_use_as_albedo = true
	facade_material.roughness = 0.76

	var building := StaticBody3D.new()
	building.name = "Building_%d" % seed
	var visual := MeshInstance3D.new()
	visual.name = "DetailedFacade"
	visual.mesh = building_mesh
	visual.material_override = facade_material
	building.add_child(visual)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, depth)
	collision.shape = shape
	collision.position.y = height * 0.5
	building.add_child(collision)
	building.set_meta("floors", floors)
	return building

static func _add_window(
	builder: SurfaceTool,
	center: Vector3,
	width: float,
	height: float,
	glass: Color,
	side_facing: bool
) -> void:
	var frame := Color("344149")
	if side_facing:
		_add_box(builder, center, Vector3(0.11, height + 0.12, width + 0.12), frame)
		_add_box(builder, center, Vector3(0.13, height - 0.10, width - 0.10), glass)
		_add_box(builder, center + Vector3(0.08, 0, 0), Vector3(0.16, height, 0.045), frame)
	else:
		_add_box(builder, center, Vector3(width + 0.12, height + 0.12, 0.11), frame)
		_add_box(builder, center, Vector3(width - 0.10, height - 0.10, 0.13), glass)
		_add_box(builder, center + Vector3(0, 0, -0.08), Vector3(0.045, height, 0.16), frame)
		_add_box(builder, center + Vector3(0, -height * 0.12, -0.08), Vector3(width, 0.035, 0.16), frame.lightened(0.18))

static func _add_box(builder: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var half := size * 0.5
	var v := [
		center + Vector3(-half.x, -half.y, -half.z),
		center + Vector3(half.x, -half.y, -half.z),
		center + Vector3(half.x, half.y, -half.z),
		center + Vector3(-half.x, half.y, -half.z),
		center + Vector3(-half.x, -half.y, half.z),
		center + Vector3(half.x, -half.y, half.z),
		center + Vector3(half.x, half.y, half.z),
		center + Vector3(-half.x, half.y, half.z),
	]
	var faces := [
		[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7],
		[1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0],
	]
	for face in faces:
		var a: Vector3 = v[face[0]]
		var b: Vector3 = v[face[1]]
		var c: Vector3 = v[face[2]]
		var d: Vector3 = v[face[3]]
		for point in [a, b, c, a, c, d]:
			builder.set_color(color)
			builder.add_vertex(point)

