extends CanvasLayer
class_name DrivingHud

signal action_requested(action: String)
signal paint_requested(color: Color)
signal settings_requested(settings: Dictionary)

const UI_BG := Color("101418")
const PANEL_BG := Color("192127")
const PRIMARY := Color("f2f4f3")
const SECONDARY := Color("a4afb5")
const ACCENT := Color("38c8b5")
const AMBER := Color("ffab40")
const DEFAULT_SETTINGS := {
	"metric": true,
	"cycle": true,
	"shake": true,
	"fullscreen": false,
	"resolution": "1600 x 900",
	"volume": 0.8,
}

var _root: Control
var _gameplay_layer: Control
var _page_layer: Control
var _speed_label: Label
var _gear_label: Label
var _rpm_label: Label
var _district_label: Label
var _time_label: Label
var _weather_label: Label
var _hint_label: Label
var _attribution_label: Label
var _minimap: CityMinimap
var _save_label: Label
var _debug_label: Label
var debug_visible := false
var _page_content: VBoxContainer
var _settings: Dictionary = {
	"metric": true,
	"cycle": true,
	"shake": true,
	"fullscreen": false,
	"resolution": "1600 x 900",
	"volume": 0.8,
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_build_gameplay_hud()

func show_main_menu(map_name: String = "PORT ASTER") -> void:
	_show_gameplay(false)
	_show_page("URBAN RIDING", map_name + "  /  FREE-ROAM DRIVING", [
		["FREE DRIVE", "free_drive"],
		["CHANGE MAP", "map_select"],
		["GARAGE", "garage"],
		["SETTINGS", "settings"],
		["CREDITS", "credits"],
		["EXIT", "exit"],
	])
	_add_page_footer("0.1.0  |  OFFLINE SINGLE-PLAYER")

func show_pause_menu(map_name: String = "PORT ASTER") -> void:
	_show_gameplay(true)
	_show_page("PAUSED", map_name, [
		["RESUME", "resume"],
		["MAP", "map"],
		["CHANGE MAP", "map_select"],
		["GARAGE", "garage"],
		["RESET VEHICLE", "reset"],
		["CHANGE TIME", "time"],
		["CHANGE WEATHER", "weather"],
		["SETTINGS", "settings"],
		["SAVE DRIVE", "save"],
		["MAIN MENU", "main_menu"],
	])

func show_garage() -> void:
	_show_page("GARAGE", "ASTER C100  /  COMPACT SPORT", [])
	var palette := [
		Color("f2f4f3"), Color("171b20"), Color("89949b"), Color("4a74a4"),
		Color("a83b3b"), Color("4b806c"), Color("d2b64b"), Color("e57d3d"),
		Color("38c8b5"),
	]
	_add_page_text("Paint selection", SECONDARY, 17)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_page_content.add_child(row)
	for color in palette:
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(38, 38)
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(19)
		swatch.add_theme_stylebox_override("normal", style)
		swatch.add_theme_stylebox_override("hover", style)
		swatch.add_theme_stylebox_override("pressed", style)
		swatch.pressed.connect(func() -> void: paint_requested.emit(color))
		row.add_child(swatch)
	_add_page_text("A lightweight front-wheel-drive hatchback.\nResponsive city steering • 165 km/h target speed", SECONDARY, 16)
	_add_page_button("CONFIRM AND RETURN", "resume")
	_add_page_button("BACK", "back")

func show_settings() -> void:
	_show_page("SETTINGS", "DISPLAY  /  HANDLING  /  ACCESSIBILITY", [])
	_add_setting_toggle("Metric units", "metric", "KM/H", "MPH")
	_add_setting_toggle("24-minute day cycle", "cycle", "ON", "OFF")
	_add_setting_toggle("Camera shake", "shake", "ON", "OFF")
	_add_setting_toggle("Fullscreen", "fullscreen", "ON", "OFF")
	var resolution_button := _make_button("Resolution: " + String(_settings["resolution"]))
	resolution_button.pressed.connect(func() -> void:
		_settings["resolution"] = "1920 x 1080" if _settings["resolution"] == "1600 x 900" else "1600 x 900"
		show_settings()
		_emit_settings()
	)
	_page_content.add_child(resolution_button)
	var volume_row := HBoxContainer.new()
	var volume_label := _make_label("Master volume", 16, SECONDARY)
	var volume := HSlider.new()
	volume.min_value = 0.0
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = float(_settings["volume"])
	volume.value_changed.connect(func(value: float) -> void:
		_settings["volume"] = value
		_emit_settings()
	)
	volume_row.add_child(volume_label)
	volume_row.add_child(volume)
	_page_content.add_child(volume_row)
	_add_page_button("BACK", "back")

func show_map(
	map_name: String,
	roads: Array[PackedVector3Array],
	player_position: Vector3,
	heading: Vector3,
	map_bounds: Rect2,
	map_atlas: Texture2D
) -> void:
	_show_page(map_name, "CITY MAP  /  NORTH UP", [])
	var map := CityMinimap.new()
	map.custom_minimum_size = Vector2(500, 300)
	map.full = true
	map.update_map(roads, player_position, heading, map_bounds, map_atlas)
	_page_content.add_child(map)
	_add_page_button("CLOSE MAP", "close_map")

func show_map_selector(map_options: Array[Dictionary], active_map_id: StringName, from_pause: bool) -> void:
	var return_label := "Return to pause menu" if from_pause else "Return to main menu"
	_show_page("SELECT MAP", "MAPS SAVE THEIR VEHICLE STATE INDEPENDENTLY", [])
	for option in map_options:
		var map_id := String(option["id"])
		var label := String(option["name"])
		if map_id == String(active_map_id):
			label += "  •  CURRENT"
		_add_page_button(label, "switch_map:" + map_id)
	_add_page_button(return_label, "map_select_back")

func show_credits() -> void:
	_show_page("CREDITS", "AN ORIGINAL CITY. A NEW WAY TO DRIVE.", [])
	_add_page_text("Created for urban_riding.\nThe city, vehicle geometry, materials and code in this initial vertical slice are generated in Godot.\nHatirjheel geography © OpenStreetMap contributors, adapted under ODbL 1.0.\nOpenLiberty informed broad technical research only; no source files or game assets were copied.", SECONDARY, 16)
	_add_page_button("BACK", "back")

func set_telemetry(speed_kmh: float, rpm: float, gear: String) -> void:
	if not is_instance_valid(_speed_label):
		return
	var displayed_speed := speed_kmh if bool(_settings["metric"]) else speed_kmh * 0.621371
	var units := "KM/H" if bool(_settings["metric"]) else "MPH"
	_speed_label.text = "%03d  %s" % [roundi(displayed_speed), units]
	_gear_label.text = "GEAR  %s" % gear
	_rpm_label.text = "ENGINE  %04d RPM" % roundi(rpm)

func set_location(district: String, time_hours: float, weather: String) -> void:
	if is_instance_valid(_district_label):
		_district_label.text = district
	if is_instance_valid(_time_label):
		_time_label.text = "%02d:%02d" % [int(time_hours), int(fposmod(time_hours * 60.0, 60.0))]
	if is_instance_valid(_weather_label):
		_weather_label.text = weather

func set_map_attribution(map_id: StringName) -> void:
	if is_instance_valid(_attribution_label):
		_attribution_label.visible = map_id == &"hatirjheel_dhaka"

func set_map(
	roads: Array[PackedVector3Array],
	position: Vector3,
	heading: Vector3,
	map_bounds: Rect2,
	map_atlas: Texture2D
) -> void:
	if is_instance_valid(_minimap):
		_minimap.update_map(roads, position, heading, map_bounds, map_atlas)

func set_playing(playing: bool) -> void:
	_show_gameplay(playing)
	_page_layer.visible = false

func set_saved(message: String) -> void:
	if is_instance_valid(_save_label):
		_save_label.text = message
		_save_label.visible = true
		get_tree().create_timer(2.0, true, false, true).timeout.connect(func() -> void:
			if is_instance_valid(_save_label):
				_save_label.visible = false
		)

func toggle_debug() -> void:
	debug_visible = not debug_visible
	if is_instance_valid(_debug_label):
		_debug_label.visible = debug_visible

func set_debug_stats(text_value: String) -> void:
	if is_instance_valid(_debug_label) and debug_visible:
		_debug_label.text = text_value

func get_settings() -> Dictionary:
	return _settings.duplicate(true)

func restore_settings(settings: Dictionary, reset_to_defaults: bool = false) -> void:
	if reset_to_defaults:
		_settings = DEFAULT_SETTINGS.duplicate(true)
	for key in _settings:
		if settings.has(key) and typeof(settings[key]) == typeof(_settings[key]):
			_settings[key] = settings[key]
	if _settings["resolution"] not in ["1600 x 900", "1920 x 1080"]:
		_settings["resolution"] = "1600 x 900"
	_settings["volume"] = clampf(float(_settings["volume"]), 0.0, 1.0)
	_emit_settings()

func _build_gameplay_hud() -> void:
	_gameplay_layer = Control.new()
	_gameplay_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_gameplay_layer)
	_gameplay_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap = CityMinimap.new()
	_minimap.position = Vector2(42, -252)
	_minimap.anchor_top = 1.0
	_minimap.anchor_bottom = 1.0
	_minimap.custom_minimum_size = Vector2(218, 218)
	_gameplay_layer.add_child(_minimap)
	_attribution_label = _anchored_label(
		"© OpenStreetMap contributors  /  ODbL 1.0",
		Vector2(0.0, 1.0),
		Vector2(0.0, 1.0),
		Vector2(36, -26),
		Vector2(360, -4),
		10,
		SECONDARY
	)
	_attribution_label.visible = false
	_gameplay_layer.add_child(_attribution_label)

	_district_label = _anchored_label("CENTRAL HEIGHTS", Vector2(0.5, 0.0), Vector2(0.5, 0.0), Vector2(-270, 34), Vector2(270, 68), 22, PRIMARY)
	_gameplay_layer.add_child(_district_label)
	_time_label = _anchored_label("16:24", Vector2(1.0, 0.0), Vector2(1.0, 0.0), Vector2(-180, 34), Vector2(-38, 72), 20, PRIMARY)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gameplay_layer.add_child(_time_label)
	_weather_label = _anchored_label("CLEAR", Vector2(1.0, 0.0), Vector2(1.0, 0.0), Vector2(-180, 70), Vector2(-38, 106), 14, SECONDARY)
	_weather_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gameplay_layer.add_child(_weather_label)

	var speed_panel := PanelContainer.new()
	speed_panel.anchor_left = 1.0
	speed_panel.anchor_top = 1.0
	speed_panel.anchor_right = 1.0
	speed_panel.anchor_bottom = 1.0
	speed_panel.offset_left = -360
	speed_panel.offset_top = -184
	speed_panel.offset_right = -34
	speed_panel.offset_bottom = -34
	speed_panel.add_theme_stylebox_override("panel", _panel_style(0.88))
	_gameplay_layer.add_child(speed_panel)
	var speed_box := VBoxContainer.new()
	speed_box.alignment = BoxContainer.ALIGNMENT_END
	speed_box.add_theme_constant_override("separation", 2)
	speed_panel.add_child(speed_box)
	_speed_label = _make_label("000  KM/H", 38, PRIMARY)
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_box.add_child(_speed_label)
	_gear_label = _make_label("GEAR  1", 16, ACCENT)
	_gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_box.add_child(_gear_label)
	_rpm_label = _make_label("ENGINE  0850 RPM", 13, SECONDARY)
	_rpm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_box.add_child(_rpm_label)
	_hint_label = _anchored_label("WASD DRIVE   •   SPACE HANDBRAKE   •   C CAMERA   •   ESC PAUSE", Vector2(0.5, 1.0), Vector2(0.5, 1.0), Vector2(-360, -42), Vector2(360, -12), 13, SECONDARY)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gameplay_layer.add_child(_hint_label)
	_save_label = _anchored_label("SAVED", Vector2(0.5, 0.0), Vector2(0.5, 0.0), Vector2(-100, 92), Vector2(100, 126), 16, ACCENT)
	_save_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_label.visible = false
	_gameplay_layer.add_child(_save_label)
	_debug_label = _anchored_label("PERFORMANCE", Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(36, 34), Vector2(520, 510), 14, PRIMARY)
	_debug_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_debug_label.visible = false
	_gameplay_layer.add_child(_debug_label)

	_page_layer = Control.new()
	_page_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_layer.visible = false
	_page_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_page_layer)

