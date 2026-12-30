extends Node
## Pure local LAN P2P Multiplayer Manager (ENet + UDP auto-discovery).
## Supports 2-12 players (Host + up to 11 clients) with dynamic per-peer relay.
## Low-latency ENet tuning: Range Coder compression, dedicated RPC channels
## (Ch0: unreliable movement/timer, Ch1: reliable combat fast-path, Ch2: reliable state),
## compact packed Arrays instead of string-keyed Dictionaries, and cached peer IDs.
## Zero internet, zero external servers (no STUN/TURN/Cloudflare).
## Routes ALL gameplay RPCs through this autoload so NodePaths always match across every peer.

signal connection_changed
signal lobby_updated
signal rooms_updated
signal player_joined(peer_id: int)
signal player_left(peer_id: int)
signal match_started(map_idx: int, win_mode: String, kill_limit: int, duration_sec: int, drop_freq: String, spawn_order: Array)
signal returned_to_lobby
signal match_ended(winner_peer: int, scores: Dictionary, reason: String, final_roster: Array)
signal state_error(msg: String)

signal remote_state_received(peer_id: int, state: Array)
signal remote_projectile_received(data: Array)
signal remote_melee_received(peer_id: int, angle: float, wid: String, pos: Vector2)
signal remote_damage_applied(target_peer: int, new_hp: int, new_shield: int, knockback: Vector2, attacker_peer: int, source: String, died: bool)
signal remote_heal_received(peer_id: int, amount: int)
signal remote_respawn_received(peer_id: int, pos: Vector2)
signal remote_weapon_claim_received(pickup_id: int, by_peer: int, wid: String, mag: int, resv: int, wpos: Vector2)
signal remote_weapon_drop_received(pickup_id: int, wid: String, mag: int, resv: int, pos: Vector2, toss_vel: Vector2)
signal remote_weapon_spawn_received(pickup_id: int, wid: String, mag: int, resv: int, pos: Vector2, toss_vel: Vector2, is_map_spawn: bool, pad_index: int)
signal remote_weapon_removed_received(pickup_id: int)
signal remote_item_spawn_received(uid: int, kind: String, pos: Vector2, amount: int, pad_index: int)
signal remote_item_removed(uid: int)
signal remote_explosion_fx_received(pos: Vector2, radius: float, is_emp: bool)
signal remote_prop_broken_received(pos: Vector2, kind: String)
signal host_weapon_claim_requested(pickup_id: int, sender_peer: int)

const DEFAULT_PORT := 24567
const DISCOVERY_PORT := 24568
const MAX_CLIENTS := 11 # Host + 11 clients = 12 players max
const ENET_CHANNELS := 4
const BEACON_MAGIC := "SUNBREAK_PVP_ROOM"
const PROBE_MAGIC := "SUNBREAK_PVP_PROBE"

var is_multiplayer: bool = false
var is_host: bool = false
var in_lobby: bool = false
var room_name: String = "Sticker Clash Room"
var lobby_map_idx: int = 0
var lobby_win_mode: String = "kills"     # "kills" | "time"
var lobby_kill_limit: int = 10
var lobby_duration_sec: int = 180
var lobby_drop_freq: String = "medium"   # "very_low" | "medium" | "high"
var peer_info: Dictionary = {} # peer_id (int) -> {"name": String, "hero": String, "color_idx": int, "is_host": bool}
var discovered_rooms: Dictionary = {} # "ip:port" -> Dictionary
var status_text: String = "Offline"

var _peer_ids_cache: Array[int] = []
var _peer_melee_last_ms: Dictionary = {} # peer_id -> last accepted melee swing Time.get_ticks_msec()
var _beacon_udp: PacketPeerUDP = null
var _scan_udp: PacketPeerUDP = null
var _beacon_timer: float = 0.0
var _scanning: bool = false
var _scan_timer: float = 0.0

func is_supported() -> bool:
	return not OS.has_feature("web")

func get_local_peer_id() -> int:
	if not is_multiplayer or multiplayer.multiplayer_peer == null:
		return 1
	return multiplayer.get_unique_id()

func is_authority() -> bool:
	return (not is_multiplayer) or multiplayer.is_server()

func _rebuild_peer_ids_cache() -> void:
	_peer_ids_cache.clear()
	for k in peer_info.keys():
		_peer_ids_cache.append(int(k))
	_peer_ids_cache.sort()

