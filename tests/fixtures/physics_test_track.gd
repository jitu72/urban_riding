extends Node3D

const ROAD_WIDTH := 8.0
const ROAD_THICKNESS := 0.18
const ROAD_CLEARANCE := 0.745

var road_points := PackedVector3Array([
	Vector3(0.0, 0.0, 45.0),
	Vector3(0.0, 0.0, -55.0),
	Vector3(0.0, 0.6, -100.0),
	Vector3(0.0, 1.8, -145.0),
	Vector3(0.0, 3.0, -190.0),
	Vector3(0.0, 3.6, -235.0),
	Vector3(0.0, 3.6, -285.0),
	Vector3(0.0, 3.0, -330.0),
	Vector3(0.0, 1.8, -375.0),
	Vector3(0.0, 0.6, -420.0),
	Vector3(0.0, 0.0, -465.0),
	Vector3(0.0, 0.0, -515.0),
	Vector3(0.0, 3.0, -555.0),
	Vector3(0.0, 6.0, -595.0),
	Vector3(0.0, 8.0, -635.0),
	Vector3(0.0, 8.0, -685.0),
	Vector3(0.0, 5.0, -725.0),
	Vector3(0.0, 2.0, -765.0),
	Vector3(0.0, 0.0, -805.0),
	Vector3(0.0, 0.0, -875.0),
])

var section_names := PackedStringArray([
	"Flat Asphalt",
	"First Incline",
	"Gradual Incline",
	"Ramp Transition",
	"Rising Slope",
	"Road Seam",
	"Gradual Decline",
	"Declining Slope",
	"Final Decline",
	"Level Transition",
	"Braking Approach",
	"Steep Hill Lower",
	"Steep Hill Upper",
	"Steep Hill Crest",
	"Steep Hill Top",
	"Downhill Transition",
	"Steep Hill Descent",
	"Valley Transition",
	"Braking Area",
])

func _ready() -> void:
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_color = Color("343a3c")
	asphalt.roughness = 0.94
	for index in range(road_points.size() - 1):
		_add_road_section(index, asphalt)
	_add_speed_bump(-845.0, 0.0)
	_add_curb()

func sample_surface_height(position: Vector3) -> float:
	var horizontal_position := Vector2(position.x, position.z)
	var nearest_distance := INF
	var nearest_height := 0.0
	for index in range(road_points.size() - 1):
		var start: Vector3 = road_points[index]
		var finish: Vector3 = road_points[index + 1]
		var horizontal_start := Vector2(start.x, start.z)
		var horizontal_line := Vector2(finish.x, finish.z) - horizontal_start
		var amount := clampf(
			(horizontal_position - horizontal_start).dot(horizontal_line) / maxf(horizontal_line.length_squared(), 0.0001),
			0.0,
			1.0
		)
		var projected := horizontal_start + horizontal_line * amount
		var distance := horizontal_position.distance_to(projected)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_height = lerpf(start.y, finish.y, amount)
	return nearest_height

func _add_road_section(index: int, asphalt: StandardMaterial3D) -> void:
	var start: Vector3 = road_points[index]
	var finish: Vector3 = road_points[index + 1]
	var direction := finish - start
	var horizontal_length := Vector2(direction.x, direction.z).length()
	var length := direction.length()
	var midpoint := (start + finish) * 0.5
	var yaw := atan2(direction.x, direction.z)
	var pitch := -atan2(direction.y, horizontal_length)
	var road := StaticBody3D.new()
	road.name = "PhysicsTrack_%s" % section_names[index].replace(" ", "")
	road.position = midpoint - Vector3.UP * ROAD_THICKNESS * 0.5
	road.rotation = Vector3(pitch, yaw, 0.0)
	road.collision_layer = 1
	road.collision_mask = 1
	var shape := BoxShape3D.new()
	shape.size = Vector3(ROAD_WIDTH, ROAD_THICKNESS, length)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	road.add_child(collision)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = shape.size
	visual.mesh = mesh
	visual.material_override = asphalt
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road.add_child(visual)
	add_child(road)

func _add_speed_bump(z_position: float, road_height: float) -> void:
	var bump := StaticBody3D.new()
	bump.name = "ControlledSuspensionBump"
	bump.position = Vector3(0.0, road_height + 0.07, z_position)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(ROAD_WIDTH, 0.14, 0.7)
	collision.shape = shape
	bump.add_child(collision)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = shape.size
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("d7b26a")
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bump.add_child(visual)
	add_child(bump)

func _add_curb() -> void:
	var curb := StaticBody3D.new()
	curb.name = "ShallowTestCurb"
	curb.position = Vector3(5.0, 0.08, 0.0)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.24, 0.16, 30.0)
	collision.shape = shape
	curb.add_child(collision)
	add_child(curb)
