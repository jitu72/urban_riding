extends Control
class_name CityMinimap

var road_graph: Array[PackedVector3Array] = []
var player_position := Vector3.ZERO
var player_heading := Vector2(0, -1)
var zoom := 0.34
var map_bounds := Rect2(-600.0, -600.0, 1200.0, 1200.0)
var map_atlas: Texture2D
var full := false

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 4.0
	if map_atlas != null:
		if full:
			draw_texture_rect(map_atlas, Rect2(Vector2.ZERO, size), false)
			center = _world_to_map_screen(player_position)
		else:
			draw_rect(Rect2(Vector2.ZERO, size), Color("19333e"))
			var source_size := Vector2(288.0, 288.0)
			var source_origin := _world_to_map_uv(player_position) * Vector2(map_atlas.get_size()) - source_size * 0.5
			source_origin.x = clampf(source_origin.x, 0.0, maxf(0.0, map_atlas.get_width() - source_size.x))
			source_origin.y = clampf(source_origin.y, 0.0, maxf(0.0, map_atlas.get_height() - source_size.y))
			draw_texture_rect_region(
				map_atlas,
				Rect2(Vector2.ZERO, size),
				Rect2(source_origin, source_size)
			)
	elif full:
		draw_rect(Rect2(Vector2.ZERO, size), Color("10181c"))
		for route in road_graph:
			for index in range(1, route.size()):
				draw_line(
					_world_to_map_screen(route[index - 1]),
					_world_to_map_screen(route[index]),
					Color("849297"),
					2.3,
					true
				)
		center = _world_to_map_screen(player_position)
	else:
		draw_circle(center, radius, Color("10181c"))
		draw_arc(center, radius - 1.0, 0.0, TAU, 80, Color("526369"), 2.0, true)
		draw_arc(center, radius - 7.0, 0.0, TAU, 80, Color("27343a"), 1.0, true)
		for route in road_graph:
			if route.size() < 2:
				continue
			for index in range(route.size() - 1):
				var first: Vector3 = route[index]
				var second: Vector3 = route[index + 1]
				var relative_start := Vector2(first.x - player_position.x, first.z - player_position.z)
				var relative_end := Vector2(second.x - player_position.x, second.z - player_position.z)
				var clipped := _clip_segment(relative_start, relative_end, radius * 0.86 / zoom)
				if clipped.size() == 2:
					draw_line(
						center + clipped[0] * zoom,
						center + clipped[1] * zoom,
						Color("849297"),
						2.3,
						true
					)
	var heading := player_heading.normalized()
	var tip := center + heading * 11.0
	var side := Vector2(-heading.y, heading.x) * 6.5
	draw_colored_polygon(PackedVector2Array([tip, center - heading * 6.0 + side, center - heading * 6.0 - side]), Color("38c8b5"))
	draw_circle(center, 2.2, Color("f4f3e9"))

func _clip_segment(start: Vector2, finish: Vector2, radius: float) -> PackedVector2Array:
	var delta := finish - start
	var a := delta.length_squared()
	if a < 0.0001:
		return PackedVector2Array()
	var b := 2.0 * start.dot(delta)
	var c := start.length_squared() - radius * radius
	var discriminant := b * b - 4.0 * a * c
	if discriminant < 0.0:
		if c <= 0.0 and finish.length_squared() <= radius * radius:
			return PackedVector2Array([start, finish])
		return PackedVector2Array()
	var root := sqrt(discriminant)
	var enter := maxf(0.0, (-b - root) / (2.0 * a))
	var exit := minf(1.0, (-b + root) / (2.0 * a))
	if enter > exit:
		return PackedVector2Array()
	return PackedVector2Array([start + delta * enter, start + delta * exit])

func update_map(
	roads: Array[PackedVector3Array],
	position: Vector3,
	heading: Vector3,
	bounds: Rect2,
	atlas: Texture2D
) -> void:
	road_graph = roads
	player_position = position
	player_heading = Vector2(heading.x, heading.z)
	map_bounds = bounds
	map_atlas = atlas
	queue_redraw()

func _world_to_map_uv(position: Vector3) -> Vector2:
	return Vector2(
		(position.x - map_bounds.position.x) / maxf(map_bounds.size.x, 0.001),
		(position.z - map_bounds.position.y) / maxf(map_bounds.size.y, 0.001)
	)

func _world_to_map_screen(position: Vector3) -> Vector2:
	return _world_to_map_uv(position) * size