func _tune_enet_peer_low_latency(peer_id: int) -> void:
	var mp: ENetMultiplayerPeer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp == null:
		return
	var ep: ENetPacketPeer = mp.get_peer(peer_id)
	if ep != null:
		# Resilient to brief mobile Wi-Fi/hotspot jitter without sluggish 30s drops
		ep.set_timeout(24, 3000, 12000)

func get_peer_display_name(pid: int) -> String:
	var info: Dictionary = peer_info.get(pid, {})
	var nm: String = str(info.get("name", ""))
	if nm != "":
		return nm
	for entry in GameState.pvp_final_roster:
		if int(entry.get("pid", -1)) == pid:
			return str(entry.get("name", "P%d" % pid))
	return "P%d" % pid

func get_local_ips() -> Array[String]:
	var lan: Array[String] = []
	var other: Array[String] = []
	for raw_ip in IP.get_local_addresses():
		var ip: String = str(raw_ip)
		if ":" in ip:
			continue
		if ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			lan.append(ip)
		else:
			other.append(ip)
	if not lan.is_empty():
		return lan
	if not other.is_empty():
		return other
	return ["127.0.0.1"]

func _process(delta: float) -> void:
	if is_host and is_multiplayer and in_lobby and _beacon_udp != null:
		while _beacon_udp.get_available_packet_count() > 0:
			var pkt: PackedByteArray = _beacon_udp.get_packet()
			var src_ip: String = _beacon_udp.get_packet_ip()
			var src_port: int = _beacon_udp.get_packet_port()
			var msg: String = pkt.get_string_from_utf8()
			if msg == PROBE_MAGIC and src_ip != "" and src_port > 0:
				_send_beacon_to(src_ip, src_port)
		_beacon_timer -= delta
		if _beacon_timer <= 0.0:
			_beacon_timer = 1.0
			_send_beacon_to("255.255.255.255", DISCOVERY_PORT)

	if _scanning and _scan_udp != null:
		var dirty: bool = false
		while _scan_udp.get_available_packet_count() > 0:
			var pkt2: PackedByteArray = _scan_udp.get_packet()
			var src_ip2: String = _scan_udp.get_packet_ip()
			var txt: String = pkt2.get_string_from_utf8()
			if _parse_beacon(txt, src_ip2):
				dirty = true
		var now_s: float = Time.get_ticks_msec() * 0.001
		var expired: Array[String] = []
		for key in discovered_rooms.keys():
			if now_s - float(discovered_rooms[key]["last_seen"]) > 4.5:
				expired.append(str(key))
		for ek in expired:
			discovered_rooms.erase(ek)
			dirty = true
		if dirty:
			emit_signal("rooms_updated")
		_scan_timer -= delta
		if _scan_timer <= 0.0:
			_scan_timer = 1.5
			send_discovery_probe()

func _make_beacon_string() -> String:
	var host_name: String = GameState.player_name.replace("|", "")
	var r_name: String = room_name.replace("|", "")
	return "%s|%s|%s|%d|%d|%d|%d|%s" % [
		BEACON_MAGIC, r_name, host_name, lobby_map_idx, peer_info.size(), MAX_CLIENTS + 1, DEFAULT_PORT, lobby_win_mode
	]

func _send_beacon_to(ip: String, port: int) -> void:
	if _beacon_udp == null:
		return
	_beacon_udp.set_dest_address(ip, port)
	_beacon_udp.put_packet(_make_beacon_string().to_utf8_buffer())

func _parse_beacon(txt: String, sender_ip: String) -> bool:
	var parts: PackedStringArray = txt.split("|")
	if parts.size() < 7 or parts[0] != BEACON_MAGIC:
		return false
	var ip: String = sender_ip if sender_ip != "" else "127.0.0.1"
	var port: int = int(parts[6])
	var key: String = "%s:%d" % [ip, port]
	discovered_rooms[key] = {
		"key": key,
		"name": parts[1],
		"host": parts[2],
		"map_idx": int(parts[3]),
		"players": int(parts[4]),
		"max_players": int(parts[5]),
		"ip": ip,
		"port": port,
		"win_mode": str(parts[7]) if parts.size() >= 8 else "kills",
		"last_seen": Time.get_ticks_msec() * 0.001,
	}
	return true

