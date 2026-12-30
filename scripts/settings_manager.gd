extends Node
## Persistent local settings manager (Input, Display, Audio, Gameplay).
## All camera, UI scale, control bindings, and audio settings stay strictly local per player.

signal settings_changed
signal bindings_changed
signal camera_changed
signal layout_changed

const SAVE_PATH := "user://sunbreak_settings.cfg"

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(640, 360),
	Vector2i(960, 540),
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
]

const REBIND_ACTIONS: Array[String] = [
	"move_left", "move_right", "move_up", "move_down",
	"shoot", "reload", "dash", "interact", "drop_weapon",
	"prev_weapon", "next_weapon",
	"weapon_1", "weapon_2", "weapon_3", "pause"
]

const ACTION_LABELS := {
	"move_left": "Move Left",
	"move_right": "Move Right",
	"move_up": "Move Up",
	"move_down": "Move Down",
	"shoot": "Fire",
	"reload": "Reload",
	"dash": "Dash",
	"interact": "Interact",
	"drop_weapon": "Drop Gun",
	"prev_weapon": "Prev Gun",
	"next_weapon": "Next Gun",
	"weapon_1": "Slot 1",
	"weapon_2": "Slot 2",
	"weapon_3": "Melee",
	"pause": "Pause",
}

# Input settings
var input_mode: String = "auto" # auto | keyboard | touch
var _detected_touch: bool = false
var mouse_sensitivity: float = 1.0
var vibration_enabled: bool = true

# Display settings
var resolution_idx: int = 2 # 1280x720 default
var fullscreen: bool = false
var camera_zoom: float = 1.0
var ui_scale: float = 1.0

# Separate Android/Mobile-only settings (NEVER affect Desktop!)
var android_camera_zoom: float = 1.70
var android_ui_scale: float = 1.15
var mobile_left_joy_mode: String = "classic"   # classic | move_only
var mobile_right_joy_mode: String = "classic"  # classic | dual_zone
var mobile_fire_threshold: float = 0.72        # 0.45..0.92 fraction of joystick radius

# Audio settings
var master_volume: float = 0.85
var sfx_volume: float = 0.9
var music_volume: float = 0.45
var muted: bool = false

# Gameplay / QoL settings
var screen_shake: float = 1.0
var show_damage_numbers: bool = true
var show_enemy_labels: bool = true
var auto_reload: bool = true
var show_laser_sight: bool = true
var show_hit_markers: bool = true

# Customizable HUD & touch layout (position offset from anchor, scale, opacity)
const LAYOUT_ELEMENTS: Array[String] = ["hud_stats", "minimap", "weapon_bar", "move_joy", "aim_joy", "fire_btn", "touch_btns"]
const DEFAULT_LAYOUT := {
	"hud_stats": {"anchor": "top_left", "ox": 8.0, "oy": 6.0, "scale": 1.0, "opacity": 1.0},
	"minimap": {"anchor": "top_right", "ox": -68.0, "oy": 6.0, "scale": 1.0, "opacity": 1.0},
	"weapon_bar": {"anchor": "center_bottom", "ox": -103.0, "oy": -50.0, "scale": 1.0, "opacity": 1.0},
	"move_joy": {"anchor": "bottom_left", "ox": 26.0, "oy": -104.0, "scale": 1.0, "opacity": 0.0},
	"aim_joy": {"anchor": "bottom_right", "ox": -106.0, "oy": -156.0, "scale": 1.0, "opacity": 0.0},
	"fire_btn": {"anchor": "bottom_right", "ox": -72.0, "oy": -118.0, "scale": 1.15, "opacity": 0.92},
	"touch_btns": {"anchor": "bottom_right", "ox": -206.0, "oy": -58.0, "scale": 1.0, "opacity": 1.0},
}
const DEFAULT_ANDROID_LAYOUT := {
	"hud_stats": {"anchor": "top_left", "ox": 8.0, "oy": 6.0, "scale": 1.65, "opacity": 1.0},
	"minimap": {"anchor": "top_right", "ox": -74.0, "oy": 8.0, "scale": 1.65, "opacity": 1.0},
	"weapon_bar": {"anchor": "center_bottom", "ox": -103.0, "oy": -54.0, "scale": 1.0, "opacity": 1.0},
	"move_joy": {"anchor": "bottom_left", "ox": 26.0, "oy": -112.0, "scale": 1.15, "opacity": 0.85},
	"aim_joy": {"anchor": "bottom_right", "ox": -164.0, "oy": -134.0, "scale": 1.10, "opacity": 0.82},
	"fire_btn": {"anchor": "bottom_right", "ox": -70.0, "oy": -114.0, "scale": 1.20, "opacity": 0.92},
	"touch_btns": {"anchor": "bottom_right", "ox": -202.0, "oy": -38.0, "scale": 0.95, "opacity": 0.95},
}
var hud_layout: Dictionary = {}

