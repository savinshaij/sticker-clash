extends Node2D
## Main game orchestrator for Sticker Clash (Godot 4.8).
## Supports:
##   1) Offline single-player campaign (START RUN)
##   2) Strict pure LAN P2P PvP (Host/Join Lobby -> ZERO NPCs, ZERO AI, authoritative host!)

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const NPC_SCENE := preload("res://scenes/npc.tscn")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const PROP_SCENE := preload("res://scenes/world_prop.tscn")
const PICKUP_SCENE := preload("res://scenes/item_pickup.tscn")
const WEAPON_PICKUP_SCENE := preload("res://scenes/weapon_pickup.tscn")
const HAZARD_SCENE := preload("res://scenes/hazard.tscn")
const PROJ_SCENE := preload("res://scenes/projectile.tscn")

const WAVE_SPECS: Array[Dictionary] = [
	{"title": "WAVE 1 · CANYON SCOUTS", "grub": 5, "moth": 2, "hopper": 2, "brute": 0, "boss": false},
	{"title": "WAVE 2 · DUNE SWARM", "grub": 7, "moth": 3, "hopper": 3, "brute": 1, "boss": false},
	{"title": "WAVE 3 · IRONFANG RAID", "grub": 6, "moth": 3, "hopper": 3, "brute": 2, "boss": true},
	{"title": "WAVE 4 · RIFT FINALE", "grub": 8, "moth": 5, "hopper": 4, "brute": 3, "boss": true},
]

@onready var map_builder: MapBuilder = $MapBuilder
@onready var entities: Node2D = $Entities
@onready var cam: Camera2D = $Camera2D
@onready var hud: GameHud = $HUD

var _player: Player = null
var _remote_players: Dictionary = {} # peer_id -> Player
var _pvp_hp: Dictionary = {}         # Host-authoritative peer_id -> int HP
var _pvp_respawns: Dictionary = {}   # Host-authoritative peer_id -> float seconds remaining
var _spawn_queue: Array[String] = []
var _spawn_timer: float = 0.0
var _wave_clear_timer: float = 0.0
var _wave_banner_timer: float = 0.0
var _shake: float = 0.0
var _boss_intro_shown: bool = false
var _attract_t: float = 0.0
var _radar_timer: float = 0.0
var _next_wpickup_id: int = 1
var _next_item_uid: int = 1
var _pvp_started_count: int = 0
var _pvp_timer_sync_accum: float = 0.0
var _pvp_match_ended_flag: bool = false
var _weapon_pads: Array[Vector2i] = []
var _weapon_pad_timers: Dictionary = {} # pad_index -> seconds until next spawn
var _medkit_pads: Array[Vector2i] = []
var _medkit_pad_timers: Dictionary = {} # pad_index -> seconds until next spawn
var _cam_target: Vector2 = Vector2.ZERO

func _ready() -> void:
	cam.position_smoothing_enabled = false
	_apply_camera_settings()
	SettingsManager.settings_changed.connect(_apply_camera_settings)
	SettingsManager.camera_changed.connect(_apply_camera_settings)
	get_viewport().size_changed.connect(_apply_camera_settings)

	# Wire NetworkManager autoload signals (guaranteed identical NodePath on every device!)
	NetworkManager.player_joined.connect(_on_peer_joined)
	NetworkManager.player_left.connect(_on_peer_left)
	NetworkManager.match_started.connect(_on_pvp_match_started)
	NetworkManager.returned_to_lobby.connect(_on_returned_to_lobby)
	NetworkManager.match_ended.connect(_on_pvp_match_ended)
	NetworkManager.remote_state_received.connect(_on_remote_state_received)
	NetworkManager.remote_projectile_received.connect(_on_remote_projectile_received)
	NetworkManager.remote_melee_received.connect(_on_remote_melee_received)
	NetworkManager.remote_damage_applied.connect(_on_remote_damage_applied)
	NetworkManager.remote_heal_received.connect(_on_remote_heal_received)
	NetworkManager.remote_respawn_received.connect(_on_remote_respawn_received)
	NetworkManager.host_weapon_claim_requested.connect(_authorize_weapon_claim)
	NetworkManager.remote_weapon_claim_received.connect(_on_remote_weapon_claim_received)
	NetworkManager.remote_weapon_drop_received.connect(_on_remote_weapon_drop_received)
	NetworkManager.remote_weapon_spawn_received.connect(_on_remote_weapon_spawn_received)
	NetworkManager.remote_weapon_removed_received.connect(_on_remote_weapon_removed_received)
	NetworkManager.remote_item_spawn_received.connect(_on_remote_item_spawn_received)
	NetworkManager.remote_item_removed.connect(_on_remote_item_removed)
	NetworkManager.remote_explosion_fx_received.connect(_on_remote_explosion_fx_received)
	NetworkManager.remote_prop_broken_received.connect(_on_remote_prop_broken_received)

	hud.start_requested.connect(_start_singleplayer_run)
	hud.pause_toggled.connect(_toggle_pause)
	hud.quit_match_requested.connect(_quit_match)
	hud.restart_requested.connect(func():
		if GameState.is_pvp_mode:
			if NetworkManager.is_host:
				NetworkManager.host_start_match()
		else:
			_start_singleplayer_run(GameState.selected_hero)
	)
	hud.respawn_requested.connect(_respawn_local_player)
	hud.title_requested.connect(_return_to_title)
	hud.lobby_requested.connect(func():
		if NetworkManager.is_host:
			NetworkManager.host_return_to_lobby()
	)
	hud.interact_pressed.connect(_handle_interact)
	hud.drop_pressed.connect(func():
		if _player != null and is_instance_valid(_player):
			_player.drop_active_weapon()
	)
	hud.reload_pressed.connect(func():
		if _player != null and is_instance_valid(_player):
			_player.start_reload()
	)
	hud.slot_selected.connect(func(idx: int):
		if _player != null and is_instance_valid(_player):
			_player.switch_slot(idx)
	)
	hud.dialogue_action.connect(_handle_dialogue_action)
	hud.dash_pressed.connect(func():
		if _player != null and is_instance_valid(_player):
			_player.trigger_dash()
	)
	hud.touch_move_changed.connect(func(v: Vector2):
		if _player != null and is_instance_valid(_player):
			_player.touch_move = v
	)
	hud.touch_aim_changed.connect(func(v: Vector2, f: bool):
		if _player != null and is_instance_valid(_player):
			_player.touch_aim = v
			_player.touch_firing = f
			_player.touch_fire_btn_held = hud.is_fire_button_held()
	)
	hud.map_selected.connect(func(idx: int):
		GameState.selected_map_idx = idx
		GameState.save_data()
		if GameState.phase == "TITLE":
			_setup_world(false, false, [])
	)
	hud.profile_updated.connect(func():
		if _player != null and is_instance_valid(_player):
			_player.player_label = GameState.player_name
			_player.refresh_visuals()
		NetworkManager.push_local_profile()
	)

	_setup_world(false, false, [])
	GameState.phase = "TITLE"
	GameState.emit_signal("hud_updated")

func _apply_camera_settings() -> void:
	if cam == null:
		return
	var z: float = SettingsManager.get_active_camera_zoom()
	if SettingsManager.is_mobile_platform():
		var vp_sz: Vector2 = get_viewport().get_visible_rect().size
		if vp_sz.y > 1.0:
			var aspect: float = vp_sz.x / vp_sz.y
			if aspect > 1.95:
				z += minf(0.12, (aspect - 1.95) * 0.25)
		z = clampf(z, 1.0, 2.5)
	else:
		z = clampf(z, 0.75, 1.8)
	cam.zoom = Vector2(z, z)
	_update_camera_limits()
	if _cam_target != Vector2.ZERO:
		cam.global_position = _clamp_camera_pos(_cam_target)

func _update_camera_limits() -> void:
	if cam == null:
		return
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(MapBuilder.WORLD_WIDTH)
	cam.limit_bottom = int(MapBuilder.WORLD_HEIGHT)

func _clamp_camera_pos(desired: Vector2) -> Vector2:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var half_view: Vector2 = (vp_size * 0.5) / Vector2(maxf(0.1, cam.zoom.x), maxf(0.1, cam.zoom.y))
	var out: Vector2 = desired
	if half_view.x * 2.0 >= MapBuilder.WORLD_WIDTH:
		out.x = MapBuilder.WORLD_WIDTH * 0.5
	else:
		out.x = clampf(out.x, half_view.x, MapBuilder.WORLD_WIDTH - half_view.x)
	if half_view.y * 2.0 >= MapBuilder.WORLD_HEIGHT:
		out.y = MapBuilder.WORLD_HEIGHT * 0.5
	else:
		out.y = clampf(out.y, half_view.y, MapBuilder.WORLD_HEIGHT - half_view.y)
	return out