func start_discovery() -> void:
	if not is_supported():
		return
	stop_discovery()
	discovered_rooms.clear()
	_scan_udp = PacketPeerUDP.new()
	_scan_udp.set_broadcast_enabled(true)
	var err: Error = _scan_udp.bind(0, "0.0.0.0")
	if err != OK:
		_scan_udp = null
		return
	_scanning = true
	_scan_timer = 1.5
	send_discovery_probe()
	emit_signal("rooms_updated")

func send_discovery_probe() -> void:
	if _scan_udp == null:
		return
	var data: PackedByteArray = PROBE_MAGIC.to_utf8_buffer()
	_scan_udp.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	_scan_udp.put_packet(data)
	_scan_udp.set_dest_address("127.0.0.1", DISCOVERY_PORT)
	_scan_udp.put_packet(data)

func stop_discovery() -> void:
	_scanning = false
	if _scan_udp != null:
		_scan_udp.close()
		_scan_udp = null

func _start_beacon() -> void:
	_stop_beacon()
	_beacon_udp = PacketPeerUDP.new()
	_beacon_udp.set_broadcast_enabled(true)
	var err: Error = _beacon_udp.bind(DISCOVERY_PORT, "0.0.0.0")
	if err != OK:
		_beacon_udp.bind(0, "0.0.0.0")
	_beacon_timer = 0.2

func _stop_beacon() -> void:
	if _beacon_udp != null:
		_beacon_udp.close()
		_beacon_udp = null

func host_game(port: int = DEFAULT_PORT) -> bool:
	if not is_supported():
		status_text = "LAN unavailable on Web"
		emit_signal("state_error", status_text)
		return false
	stop_discovery()
	leave_session()
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, MAX_CLIENTS, ENET_CHANNELS)
	if err != OK:
		status_text = "Host failed (%d)" % err
		emit_signal("state_error", status_text)
		return false
	if peer.host != null:
		peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	is_multiplayer = true
	is_host = true
	in_lobby = true
	lobby_map_idx = GameState.selected_map_idx
	lobby_win_mode = GameState.pvp_win_mode
	lobby_kill_limit = GameState.pvp_kill_limit
	lobby_duration_sec = GameState.pvp_duration_sec
	lobby_drop_freq = GameState.pvp_drop_freq
	room_name = "%s'S ROOM" % GameState.player_name.to_upper()
	peer_info = {
		1: {
			"name": GameState.player_name,
			"hero": GameState.selected_hero,
			"color_idx": GameState.player_color_idx,
			"is_host": true,
		}
	}
	_rebuild_peer_ids_cache()
	status_text = "Waiting in lobby (%d/%d)" % [peer_info.size(), MAX_CLIENTS + 1]
	_connect_signals()
	_start_beacon()
	emit_signal("connection_changed")
	emit_signal("lobby_updated")
	return true

func join_game(address: String, port: int = DEFAULT_PORT) -> bool:
	if not is_supported():
		status_text = "LAN unavailable on Web"
		emit_signal("state_error", status_text)
		return false
	stop_discovery()
	leave_session()
	var ip: String = address.strip_edges()
	if ip == "":
		ip = "127.0.0.1"
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(ip, port, ENET_CHANNELS)
	if err != OK:
		status_text = "Join failed (%d)" % err
		emit_signal("state_error", status_text)
		return false
	if peer.host != null:
		peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	is_multiplayer = true
	is_host = false
	in_lobby = false
	status_text = "Connecting %s:%d..." % [ip, port]
	_connect_signals()
	emit_signal("connection_changed")
	return true

func request_quit_match() -> void:
	if not is_multiplayer:
		leave_session()
		return
	if is_host:
		leave_session()
	else:
		rpc_id(1, "_rpc_player_quit_to_host")
		call_deferred("leave_session")

@rpc("any_peer", "call_remote", "reliable", 2)
func _rpc_player_quit_to_host() -> void:
	if not is_host:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender <= 1:
		return
	_remove_peer_and_sync(sender, "LEFT THE MATCH")

func leave_session() -> void:
	_stop_beacon()
	stop_discovery()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	is_multiplayer = false
	is_host = false
	in_lobby = false
	peer_info.clear()
	_peer_ids_cache.clear()
	_peer_melee_last_ms.clear()
	status_text = "Offline"
	emit_signal("connection_changed")
	emit_signal("lobby_updated")

