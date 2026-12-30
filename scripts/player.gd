extends CharacterBody2D
class_name Player
## Mini Militia-style player controller with 3-slot loadout, empty-slot warning,
## character & colour customization, PvP hit/melee sync, and reliable real-time
## LAN movement synchronization routed through NetworkManager.

signal damaged(amount: int, pos: Vector2, source: String)
signal died(source: String)
signal interact_requested
signal drop_requested(weapon_id: String, mag: int, reserve: int, dir: Vector2, pos: Vector2)
signal fired_projectile(proj: Projectile)
signal hit_enemy(is_kill: bool)
signal weapon_state_changed(weapon_id: String)
signal firing_visual_pulse(recoil_strength: float)

const PROJ_SCENE := preload("res://scenes/projectile.tscn")

@export var peer_id: int = 1
@export var is_remote: bool = false
@export var hero_id_override: String = ""
@export var player_color_idx_override: int = 0
@export var player_label: String = "Ranger"

var touch_move: Vector2 = Vector2.ZERO
var touch_aim: Vector2 = Vector2.ZERO
var touch_firing: bool = false
var touch_fire_btn_held: bool = false

var _aim_angle: float = 0.0
var _dash_timer: float = 0.0
var _dash_cd: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _invuln_timer: float = 0.0
var _respawn_tween: Tween = null
var _fire_timer: float = 0.0
var _melee_cd: float = 0.0
var _melee_cd_duration: float = 0.0
var _remote_melee_cd: float = 0.0
var _remote_melee_cd_dur: float = 0.0
var _reload_timer: float = 0.0
var _reload_duration: float = 0.0
var _walk_phase: float = 0.0
var _recoil: float = 0.0
var _swing_timer: float = 0.0
var _muzzle_timer: float = 0.0
var _is_dead: bool = false

# Remote timestamped snapshot interpolation state
var _remote_weapon: String = "pistol"
var _remote_target_pos: Vector2 = Vector2.ZERO
var _remote_vel: Vector2 = Vector2.ZERO
var _remote_moving: bool = false
var _remote_dashing: bool = false
var _remote_snaps: Array = []       # Sorted by sender_t: [{"t": float, "pos": Vector2, "vel": Vector2, "ang": float}]
var _remote_last_seq: int = -1
var _remote_clock_offset: float = 0.0
var _remote_clock_init: bool = false
var _remote_last_recv_t: float = 0.0
var _remote_jitter_ema: float = 0.015
var _remote_interp_delay: float = 0.075
var _remote_expected_dt: float = 0.034
var _remote_render_pos: Vector2 = Vector2.ZERO
var _sync_accum: float = 0.0
var _sync_seq: int = 0
var _last_sync_heartbeat: float = 0.0
var _last_sent_pos: Vector2 = Vector2(-9999, -9999)
var _last_sent_ang: float = -999.0
var _last_sent_wid: String = ""
var _last_sent_dead: bool = false
var _last_sent_dsh: bool = false
var _last_sent_moving: bool = false
var _last_sent_hpr: float = -1.0

var _muzzle_flash: Polygon2D = null
var _laser_line: Line2D = null
var _aim_guide: Line2D = null
var _slash_arc: Polygon2D = null
var _name_tag: Label = null
var _hp_bg: ColorRect = null
var _hp_fill: ColorRect = null

@onready var sprite: Sprite2D = $Sprite2D
@onready var gun_pivot: Node2D = $GunPivot
@onready var gun_sprite: Sprite2D = $GunPivot/GunSprite
@onready var pickup_area: Area2D = $PickupArea

func _ready() -> void:
	collision_layer = 2 # Layer 2: Player
	collision_mask = 1 | 128 | (2 if GameState.is_pvp_mode else 4) # World, solid blades (128), plus players (PvP) or enemies (SP)
	pickup_area.collision_layer = 2
	pickup_area.collision_mask = 8 # Layer 4: Pickups
	_remote_target_pos = global_position
	if not is_remote:
		add_to_group("player")
	add_to_group("all_players")
	_build_fx_nodes()
	refresh_visuals()

func _build_fx_nodes() -> void:
	_muzzle_flash = Polygon2D.new()
	_muzzle_flash.color = Color("#fff3a1")
	_muzzle_flash.polygon = PackedVector2Array([0, -4, 9, 0, 0, 4, -2, 0])
	_muzzle_flash.position = Vector2(18, 0)
	_muzzle_flash.visible = false
	gun_pivot.add_child(_muzzle_flash)

	_slash_arc = Polygon2D.new()
	_slash_arc.color = Color(0.95, 0.96, 1.0, 0.65)
	_slash_arc.polygon = PackedVector2Array([6, -15, 22, -10, 27, 0, 22, 10, 6, 15, 14, 7, 17, 0, 14, -7])
	_slash_arc.visible = false
	gun_pivot.add_child(_slash_arc)

	_laser_line = Line2D.new()
	_laser_line.width = 1.0
	_laser_line.default_color = Color(1.0, 0.35, 0.30, 0.55)
	_laser_line.visible = false
	gun_pivot.add_child(_laser_line)

	# Small white mobile-only aim guide (pure barrel direction, zero auto-aim!)
	_aim_guide = Line2D.new()
	_aim_guide.width = 1.2
	_aim_guide.default_color = Color(1.0, 1.0, 1.0, 0.443)
	_aim_guide.points = PackedVector2Array([Vector2(25, 0), Vector2(60, 0)])
	_aim_guide.visible = false
	gun_pivot.add_child(_aim_guide)

	# Show username & compact HP bar cleanly in multiplayer PvP
	if NetworkManager.is_multiplayer:
		var lbl_col: Color = GameState.get_player_color(player_color_idx_override if is_remote else GameState.player_color_idx)
		if lbl_col.r + lbl_col.g + lbl_col.b < 1.2:
			lbl_col = Color("#fff7ec")
		_name_tag = UiTheme.make_label(player_label.to_upper(), 7, lbl_col)
		_name_tag.position = Vector2(-46, -24)
		_name_tag.size = Vector2(92, 12)
		_name_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(_name_tag)

		if is_remote:
			_hp_bg = ColorRect.new()
			_hp_bg.color = Color("#382b3e")
			_hp_bg.position = Vector2(-11, -13)
			_hp_bg.size = Vector2(22, 3)
			_hp_fill = ColorRect.new()
			_hp_fill.color = Color("#dd674c")
			_hp_fill.position = Vector2(1, 1)
			_hp_fill.size = Vector2(20, 1)
			_hp_bg.add_child(_hp_fill)
			add_child(_hp_bg)