func _clear_entities() -> void:
	for ch in entities.get_children():
		entities.remove_child(ch)
		ch.queue_free()
	for p in get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p):
			if p.get_parent() != null:
				p.get_parent().remove_child(p)
			p.queue_free()
	_player = null
	_remote_players.clear()
	_pvp_hp.clear()
	_pvp_respawns.clear()

func _setup_world(active_run: bool, pvp_mode: bool, spawn_order: Array) -> void:
	_clear_entities()
	var layout: Dictionary = map_builder.build_map(GameState.get_active_map_id())
	_update_camera_limits()
	_spawn_queue.clear()
	_wave_clear_timer = 0.0
	_boss_intro_shown = false
	_next_wpickup_id = 1
	_next_item_uid = 1
	_weapon_pads.clear()
	_weapon_pad_timers.clear()
	_medkit_pads.clear()
	_medkit_pad_timers.clear()

	var local_pid: int = NetworkManager.get_local_peer_id()
	var pvp_spawns: Array[Vector2i] = map_builder.get_pvp_spawn_tiles()

	# Spawn local Player with deterministic peer-based name
	_player = PLAYER_SCENE.instantiate() as Player
	_player.name = "Player_%d" % local_pid
	_player.peer_id = local_pid
	_player.is_remote = false
	_player.player_label = GameState.player_name
	var local_spawn_tile: Vector2i = MapBuilder.PLAYER_SPAWN_TILE
	if pvp_mode:
		var slot_idx: int = spawn_order.find(local_pid)
		if slot_idx < 0:
			slot_idx = 0
		local_spawn_tile = pvp_spawns[slot_idx % pvp_spawns.size()]
	_player.position = entities.to_local(map_builder.tile_to_world(local_spawn_tile))
	_player.damaged.connect(func(amt: int, pos: Vector2, src: String):
		_shake = maxf(_shake, 5.5 * SettingsManager.screen_shake)
		_spawn_float("-%d" % amt, Color("#f27262"), pos)
		if src == "Blade":
			_spawn_float("BLADE!", Color("#ffae66"), pos + Vector2(0, -10))
	)
	_player.died.connect(func(src: String):
		AudioManager.play_variant("lose", -1.0)
		GameState.last_damage_source = src
		if not pvp_mode:
			GameState.phase = "GAME_OVER"
			GameState.save_data()
			GameState.emit_signal("hud_updated")
	)
	_player.interact_requested.connect(_handle_interact)
	_player.drop_requested.connect(_on_player_drop_requested)
	_player.fired_projectile.connect(_wire_projectile)
	_player.hit_enemy.connect(func(is_kill: bool): GameState.emit_signal("hit_confirmed", is_kill))
	_player.firing_visual_pulse.connect(func(rec: float):
		_shake = maxf(_shake, rec * 2.2 * SettingsManager.screen_shake)
		hud.pulse_reticle(rec)
	)
	entities.add_child(_player)
	_pvp_hp[local_pid] = 100

	_cam_target = _player.global_position
	cam.global_position = _clamp_camera_pos(_cam_target)

	# Spawn all connected remote human players deterministically for PvP
	if pvp_mode and NetworkManager.is_multiplayer:
		for pid_v in spawn_order:
			var pid: int = int(pid_v)
			if pid != local_pid:
				var sidx: int = spawn_order.find(pid)
				if sidx < 0:
					sidx = 0
				_spawn_remote_player(pid, pvp_spawns[sidx % pvp_spawns.size()])

	# Explosive Barrels & Spinning Blade Hazards (shared for both PvP and SP)
	for t_var in layout.get("barrels_red", []):
		_spawn_prop("barrel_red", t_var as Vector2i)
	for t_var in layout.get("barrels_blue", []):
		_spawn_prop("barrel_blue", t_var as Vector2i)

	for h_var in layout.get("hazards", []):
		var hd: Dictionary = h_var
		_spawn_hazard("blade", hd["tile"] as Vector2i)

	# Fixed weapon spawn pads (weighted random standard weapon per pad!)
	for pad_v in layout.get("weapon_pads", []):
		_weapon_pads.append(pad_v as Vector2i)
	_medkit_pads = map_builder.get_medkit_spawn_tiles()

	if pvp_mode:
		# Host spawns fixed weapon & dedicated medkit pads after brief settle so all clients finish loading
		if NetworkManager.is_host:
			for i in range(_weapon_pads.size()):
				_weapon_pad_timers[i] = 0.25
			for i in range(_medkit_pads.size()):
				_medkit_pad_timers[i] = 0.25
	else:
		# Offline mode: spawn weighted random standard weapons on fixed pads immediately
		for i in range(_weapon_pads.size()):
			var wpos: Vector2 = map_builder.tile_to_world(_weapon_pads[i])
			var wid: String = AssetCatalog.pick_random_weapon_id(true)
			_spawn_weapon_pickup(wid, wpos, -1, -1, Vector2.ZERO, true, i)
		# Dedicated medkit pads
		for i in range(_medkit_pads.size()):
			_spawn_pickup("medkit", map_builder.tile_to_world(_medkit_pads[i]), 30, 0, i)
		# Offline-only editor-placed pickups (coins / extra medkits)
		for pk_var in layout.get("pickups", []):
			var pkd: Dictionary = pk_var
			var pk_type: String = str(pkd["type"])
			if pk_type == "coin" or pk_type == "medkit":
				_spawn_pickup(pk_type, map_builder.tile_to_world(pkd["tile"] as Vector2i), int(pkd.get("amount", 10)))

	# STRICT PvP GUARANTEE: ZERO NPCs, ZERO enemies, ZERO AI in multiplayer PvP!
	if pvp_mode:
		return

	# Single-player offline only: spawn friendly NPCs & enemy waves
	var hero_row: int = int(GameState.HEROES[GameState.selected_hero]["row"])
	if GameState.get_active_map_id() == "outpost":
		_spawn_npc("quartermaster", "Chief Bramble", "Quartermaster", 1 if hero_row != 1 else 0, "quartermaster", false, Vector2i(18, 5))
		_spawn_npc("scout", "Scout Pip", "Outpost Ally", 2 if hero_row != 2 else 0, "scout", true, Vector2i(14, 15))
		_spawn_npc("tinker", "Tinker Vex", "Gate Engineer", 3 if hero_row != 3 else 1, "tinker", true, Vector2i(24, 13))
	else:
		_spawn_npc("quartermaster", "Chief Bramble", "Quartermaster", 1 if hero_row != 1 else 0, "quartermaster", false, Vector2i(18, 10))
		_spawn_npc("scout", "Scout Pip", "Arena Ally", 2 if hero_row != 2 else 0, "scout", true, Vector2i(15, 13))

	if active_run:
		_start_wave(1)
	else:
		_spawn_enemy("grub", map_builder.tile_to_world(Vector2i(12, 19)))
		_spawn_enemy("hopper", map_builder.tile_to_world(Vector2i(22, 11)))
		_spawn_enemy("moth", map_builder.tile_to_world(Vector2i(29, 12)))

func _spawn_remote_player(pid: int, tile: Vector2i) -> void:
	if _remote_players.has(pid):
		return
	var info: Dictionary = NetworkManager.peer_info.get(pid, {})
	var rp: Player = PLAYER_SCENE.instantiate() as Player
	rp.name = "Player_%d" % pid
	rp.peer_id = pid
	rp.is_remote = true
	rp.hero_id_override = str(info.get("hero", "bear"))
	rp.player_color_idx_override = int(info.get("color_idx", 0))
	rp.player_label = str(info.get("name", "P%d" % pid))
	rp.position = entities.to_local(map_builder.tile_to_world(tile))
	_remote_players[pid] = rp
	_pvp_hp[pid] = 100
	entities.add_child(rp)

func _on_peer_joined(_pid: int) -> void:
	# Lobby stays open; remote players spawn together on match_started
	pass

func _on_peer_left(pid: int) -> void:
	if _remote_players.has(pid):
		var node: Node = _remote_players[pid]
		_remote_players.erase(pid)
		if is_instance_valid(node):
			node.queue_free()
	_pvp_hp.erase(pid)
	_pvp_respawns.erase(pid)
	GameState.pvp_scores.erase(pid)
	GameState.emit_signal("hud_updated")
	# Last-player-standing automatic win detection!
	if NetworkManager.is_host and GameState.is_pvp_mode and not _pvp_match_ended_flag and (GameState.phase == "PLAYING" or GameState.phase == "PAUSED"):
		if _pvp_started_count >= 2 and NetworkManager.peer_info.size() <= 1:
			var winner_pid: int = 1
			for k in NetworkManager.peer_info.keys():
				winner_pid = int(k)
				break
			_finish_pvp_match(winner_pid, "LAST PLAYER STANDING")