func _connect_signals() -> void:
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.connect(_on_connected_to_server)
	if not multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.connect(_on_connection_failed)
	if not multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.connect(_on_server_disconnected)

func _build_lobby_options_dict() -> Dictionary:
	return {
		"map_idx": lobby_map_idx,
		"win_mode": lobby_win_mode,
		"kill_limit": lobby_kill_limit,
		"duration_sec": lobby_duration_sec,
		"drop_freq": lobby_drop_freq,
		"room_name": room_name,
	}

func _apply_lobby_options_dict(opts: Dictionary) -> void:
	lobby_map_idx = clampi(int(opts.get("map_idx", 0)), 0, GameState.MAPS.size() - 1)
	var wm: String = str(opts.get("win_mode", "kills"))
	lobby_win_mode = wm if (wm == "kills" or wm == "time") else "kills"
	lobby_kill_limit = clampi(int(opts.get("kill_limit", 10)), 1, 99)
	lobby_duration_sec = clampi(int(opts.get("duration_sec", 180)), 30, 1800)
	var df: String = str(opts.get("drop_freq", "medium"))
	lobby_drop_freq = df if (df == "very_low" or df == "medium" or df == "high") else "medium"
	room_name = str(opts.get("room_name", room_name))
	GameState.selected_map_idx = lobby_map_idx
	GameState.pvp_win_mode = lobby_win_mode
	GameState.pvp_kill_limit = lobby_kill_limit
	GameState.pvp_duration_sec = lobby_duration_sec
	GameState.pvp_drop_freq = lobby_drop_freq

func _on_peer_connected(id: int) -> void:
	_tune_enet_peer_low_latency(id)
	if is_host:
		if not peer_info.has(id):
			peer_info[id] = {
				"name": "Player %d" % (peer_info.size() + 1),
				"hero": "bear",
				"color_idx": peer_info.size() % GameState.PLAYER_COLORS.size(),
				"is_host": false,
			}
			_rebuild_peer_ids_cache()
		status_text = "Hosting (%d/%d)" % [peer_info.size(), MAX_CLIENTS + 1]
		rpc("_sync_lobby_state", peer_info, _build_lobby_options_dict())
	emit_signal("player_joined", id)
	emit_signal("connection_changed")
	emit_signal("lobby_updated")

func _on_peer_disconnected(id: int) -> void:
	_remove_peer_and_sync(id, "DISCONNECTED")

func _remove_peer_and_sync(id: int, reason_txt: String) -> void:
	if not peer_info.has(id):
		return
	var departed_name: String = get_peer_display_name(id).to_upper()
	peer_info.erase(id)
	_peer_melee_last_ms.erase(id)
	_rebuild_peer_ids_cache()
	if is_host:
		status_text = "Hosting (%d/%d)" % [peer_info.size(), MAX_CLIENTS + 1]
		rpc("_sync_lobby_state", peer_info, _build_lobby_options_dict())
		if GameState.is_pvp_mode and GameState.phase == "PLAYING":
			GameState.emit_signal("pvp_kill_feed", "%s %s" % [departed_name, reason_txt], Color("#ff8a7a"))
	emit_signal("player_left", id)
	emit_signal("connection_changed")
	emit_signal("lobby_updated")

func _on_connected_to_server() -> void:
	_tune_enet_peer_low_latency(1)
	in_lobby = true
	status_text = "Connected · Waiting for Host"
	push_local_profile()
	emit_signal("connection_changed")
	emit_signal("lobby_updated")

func _on_connection_failed() -> void:
	leave_session()
	status_text = "Connection failed"
	emit_signal("state_error", status_text)

func _on_server_disconnected() -> void:
	leave_session()
	status_text = "Host disconnected"
	emit_signal("state_error", status_text)
	emit_signal("returned_to_lobby")

func push_local_profile() -> void:
	if not is_multiplayer:
		return
	var nm: String = GameState.get_sanitized_name(GameState.player_name)
	if nm == "":
		nm = "Ranger"
	if is_host:
		peer_info[1] = {
			"name": nm,
			"hero": GameState.selected_hero,
			"color_idx": GameState.player_color_idx,
			"is_host": true,
		}
		_rebuild_peer_ids_cache()
		room_name = "%s'S ROOM" % nm.to_upper()
		rpc("_sync_lobby_state", peer_info, _build_lobby_options_dict())
		emit_signal("lobby_updated")
	else:
		rpc_id(1, "_rpc_register_profile", nm, GameState.selected_hero, GameState.player_color_idx)