func get_aim_angle() -> float:
	return _aim_angle

func get_active_weapon_id() -> String:
	return _remote_weapon if is_remote else GameState.get_active_weapon_id()

func is_dead() -> bool:
	return _is_dead

func get_base_color() -> Color:
	var cidx: int = player_color_idx_override if is_remote else GameState.player_color_idx
	return GameState.get_player_color(cidx)

func get_muzzle_global_position() -> Vector2:
	return global_position + Vector2.RIGHT.rotated(_aim_angle) * 14.0

func set_remote_hp_ratio(ratio: float) -> void:
	if _hp_fill != null:
		_hp_fill.size.x = 20.0 * clampf(ratio, 0.0, 1.0)

func snap_to(pos: Vector2) -> void:
	global_position = pos
	_remote_target_pos = pos
	_remote_render_pos = pos
	velocity = Vector2.ZERO
	_remote_vel = Vector2.ZERO
	_remote_snaps.clear()
	_remote_clock_init = false
	_remote_last_seq = -1

func refresh_visuals() -> void:
	var hid: String = hero_id_override if (is_remote and hero_id_override != "") else GameState.selected_hero
	var h: Dictionary = GameState.HEROES.get(hid, GameState.HEROES["fox"])
	var p_atlas := AtlasTexture.new()
	p_atlas.atlas = AssetCatalog.PLAYERS_TEX
	p_atlas.region = Rect2((3 if _is_dead else 0) * 24, int(h["row"]) * 24, 24, 24)
	p_atlas.filter_clip = true
	sprite.texture = p_atlas
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.modulate = get_base_color()

	var wid: String = get_active_weapon_id()
	gun_sprite.texture = AssetCatalog.get_weapon_tex(wid)
	gun_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gun_sprite.visible = not _is_dead
	if _name_tag != null:
		_name_tag.text = player_label.to_upper()
		var col: Color = get_base_color()
		_name_tag.add_theme_color_override("font_color", col if (col.r + col.g + col.b) > 1.2 else Color("#fff7ec"))
	if _hp_bg != null:
		_hp_bg.visible = not _is_dead
	if not is_remote:
		emit_signal("weapon_state_changed", wid)

func set_dead(dead: bool) -> void:
	_is_dead = dead
	if dead:
		velocity = Vector2.ZERO
		_reload_timer = 0.0
		_melee_cd = 0.0
		_melee_cd_duration = 0.0
		_swing_timer = 0.0
		GameState.is_reloading = false
		GameState.is_melee_cooling = false
		GameState.melee_cd_progress = 1.0
		if _laser_line != null:
			_laser_line.visible = false
		if _aim_guide != null:
			_aim_guide.visible = false
	else:
		_invuln_timer = 1.4
	refresh_visuals()
	if not is_remote:
		_send_network_state(true)

func play_respawn_anim() -> void:
	if _respawn_tween != null and _respawn_tween.is_valid():
		_respawn_tween.kill()
	sprite.scale = Vector2(0.25, 0.25)
	gun_sprite.scale = Vector2(0.2, 0.2)
	modulate.a = 0.0
	_respawn_tween = create_tween()
	_respawn_tween.set_trans(Tween.TRANS_BACK)
	_respawn_tween.set_ease(Tween.EASE_OUT)
	_respawn_tween.tween_property(sprite, "scale", Vector2.ONE, 0.34)
	_respawn_tween.parallel().tween_property(gun_sprite, "scale", Vector2(0.85, 0.85), 0.34)
	_respawn_tween.parallel().tween_property(self, "modulate:a", 1.0, 0.22)

func _is_seq_newer(seq: int, last_seq: int) -> bool:
	if last_seq < 0:
		return true
	var diff: int = (seq - last_seq) & 0xFFFF
	return diff > 0 and diff < 32768