func _on_pvp_match_started(map_idx: int, win_mode: String, kill_limit: int, duration_sec: int, drop_freq: String, spawn_order: Array) -> void:
	GameState.selected_map_idx = map_idx
	GameState.pvp_win_mode = win_mode
	GameState.pvp_kill_limit = kill_limit
	GameState.pvp_duration_sec = duration_sec
	GameState.pvp_drop_freq = drop_freq
	GameState.reset_run(GameState.selected_hero, true)
	GameState.pvp_time_left = float(duration_sec)
	_pvp_started_count = spawn_order.size()
	_pvp_match_ended_flag = false
	_pvp_timer_sync_accum = 0.0
	for pid_v in spawn_order:
		GameState.pvp_scores[int(pid_v)] = {"kills": 0, "deaths": 0}
	GameState.phase = "PLAYING"
	hud.close_all_modals()
	var banner: String = ("PVP · %s" % _format_clock(duration_sec)) if win_mode == "time" else ("PVP · %d KILLS · %s" % [kill_limit, _format_clock(duration_sec)])
	hud.set_wave_banner(banner)
	_wave_banner_timer = 2.8
	_setup_world(true, true, spawn_order)
	AudioManager.play_sfx("select-a", -2.0)
	GameState.emit_signal("pvp_timer_updated", GameState.pvp_time_left)
	GameState.emit_signal("hud_updated")

func _on_returned_to_lobby() -> void:
	_pvp_match_ended_flag = false
	hud.hide_dialogue()
	hud.close_options()
	if NetworkManager.is_multiplayer:
		GameState.phase = "LOBBY"
		hud.open_lobby()
	else:
		GameState.phase = "TITLE"
		_setup_world(false, false, [])
	GameState.emit_signal("hud_updated")

func _on_pvp_match_ended(_winner_peer: int, _final_scores: Dictionary, _reason: String, _final_roster: Array) -> void:
	_pvp_match_ended_flag = true
	GameState.phase = "PVP_END"
	AudioManager.play_sfx("coin-d", -1.0)
	GameState.emit_signal("hud_updated")

func _build_final_roster(scores_dict: Dictionary) -> Array:
	var roster: Array = []
	for pid_k in NetworkManager.peer_info.keys():
		var pid: int = int(pid_k)
		var info: Dictionary = NetworkManager.peer_info[pid_k]
		var sd: Dictionary = scores_dict.get(pid, {"kills": 0, "deaths": 0})
		roster.append({
			"pid": pid,
			"name": str(info.get("name", "P%d" % pid)),
			"hero": str(info.get("hero", "fox")),
			"color_idx": int(info.get("color_idx", 0)),
			"kills": int(sd.get("kills", 0)),
			"deaths": int(sd.get("deaths", 0)),
		})
	roster.sort_custom(func(a, b):
		if int(a["kills"]) != int(b["kills"]):
			return int(a["kills"]) > int(b["kills"])
		if int(a["deaths"]) != int(b["deaths"]):
			return int(a["deaths"]) < int(b["deaths"])
		return int(a["pid"]) < int(b["pid"])
	)
	return roster

func _finish_pvp_match(winner_peer: int, reason: String) -> void:
	if not NetworkManager.is_host or _pvp_match_ended_flag:
		return
	_pvp_match_ended_flag = true
	var roster: Array = _build_final_roster(GameState.pvp_scores)
	NetworkManager.host_broadcast_match_end(winner_peer, GameState.pvp_scores.duplicate(true), reason, roster)

func _pick_time_winner() -> int:
	var roster: Array = _build_final_roster(GameState.pvp_scores)
	if roster.is_empty():
		return -1
	if roster.size() >= 2 and int(roster[0]["kills"]) == int(roster[1]["kills"]) and int(roster[0]["deaths"]) == int(roster[1]["deaths"]):
		return -1 # Draw
	return int(roster[0]["pid"])

func _format_clock(total_sec: int) -> String:
	var s: int = maxi(0, total_sec)
	return "%02d:%02d" % [floori(float(s) / 60.0), s % 60]

func _get_medkit_respawn_interval() -> float:
	match GameState.pvp_drop_freq:
		"very_low": return 28.0
		"high": return 9.0
		_: return 16.0

# ---------------------------------------------------------------------------
# NodePath-Safe Network Sync Handlers
# ---------------------------------------------------------------------------
func _on_remote_state_received(peer_id: int, state: Array) -> void:
	if _remote_players.has(peer_id):
		var rp: Player = _remote_players[peer_id] as Player
		if rp != null and is_instance_valid(rp):
			rp.apply_remote_state(state)

func _on_remote_projectile_received(data: Array) -> void:
	if data.size() < 9:
		return
	var owner_p: int = int(data[0])
	if owner_p == NetworkManager.get_local_peer_id():
		return
	if _remote_players.has(owner_p):
		var rp: Player = _remote_players[owner_p] as Player
		if rp != null and is_instance_valid(rp):
			rp.trigger_remote_muzzle()
	var wid_idx: int = clampi(int(data[5]), 0, AssetCatalog.WEAPON_ORDER.size() - 1)
	var wid: String = AssetCatalog.WEAPON_ORDER[wid_idx]
	var w: Dictionary = AssetCatalog.get_weapon_data(wid)
	var proj_type: String = str(w["proj_type"])
	var proj_color: Color = Color("#ff9d52") if proj_type == "heavy" else Color("#ffd982")
	if proj_type == "sniper":
		proj_color = Color("#fff7ec")
	AudioManager.play_sfx(str(w["sfx"]), -8.0, 0.08)

	var bullet: Projectile = PROJ_SCENE.instantiate() as Projectile
	bullet.position = Vector2(float(data[1]), float(data[2]))
	bullet.direction = Vector2(float(data[3]), float(data[4])).normalized()
	bullet.speed = float(w["speed"])
	bullet.damage = int(data[6])
	bullet.from_player = true
	bullet.owner_peer = owner_p
	bullet.pierce = int(data[8])
	bullet.max_range = float(w["range"])
	bullet.color = proj_color
	bullet.proj_type = proj_type
	bullet.blast_radius = float(w["blast_radius"])
	bullet.knockback = float(w["knockback"])
	bullet.weapon_name = str(w["name"])
	# Only the Host resolves authoritative PvP hits & damage!
	bullet.is_visual_only = not NetworkManager.is_authority()
	_wire_projectile(bullet)
	call_deferred("add_child", bullet)

func _on_remote_melee_received(peer_id: int, angle: float, wid: String, pos: Vector2) -> void:
	if _remote_players.has(peer_id):
		var rp: Player = _remote_players[peer_id] as Player
		if rp != null and is_instance_valid(rp):
			rp.trigger_remote_melee(angle)
	# Authoritative Host validation for joining players' melee swings!
	if NetworkManager.is_host and GameState.is_pvp_mode and not _pvp_match_ended_flag:
		var origin: Vector2 = pos
		if _remote_players.has(peer_id):
			var attacker_node: Player = _remote_players[peer_id] as Player
			if attacker_node != null and is_instance_valid(attacker_node):
				if attacker_node.is_dead():
					return
				# Trust live authoritative position if sender drifted slightly
				if origin.distance_to(attacker_node.global_position) > 48.0:
					origin = attacker_node.global_position
		var w: Dictionary = AssetCatalog.get_weapon_data(wid)
		var dmg: int = int(w["damage"])
		var reach: float = float(w["range"])
		var aim_dir: Vector2 = Vector2.RIGHT.rotated(angle)
		for p_node in get_tree().get_nodes_in_group("all_players"):
			if not is_instance_valid(p_node) or not (p_node is Player):
				continue
			var op: Player = p_node as Player
			if op.peer_id == peer_id or op.is_dead():
				continue
			var diff_p: Vector2 = op.global_position - origin
			var dist_p: float = diff_p.length()
			if dist_p < reach + 16.0:
				var dir_p: Vector2 = diff_p.normalized() if dist_p > 0.01 else aim_dir
				if dist_p < 18.0 or dir_p.dot(aim_dir) > -0.15:
					NetworkManager.host_apply_damage(op.peer_id, dmg, dir_p * float(w["knockback"]), peer_id, str(w["name"]))
		for prop_node in get_tree().get_nodes_in_group("props").duplicate():
			if not is_instance_valid(prop_node) or not (prop_node is Node2D):
				continue
			var prop: Node2D = prop_node as Node2D
			if origin.distance_to(prop.global_position) < reach + 14.0 and prop.has_method("take_damage"):
				prop.take_damage(int(dmg * 1.35))