@rpc("any_peer", "call_remote", "reliable", 2)
func _rpc_register_profile(p_name: String, hero_id: String, color_idx: int) -> void:
	if not is_host:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var clean_name: String = GameState.get_sanitized_name(p_name)
	if clean_name == "":
		clean_name = "Player %d" % sender
	var clean_hero: String = hero_id if GameState.HEROES.has(hero_id) else "fox"
	var clean_col: int = clampi(color_idx, 0, GameState.PLAYER_COLORS.size() - 1)
	peer_info[sender] = {
		"name": clean_name,
		"hero": clean_hero,
		"color_idx": clean_col,
		"is_host": false,
	}
	_rebuild_peer_ids_cache()
	rpc("_sync_lobby_state", peer_info, _build_lobby_options_dict())

@rpc("authority", "call_local", "reliable", 2)
func _sync_lobby_state(info: Dictionary, opts: Dictionary) -> void:
	var count_changed: bool = (info.size() != peer_info.size())
	peer_info = info.duplicate(true)
	_rebuild_peer_ids_cache()
	_apply_lobby_options_dict(opts)
	emit_signal("lobby_updated")
	if count_changed or not in_lobby:
		emit_signal("connection_changed")

func host_set_lobby_options(map_idx: int, win_mode: String, kill_limit: int, duration_sec: int, drop_freq: String) -> void:
	if not is_host or not is_multiplayer:
		return
	_apply_lobby_options_dict({
		"map_idx": map_idx,
		"win_mode": win_mode,
		"kill_limit": kill_limit,
		"duration_sec": duration_sec,
		"drop_freq": drop_freq,
		"room_name": room_name,
	})
	rpc("_sync_lobby_state", peer_info, _build_lobby_options_dict())

func host_start_match() -> void:
	if not is_host or not is_multiplayer:
		return
	in_lobby = false
	_stop_beacon()
	var spawn_order: Array = []
	for pid: int in _peer_ids_cache:
		spawn_order.append(pid)
	var fresh_scores: Dictionary = {}
	for pid_v in spawn_order:
		fresh_scores[int(pid_v)] = {"kills": 0, "deaths": 0}
	GameState.pvp_scores = fresh_scores
	rpc("_rpc_start_match", _build_lobby_options_dict(), spawn_order)

@rpc("authority", "call_local", "reliable", 2)
func _rpc_start_match(opts: Dictionary, spawn_order: Array) -> void:
	in_lobby = false
	_apply_lobby_options_dict(opts)
	emit_signal("match_started", lobby_map_idx, lobby_win_mode, lobby_kill_limit, lobby_duration_sec, lobby_drop_freq, spawn_order)

func host_return_to_lobby() -> void:
	if not is_host or not is_multiplayer:
		return
	in_lobby = true
	_start_beacon()
	rpc("_rpc_return_to_lobby")

@rpc("authority", "call_local", "reliable", 2)
func _rpc_return_to_lobby() -> void:
	in_lobby = true
	emit_signal("returned_to_lobby")

func host_sync_timer(seconds_left: float) -> void:
	if not is_host or not is_multiplayer:
		return
	rpc("_rpc_sync_timer", seconds_left)

@rpc("authority", "call_local", "unreliable_ordered", 0)
func _rpc_sync_timer(seconds_left: float) -> void:
	GameState.pvp_time_left = maxf(0.0, seconds_left)
	GameState.emit_signal("pvp_timer_updated", GameState.pvp_time_left)

# ---------------------------------------------------------------------------
# Low-Latency Compact Packed-Array Sync (Ch0: movement, Ch1: combat, Ch2: state)
# Movement packet: [pos_x, pos_y, vel_x, vel_y, aim_ang, wid_idx, flags, hp_byte, seq, t_ms]
#   flags bit 0: moving, bit 1: dashing, bit 2: reserved, bit 3: dead
# Projectile packet: [owner_peer, pos_x, pos_y, dir_x, dir_y, wid_idx, dmg, reserved, pierce]
# ---------------------------------------------------------------------------
func send_player_state(state: Array) -> void:
	if not is_multiplayer or _peer_ids_cache.size() <= 1:
		return
	if is_host:
		for pid: int in _peer_ids_cache:
			if pid != 1:
				rpc_id(pid, "_rpc_player_state", 1, state)
	else:
		rpc_id(1, "_rpc_player_state_to_host", state)