func apply_remote_state(st: Array) -> void:
	if not is_remote or st.size() < 8:
		return
	var now_s: float = float(Time.get_ticks_usec()) * 0.000001
	var has_seq_meta: bool = st.size() >= 10
	var seq: int = int(st[8]) & 0xFFFF if has_seq_meta else -1
	if has_seq_meta and not _is_seq_newer(seq, _remote_last_seq):
		return
	if has_seq_meta:
		_remote_last_seq = seq

	var sender_t: float = float(st[9]) * 0.001 if has_seq_meta else now_s
	var new_pos := Vector2(float(st[0]), float(st[1]))
	var new_vel := Vector2(float(st[2]), float(st[3]))
	var new_ang: float = float(st[4])
	var wid_idx: int = clampi(int(st[5]), 0, AssetCatalog.WEAPON_ORDER.size() - 1)
	var wid: String = AssetCatalog.WEAPON_ORDER[wid_idx]
	var flags: int = int(st[6])
	_remote_moving = (flags & 1) != 0
	_remote_dashing = (flags & 2) != 0
	var dead: bool = (flags & 8) != 0
	var hp_r: float = clampf(float(st[7]) / 255.0, 0.0, 1.0)
	set_remote_hp_ratio(hp_r)
	if wid != _remote_weapon or dead != _is_dead:
		_remote_weapon = wid
		_is_dead = dead
		refresh_visuals()

	# Teleport / respawn reset (never lerp across the whole map!)
	if global_position.distance_to(new_pos) > 110.0 or _remote_snaps.is_empty():
		global_position = new_pos
		_remote_render_pos = new_pos
		_remote_snaps.clear()
		_remote_clock_offset = sender_t - now_s
		_remote_clock_init = true
		_remote_last_recv_t = now_s
	else:
		# Track expected send cadence & arrival jitter to size the interpolation buffer smoothly
		var prev_last: Dictionary = _remote_snaps[_remote_snaps.size() - 1]
		var s_dt: float = sender_t - float(prev_last["t"])
		if s_dt > 0.005 and s_dt < 0.25:
			_remote_expected_dt = lerpf(_remote_expected_dt, s_dt, 0.12)
		var arr_dt: float = now_s - _remote_last_recv_t
		_remote_last_recv_t = now_s
		if arr_dt > 0.0 and arr_dt < 0.35:
			var jitter_sample: float = absf(arr_dt - _remote_expected_dt)
			_remote_jitter_ema = lerpf(_remote_jitter_ema, jitter_sample, 0.16)
		var target_delay: float = clampf(_remote_expected_dt * 1.9 + _remote_jitter_ema * 1.8, 0.065, 0.155)
		# Rise promptly on Wi-Fi spikes, settle down gently when steady
		var d_rate: float = 0.25 if target_delay > _remote_interp_delay else 0.04
		_remote_interp_delay = lerpf(_remote_interp_delay, target_delay, d_rate)

		# Smooth sender-to-local clock offset (tracks lowest-latency samples fast, drifts gently upward)
		var inst_offset: float = sender_t - now_s
		if not _remote_clock_init or absf(inst_offset - _remote_clock_offset) > 0.5:
			_remote_clock_offset = inst_offset
			_remote_clock_init = true
		elif inst_offset > _remote_clock_offset:
			_remote_clock_offset = lerpf(_remote_clock_offset, inst_offset, 0.18)
		else:
			_remote_clock_offset = lerpf(_remote_clock_offset, inst_offset, 0.04)

	_remote_target_pos = new_pos
	_remote_vel = new_vel
	_aim_angle = new_ang

	var snap := {"t": sender_t, "pos": new_pos, "vel": new_vel, "ang": new_ang}
	# Insert sorted by timestamp (guards against out-of-order UDP delivery)
	var inserted: bool = false
	for i in range(_remote_snaps.size() - 1, -1, -1):
		var st_i: float = float(_remote_snaps[i]["t"])
		if absf(sender_t - st_i) < 0.001:
			_remote_snaps[i] = snap
			inserted = true
			break
		if sender_t > st_i:
			_remote_snaps.insert(i + 1, snap)
			inserted = true
			break
	if not inserted:
		_remote_snaps.insert(0, snap)
	while _remote_snaps.size() > 16:
		_remote_snaps.pop_front()

func _sample_remote_snapshot(render_t: float) -> Dictionary:
	var n: int = _remote_snaps.size()
	if n == 0:
		return {"pos": global_position, "vel": _remote_vel, "ang": _aim_angle}
	if n == 1:
		var only: Dictionary = _remote_snaps[0]
		return {"pos": only["pos"], "vel": only["vel"], "ang": only["ang"]}
	var first: Dictionary = _remote_snaps[0]
	if render_t <= float(first["t"]):
		return {"pos": first["pos"], "vel": first["vel"], "ang": first["ang"]}
	var last: Dictionary = _remote_snaps[n - 1]
	var last_t: float = float(last["t"])
	if render_t >= last_t:
		# Packet delayed/lost: glide smoothly at 1.0x velocity with gentle damping (never 0.55x stutter!)
		var extrap: float = minf(render_t - last_t, 0.14)
		var lpos: Vector2 = last["pos"]
		var lvel: Vector2 = last["vel"]
		if _remote_moving and not _is_dead and lvel.length_squared() > 9.0:
			var damp_t: float = extrap if extrap <= 0.06 else (0.06 + (extrap - 0.06) * 0.45)
			return {"pos": lpos + lvel * damp_t, "vel": lvel, "ang": float(last["ang"])}
		return {"pos": lpos, "vel": Vector2.ZERO, "ang": float(last["ang"])}
	# Cubic Hermite interpolation between bracketing snapshots [a, b]
	for i in range(n - 1):
		var a: Dictionary = _remote_snaps[i]
		var b: Dictionary = _remote_snaps[i + 1]
		var ta: float = float(a["t"])
		var tb: float = float(b["t"])
		if render_t >= ta and render_t <= tb:
			var dt: float = maxf(0.0001, tb - ta)
			var u: float = clampf((render_t - ta) / dt, 0.0, 1.0)
			var p0: Vector2 = a["pos"]
			var p1: Vector2 = b["pos"]
			var v0: Vector2 = a["vel"] * dt
			var v1: Vector2 = b["vel"] * dt
			var u2: float = u * u
			var u3: float = u2 * u
			var h00: float = 2.0 * u3 - 3.0 * u2 + 1.0
			var h10: float = u3 - 2.0 * u2 + u
			var h01: float = -2.0 * u3 + 3.0 * u2
			var h11: float = u3 - u2
			var interp_p: Vector2 = p0 * h00 + v0 * h10 + p1 * h01 + v1 * h11
			var interp_v: Vector2 = (a["vel"] as Vector2).lerp(b["vel"] as Vector2, u)
			var interp_a: float = lerp_angle(float(a["ang"]), float(b["ang"]), u)
			return {"pos": interp_p, "vel": interp_v, "ang": interp_a}
	return {"pos": last["pos"], "vel": last["vel"], "ang": float(last["ang"])}