func _on_remote_damage_applied(target_peer: int, amount: int, _unused_sh: int, knockback: Vector2, attacker_peer: int, source: String, _unused_d: bool) -> void:
	if not GameState.is_pvp_mode:
		return
	var local_pid: int = NetworkManager.get_local_peer_id()
	# Apply damage locally on the victim's own Player instance
	if target_peer == local_pid and _player != null and is_instance_valid(_player):
		_player.take_damage(amount, knockback, source, attacker_peer)
	elif _remote_players.has(target_peer):
		var rp: Player = _remote_players[target_peer] as Player
		if rp != null and is_instance_valid(rp):
			_spawn_float("-%d" % amount, Color("#f27262"), rp.global_position)
	if attacker_peer == local_pid and target_peer != local_pid:
		GameState.emit_signal("hit_confirmed", false)

	# Host tracks authoritative PvP HP, deaths, kills & victory!
	if NetworkManager.is_host and not _pvp_match_ended_flag:
		if not _pvp_hp.has(target_peer):
			_pvp_hp[target_peer] = 100
		if int(_pvp_hp[target_peer]) <= 0:
			return
		var new_hp: int = maxi(0, int(_pvp_hp[target_peer]) - amount)
		_pvp_hp[target_peer] = new_hp
		if _remote_players.has(target_peer):
			(_remote_players[target_peer] as Player).set_remote_hp_ratio(float(new_hp) / 100.0)
		if new_hp <= 0:
			_pvp_respawns[target_peer] = 2.5
			var sc: Dictionary = GameState.pvp_scores.duplicate(true)
			if not sc.has(target_peer):
				sc[target_peer] = {"kills": 0, "deaths": 0}
			sc[target_peer]["deaths"] = int(sc[target_peer]["deaths"]) + 1
			if attacker_peer > 0 and attacker_peer != target_peer:
				if not sc.has(attacker_peer):
					sc[attacker_peer] = {"kills": 0, "deaths": 0}
				sc[attacker_peer]["kills"] = int(sc[attacker_peer]["kills"]) + 1
			GameState.pvp_scores = sc
			NetworkManager.host_broadcast_kill(target_peer, attacker_peer, source, sc)
			if GameState.pvp_win_mode == "kills" and attacker_peer > 0 and attacker_peer != target_peer and int(sc[attacker_peer]["kills"]) >= GameState.pvp_kill_limit:
				_finish_pvp_match(attacker_peer, "KILL LIMIT REACHED (%d)" % GameState.pvp_kill_limit)

func _on_remote_heal_received(peer_id: int, amount: int) -> void:
	if not NetworkManager.is_host or not GameState.is_pvp_mode:
		return
	var cur_hp: int = int(_pvp_hp.get(peer_id, 100))
	if cur_hp <= 0:
		return
	var new_hp: int = mini(100, cur_hp + clampi(amount, 1, 50))
	_pvp_hp[peer_id] = new_hp
	if _remote_players.has(peer_id):
		var rp: Player = _remote_players[peer_id] as Player
		if rp != null and is_instance_valid(rp):
			rp.set_remote_hp_ratio(float(new_hp) / 100.0)

func _on_remote_respawn_received(target_peer: int, pos: Vector2) -> void:
	_pvp_hp[target_peer] = 100
	if target_peer == NetworkManager.get_local_peer_id() and _player != null and is_instance_valid(_player):
		GameState.respawn_reset()
		_player.snap_to(pos)
		_player.set_dead(false)
		_player.play_respawn_anim()
		hud.play_respawn_fade()
		_spawn_explosion_ring(pos, 26.0, true)
		if _cam_target.distance_to(pos) > 260.0:
			_cam_target = _cam_target.lerp(pos, 0.55)
		_spawn_float("RESPAWNED!", Color("#6dd1b8"), pos)
	elif _remote_players.has(target_peer):
		var rp: Player = _remote_players[target_peer] as Player
		if rp != null and is_instance_valid(rp):
			rp.snap_to(pos)
			rp.set_remote_hp_ratio(1.0)
			rp.set_dead(false)
			rp.play_respawn_anim()
			_spawn_explosion_ring(pos, 24.0, true)

func _pick_safest_pvp_spawn(for_peer: int) -> Vector2:
	var tiles: Array[Vector2i] = map_builder.get_pvp_spawn_tiles()
	var best_pos: Vector2 = map_builder.tile_to_world(tiles[0])
	var best_min_d: float = -1.0
	for t in tiles:
		var cand: Vector2 = map_builder.tile_to_world(t)
		var min_d: float = 99999.0
		for p_node in get_tree().get_nodes_in_group("all_players"):
			if not is_instance_valid(p_node) or not (p_node is Player):
				continue
			var pl: Player = p_node as Player
			if pl.peer_id == for_peer or pl.is_dead():
				continue
			min_d = minf(min_d, cand.distance_to(pl.global_position))
		if min_d > best_min_d:
			best_min_d = min_d
			best_pos = cand
	return best_pos

func _wire_projectile(proj: Projectile) -> void:
	proj.exploded.connect(func(pos: Vector2, rad: float, dmg: int, from_p: bool, owner_p: int):
		call_deferred("_apply_explosion", pos, rad, dmg, from_p, "rocket", owner_p)
	)
	proj.hit_target.connect(func(is_p: bool):
		if is_p:
			GameState.emit_signal("hit_confirmed", false)
	)
	proj.hit_pvp_player.connect(func(target_peer: int, dmg: int, knock: Vector2, owner_p: int, src: String):
		if NetworkManager.is_authority() and GameState.is_pvp_mode:
			NetworkManager.host_apply_damage(target_peer, dmg, knock, owner_p, src)
	)

func _spawn_npc(id: String, npc_name: String, title: String, row: int, role: String, can_fight: bool, tile: Vector2i) -> void:
	var n: DesertNpc = NPC_SCENE.instantiate() as DesertNpc
	n.npc_id = id
	n.npc_name = npc_name
	n.npc_title = title
	n.sprite_row = row
	n.role = role
	n.can_fight = can_fight
	n.position = entities.to_local(map_builder.tile_to_world(tile))
	entities.call_deferred("add_child", n)

func _spawn_prop(kind: String, tile: Vector2i) -> void:
	var p: WorldProp = PROP_SCENE.instantiate() as WorldProp
	p.prop_kind = kind
	p.position = entities.to_local(map_builder.tile_to_world(tile))
	p.destroyed.connect(_on_prop_destroyed)
	entities.call_deferred("add_child", p)

func _spawn_hazard(_kind: String, tile: Vector2i) -> void:
	var h: DesertHazard = HAZARD_SCENE.instantiate() as DesertHazard
	h.hazard_kind = "blade"
	h.position = entities.to_local(map_builder.tile_to_world(tile))
	entities.call_deferred("add_child", h)

func _spawn_pickup(kind: String, pos: Vector2, amount: int, uid: int = 0, pad_index: int = -1) -> void:
	if GameState.is_pvp_mode and kind == "coin":
		return
	var item: ItemPickup = PICKUP_SCENE.instantiate() as ItemPickup
	item.position = entities.to_local(pos)
	item.pickup_uid = uid
	item.setup(kind, amount, pad_index)
	item.picked_up.connect(func(_t: String, txt: String, col: Color, wpos: Vector2):
		if SettingsManager.show_damage_numbers:
			_spawn_float(txt, col, wpos)
	)
	item.claimed_pad.connect(func(pidx: int):
		if pidx >= 0 and (not GameState.is_pvp_mode or NetworkManager.is_host):
			_medkit_pad_timers[pidx] = _get_medkit_respawn_interval() if GameState.is_pvp_mode else 25.0
	)
	entities.call_deferred("add_child", item)

func _on_remote_item_spawn_received(uid: int, kind: String, pos: Vector2, amount: int, pad_index: int) -> void:
	_spawn_pickup(kind, pos, amount, uid, pad_index)

func _on_remote_item_removed(uid: int) -> void:
	for pk_node in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(pk_node) and pk_node is ItemPickup:
			var pk: ItemPickup = pk_node as ItemPickup
			if pk.pickup_uid == uid:
				pk.force_remove()

func _on_remote_explosion_fx_received(pos: Vector2, radius: float, is_emp: bool) -> void:
	AudioManager.play_variant("explosion", -1.0)
	_shake = maxf(_shake, 7.0 * SettingsManager.screen_shake)
	_spawn_explosion_ring(pos, radius, is_emp)

func _on_remote_prop_broken_received(pos: Vector2, kind: String) -> void:
	for p_node in get_tree().get_nodes_in_group("props"):
		if is_instance_valid(p_node) and p_node is WorldProp:
			var wp: WorldProp = p_node as WorldProp
			if wp.prop_kind == kind and wp.global_position.distance_to(pos) < 8.0 and not wp.is_destroyed():
				wp.take_damage(9999)
				break