func _show_page(title: String, subtitle: String, actions: Array) -> void:
	if not is_instance_valid(_page_layer):
		return
	_page_layer.visible = true
	for child in _page_layer.get_children():
		child.queue_free()
	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.035, 0.055, 0.07, 0.66)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_page_layer.add_child(scrim)
	var panel := PanelContainer.new()
	panel.position = Vector2(105, 86)
	panel.custom_minimum_size = Vector2(490, 0)
	panel.add_theme_stylebox_override("panel", _panel_style(0.97))
	_page_layer.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 31)
	panel.add_child(margin)
	_page_content = VBoxContainer.new()
	_page_content.add_theme_constant_override("separation", 13)
	margin.add_child(_page_content)
	var logo := _make_label(title, 35, PRIMARY)
	_page_content.add_child(logo)
	var sub := _make_label(subtitle, 13, ACCENT)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page_content.add_child(sub)
	var divider := ColorRect.new()
	divider.custom_minimum_size.y = 2
	divider.color = Color("38c8b5")
	_page_content.add_child(divider)
	for action in actions:
		_add_page_button(String(action[0]), String(action[1]))

func _add_page_button(text_value: String, action: String) -> void:
	var button := _make_button(text_value)
	button.pressed.connect(func() -> void: action_requested.emit(action))
	_page_content.add_child(button)