var _default_bindings: Dictionary = {}
var _save_dirty: bool = false
var _save_delay: float = 0.0

func _ready() -> void:
	_capture_defaults()
	_reset_layout_dict()
	load_settings()
	apply_display()
	apply_audio()
	_detected_touch = DisplayServer.is_touchscreen_available()

func _process(delta: float) -> void:
	if _save_dirty:
		_save_delay -= delta
		if _save_delay <= 0.0:
			save_settings()

func _notification(what: int) -> void:
	# Android can kill a backgrounded app, so write any pending change right away.
	if what == NOTIFICATION_APPLICATION_PAUSED:
		flush_pending_save()

func flush_pending_save() -> void:
	if _save_dirty:
		save_settings()

func save_settings_deferred(delay_s: float = 0.35) -> void:
	_save_dirty = true
	_save_delay = delay_s

func _capture_defaults() -> void:
	_default_bindings.clear()
	for action: String in REBIND_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var arr: Array = []
		for ev in InputMap.action_get_events(action):
			arr.append(ev.duplicate())
		_default_bindings[action] = arr

func _input(event: InputEvent) -> void:
	# Auto-detect ONLY when input_mode == "auto" — never override a manual selection!
	if input_mode != "auto":
		return
	# Phones are always touch. Flipping modes here rebuilt the Options tab mid-tap.
	if is_mobile_platform():
		return
	# A mouse event emulated from a touch is not a real mouse (e.g. web on phones).
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if not _detected_touch:
			_detected_touch = true
			emit_signal("settings_changed")
	elif event is InputEventKey and event.pressed:
		if _detected_touch:
			_detected_touch = false
			emit_signal("settings_changed")
	elif event is InputEventMouseButton and event.pressed:
		if _detected_touch:
			_detected_touch = false
			emit_signal("settings_changed")

func is_mobile_platform() -> bool:
	return OS.has_feature("android") or OS.has_feature("mobile")

func _get_active_default_layout() -> Dictionary:
	return DEFAULT_ANDROID_LAYOUT if is_mobile_platform() else DEFAULT_LAYOUT

func get_active_camera_zoom() -> float:
	return android_camera_zoom if is_mobile_platform() else camera_zoom

func get_safe_rect_px(vp_size: Vector2) -> Rect2:
	if not is_mobile_platform():
		return Rect2(Vector2.ZERO, vp_size)
	var win_sz: Vector2i = DisplayServer.window_get_size()
	var safe_win: Rect2i = DisplayServer.get_display_safe_area()
	if win_sz.x <= 0 or win_sz.y <= 0 or safe_win.size.x <= 0 or safe_win.size.y <= 0:
		return Rect2(Vector2(10.0, 6.0), Vector2(maxf(240.0, vp_size.x - 20.0), maxf(180.0, vp_size.y - 12.0)))
	var sx: float = vp_size.x / float(win_sz.x)
	var sy: float = vp_size.y / float(win_sz.y)
	var ml: float = clampf(float(safe_win.position.x) * sx, 0.0, 64.0)
	var mt: float = clampf(float(safe_win.position.y) * sy, 0.0, 32.0)
	var mr: float = clampf(float(win_sz.x - safe_win.end.x) * sx, 0.0, 64.0)
	var mb: float = clampf(float(win_sz.y - safe_win.end.y) * sy, 0.0, 32.0)
	# Guarantee small breathing margin on notched / gesture-bar phones
	ml = maxf(ml, 6.0)
	mr = maxf(mr, 6.0)
	mt = maxf(mt, 4.0)
	mb = maxf(mb, 4.0)
	var w: float = maxf(240.0, vp_size.x - ml - mr)
	var h: float = maxf(180.0, vp_size.y - mt - mb)
	return Rect2(Vector2(ml, mt), Vector2(w, h))