func _has_active_weapon_on_pad(pad_idx: int) -> bool:
	if pad_idx < 0:
		return false
	for wp_node in get_tree().get_nodes_in_group("weapon_pickups"):
		if is_instance_valid(wp_node) and wp_node is WeaponPickup:
			var wp: WeaponPickup = wp_node as WeaponPickup
			if wp.is_map_spawn and wp.pad_index == pad_idx and not wp._claimed:
				return true
	return false

func _spawn_weapon_pickup(weapon_id: String, pos: Vector2, mag: int, reserve: int, toss_vel: Vector2, is_map_spawn: bool = false, pad_index: int = -1, forced_id: int = -1) -> int:
	if is_map_spawn and _has_active_weapon_on_pad(pad_index):
		return -1
	var pid: int = forced_id if forced_id > 0 else _next_wpickup_id
	if forced_id <= 0:
		_next_wpickup_id += 1
	else:
		_next_wpickup_id = maxi(_next_wpickup_id, forced_id + 1)
	var wp: WeaponPickup = WEAPON_PICKUP_SCENE.instantiate() as WeaponPickup
	wp.position = entities.to_local(pos)
	wp.setup(pid, weapon_id, mag, reserve, toss_vel, is_map_spawn, pad_index)
	wp.despawned.connect(_on_weapon_pickup_despawned)
	entities.call_deferred("add_child", wp)
	return pid

func _on_weapon_pickup_despawned(pickup_id: int) -> void:
	if GameState.is_pvp_mode and NetworkManager.is_host:
		NetworkManager.host_remove_weapon_pickup(pickup_id)

func _on_remote_weapon_spawn_received(pickup_id: int, wid: String, mag: int, resv: int, pos: Vector2, toss_vel: Vector2, is_map_spawn: bool, pad_index: int) -> void:
	for wp_node in get_tree().get_nodes_in_group("weapon_pickups"):
		if is_instance_valid(wp_node) and wp_node is WeaponPickup:
			var existing: WeaponPickup = wp_node as WeaponPickup
			if existing.pickup_id == pickup_id:
				return
			if is_map_spawn and existing.is_map_spawn and existing.pad_index == pad_index and not existing._claimed:
				return
	_spawn_weapon_pickup(wid, pos, mag, resv, toss_vel, is_map_spawn, pad_index, pickup_id)

func _on_remote_weapon_removed_received(pickup_id: int) -> void:
	for wp_node in get_tree().get_nodes_in_group("weapon_pickups"):
		if is_instance_valid(wp_node) and wp_node is WeaponPickup:
			if (wp_node as WeaponPickup).pickup_id == pickup_id:
				(wp_node as WeaponPickup).force_remove()

func _spawn_enemy(kind: String, pos: Vector2) -> void:
	if GameState.is_pvp_mode:
		return
	var e: DesertEnemy = ENEMY_SCENE.instantiate() as DesertEnemy
	e.enemy_kind = kind
	e.position = entities.to_local(pos)
	e.defeated.connect(_on_enemy_defeated)
	e.spawned_projectile.connect(_wire_projectile)
	entities.call_deferred("add_child", e)
	if kind == "boss" and not _boss_intro_shown and GameState.phase == "PLAYING":
		_boss_intro_shown = true
		GameState.phase = "DIALOGUE"
		hud.show_dialogue("Ironfang", "Rift Raider Boss", 3, "YOU WILL NEVER DEFEAT ME!", [
			{"id": "close", "label": "FIGHT!", "primary": true}
		])
		AudioManager.play_sfx("explosion-c", -2.0)
		GameState.emit_signal("hud_updated")

func _start_singleplayer_run(hero_id: String) -> void:
	NetworkManager.leave_session()
	AudioManager.play_sfx("select-a", -3.0)
	GameState.reset_run(hero_id, false)
	GameState.phase = "PLAYING"
	hud.close_all_modals()
	_setup_world(true, false, [])
	GameState.emit_signal("hud_updated")

func _respawn_local_player() -> void:
	if GameState.is_pvp_mode:
		return
	if _player == null or not is_instance_valid(_player):
		_start_singleplayer_run(GameState.selected_hero)
		return
	GameState.respawn_reset()
	var sp: Vector2 = map_builder.tile_to_world(MapBuilder.PLAYER_SPAWN_TILE)
	_player.snap_to(sp)
	_player.set_dead(false)
	_player.play_respawn_anim()
	hud.play_respawn_fade()
	_spawn_explosion_ring(sp, 28.0, true)
	if _cam_target.distance_to(sp) > 260.0:
		_cam_target = _cam_target.lerp(sp, 0.55)
	GameState.phase = "PLAYING"
	_spawn_float("RESPAWNED!", Color("#6dd1b8"), _player.global_position)
	GameState.emit_signal("hud_updated")

func _start_wave(wave_num: int) -> void:
	if GameState.is_pvp_mode:
		return
	GameState.wave = wave_num
	var spec: Dictionary = WAVE_SPECS[mini(wave_num - 1, WAVE_SPECS.size() - 1)]
	_spawn_queue.clear()
	for k in ["grub", "moth", "hopper", "brute"]:
		for _i in range(int(spec[k])):
			_spawn_queue.append(k)
	_spawn_queue.shuffle()
	if bool(spec["boss"]):
		_spawn_queue.append("boss")
	_spawn_timer = 0.5
	_wave_banner_timer = 2.6
	hud.set_wave_banner(str(spec["title"]))
	GameState.emit_signal("hud_updated")