func trigger_remote_melee(angle: float) -> void:
	if not is_remote:
		return
	_aim_angle = angle
	_swing_timer = 0.24
	var rw: Dictionary = AssetCatalog.get_weapon_data(_remote_weapon)
	var rate: float = maxf(0.1, float(rw.get("rate", 0.9)))
	_remote_melee_cd_dur = 1.0 / rate
	_remote_melee_cd = _remote_melee_cd_dur
	AudioManager.play_sfx("jump-b", -6.0, 0.1)

func _compute_melee_pose(swing_t: float, cd_rem: float, cd_dur: float) -> Dictionary:
	# Two-phase animation: fast forward slash arc -> deliberate shoulder pull-back recovery.
	if swing_t > 0.0:
		var u: float = clampf(1.0 - (swing_t / 0.24), 0.0, 1.0)
		var rot_off: float = lerpf(-1.15, 1.15, u * u * (3.0 - 2.0 * u))
		var ext: float = sin(u * PI) * 3.8
		return {"rot": rot_off, "ext": ext}
	if cd_rem > 0.0 and cd_dur > 0.01:
		var prog: float = clampf(1.0 - (cd_rem / cd_dur), 0.0, 1.0)
		# Pull back right after slash, then ease cleanly back into ready pose by prog == 1.0
		var ease_back: float = sin(prog * PI)
		var rot_off: float = lerpf(0.62, -0.78, minf(1.0, prog * 2.4)) if prog < 0.42 else lerpf(-0.78, 0.0, (prog - 0.42) / 0.58)
		var ext: float = -3.4 * ease_back
		return {"rot": rot_off, "ext": ext}
	return {"rot": 0.0, "ext": 0.0}

func trigger_remote_muzzle() -> void:
	if not is_remote:
		return
	_muzzle_timer = 0.055
	_recoil = 0.6

func _get_sync_interval() -> float:
	var n: int = maxi(2, NetworkManager.peer_info.size())
	if n <= 3:
		return 0.033  # ~30 Hz for 2-3 players
	if n <= 6:
		return 0.045  # ~22 Hz for 4-6 players
	if n <= 9:
		return 0.062  # ~16 Hz for 7-9 players
	return 0.085      # ~12 Hz for 10-12 players

func _send_network_state(force: bool = false) -> void:
	if is_remote or not NetworkManager.is_multiplayer:
		return
	var interval: float = _get_sync_interval()
	if not force and _sync_accum < interval:
		return
	var wid: String = GameState.get_active_weapon_id()
	var hpr: float = clampf(float(GameState.hp) / maxf(1.0, float(GameState.max_hp)), 0.0, 1.0)
	var dsh: bool = _dash_timer > 0.0
	var is_moving: bool = velocity.length_squared() > 25.0
	var changed: bool = (
		force
		or is_moving
		or _last_sent_moving != is_moving
		or _last_sent_pos.distance_squared_to(global_position) > 0.09
		or absf(angle_difference(_last_sent_ang, _aim_angle)) > 0.025
		or _last_sent_wid != wid
		or _last_sent_dead != _is_dead
		or _last_sent_dsh != dsh
		or absf(_last_sent_hpr - hpr) > 0.005
		or _last_sync_heartbeat >= 0.35
	)
	if not changed:
		return
	# Fixed-phase accumulator prevents frame-rate beating & send jitter
	if force:
		_sync_accum = 0.0
	else:
		_sync_accum = fmod(_sync_accum, interval)
	_last_sync_heartbeat = 0.0
	_last_sent_pos = global_position
	_last_sent_ang = _aim_angle
	_last_sent_wid = wid
	_last_sent_dead = _is_dead
	_last_sent_dsh = dsh
	_last_sent_moving = is_moving
	_last_sent_hpr = hpr
	_sync_seq = (_sync_seq + 1) & 0xFFFF
	var wid_idx: int = AssetCatalog.WEAPON_ORDER.find(wid)
	if wid_idx < 0:
		wid_idx = 0
	var flags: int = 0
	if is_moving:
		flags |= 1
	if dsh:
		flags |= 2
	if _is_dead:
		flags |= 8
	var pkt := [
		snappedf(global_position.x, 0.125),
		snappedf(global_position.y, 0.125),
		snappedf(velocity.x, 0.5),
		snappedf(velocity.y, 0.5),
		snappedf(_aim_angle, 0.02),
		wid_idx,
		flags,
		clampi(int(round(hpr * 255.0)), 0, 255),
		_sync_seq,
		Time.get_ticks_msec(),
	]
	NetworkManager.send_player_state(pkt)