@rpc("any_peer", "call_remote", "unreliable", 0)
func _rpc_player_state_to_host(state: Array) -> void:
	if not is_host or state.size() < 8:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not peer_info.has(sender):
		return
	emit_signal("remote_state_received", sender, state)
	for pid: int in _peer_ids_cache:
		if pid != 1 and pid != sender:
			rpc_id(pid, "_rpc_player_state", sender, state)

@rpc("authority", "call_remote", "unreliable", 0)
func _rpc_player_state(from_peer: int, state: Array) -> void:
	if state.size() < 8:
		return
	emit_signal("remote_state_received", from_peer, state)

func send_projectile_spawn(pkt: Array) -> void:
	if not is_multiplayer or _peer_ids_cache.size() <= 1:
		return
	if is_host:
		for pid: int in _peer_ids_cache:
			if pid != 1:
				rpc_id(pid, "_rpc_projectile_spawn", 1, pkt)
	else:
		rpc_id(1, "_rpc_projectile_spawn_to_host", pkt)

@rpc("any_peer", "call_remote", "reliable", 1)
func _rpc_projectile_spawn_to_host(pkt: Array) -> void:
	if not is_host or pkt.size() < 9:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not peer_info.has(sender):
		return
	pkt[0] = sender
	emit_signal("remote_projectile_received", pkt)
	for pid: int in _peer_ids_cache:
		if pid != 1 and pid != sender:
			rpc_id(pid, "_rpc_projectile_spawn", sender, pkt)

@rpc("authority", "call_remote", "reliable", 1)
func _rpc_projectile_spawn(from_peer: int, pkt: Array) -> void:
	if pkt.size() < 9:
		return
	pkt[0] = from_peer
	emit_signal("remote_projectile_received", pkt)

func send_melee_swing(angle: float, wid: String = "knife", pos: Vector2 = Vector2.ZERO) -> void:
	if not is_multiplayer or _peer_ids_cache.size() <= 1:
		return
	if is_host:
		for pid: int in _peer_ids_cache:
			if pid != 1:
				rpc_id(pid, "_rpc_melee_swing", 1, angle, wid, pos)
	else:
		rpc_id(1, "_rpc_melee_swing_to_host", angle, wid, pos)

@rpc("any_peer", "call_remote", "reliable", 1)
func _rpc_melee_swing_to_host(angle: float, wid: String, pos: Vector2) -> void:
	if not is_host:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not peer_info.has(sender):
		return
	var clean_wid: String = wid if AssetCatalog.WEAPONS.has(wid) else "knife"
	var w_data: Dictionary = AssetCatalog.get_weapon_data(clean_wid)
	var eff_rate: float = float(w_data["rate"])
	var min_cd_ms: int = maxi(500, int(round((1000.0 / maxf(0.1, eff_rate)) * 0.85)))
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_peer_melee_last_ms.get(sender, -100000))
	if now_ms - prev_ms < min_cd_ms:
		return
	_peer_melee_last_ms[sender] = now_ms
	emit_signal("remote_melee_received", sender, angle, clean_wid, pos)
	for pid: int in _peer_ids_cache:
		if pid != 1 and pid != sender:
			rpc_id(pid, "_rpc_melee_swing", sender, angle, clean_wid, pos)

@rpc("authority", "call_remote", "reliable", 1)
func _rpc_melee_swing(from_peer: int, angle: float, wid: String, pos: Vector2) -> void:
	emit_signal("remote_melee_received", from_peer, angle, wid, pos)

# Authoritative Host Damage, Health, Kills, Deaths & Match End (Channel 2: guaranteed order, never blocks movement)
func host_apply_damage(target_peer: int, amount: int, knockback: Vector2, attacker_peer: int, source: String) -> void:
	if not is_multiplayer or not is_host:
		return
	rpc("_rpc_damage_applied", target_peer, amount, knockback, attacker_peer, source)

@rpc("authority", "call_local", "reliable", 2)
func _rpc_damage_applied(target_peer: int, amount: int, knockback: Vector2, attacker_peer: int, source: String) -> void:
	emit_signal("remote_damage_applied", target_peer, amount, 0, knockback, attacker_peer, source, false)