func _process(delta: float) -> void:
	_attract_t += delta
	_shake = maxf(0.0, _shake - delta * 20.0)

	if GameState.phase == "TITLE" or GameState.phase == "LOBBY":
		var attract := Vector2(
			MapBuilder.WORLD_WIDTH * 0.5 + cos(_attract_t * 0.22) * 85.0,
			MapBuilder.WORLD_HEIGHT * 0.5 + sin(_attract_t * 0.17) * 48.0
		)
		cam.global_position = _clamp_camera_pos(attract)
		return

	if _player != null and is_instance_valid(_player):
		var desired: Vector2 = _player.global_position
		if GameState.phase == "PLAYING" and not GameState.is_touch_ui() and not _player.is_dead():
			var vp_sz: Vector2 = get_viewport().get_visible_rect().size
			var mouse_norm: Vector2 = ((get_viewport().get_mouse_position() / maxf(1.0, vp_sz.x)) - Vector2(0.5, 0.5 * vp_sz.y / maxf(1.0, vp_sz.x)))
			var look_ahead: Vector2 = (mouse_norm * 46.0 * SettingsManager.mouse_sensitivity).limit_length(38.0)
			desired += look_ahead
		_cam_target = _cam_target.lerp(desired, minf(1.0, delta * 8.5))
		var shake_off := Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
		cam.global_position = _clamp_camera_pos(_cam_target + shake_off)
		hud.set_player_screen_pos(_player.get_global_transform_with_canvas().origin)
	else:
		hud.set_player_screen_pos(Vector2(-999, -999))

	if GameState.phase != "PLAYING" and not (GameState.is_pvp_mode and GameState.phase == "PAUSED"):
		return

	if _wave_banner_timer > 0.0:
		_wave_banner_timer -= delta
		if _wave_banner_timer <= 0.0:
			hud.set_wave_banner("")

	# Host-authoritative PvP match timer, respawns & dynamic item drop pacing (ZERO AI/waves!)
	if GameState.is_pvp_mode:
		if not _pvp_match_ended_flag:
			GameState.pvp_time_left = maxf(0.0, GameState.pvp_time_left - delta)
			GameState.emit_signal("pvp_timer_updated", GameState.pvp_time_left)
			if NetworkManager.is_host:
				_pvp_timer_sync_accum += delta
				if _pvp_timer_sync_accum >= 1.0:
					_pvp_timer_sync_accum = 0.0
					NetworkManager.host_sync_timer(GameState.pvp_time_left)
				if GameState.pvp_time_left <= 0.0:
					NetworkManager.host_sync_timer(0.0)
					_finish_pvp_match(_pick_time_winner(), "TIME UP")

				# Host-authoritative fixed weapon pad respawns (only when empty after collection!)
				var w_ready: Array[int] = []
				for idx_k in _weapon_pad_timers.keys():
					var widx: int = int(idx_k)
					_weapon_pad_timers[widx] = float(_weapon_pad_timers[widx]) - delta
					if float(_weapon_pad_timers[widx]) <= 0.0:
						w_ready.append(widx)
				for widx in w_ready:
					_weapon_pad_timers.erase(widx)
					if widx >= 0 and widx < _weapon_pads.size() and not _has_active_weapon_on_pad(widx):
						var wid: String = AssetCatalog.pick_random_weapon_id(true)
						var wdata: Dictionary = AssetCatalog.get_weapon_data(wid)
						var wpid: int = _next_wpickup_id
						_next_wpickup_id += 1
						NetworkManager.host_spawn_weapon_pickup(
							wpid, wid, int(wdata["mag"]), int(wdata["reserve"]),
							map_builder.tile_to_world(_weapon_pads[widx]), Vector2.ZERO, true, widx
						)

				# Host-authoritative dedicated medkit spawn pad respawns
				var m_ready: Array[int] = []
				for mid_k in _medkit_pad_timers.keys():
					var midx: int = int(mid_k)
					_medkit_pad_timers[midx] = float(_medkit_pad_timers[midx]) - delta
					if float(_medkit_pad_timers[midx]) <= 0.0:
						m_ready.append(midx)
				for midx in m_ready:
					_medkit_pad_timers.erase(midx)
					if midx >= 0 and midx < _medkit_pads.size():
						var uid: int = _next_item_uid
						_next_item_uid += 1
						NetworkManager.host_spawn_item_pickup(uid, "medkit", map_builder.tile_to_world(_medkit_pads[midx]), 30, midx)

		if NetworkManager.is_host and not _pvp_match_ended_flag:
			var done_peers: Array[int] = []
			for pid_k in _pvp_respawns.keys():
				var pid: int = int(pid_k)
				_pvp_respawns[pid] = float(_pvp_respawns[pid]) - delta
				if float(_pvp_respawns[pid]) <= 0.0:
					done_peers.append(pid)
			for dp in done_peers:
				_pvp_respawns.erase(dp)
				var sp_pos: Vector2 = _pick_safest_pvp_spawn(dp)
				NetworkManager.host_broadcast_respawn(dp, sp_pos)
		hud.set_boss_bar("", 0, 0)
	else:
		# Offline pad respawns (fixed weapon pads + dedicated medkit pads)
		var off_w_ready: Array[int] = []
		for idx_k in _weapon_pad_timers.keys():
			var widx: int = int(idx_k)
			_weapon_pad_timers[widx] = float(_weapon_pad_timers[widx]) - delta
			if float(_weapon_pad_timers[widx]) <= 0.0:
				off_w_ready.append(widx)
		for widx in off_w_ready:
			_weapon_pad_timers.erase(widx)
			if widx >= 0 and widx < _weapon_pads.size() and not _has_active_weapon_on_pad(widx):
				var wid: String = AssetCatalog.pick_random_weapon_id(true)
				_spawn_weapon_pickup(wid, map_builder.tile_to_world(_weapon_pads[widx]), -1, -1, Vector2.ZERO, true, widx)

		var off_m_ready: Array[int] = []
		for mid_k in _medkit_pad_timers.keys():
			var midx: int = int(mid_k)
			_medkit_pad_timers[midx] = float(_medkit_pad_timers[midx]) - delta
			if float(_medkit_pad_timers[midx]) <= 0.0:
				off_m_ready.append(midx)
		for midx in off_m_ready:
			_medkit_pad_timers.erase(midx)
			if midx >= 0 and midx < _medkit_pads.size():
				_spawn_pickup("medkit", map_builder.tile_to_world(_medkit_pads[midx]), 30, 0, midx)

		# Single-player offline wave spawning only
		if not _spawn_queue.is_empty():
			_spawn_timer -= delta
			if _spawn_timer <= 0.0 and get_tree().get_nodes_in_group("enemies").size() < 14:
				var next_kind: String = _spawn_queue.pop_front()
				var fallback_spawns: Array[Vector2i] = map_builder.get_pvp_spawn_tiles()
				var fallback_tile: Vector2i = fallback_spawns[randi() % fallback_spawns.size()] if not fallback_spawns.is_empty() else MapBuilder.PLAYER_SPAWN_TILE
				var spawn_pos: Vector2 = map_builder.tile_to_world(fallback_tile) + Vector2(randf_range(-12, 12), randf_range(-12, 12))
				_spawn_enemy(next_kind, spawn_pos)
				_spawn_timer = 1.6 if next_kind == "boss" else maxf(0.7, 1.4 - GameState.wave * 0.14)
		elif get_tree().get_nodes_in_group("enemies").is_empty():
			if GameState.wave >= GameState.max_waves:
				GameState.phase = "VICTORY"
				GameState.save_data()
				AudioManager.play_sfx("coin-d", -1.0)
				GameState.emit_signal("hud_updated")
			else:
				_wave_clear_timer += delta
				if _wave_clear_timer >= 2.4:
					_wave_clear_timer = 0.0
					GameState.hp = mini(GameState.max_hp, GameState.hp + 25)
					_start_wave(GameState.wave + 1)

		var boss: DesertEnemy = null
		for e_node in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e_node) and e_node is DesertEnemy:
				var e: DesertEnemy = e_node as DesertEnemy
				if not e._is_dead and e.enemy_kind == "boss":
					boss = e
					break
		if boss != null and is_instance_valid(boss):
			hud.set_boss_bar("IRONFANG", boss.hp, boss.max_hp)
		else:
			hud.set_boss_bar("", 0, 0)

	hud.set_prompt(_get_interact_prompt())

	_radar_timer += delta
	if _radar_timer >= 0.12:
		_radar_timer = 0.0
		_update_radar()

func _get_interact_prompt() -> String:
	if _player == null or not is_instance_valid(_player) or _player.is_dead():
		return ""
	var best_wp: WeaponPickup = _find_nearest_weapon_pickup(30.0)
	if best_wp != null:
		return best_wp.get_prompt_text()
	var key_lbl: String = SettingsManager.get_binding_label("interact")
	if not GameState.is_pvp_mode:
		for n_node in get_tree().get_nodes_in_group("npcs"):
			if is_instance_valid(n_node) and n_node is DesertNpc:
				var n: DesertNpc = n_node as DesertNpc
				if _player.global_position.distance_to(n.global_position) < 34.0:
					return "[%s] %s" % [key_lbl, n.npc_name.to_upper()]
	return ""

func _find_nearest_weapon_pickup(max_dist: float) -> WeaponPickup:
	if _player == null or not is_instance_valid(_player):
		return null
	var best: WeaponPickup = null
	var best_d: float = max_dist
	for wp_node in get_tree().get_nodes_in_group("weapon_pickups"):
		if is_instance_valid(wp_node) and wp_node is WeaponPickup:
			var wp: WeaponPickup = wp_node as WeaponPickup
			if not wp.can_be_picked_up():
				continue
			var d: float = _player.global_position.distance_to(wp.global_position)
			if d < best_d:
				best_d = d
				best = wp
	return best

func _handle_interact() -> void:
	if GameState.phase != "PLAYING" or _player == null or not is_instance_valid(_player) or _player.is_dead():
		return
	var wp: WeaponPickup = _find_nearest_weapon_pickup(32.0)
	if wp != null:
		if NetworkManager.is_multiplayer and not NetworkManager.is_authority():
			NetworkManager.request_weapon_claim(wp.pickup_id)
		else:
			_authorize_weapon_claim(wp.pickup_id, NetworkManager.get_local_peer_id())
		return
	if not GameState.is_pvp_mode:
		for n_node in get_tree().get_nodes_in_group("npcs"):
			if is_instance_valid(n_node) and n_node is DesertNpc:
				var n: DesertNpc = n_node as DesertNpc
				if _player.global_position.distance_to(n.global_position) < 36.0:
					_open_npc_dialogue(n)
					return

func _authorize_weapon_claim(pickup_id: int, by_peer: int) -> void:
	if not NetworkManager.is_authority():
		return
	for wp_node in get_tree().get_nodes_in_group("weapon_pickups"):
		if is_instance_valid(wp_node) and wp_node is WeaponPickup:
			var wp: WeaponPickup = wp_node as WeaponPickup
			if wp.pickup_id == pickup_id and wp.can_be_picked_up():
				var wid: String = wp.weapon_id
				var mag: int = wp.mag_ammo
				var resv: int = wp.reserve_ammo
				var wpos: Vector2 = wp.global_position
				var pad_idx: int = wp.pad_index
				var is_pad_spawn: bool = wp.is_map_spawn
				if wp.try_claim(by_peer):
					if is_pad_spawn and pad_idx >= 0:
						_weapon_pad_timers[pad_idx] = 18.0 if GameState.is_pvp_mode else 24.0
					if NetworkManager.is_multiplayer:
						NetworkManager.broadcast_weapon_grant(pickup_id, by_peer, wid, mag, resv, wpos)
					else:
						_apply_weapon_grant(by_peer, wid, mag, resv, wpos)
				return