func _unhandled_input(event: InputEvent) -> void:
	if is_remote or _is_dead or GameState.phase != "PLAYING":
		return
	for i in range(3):
		if event.is_action_pressed("weapon_%d" % (i + 1)):
			switch_slot(i)
			return
	if event.is_action_pressed("prev_weapon"):
		cycle_slot(-1)
		return
	if event.is_action_pressed("next_weapon"):
		cycle_slot(1)
		return
	if event.is_action_pressed("reload"):
		start_reload()
		return
	if event.is_action_pressed("drop_weapon"):
		drop_active_weapon()
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cycle_slot(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cycle_slot(-1)

func cycle_slot(step: int) -> void:
	if is_remote or _is_dead:
		return
	var cur: int = GameState.active_slot
	for _attempt in range(3):
		cur = (cur + step + 3) % 3
		if GameState.loadout[cur] != "":
			switch_slot(cur)
			return

func switch_slot(slot_idx: int) -> void:
	if is_remote or _is_dead:
		return
	if slot_idx < 0 or slot_idx >= 3:
		return
	if GameState.loadout[slot_idx] == "":
		# DO NOT silently switch to another weapon — show clear warning indicator!
		AudioManager.play_sfx("error-a", -5.0, 0.06)
		GameState.emit_signal("slot_warning", slot_idx, "EMPTY SLOT")
		return
	GameState.emit_signal("slot_warning_cleared")
	if slot_idx == GameState.active_slot:
		return
	GameState.active_slot = slot_idx
	_reload_timer = 0.0
	GameState.is_reloading = false
	GameState.reload_progress = 0.0
	_fire_timer = minf(_fire_timer, 0.06)
	AudioManager.play_sfx("select-a", -6.0, 0.12)
	refresh_visuals()
	_send_network_state(true)
	GameState.emit_signal("weapon_changed", GameState.get_active_weapon_id())
	GameState.emit_signal("hud_updated")

func equip_picked_weapon(weapon_id: String, mag: int, reserve: int, _force_swap: bool) -> Dictionary:
	var w: Dictionary = AssetCatalog.get_weapon_data(weapon_id)
	var is_melee: bool = bool(w["melee"])

	var dropped_info: Dictionary = {"dropped": false, "weapon_id": "", "mag": 0, "reserve": 0}
	if is_melee:
		# Slot 3 (index 2) is permanently reserved for melee weapons.
		# Redirect melee pickups from Slot 1/2 to Slot 3 and always drop any equipped melee weapon.
		var old_melee: String = GameState.loadout[2]
		if old_melee != "":
			dropped_info = {"dropped": true, "weapon_id": old_melee, "mag": 0, "reserve": 0}
		GameState.loadout[2] = weapon_id
		GameState.slot_mags[2] = 0
		GameState.slot_reserves[2] = 0
		GameState.active_slot = 2
	else:
		# Slots 1 & 2 (indices 0 & 1) are reserved for guns.
		# Duplicate guns are allowed across both slots — never merge or silently replace.
		var target_slot: int = -1
		if GameState.active_slot < 2 and GameState.loadout[GameState.active_slot] == "":
			target_slot = GameState.active_slot
		elif GameState.loadout[0] == "":
			target_slot = 0
		elif GameState.loadout[1] == "":
			target_slot = 1
		else:
			target_slot = GameState.active_slot if GameState.active_slot < 2 else 0

		var prev_wid: String = GameState.loadout[target_slot]
		if prev_wid != "":
			dropped_info = {
				"dropped": true,
				"weapon_id": prev_wid,
				"mag": maxi(0, GameState.slot_mags[target_slot]),
				"reserve": maxi(0, GameState.slot_reserves[target_slot]),
			}
		GameState.loadout[target_slot] = weapon_id
		GameState.slot_mags[target_slot] = maxi(0, mag)
		GameState.slot_reserves[target_slot] = maxi(0, reserve)
		GameState.active_slot = target_slot

	_reload_timer = 0.0
	GameState.is_reloading = false
	GameState.reload_progress = 0.0
	AudioManager.play_sfx("coin-d", -4.0, 0.08)
	GameState.emit_signal("slot_warning_cleared")
	refresh_visuals()
	_send_network_state(true)
	GameState.emit_signal("weapon_changed", GameState.get_active_weapon_id())
	GameState.emit_signal("hud_updated")
	return dropped_info

func drop_active_weapon() -> void:
	if is_remote or _is_dead or GameState.phase != "PLAYING":
		return
	var slot: int = GameState.active_slot
	if slot >= 2:
		return
	var wid: String = GameState.loadout[slot]
	if wid == "":
		return
	var mag: int = GameState.slot_mags[slot]
	var resv: int = GameState.slot_reserves[slot]
	GameState.loadout[slot] = ""
	GameState.slot_mags[slot] = 0
	GameState.slot_reserves[slot] = 0
	var other: int = 1 if slot == 0 else 0
	if GameState.loadout[other] != "":
		GameState.active_slot = other
	else:
		if GameState.loadout[2] == "":
			GameState.loadout[2] = "knife"
		GameState.active_slot = 2
	_reload_timer = 0.0
	GameState.is_reloading = false
	GameState.reload_progress = 0.0
	GameState.emit_signal("slot_warning_cleared")
	refresh_visuals()
	_send_network_state(true)
	emit_signal("drop_requested", wid, mag, resv, Vector2.RIGHT.rotated(_aim_angle), global_position)
	GameState.emit_signal("weapon_changed", GameState.get_active_weapon_id())
	GameState.emit_signal("hud_updated")

func start_reload() -> void:
	if is_remote or _is_dead or GameState.phase != "PLAYING":
		return
	if _reload_timer > 0.0:
		return
	var slot: int = GameState.active_slot
	if slot >= 2:
		return
	var wid: String = GameState.get_active_weapon_id()
	var w: Dictionary = AssetCatalog.get_weapon_data(wid)
	var mag_cap: int = int(w["mag"])
	if GameState.slot_mags[slot] >= mag_cap:
		return
	if GameState.slot_reserves[slot] <= 0:
		AudioManager.play_sfx("error-a", -6.0)
		GameState.emit_signal("slot_warning", slot, "EMPTY - DROP!")
		return
	_reload_duration = float(w["reload"])
	_reload_timer = _reload_duration
	GameState.is_reloading = true
	GameState.reload_progress = 0.0
	AudioManager.play_sfx("move-a", -5.0, 0.05)
	GameState.emit_signal("hud_updated")

func _finish_reload() -> void:
	var slot: int = GameState.active_slot
	var wid: String = GameState.get_active_weapon_id()
	var w: Dictionary = AssetCatalog.get_weapon_data(wid)
	var needed: int = maxi(0, int(w["mag"]) - GameState.slot_mags[slot])
	var loaded: int = GameState.consume_slot_reserve(slot, needed)
	GameState.slot_mags[slot] += loaded
	_reload_timer = 0.0
	GameState.is_reloading = false
	GameState.reload_progress = 0.0
	AudioManager.play_sfx("select-a", -4.0, 0.04)
	GameState.emit_signal("hud_updated")

func trigger_dash() -> void:
	if is_remote or _is_dead or GameState.phase != "PLAYING":
		return
	if _dash_cd > 0.0 or GameState.stamina < GameState.max_stamina:
		AudioManager.play_sfx("error-a", -8.0)
		return
	var mv: Vector2 = _get_move_input()
	_dash_dir = mv.normalized() if mv.length() > 0.1 else Vector2.RIGHT.rotated(_aim_angle)
	_dash_timer = 0.16
	_invuln_timer = maxf(_invuln_timer, 0.24)
	_dash_cd = 0.25
	GameState.stamina = 0.0
	GameState.emit_signal("hud_updated")
	AudioManager.play_variant("jump", -6.0)
	_send_network_state(true)

func _get_move_input() -> Vector2:
	var kb: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if touch_move.length() > 0.08:
		return touch_move.limit_length(1.0)
	return kb

func _process(delta: float) -> void:
	if not is_remote:
		return
	var base_col: Color = get_base_color()
	_swing_timer = maxf(0.0, _swing_timer - delta)
	_remote_melee_cd = maxf(0.0, _remote_melee_cd - delta)
	_muzzle_timer = maxf(0.0, _muzzle_timer - delta)
	_recoil = maxf(0.0, _recoil - delta * 9.5)
	if not _remote_snaps.is_empty():
		var now_s: float = float(Time.get_ticks_usec()) * 0.000001
		var render_t: float = now_s + _remote_clock_offset - _remote_interp_delay
		var sampled: Dictionary = _sample_remote_snapshot(render_t)
		var target_p: Vector2 = sampled["pos"] as Vector2
		if global_position.distance_to(target_p) > 110.0:
			_remote_render_pos = target_p
		else:
			# Smooth micro-convergence removes any clock-step artifacts without snapping
			_remote_render_pos = _remote_render_pos.lerp(target_p, minf(1.0, delta * 26.0))
		global_position = _remote_render_pos
		_remote_vel = sampled["vel"] as Vector2
		_aim_angle = lerp_angle(_aim_angle, float(sampled["ang"]), minf(1.0, delta * 24.0))
	var visually_moving: bool = _remote_moving or _remote_vel.length_squared() > 36.0
	if visually_moving and not _is_dead:
		_walk_phase += delta * 10.5
	var rh: Dictionary = GameState.HEROES.get(hero_id_override, GameState.HEROES["fox"])
	var ratlas: AtlasTexture = sprite.texture as AtlasTexture
	if ratlas != null:
		var rcol: int = 3 if _is_dead else ((int(_walk_phase) % 2) if visually_moving else 0)
		ratlas.region = Rect2(rcol * 24, int(rh["row"]) * 24, 24, 24)
	sprite.position.y = roundf(-absf(sin(_walk_phase * 0.5)) * 2.0) if (visually_moving and not _is_dead) else 0.0
	sprite.flip_h = cos(_aim_angle) < 0.0
	sprite.modulate = Color(base_col.r, base_col.g, base_col.b, 0.65 if _remote_dashing else 1.0)
	var r_pose: Dictionary = _compute_melee_pose(_swing_timer, _remote_melee_cd, _remote_melee_cd_dur)
	gun_pivot.rotation = _aim_angle + float(r_pose["rot"])
	gun_sprite.flip_v = cos(_aim_angle) < 0.0
	gun_sprite.position.x = 10.0 - _recoil * 3.8 + float(r_pose["ext"])
	if _muzzle_flash != null:
		_muzzle_flash.visible = _muzzle_timer > 0.0
	if _slash_arc != null:
		_slash_arc.visible = _swing_timer > 0.0
		_slash_arc.modulate.a = clampf(_swing_timer * 4.5, 0.0, 0.78)

func _physics_process(delta: float) -> void:
	if is_remote:
		return
	var base_col: Color = get_base_color()

	if _is_dead or GameState.phase != "PLAYING":
		velocity = Vector2.ZERO
		if _laser_line != null:
			_laser_line.visible = false
		if _aim_guide != null:
			_aim_guide.visible = false
		_sync_accum += delta
		_last_sync_heartbeat += delta
		if NetworkManager.is_multiplayer and _sync_accum >= _get_sync_interval():
			_send_network_state(false)
		return

	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_fire_timer = maxf(0.0, _fire_timer - delta)
	_melee_cd = maxf(0.0, _melee_cd - delta)
	_recoil = maxf(0.0, _recoil - delta * 9.5)
	_swing_timer = maxf(0.0, _swing_timer - delta)
	_muzzle_timer = maxf(0.0, _muzzle_timer - delta)
	_sync_accum += delta
	_last_sync_heartbeat += delta
	GameState.stamina = minf(GameState.max_stamina, GameState.stamina + (GameState.max_stamina / 5.0) * delta)

	if _reload_timer > 0.0:
		_reload_timer -= delta
		GameState.reload_progress = clampf(1.0 - (_reload_timer / maxf(0.01, _reload_duration)), 0.0, 1.0)
		if _reload_timer <= 0.0:
			_finish_reload()

	var h: Dictionary = GameState.HEROES.get(GameState.selected_hero, GameState.HEROES["fox"])
	var wid: String = GameState.get_active_weapon_id()
	var w: Dictionary = AssetCatalog.get_weapon_data(wid)
	var weight_slow: float = float(w["weight"]) * 2.5
	var move_spd: float = maxf(68.0, float(h["speed"]) - weight_slow)
	var mv: Vector2 = _get_move_input()
	if _dash_timer > 0.0:
		_dash_timer -= delta
		velocity = _dash_dir * 245.0
	else:
		velocity = velocity.lerp(mv * move_spd, minf(1.0, delta * 17.0))

	move_and_slide()

	# Crisp outward deflection when colliding with a physical Blade hazard body
	for ci in range(get_slide_collision_count()):
		var col: KinematicCollision2D = get_slide_collision(ci)
		var collider: Object = col.get_collider()
		if collider is Node and (collider as Node).is_in_group("blade_solid"):
			var n: Vector2 = col.get_normal()
			if n.length_squared() > 0.01:
				n = n.normalized()
				var into: float = velocity.dot(n)
				if into < 25.0:
					velocity = velocity - n * into + n * 78.0
			break

	var moving: bool = velocity.length() > 12.0
	if moving:
		_walk_phase += delta * 10.5
	var p_atlas: AtlasTexture = sprite.texture as AtlasTexture
	if p_atlas != null:
		var frame_col: int = (int(_walk_phase) % 2) if moving else 0
		p_atlas.region = Rect2(frame_col * 24, int(h["row"]) * 24, 24, 24)
	sprite.position.y = roundf(-absf(sin(_walk_phase * 0.5)) * 2.0) if moving else 0.0
	var flash_a: float = 0.5 if (_invuln_timer > 0.0 and int(_invuln_timer * 18.0) % 2 == 0) else 1.0
	sprite.modulate = Color(base_col.r, base_col.g, base_col.b, flash_a)

	if touch_aim.length() > 0.15:
		_aim_angle = touch_aim.angle()
	elif not GameState.is_touch_ui():
		_aim_angle = (get_global_mouse_position() - global_position).angle()
	elif mv.length() > 0.15 and not SettingsManager.is_mobile_left_move_only():
		_aim_angle = mv.angle()

	# Sync melee cooldown progress for HUD circular reload ring & recovery visual
	var active_is_melee: bool = bool(w["melee"])
	if active_is_melee and _melee_cd > 0.0 and _melee_cd_duration > 0.01:
		GameState.is_melee_cooling = true
		GameState.melee_cd_progress = clampf(1.0 - (_melee_cd / _melee_cd_duration), 0.0, 1.0)
	else:
		GameState.is_melee_cooling = false
		GameState.melee_cd_progress = 1.0

	var m_pose: Dictionary = _compute_melee_pose(_swing_timer, _melee_cd if active_is_melee else 0.0, _melee_cd_duration)
	sprite.flip_h = cos(_aim_angle) < 0.0
	gun_pivot.rotation = _aim_angle + float(m_pose["rot"])
	gun_sprite.flip_v = cos(_aim_angle) < 0.0
	gun_sprite.position.x = 10.0 - _recoil * 3.8 + float(m_pose["ext"])

	if _muzzle_flash != null:
		_muzzle_flash.visible = _muzzle_timer > 0.0
		_muzzle_flash.scale = Vector2(0.8 + _recoil * 0.6, 0.7 + _recoil * 0.4)
	if _slash_arc != null:
		_slash_arc.visible = _swing_timer > 0.0
		_slash_arc.modulate.a = clampf(_swing_timer * 4.5, 0.0, 0.78)

	if _laser_line != null:
		var use_laser: bool = SettingsManager.show_laser_sight and bool(w["laser"]) and not _is_dead
		_laser_line.visible = use_laser
		if use_laser:
			var laser_len: float = float(w["range"]) * 0.65
			_laser_line.points = PackedVector2Array([Vector2(14, 0), Vector2(laser_len, 0)])

	if _aim_guide != null:
		_aim_guide.visible = GameState.is_touch_ui() and not _is_dead and GameState.phase == "PLAYING"

	var wants_fire: bool = touch_firing or (not GameState.is_touch_ui() and Input.is_action_pressed("shoot"))
	if wants_fire and _fire_timer <= 0.0 and _reload_timer <= 0.0:
		_fire_weapon()

	if Input.is_action_just_pressed("dash"):
		trigger_dash()
	if Input.is_action_just_pressed("interact"):
		emit_signal("interact_requested")

	_send_network_state(false)

func _fire_weapon() -> bool:
	var slot: int = GameState.active_slot
	var wid: String = GameState.get_active_weapon_id()
	var w: Dictionary = AssetCatalog.get_weapon_data(wid)
	var is_melee: bool = bool(w["melee"])

	if is_melee and _melee_cd > 0.0:
		return false

	if not is_melee:
		if GameState.slot_mags[slot] <= 0:
			if SettingsManager.auto_reload and GameState.slot_reserves[slot] > 0:
				start_reload()
			else:
				AudioManager.play_sfx("error-a", -6.0)
				if GameState.slot_reserves[slot] <= 0:
					GameState.emit_signal("slot_warning", slot, "EMPTY - DROP!")
				_fire_timer = 0.25
			return false
		GameState.slot_mags[slot] = maxi(0, GameState.slot_mags[slot] - 1)
		GameState.emit_signal("hud_updated")

	var dmg: int = int(w["damage"])
	var rate: float = float(w["rate"])
	var cd_s: float = 1.0 / maxf(0.1, rate)
	_fire_timer = cd_s
	if is_melee:
		_melee_cd = cd_s
		_melee_cd_duration = cd_s
		GameState.is_melee_cooling = true
		GameState.melee_cd_progress = 0.0
	var rec: float = float(w["recoil"])
	_recoil = minf(1.5, rec)
	emit_signal("firing_visual_pulse", rec)
	AudioManager.play_sfx(str(w["sfx"]), -4.0 if wid != "smg" else -7.5, 0.08)
	SettingsManager.vibrate(18 if wid == "launcher" or wid == "shotgun" else 10)

	if is_melee:
		_swing_timer = 0.24
		var reach: float = float(w["range"])
		var hit_any: bool = false
		if GameState.is_pvp_mode:
			# Send authoritative melee swing (pos, angle, wid) so BOTH host and joining players deal real melee damage!
			NetworkManager.send_melee_swing(_aim_angle, wid, global_position)
			if NetworkManager.is_authority():
				for p_node in get_tree().get_nodes_in_group("all_players"):
					if not is_instance_valid(p_node) or not (p_node is Player):
						continue
					var op: Player = p_node as Player
					if op.peer_id == peer_id or op.is_dead():
						continue
					var diff_p: Vector2 = op.global_position - global_position
					if diff_p.length() < reach + 14.0:
						var aim_dir: Vector2 = Vector2.RIGHT.rotated(_aim_angle)
						var dir_p: Vector2 = diff_p.normalized() if diff_p.length() > 0.01 else aim_dir
						if diff_p.length() < 18.0 or dir_p.dot(aim_dir) > -0.15:
							NetworkManager.host_apply_damage(op.peer_id, dmg, dir_p * float(w["knockback"]), peer_id, str(w["name"]))
							hit_any = true
				for prop_node in get_tree().get_nodes_in_group("props").duplicate():
					if not is_instance_valid(prop_node) or not (prop_node is Node2D):
						continue
					var prop: Node2D = prop_node as Node2D
					if global_position.distance_to(prop.global_position) < reach + 12.0 and prop.has_method("take_damage"):
						prop.take_damage(int(dmg * 1.35))
						hit_any = true
		else:
			var enemies_snap: Array[Node] = get_tree().get_nodes_in_group("enemies").duplicate()
			for e_node in enemies_snap:
				if not is_instance_valid(e_node) or not (e_node is Node2D):
					continue
				var e: Node2D = e_node as Node2D
				var diff: Vector2 = e.global_position - global_position
				var dist: float = diff.length()
				if dist < reach + 10.0 and e.has_method("take_damage"):
					var dir: Vector2 = diff.normalized() if dist > 0.01 else Vector2.RIGHT.rotated(_aim_angle)
					e.take_damage(dmg, dir * float(w["knockback"]))
					hit_any = true
			var props_snap: Array[Node] = get_tree().get_nodes_in_group("props").duplicate()
			for prop_node in props_snap:
				if not is_instance_valid(prop_node) or not (prop_node is Node2D):
					continue
				var prop: Node2D = prop_node as Node2D
				if global_position.distance_to(prop.global_position) < reach + 10.0 and prop.has_method("take_damage"):
					prop.take_damage(int(dmg * 1.35))
					hit_any = true
		if hit_any:
			emit_signal("hit_enemy", false)
		return true

	_muzzle_timer = 0.055
	var pellets: int = int(w["pellets"])
	var spread: float = float(w["spread"])
	var proj_type: String = str(w["proj_type"])
	var proj_color: Color = Color("#ff9d52") if proj_type == "heavy" else Color("#ffd982")
	if proj_type == "sniper":
		proj_color = Color("#fff7ec")

	for _i in range(pellets):
		var ang: float = _aim_angle + randf_range(-spread * 0.5, spread * 0.5)
		var spawn_pos: Vector2 = get_muzzle_global_position()
		var dir_v: Vector2 = Vector2.RIGHT.rotated(ang)
		var bullet: Projectile = PROJ_SCENE.instantiate() as Projectile
		bullet.position = spawn_pos
		bullet.direction = dir_v
		bullet.speed = float(w["speed"])
		bullet.damage = dmg
		bullet.from_player = true
		bullet.owner_peer = peer_id
		bullet.pierce = int(w["pierce"])
		bullet.max_range = float(w["range"])
		bullet.color = proj_color
		bullet.proj_type = proj_type
		bullet.blast_radius = float(w["blast_radius"])
		bullet.knockback = float(w["knockback"])
		bullet.weapon_name = str(w["name"])
		bullet.is_visual_only = GameState.is_pvp_mode and not NetworkManager.is_authority()
		emit_signal("fired_projectile", bullet)
		get_tree().current_scene.call_deferred("add_child", bullet)

		if NetworkManager.is_multiplayer:
			var p_wid_idx: int = AssetCatalog.WEAPON_ORDER.find(wid)
			if p_wid_idx < 0:
				p_wid_idx = 0
			var pierce_val: int = int(w["pierce"])
			NetworkManager.send_projectile_spawn([
				peer_id,
				snappedf(spawn_pos.x, 0.25),
				snappedf(spawn_pos.y, 0.25),
				snappedf(dir_v.x, 0.002),
				snappedf(dir_v.y, 0.002),
				p_wid_idx,
				dmg,
				0,
				pierce_val,
			])

	if GameState.slot_mags[slot] <= 0 and SettingsManager.auto_reload and GameState.slot_reserves[slot] > 0:
		call_deferred("start_reload")
	return true

func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO, source: String = "Enemy", attacker_peer: int = -1) -> void:
	if is_remote or _is_dead or GameState.phase != "PLAYING":
		return
	if _invuln_timer > 0.0 and not GameState.is_pvp_mode:
		return
	if _invuln_timer > 0.0 and GameState.is_pvp_mode and attacker_peer <= 0:
		return
	GameState.hp = maxi(0, GameState.hp - amount)
	GameState.last_damage_source = source
	if not GameState.is_pvp_mode:
		_invuln_timer = 0.55 if source == "Blade" else 0.72
	elif attacker_peer <= 0:
		_invuln_timer = 0.45
	velocity += knockback
	AudioManager.play_variant("hurt", -2.0)
	SettingsManager.vibrate(45)
	emit_signal("damaged", amount, global_position, source)
	GameState.emit_signal("player_damaged_flash", clampf(float(amount) / 30.0, 0.35, 1.0))
	GameState.emit_signal("hud_updated")
	_send_network_state(true)
	if GameState.hp <= 0:
		_is_dead = true
		_melee_cd = 0.0
		_melee_cd_duration = 0.0
		_swing_timer = 0.0
		GameState.is_melee_cooling = false
		GameState.melee_cd_progress = 1.0
		GameState.deaths += 1
		refresh_visuals()
		_send_network_state(true)
		emit_signal("died", source)