func send_heal(amount: int) -> void:
	if not is_multiplayer or amount <= 0:
		return
	var safe_amt: int = clampi(amount, 1, 50)
	if is_host:
		emit_signal("remote_heal_received", 1, safe_amt)
	else:
		rpc_id(1, "_rpc_heal_to_host", safe_amt)

@rpc("any_peer", "call_remote", "reliable", 2)
func _rpc_heal_to_host(amount: int) -> void:
	if not is_host:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not peer_info.has(sender):
		return
	var safe_amt: int = clampi(amount, 1, 50)
	emit_signal("remote_heal_received", sender, safe_amt)

func host_broadcast_kill(victim_peer: int, attacker_peer: int, source: String, updated_scores: Dictionary) -> void:
	if not is_multiplayer or not is_host:
		return
	rpc("_rpc_kill_event", victim_peer, attacker_peer, source, updated_scores)

@rpc("authority", "call_local", "reliable", 2)
func _rpc_kill_event(victim_peer: int, attacker_peer: int, source: String, updated_scores: Dictionary) -> void:
	GameState.pvp_scores = updated_scores.duplicate(true)
	var v_name: String = get_peer_display_name(victim_peer).to_upper()
	var a_name: String = get_peer_display_name(attacker_peer).to_upper() if attacker_peer > 0 and attacker_peer != victim_peer else ""
	var feed: String = ("%s [%s] %s" % [a_name, source.to_upper(), v_name]) if a_name != "" else ("%s [%s]" % [v_name, source.to_upper()])
	GameState.emit_signal("pvp_kill_feed", feed, Color("#ffd982"))
	GameState.emit_signal("hud_updated")

func host_broadcast_match_end(winner_peer: int, final_scores: Dictionary, reason: String, final_roster: Array) -> void:
	if not is_multiplayer or not is_host:
		return
	rpc("_rpc_match_end", winner_peer, final_scores, reason, final_roster)

@rpc("authority", "call_local", "reliable", 2)
func _rpc_match_end(winner_peer: int, final_scores: Dictionary, reason: String, final_roster: Array) -> void:
	GameState.pvp_scores = final_scores.duplicate(true)
	GameState.pvp_winner_peer = winner_peer
	GameState.pvp_end_reason = reason
	GameState.pvp_final_roster = final_roster.duplicate(true)
	emit_signal("match_ended", winner_peer, final_scores, reason, final_roster)

func host_broadcast_respawn(target_peer: int, pos: Vector2) -> void:
	if not is_multiplayer or not is_host:
		return
	rpc("_rpc_respawn_peer", target_peer, pos)

@rpc("authority", "call_local", "reliable", 2)
func _rpc_respawn_peer(target_peer: int, pos: Vector2) -> void:
	emit_signal("remote_respawn_received", target_peer, pos)

# Authoritative Explosion & Prop FX sync (Channel 1: combat FX)
func host_broadcast_explosion_fx(pos: Vector2, radius: float, is_emp: bool) -> void:
	if not is_multiplayer or not is_host:
		return
	for pid: int in _peer_ids_cache:
		if pid != 1:
			rpc_id(pid, "_rpc_explosion_fx", pos, radius, is_emp)

@rpc("authority", "call_remote", "reliable", 1)
func _rpc_explosion_fx(pos: Vector2, radius: float, is_emp: bool) -> void:
	emit_signal("remote_explosion_fx_received", pos, radius, is_emp)

func host_broadcast_prop_broken(pos: Vector2, kind: String) -> void:
	if not is_multiplayer or not is_host:
		return
	for pid: int in _peer_ids_cache:
		if pid != 1:
			rpc_id(pid, "_rpc_prop_broken", pos, kind)

@rpc("authority", "call_remote", "reliable", 1)
func _rpc_prop_broken(pos: Vector2, kind: String) -> void:
	emit_signal("remote_prop_broken_received", pos, kind)

# Authoritative Dynamic Item Pickup Sync (Channel 2)
func host_spawn_item_pickup(uid: int, kind: String, pos: Vector2, amount: int, pad_index: int = -1) -> void:
	if not is_multiplayer or not is_host:
		return
	rpc("_rpc_spawn_item_pickup", uid, kind, pos, amount, pad_index)