func _on_remote_weapon_claim_received(pickup_id: int, by_peer: int, wid: String, mag: int, resv: int, wpos: Vector2) -> void:
	for wp_node in get_tree().get_nodes_in_group("weapon_pickups"):
		if is_instance_valid(wp_node) and wp_node is WeaponPickup:
			if (wp_node as WeaponPickup).pickup_id == pickup_id:
				(wp_node as WeaponPickup).force_remove()
	if by_peer == NetworkManager.get_local_peer_id():
		_apply_weapon_grant(by_peer, wid, mag, resv, wpos)

func _apply_weapon_grant(_by_peer: int, wid: String, mag: int, resv: int, wpos: Vector2) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var dropped: Dictionary = _player.equip_picked_weapon(wid, mag, resv, true)
	var w: Dictionary = AssetCatalog.get_weapon_data(wid)
	_spawn_float("GOT %s!" % str(w["name"]).to_upper(), Color("#ffd982"), wpos)
	if bool(dropped.get("dropped", false)):
		var toss_dir: Vector2 = Vector2.RIGHT.rotated(_player.get_aim_angle() + randf_range(-0.4, 0.4))
		_spawn_or_sync_drop(str(dropped["weapon_id"]), int(dropped["mag"]), int(dropped["reserve"]), toss_dir, _player.global_position)

func _on_player_drop_requested(wid: String, mag: int, resv: int, dir: Vector2, pos: Vector2) -> void:
	_spawn_or_sync_drop(wid, mag, resv, dir, pos)

func _spawn_or_sync_drop(wid: String, mag: int, resv: int, dir: Vector2, pos: Vector2) -> void:
	if NetworkManager.is_multiplayer:
		NetworkManager.send_weapon_drop(wid, mag, resv, pos + dir * 10.0, dir * 82.0)
	else:
		_spawn_weapon_pickup(wid, pos + dir * 10.0, mag, resv, dir * 82.0, false, -1)

func _on_remote_weapon_drop_received(_unused_pid: int, wid: String, mag: int, resv: int, pos: Vector2, toss_vel: Vector2) -> void:
	if NetworkManager.is_host and GameState.is_pvp_mode:
		var wpid: int = _next_wpickup_id
		_next_wpickup_id += 1
		NetworkManager.host_spawn_weapon_pickup(wpid, wid, mag, resv, pos, toss_vel, false, -1)
	elif not NetworkManager.is_multiplayer:
		_spawn_weapon_pickup(wid, pos, mag, resv, toss_vel, false, -1)

func _open_npc_dialogue(npc: DesertNpc) -> void:
	AudioManager.play_sfx("select-a", -3.0)
	GameState.phase = "DIALOGUE"
	if npc.role == "quartermaster":
		var actions: Array = []
		var msg: String = "Grab medkits or a fresh Rocket Launcher before the next wave!"
		if GameState.quest_state == "available":
			msg = "Raiders are swarming the outpost. Clear 8 foes for 60G!"
			actions.append({"id": "accept_quest", "label": "ACCEPT", "primary": true})
		elif GameState.quest_state == "ready":
			msg = "Great shooting! Here is your bounty payout."
			actions.append({"id": "claim_quest", "label": "CLAIM %dG" % GameState.quest_reward, "primary": true})
		actions.append({"id": "buy_medkit", "label": "MED 30G", "disabled": GameState.coins < 30 or GameState.hp >= GameState.max_hp})
		actions.append({"id": "buy_launcher", "label": "ROCKET 75G", "disabled": GameState.coins < 75})
		actions.append({"id": "close", "label": "CLOSE"})
		hud.show_dialogue(npc.npc_name, npc.npc_title, npc.sprite_row, msg, actions)
	elif npc.role == "tinker":
		var actions: Array = []
		if not GameState.ally_boosted:
			actions.append({"id": "boost_allies", "label": "BOOST 50G", "primary": true, "disabled": GameState.coins < 50})
		actions.append({"id": "close", "label": "BACK"})
		hud.show_dialogue(npc.npc_name, npc.npc_title, npc.sprite_row,
			"Watch out for spinning blades! Drop empty guns and grab fresh ones.", actions)
	else:
		hud.show_dialogue(npc.npc_name, npc.npc_title, npc.sprite_row,
			"Red barrels fire shrapnel and blue barrels shock foes. Watch your blast radius!", [{"id": "close", "label": "OK", "primary": true}])
	GameState.emit_signal("hud_updated")

func _handle_dialogue_action(aid: String) -> void:
	if aid == "close":
		hud.hide_dialogue()
		GameState.phase = "PLAYING"
		GameState.emit_signal("hud_updated")
		return
	elif aid == "accept_quest":
		GameState.quest_state = "active"
		AudioManager.play_sfx("select-a", -2.0)
	elif aid == "claim_quest":
		GameState.coins += GameState.quest_reward
		GameState.add_score(150)
		GameState.quest_state = "done"
		AudioManager.play_variant("coin", -2.0)
	elif aid == "buy_medkit" and GameState.coins >= 30:
		GameState.coins -= 30
		GameState.hp = mini(GameState.max_hp, GameState.hp + 50)
		AudioManager.play_sfx("coin-c", -2.0)
	elif aid == "buy_launcher" and GameState.coins >= 75 and _player != null:
		GameState.coins -= 75
		_spawn_weapon_pickup("launcher", _player.global_position + Vector2(0, 14), 2, 4, Vector2(0, 30), false, -1)
		AudioManager.play_sfx("coin-d", -2.0)
	elif aid == "boost_allies" and GameState.coins >= 50:
		GameState.coins -= 50
		GameState.ally_boosted = true
		AudioManager.play_sfx("coin-d", -2.0)
	hud.hide_dialogue()
	GameState.phase = "PLAYING"
	GameState.emit_signal("hud_updated")

func _on_enemy_defeated(kind: String, pos: Vector2) -> void:
	_spawn_pickup("coin", pos + Vector2(-5, 0), 20 if kind == "boss" else (12 if kind == "brute" else 6))
	if kind == "boss":
		call_deferred("_apply_explosion", pos, 64.0, 45, true, "boss", 1)
		_spawn_pickup("medkit", pos + Vector2(8, 0), 40)
		var drop_wid: String = "launcher" if randf() < 0.5 else "sniper"
		_spawn_weapon_pickup(drop_wid, pos + Vector2(10, -8), -1, -1, Vector2(36, -12), false, -1)
	elif kind == "brute" and randf() < 0.55:
		var wid: String = AssetCatalog.pick_random_weapon_id(true)
		_spawn_weapon_pickup(wid, pos, -1, -1, Vector2(randf_range(-35, 35), randf_range(-25, 25)), false, -1)
	elif randf() < 0.22:
		_spawn_pickup("medkit", pos + Vector2(0, 6), 25)

func _on_prop_destroyed(kind: String, pos: Vector2) -> void:
	if GameState.is_pvp_mode and NetworkManager.is_host:
		NetworkManager.host_broadcast_prop_broken(pos, kind)
	if kind == "barrel_red" or kind == "barrel_blue":
		if not GameState.is_pvp_mode or NetworkManager.is_authority():
			call_deferred("_apply_explosion", pos, 60.0 if kind == "barrel_red" else 68.0, 85 if kind == "barrel_red" else 60, false, kind, 0)