func is_touch_active() -> bool:
	if is_mobile_platform():
		if input_mode == "keyboard":
			return false
		return true
	if input_mode == "touch":
		return true
	if input_mode == "keyboard":
		return false
	return _detected_touch

func get_input_mode_label() -> String:
	if input_mode == "touch":
		return "Touch (Manual)"
	if input_mode == "keyboard":
		return "KB+Mouse (Manual)"
	return "Auto (%s)" % ("Touch" if _detected_touch else "KB+Mouse")

func set_input_mode(mode: String) -> void:
	if mode != "auto" and mode != "keyboard" and mode != "touch":
		return
	input_mode = mode
	save_settings()
	emit_signal("settings_changed")

func is_mobile_left_move_only() -> bool:
	return is_mobile_platform() and mobile_left_joy_mode == "move_only"

func is_mobile_right_dual_zone() -> bool:
	return is_mobile_platform() and mobile_right_joy_mode == "dual_zone"

func get_mobile_control_preset() -> String:
	if mobile_left_joy_mode == "move_only" and mobile_right_joy_mode == "dual_zone":
		return "new"
	if mobile_left_joy_mode == "classic" and mobile_right_joy_mode == "classic":
		return "classic"
	return "custom"

func set_mobile_control_preset(preset: String) -> void:
	if preset == "new":
		mobile_left_joy_mode = "move_only"
		mobile_right_joy_mode = "dual_zone"
	elif preset == "classic":
		mobile_left_joy_mode = "classic"
		mobile_right_joy_mode = "classic"
	else:
		return
	save_settings()
	emit_signal("settings_changed")

func set_mobile_left_joy_mode(mode: String) -> void:
	if mode != "classic" and mode != "move_only":
		return
	mobile_left_joy_mode = mode
	save_settings()
	emit_signal("settings_changed")

func set_mobile_right_joy_mode(mode: String) -> void:
	if mode != "classic" and mode != "dual_zone":
		return
	mobile_right_joy_mode = mode
	save_settings()
	emit_signal("settings_changed")

func set_mobile_fire_threshold(val: float) -> void:
	mobile_fire_threshold = clampf(val, 0.45, 0.92)
	save_settings_deferred()

func get_binding_label(action: String) -> String:
	if not InputMap.has_action(action):
		return "-"
	var evs: Array[InputEvent] = InputMap.action_get_events(action)
	if evs.is_empty():
		return "None"
	var first: InputEvent = evs[0]
	if first is InputEventKey:
		var kc: int = (first as InputEventKey).physical_keycode
		if kc == 0:
			kc = (first as InputEventKey).keycode
		return OS.get_keycode_string(kc)
	if first is InputEventMouseButton:
		var bi: int = (first as InputEventMouseButton).button_index
		match bi:
			MOUSE_BUTTON_LEFT: return "LMB"
			MOUSE_BUTTON_RIGHT: return "RMB"
			MOUSE_BUTTON_MIDDLE: return "MMB"
			MOUSE_BUTTON_WHEEL_UP: return "Wheel Up"
			MOUSE_BUTTON_WHEEL_DOWN: return "Wheel Dn"
			_: return "Mouse %d" % bi
	return first.as_text()