@rpc("authority", "call_local", "reliable", 2)
func _rpc_spawn_item_pickup(uid: int, kind: String, pos: Vector2, amount: int, pad_index: int) -> void:
	emit_signal("remote_item_spawn_received", uid, kind, pos, amount, pad_index)

func send_item_pickup_claimed(uid: int) -> void:
	if not is_multiplayer or uid <= 0:
		return
	if is_host:
		rpc("_rpc_remove_item_pickup", uid)
	else:
		rpc_id(1, "_rpc_item_claimed_to_host", uid)

@rpc("any_peer", "call_remote", "reliable", 2)
func _rpc_item_claimed_to_host(uid: int) -> void:
	if not is_host:
		return
	rpc("_rpc_remove_item_pickup", uid)

@rpc("authority", "call_local", "reliable", 2)
func _rpc_remove_item_pickup(uid: int) -> void:
	emit_signal("remote_item_removed", uid)

# Authoritative Weapon Pickups & Drops (Channel 2)
func request_weapon_claim(pickup_id: int) -> void:
	if not is_multiplayer:
		return
	if not is_host:
		rpc_id(1, "_rpc_req_weapon_claim", pickup_id)

@rpc("any_peer", "call_remote", "reliable", 2)
func _rpc_req_weapon_claim(pickup_id: int) -> void:
	if not is_host:
		return
	emit_signal("host_weapon_claim_requested", pickup_id, multiplayer.get_remote_sender_id())

func broadcast_weapon_grant(pickup_id: int, by_peer: int, wid: String, mag: int, resv: int, wpos: Vector2) -> void:
	if not is_multiplayer or not is_host:
		return
	rpc("_rpc_weapon_grant", pickup_id, by_peer, wid, mag, resv, wpos)

@rpc("authority", "call_local", "reliable", 2)
func _rpc_weapon_grant(pickup_id: int, by_peer: int, wid: String, mag: int, resv: int, wpos: Vector2) -> void:
	emit_signal("remote_weapon_claim_received", pickup_id, by_peer, wid, mag, resv, wpos)

func host_spawn_weapon_pickup(pickup_id: int, wid: String, mag: int, resv: int, pos: Vector2, toss_vel: Vector2, is_map_spawn: bool, pad_index: int) -> void:
	if not is_multiplayer or not is_host:
		return
	rpc("_rpc_weapon_spawn", pickup_id, wid, mag, resv, pos, toss_vel, is_map_spawn, pad_index)

@rpc("authority", "call_local", "reliable", 2)
func _rpc_weapon_spawn(pickup_id: int, wid: String, mag: int, resv: int, pos: Vector2, toss_vel: Vector2, is_map_spawn: bool, pad_index: int) -> void:
	emit_signal("remote_weapon_spawn_received", pickup_id, wid, mag, resv, pos, toss_vel, is_map_spawn, pad_index)

func host_remove_weapon_pickup(pickup_id: int) -> void:
	if not is_multiplayer or not is_host:
		return
	rpc("_rpc_weapon_remove", pickup_id)

@rpc("authority", "call_local", "reliable", 2)
func _rpc_weapon_remove(pickup_id: int) -> void:
	emit_signal("remote_weapon_removed_received", pickup_id)

func send_weapon_drop(wid: String, mag: int, resv: int, pos: Vector2, toss_vel: Vector2) -> void:
	if not is_multiplayer:
		return
	if is_host:
		emit_signal("remote_weapon_drop_received", 0, wid, mag, resv, pos, toss_vel)
	else:
		rpc_id(1, "_rpc_weapon_drop_to_host", wid, mag, resv, pos, toss_vel)

@rpc("any_peer", "call_remote", "reliable", 2)
func _rpc_weapon_drop_to_host(wid: String, mag: int, resv: int, pos: Vector2, toss_vel: Vector2) -> void:
	if not is_host:
		return
	var clean_wid: String = wid if AssetCatalog.WEAPONS.has(wid) else "pistol"
	var w: Dictionary = AssetCatalog.get_weapon_data(clean_wid)
	var is_melee: bool = bool(w["melee"])
	var safe_mag: int = 0 if is_melee else clampi(mag, 0, int(w["mag"]))
	var safe_resv: int = 0 if is_melee else clampi(resv, 0, int(w["reserve"]))
	emit_signal("remote_weapon_drop_received", 0, clean_wid, safe_mag, safe_resv, pos, toss_vel)