func _add_page_text(text_value: String, color: Color, font_size: int) -> void:
	var label := _make_label(text_value, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page_content.add_child(label)

func _add_page_footer(text_value: String) -> void:
	_add_page_text(text_value, SECONDARY, 12)

func _add_setting_toggle(label_text: String, key: String, on_text: String, off_text: String) -> void:
	var current := bool(_settings[key])
	var button := _make_button("%s: %s" % [label_text, on_text if current else off_text])
	button.pressed.connect(func() -> void:
		_settings[key] = not bool(_settings[key])
		show_settings()
		_emit_settings()
	)
	_page_content.add_child(button)

func _emit_settings() -> void:
	settings_requested.emit(_settings.duplicate(true))

func _show_gameplay(visible_value: bool) -> void:
	if is_instance_valid(_gameplay_layer):
		_gameplay_layer.visible = visible_value

func _make_button(text_value: String) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(0, 48)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", PRIMARY)
	button.add_theme_color_override("font_hover_color", ACCENT)
	button.add_theme_stylebox_override("normal", _button_style(Color("222d33")))
	button.add_theme_stylebox_override("hover", _button_style(Color("293a40")))
	button.add_theme_stylebox_override("pressed", _button_style(Color("1d4b4d")))
	return button

func _make_label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _anchored_label(
	text_value: String,
	anchor_left: Vector2,
	anchor_right: Vector2,
	offset_left: Vector2,
	offset_right: Vector2,
	font_size: int,
	color: Color
) -> Label:
	var label := _make_label(text_value, font_size, color)
	label.anchor_left = anchor_left.x
	label.anchor_top = anchor_left.y
	label.anchor_right = anchor_right.x
	label.anchor_bottom = anchor_right.y
	label.offset_left = offset_left.x
	label.offset_top = offset_left.y
	label.offset_right = offset_right.x
	label.offset_bottom = offset_right.y
	return label

func _panel_style(alpha: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(PANEL_BG.r, PANEL_BG.g, PANEL_BG.b, alpha)
	style.border_color = Color(0.22, 0.31, 0.34, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	return style

func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(5)
	style.content_margin_left = 14
	return style