func rebind_action(action: String, event: InputEvent) -> bool:
	if not InputMap.has_action(action):
		return false
	var ev_dup: InputEvent = event.duplicate()
	if ev_dup is InputEventKey:
		var ke: InputEventKey = ev_dup as InputEventKey
		ke.pressed = false
		ke.echo = false
		# Keep physical_keycode for layout-consistent gaming controls
		if ke.physical_keycode == 0:
			ke.physical_keycode = ke.keycode
	elif ev_dup is InputEventMouseButton:
		(ev_dup as InputEventMouseButton).pressed = false
	else:
		return false

	# Prevent silent conflicting duplicate keys by swapping old event to conflicting action
	var old_events: Array[InputEvent] = InputMap.action_get_events(action)
	for other: String in REBIND_ACTIONS:
		if other == action or not InputMap.has_action(other):
			continue
		var other_evs: Array[InputEvent] = InputMap.action_get_events(other)
		for oe in other_evs:
			if _events_match(oe, ev_dup):
				InputMap.action_erase_event(other, oe)
				if not old_events.is_empty():
					InputMap.action_add_event(other, old_events[0].duplicate())
				break

	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, ev_dup)
	save_settings()
	emit_signal("bindings_changed")
	emit_signal("settings_changed")
	return true

func _events_match(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		var ka: int = (a as InputEventKey).physical_keycode if (a as InputEventKey).physical_keycode != 0 else (a as InputEventKey).keycode
		var kb: int = (b as InputEventKey).physical_keycode if (b as InputEventKey).physical_keycode != 0 else (b as InputEventKey).keycode
		return ka != 0 and ka == kb
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	return false

func reset_controls_to_default() -> void:
	for action: String in REBIND_ACTIONS:
		if not _default_bindings.has(action):
			continue
		InputMap.action_erase_events(action)
		var arr: Array = _default_bindings[action]
		for ev in arr:
			InputMap.action_add_event(action, (ev as InputEvent).duplicate())
	mouse_sensitivity = 1.0
	save_settings()
	emit_signal("bindings_changed")
	emit_signal("settings_changed")

func set_camera_zoom(z: float) -> void:
	if is_mobile_platform():
		android_camera_zoom = clampf(z, 1.0, 2.4)
	else:
		camera_zoom = clampf(z, 0.75, 1.8)
	save_settings_deferred()
	emit_signal("camera_changed")

func set_android_camera_zoom(z: float) -> void:
	android_camera_zoom = clampf(z, 1.0, 2.4)
	save_settings_deferred()
	emit_signal("camera_changed")

func reset_display_to_default() -> void:
	if is_mobile_platform():
		android_camera_zoom = 1.70
		android_ui_scale = 1.15
	else:
		resolution_idx = 2
		fullscreen = false
		camera_zoom = 1.0
		ui_scale = 1.0
	apply_display()
	save_settings()
	emit_signal("camera_changed")
	emit_signal("settings_changed")

func _reset_layout_dict() -> void:
	hud_layout.clear()
	var base: Dictionary = _get_active_default_layout()
	for id: String in LAYOUT_ELEMENTS:
		hud_layout[id] = (base[id] as Dictionary).duplicate(true)

func get_layout_item(id: String) -> Dictionary:
	if not hud_layout.has(id):
		var base: Dictionary = _get_active_default_layout()
		if base.has(id):
			hud_layout[id] = (base[id] as Dictionary).duplicate(true)
		else:
			return {"anchor": "center_bottom", "ox": 0.0, "oy": 0.0, "scale": 1.0, "opacity": 1.0}
	return hud_layout[id] as Dictionary

func get_layout_scale_bounds(id: String) -> Vector2:
	# Mobile HUD & Map sliders center at 165% (0.80..2.50 => midpoint 1.65).
	if is_mobile_platform() and (id == "hud_stats" or id == "minimap"):
		return Vector2(0.80, 2.50)
	return Vector2(0.65, 1.65)

func set_layout_item(id: String, ox: float, oy: float, scale_v: float, opacity_v: float) -> void:
	var item: Dictionary = get_layout_item(id).duplicate(true)
	var sb: Vector2 = get_layout_scale_bounds(id)
	item["ox"] = ox
	item["oy"] = oy
	item["scale"] = clampf(scale_v, sb.x, sb.y)
	item["opacity"] = clampf(opacity_v, 0.0, 1.0)
	hud_layout[id] = item
	emit_signal("layout_changed")

func reset_layout_to_default() -> void:
	_reset_layout_dict()
	save_settings()
	emit_signal("layout_changed")

func apply_display() -> void:
	if OS.has_feature("web") or is_mobile_platform():
		# Keep Android logical viewport intact so windows never clip off-screen!
		# Android HUD scaling is handled dynamically per-element via android_ui_scale & safe area.
		if is_mobile_platform():
			get_tree().root.content_scale_factor = 1.0
		else:
			get_tree().root.content_scale_factor = clampf(ui_scale, 0.8, 1.35)
		return
	var win: Window = get_window()
	if win == null:
		return
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var res: Vector2i = RESOLUTIONS[clampi(resolution_idx, 0, RESOLUTIONS.size() - 1)]
		DisplayServer.window_set_size(res)
		var screen_sz: Vector2i = DisplayServer.screen_get_size()
		if screen_sz.x > res.x and screen_sz.y > res.y:
			DisplayServer.window_set_position(Vector2i(floori(float(screen_sz.x - res.x) * 0.5), floori(float(screen_sz.y - res.y) * 0.5)))
	get_tree().root.content_scale_factor = clampf(ui_scale, 0.8, 1.35)

func apply_audio() -> void:
	if AudioManager != null:
		AudioManager.muted = muted
		AudioManager.set_bus_volume("Master", master_volume)
		AudioManager.set_bus_volume("SFX", sfx_volume)
		AudioManager.set_bus_volume("Music", music_volume)

func vibrate(duration_ms: int = 35) -> void:
	if not vibration_enabled:
		return
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		Input.vibrate_handheld(duration_ms)

func save_settings() -> void:
	_save_dirty = false
	_save_delay = 0.0
	var cfg := ConfigFile.new()
	cfg.set_value("input", "mode", input_mode)
	cfg.set_value("input", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("input", "vibration", vibration_enabled)

	cfg.set_value("display", "resolution_idx", resolution_idx)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "camera_zoom", camera_zoom)
	cfg.set_value("display", "ui_scale", ui_scale)

	cfg.set_value("android", "defaults_ver", 3)
	cfg.set_value("android", "camera_zoom", android_camera_zoom)
	cfg.set_value("android", "ui_scale", android_ui_scale)

	cfg.set_value("mobile_controls", "left_joy_mode", mobile_left_joy_mode)
	cfg.set_value("mobile_controls", "right_joy_mode", mobile_right_joy_mode)
	cfg.set_value("mobile_controls", "fire_threshold", mobile_fire_threshold)

	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "muted", muted)

	cfg.set_value("gameplay", "screen_shake", screen_shake)
	cfg.set_value("gameplay", "damage_numbers", show_damage_numbers)
	cfg.set_value("gameplay", "enemy_labels", show_enemy_labels)
	cfg.set_value("gameplay", "auto_reload", auto_reload)
	cfg.set_value("gameplay", "laser_sight", show_laser_sight)
	cfg.set_value("gameplay", "hit_markers", show_hit_markers)

	for action: String in REBIND_ACTIONS:
		var evs: Array[InputEvent] = InputMap.action_get_events(action)
		if evs.is_empty():
			cfg.set_value("bindings", action, "none")
		elif evs[0] is InputEventKey:
			var ke: InputEventKey = evs[0] as InputEventKey
			var kc: int = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
			cfg.set_value("bindings", action, "key:%d" % kc)
		elif evs[0] is InputEventMouseButton:
			cfg.set_value("bindings", action, "mouse:%d" % (evs[0] as InputEventMouseButton).button_index)

	var layout_sec: String = "android_layout" if is_mobile_platform() else "layout"
	for id: String in LAYOUT_ELEMENTS:
		var item: Dictionary = get_layout_item(id)
		cfg.set_value(layout_sec, id + "_ox", float(item.get("ox", 0.0)))
		cfg.set_value(layout_sec, id + "_oy", float(item.get("oy", 0.0)))
		cfg.set_value(layout_sec, id + "_scale", float(item.get("scale", 1.0)))
		cfg.set_value(layout_sec, id + "_opacity", float(item.get("opacity", 1.0)))
	cfg.save(SAVE_PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	input_mode = str(cfg.get_value("input", "mode", "auto"))
	mouse_sensitivity = clampf(float(cfg.get_value("input", "mouse_sensitivity", 1.0)), 0.4, 2.0)
	vibration_enabled = bool(cfg.get_value("input", "vibration", true))

	resolution_idx = clampi(int(cfg.get_value("display", "resolution_idx", 2)), 0, RESOLUTIONS.size() - 1)
	fullscreen = bool(cfg.get_value("display", "fullscreen", false))
	camera_zoom = clampf(float(cfg.get_value("display", "camera_zoom", 1.0)), 0.75, 1.8)
	ui_scale = clampf(float(cfg.get_value("display", "ui_scale", 1.0)), 0.8, 1.35)

	var ad_ver: int = int(cfg.get_value("android", "defaults_ver", 1))
	if ad_ver < 2:
		android_camera_zoom = 1.70
		android_ui_scale = 1.15
	else:
		android_camera_zoom = clampf(float(cfg.get_value("android", "camera_zoom", 1.70)), 1.0, 2.4)
		android_ui_scale = clampf(float(cfg.get_value("android", "ui_scale", 1.15)), 0.85, 1.40)

	var l_mode: String = str(cfg.get_value("mobile_controls", "left_joy_mode", "classic"))
	var r_mode: String = str(cfg.get_value("mobile_controls", "right_joy_mode", "classic"))
	if l_mode == "move_only" or r_mode == "dual_zone":
		mobile_left_joy_mode = "move_only"
		mobile_right_joy_mode = "dual_zone"
	else:
		mobile_left_joy_mode = "classic"
		mobile_right_joy_mode = "classic"
	mobile_fire_threshold = clampf(float(cfg.get_value("mobile_controls", "fire_threshold", 0.72)), 0.45, 0.92)

	master_volume = clampf(float(cfg.get_value("audio", "master", 0.85)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx", 0.9)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music", 0.45)), 0.0, 1.0)
	muted = bool(cfg.get_value("audio", "muted", false))

	screen_shake = clampf(float(cfg.get_value("gameplay", "screen_shake", 1.0)), 0.0, 1.0)
	show_damage_numbers = bool(cfg.get_value("gameplay", "damage_numbers", true))
	show_enemy_labels = bool(cfg.get_value("gameplay", "enemy_labels", true))
	auto_reload = bool(cfg.get_value("gameplay", "auto_reload", true))
	show_laser_sight = bool(cfg.get_value("gameplay", "laser_sight", true))
	show_hit_markers = bool(cfg.get_value("gameplay", "hit_markers", true))

	for action: String in REBIND_ACTIONS:
		if not cfg.has_section_key("bindings", action):
			continue
		var raw: String = str(cfg.get_value("bindings", action, ""))
		if raw.begins_with("key:"):
			var kc: int = int(raw.substr(4))
			if kc > 0:
				var ke := InputEventKey.new()
				ke.keycode = kc as Key
				ke.physical_keycode = kc as Key
				InputMap.action_erase_events(action)
				InputMap.action_add_event(action, ke)
		elif raw.begins_with("mouse:"):
			var bi: int = int(raw.substr(6))
			if bi > 0:
				var mb := InputEventMouseButton.new()
				mb.button_index = bi as MouseButton
				InputMap.action_erase_events(action)
				InputMap.action_add_event(action, mb)

	var layout_sec: String = "android_layout" if is_mobile_platform() else "layout"
	var base: Dictionary = _get_active_default_layout()
	for id: String in LAYOUT_ELEMENTS:
		var def: Dictionary = base[id] as Dictionary
		if is_mobile_platform() and (ad_ver < 2 or (ad_ver < 3 and (id == "hud_stats" or id == "minimap" or id == "weapon_bar"))):
			hud_layout[id] = def.duplicate(true)
			continue
		var sb: Vector2 = get_layout_scale_bounds(id)
		var ox: float = float(cfg.get_value(layout_sec, id + "_ox", float(def["ox"])))
		var oy: float = float(cfg.get_value(layout_sec, id + "_oy", float(def["oy"])))
		var sc: float = clampf(float(cfg.get_value(layout_sec, id + "_scale", float(def["scale"]))), sb.x, sb.y)
		var op: float = clampf(float(cfg.get_value(layout_sec, id + "_opacity", float(def["opacity"]))), 0.0, 1.0)
		hud_layout[id] = {"anchor": str(def["anchor"]), "ox": ox, "oy": oy, "scale": sc, "opacity": op}