func _apply_explosion(pos: Vector2, radius: float, dmg: int, from_player_shot: bool, kind: String, owner_peer: int = 0) -> void:
	AudioManager.play_variant("explosion", -1.0)
	_shake = maxf(_shake, 8.0 * SettingsManager.screen_shake)
	_spawn_explosion_ring(pos, radius, kind == "barrel_blue")
	if GameState.is_pvp_mode and NetworkManager.is_host:
		NetworkManager.host_broadcast_explosion_fx(pos, radius, kind == "barrel_blue")

	if kind == "barrel_red":
		for i in range(6):
			var a: float = (TAU / 6.0) * float(i) + randf_range(-0.18, 0.18)
			var shrap: Projectile = PROJ_SCENE.instantiate() as Projectile
			shrap.position = pos + Vector2.RIGHT.rotated(a) * 8.0
			shrap.direction = Vector2.RIGHT.rotated(a)
			shrap.speed = 210.0
			shrap.damage = 24
			shrap.from_player = false
			shrap.owner_peer = 0
			shrap.proj_type = "shrapnel"
			shrap.max_range = 76.0
			shrap.color = Color("#ff8a42")
			shrap.knockback = 85.0
			shrap.weapon_name = "Shrapnel"
			shrap.is_visual_only = GameState.is_pvp_mode and not NetworkManager.is_authority()
			_wire_projectile(shrap)
			call_deferred("add_child", shrap)

	if not GameState.is_pvp_mode:
		var enemies_snap: Array[Node] = get_tree().get_nodes_in_group("enemies").duplicate()
		for e_node in enemies_snap:
			if not is_instance_valid(e_node) or not (e_node is DesertEnemy):
				continue
			var e: DesertEnemy = e_node as DesertEnemy
			if e._is_dead:
				continue
			var diff: Vector2 = e.global_position - pos
			var dist: float = diff.length()
			if dist < radius:
				var falloff: float = 1.0 - (dist / maxf(1.0, radius)) * 0.45
				var knock: Vector2 = (diff.normalized() if dist > 0.1 else Vector2.RIGHT) * (200.0 if kind == "barrel_blue" else 150.0)
				e.take_damage(int(round(float(dmg) * falloff)), knock)

	if NetworkManager.is_authority():
		for p_node in get_tree().get_nodes_in_group("all_players"):
			if not is_instance_valid(p_node) or not (p_node is Player):
				continue
			var pl: Player = p_node as Player
			if pl.is_dead():
				continue
			var diff_p: Vector2 = pl.global_position - pos
			var dist_p: float = diff_p.length()
			if dist_p < radius * 0.9:
				var is_self: bool = (GameState.is_pvp_mode and pl.peer_id == owner_peer)
				var scale_p: float = 0.30 if (is_self or (not GameState.is_pvp_mode and from_player_shot)) else 0.78
				var p_dmg: int = maxi(8, int(round(float(dmg) * scale_p * (1.0 - dist_p / maxf(1.0, radius)))))
				var knock_p: Vector2 = (diff_p.normalized() if dist_p > 0.1 else Vector2.UP) * (150.0 if kind == "barrel_blue" else 110.0)
				var src_name: String = "EMP Barrel" if kind == "barrel_blue" else ("Barrel" if kind == "barrel_red" else "Rocket")
				if GameState.is_pvp_mode:
					NetworkManager.host_apply_damage(pl.peer_id, p_dmg, knock_p, owner_peer, src_name)
				elif not pl.is_remote:
					pl.take_damage(p_dmg, knock_p, src_name)

	var props_snap: Array[Node] = get_tree().get_nodes_in_group("props").duplicate()
	for other_node in props_snap:
		if not is_instance_valid(other_node) or not (other_node is WorldProp):
			continue
		var other: WorldProp = other_node as WorldProp
		if other.is_destroyed():
			continue
		var dist_o: float = pos.distance_to(other.global_position)
		if dist_o > 0.5 and dist_o < radius * 0.9:
			other.take_damage(55)

func _spawn_explosion_ring(pos: Vector2, radius: float, is_emp: bool) -> void:
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(14):
		var a: float = TAU * float(i) / 14.0
		pts.append(Vector2(cos(a), sin(a)) * 10.0)
	ring.polygon = pts
	ring.color = Color(0.45, 0.92, 1.0, 0.82) if is_emp else Color(1.0, 0.62, 0.24, 0.85)
	ring.position = entities.to_local(pos)
	ring.z_index = 8
	entities.call_deferred("add_child", ring)
	call_deferred("_animate_explosion_ring", ring, radius / 10.0)

func _animate_explosion_ring(ring: Polygon2D, target_scale: float) -> void:
	if not is_instance_valid(ring) or not ring.is_inside_tree():
		return
	var tw: Tween = ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(target_scale, target_scale), 0.28)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.28)
	tw.tween_callback(ring.queue_free)

func _spawn_float(text: String, color: Color, pos: Vector2) -> void:
	if not SettingsManager.show_damage_numbers and (text.begins_with("-") or text.begins_with("+")):
		return
	var lbl: Label = UiTheme.make_label(text, 8, color)
	lbl.position = entities.to_local(pos + Vector2(-28, -20))
	lbl.size = Vector2(56, 14)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.z_index = 20
	entities.call_deferred("add_child", lbl)
	call_deferred("_start_float_tween", lbl)

func _start_float_tween(lbl: Label) -> void:
	if not is_instance_valid(lbl) or not lbl.is_inside_tree():
		return
	var tw: Tween = lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 16.0, 0.72)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.72)
	tw.tween_callback(lbl.queue_free)

func _update_radar() -> void:
	var blips: Array = []
	if _player != null and is_instance_valid(_player) and _player.is_inside_tree():
		blips.append({"nx": _player.global_position.x / MapBuilder.WORLD_WIDTH, "ny": _player.global_position.y / MapBuilder.WORLD_HEIGHT, "type": "player"})
	for rp_key in _remote_players.keys():
		var rp: Node2D = _remote_players[rp_key] as Node2D
		if rp != null and is_instance_valid(rp) and rp.is_inside_tree():
			blips.append({"nx": rp.global_position.x / MapBuilder.WORLD_WIDTH, "ny": rp.global_position.y / MapBuilder.WORLD_HEIGHT, "type": "enemy" if GameState.is_pvp_mode else "npc"})
	for wp_node in get_tree().get_nodes_in_group("weapon_pickups"):
		if is_instance_valid(wp_node) and wp_node is Node2D and wp_node.is_inside_tree():
			var w2d: Node2D = wp_node as Node2D
			blips.append({"nx": w2d.global_position.x / MapBuilder.WORLD_WIDTH, "ny": w2d.global_position.y / MapBuilder.WORLD_HEIGHT, "type": "weapon"})
	for pk_node in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(pk_node) and pk_node is ItemPickup and pk_node.is_inside_tree():
			var pk: ItemPickup = pk_node as ItemPickup
			if pk.item_type == "medkit":
				blips.append({"nx": pk.global_position.x / MapBuilder.WORLD_WIDTH, "ny": pk.global_position.y / MapBuilder.WORLD_HEIGHT, "type": "medkit"})
	if not GameState.is_pvp_mode:
		var home_w: Vector2 = map_builder.tile_to_world(MapBuilder.HOME_TILE)
		blips.append({"nx": home_w.x / MapBuilder.WORLD_WIDTH, "ny": home_w.y / MapBuilder.WORLD_HEIGHT, "type": "home"})
		for n_node in get_tree().get_nodes_in_group("npcs"):
			if is_instance_valid(n_node) and n_node is Node2D and n_node.is_inside_tree():
				var n2d: Node2D = n_node as Node2D
				blips.append({"nx": n2d.global_position.x / MapBuilder.WORLD_WIDTH, "ny": n2d.global_position.y / MapBuilder.WORLD_HEIGHT, "type": "npc"})
		for e_node in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e_node) or not (e_node is Node2D) or not e_node.is_inside_tree():
				continue
			if e_node is DesertEnemy and (e_node as DesertEnemy)._is_dead:
				continue
			var e2d: Node2D = e_node as Node2D
			var t: String = "boss" if (e_node is DesertEnemy and (e_node as DesertEnemy).enemy_kind == "boss") else "enemy"
			blips.append({"nx": e2d.global_position.x / MapBuilder.WORLD_WIDTH, "ny": e2d.global_position.y / MapBuilder.WORLD_HEIGHT, "type": t})
	hud.update_radar(blips)

func _toggle_pause() -> void:
	if GameState.phase == "PLAYING":
		GameState.phase = "PAUSED"
	elif GameState.phase == "PAUSED":
		if hud.is_options_open():
			hud.close_options()
			return
		GameState.phase = "PLAYING"
	GameState.emit_signal("hud_updated")

func _quit_match() -> void:
	if GameState.is_pvp_mode and NetworkManager.is_multiplayer:
		NetworkManager.request_quit_match()
	else:
		NetworkManager.leave_session()
	hud.close_all_modals()
	GameState.is_pvp_mode = false
	_pvp_match_ended_flag = false
	_setup_world(false, false, [])
	GameState.phase = "TITLE"
	GameState.emit_signal("hud_updated")

func _return_to_title() -> void:
	if GameState.is_pvp_mode and NetworkManager.is_multiplayer and GameState.phase != "PVP_END":
		NetworkManager.request_quit_match()
	else:
		NetworkManager.leave_session()
	hud.close_all_modals()
	GameState.is_pvp_mode = false
	_pvp_match_ended_flag = false
	_setup_world(false, false, [])
	GameState.phase = "TITLE"
	GameState.emit_signal("hud_updated")

func _unhandled_input(event: InputEvent) -> void:
	if hud.is_waiting_for_rebind():
		return
	if event.is_action_pressed("pause"):
		if GameState.phase == "DIALOGUE":
			hud.hide_dialogue()
			GameState.phase = "PLAYING"
			GameState.emit_signal("hud_updated")
		elif hud.is_options_open():
			hud.close_options()
		elif GameState.phase == "LOBBY":
			_return_to_title()
		else:
			_toggle_pause()
