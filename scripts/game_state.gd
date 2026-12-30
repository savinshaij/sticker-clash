extends Node
## Global run state, hero catalog, character colour palette, Mini Militia 3-slot loadout
## with per-weapon self-contained mag + reserve ammo, PvP match state, and save data.

signal hud_updated
signal weapon_changed(weapon_id: String)
signal hit_confirmed(is_kill: bool)
@warning_ignore("unused_signal")
signal player_damaged_flash(strength: float)
@warning_ignore("unused_signal")
signal slot_warning(slot_idx: int, message: String)
signal slot_warning_cleared
@warning_ignore("unused_signal")
signal pvp_kill_feed(text: String, color: Color)
@warning_ignore("unused_signal")
signal pvp_timer_updated(seconds_left: float)

const SAVE_PATH := "user://sunbreak_save.cfg"

const HEROES := {
	"fox": {"name": "Kip", "role": "Desert Ranger", "row": 0, "hp": 100, "speed": 98.0},
	"bear": {"name": "Bramble", "role": "Heavy Scavenger", "row": 1, "hp": 130, "speed": 88.0},
	"mouse": {"name": "Pip", "role": "Swift Scout", "row": 2, "hp": 90, "speed": 108.0},
	"bunny": {"name": "Rook", "role": "Bunker Commando", "row": 3, "hp": 112, "speed": 96.0},
}

# Curated colours that work cleanly across ALL 4 character sprites!
const PLAYER_COLORS: Array[Dictionary] = [
	{"name": "Default", "color": Color(1.0, 1.0, 1.0, 1.0)},
	{"name": "Gold", "color": Color(1.0, 0.90, 0.56, 1.0)},
	{"name": "Sky", "color": Color(0.62, 0.86, 1.0, 1.0)},
	{"name": "Mint", "color": Color(0.56, 0.95, 0.78, 1.0)},
	{"name": "Rose", "color": Color(1.0, 0.66, 0.72, 1.0)},
	{"name": "Violet", "color": Color(0.84, 0.68, 1.0, 1.0)},
	{"name": "Peach", "color": Color(1.0, 0.78, 0.58, 1.0)},
	{"name": "Silver", "color": Color(0.80, 0.84, 0.94, 1.0)},
]

const MAPS: Array[Dictionary] = [
	{"id": "outpost", "name": "Sunbreak Outpost", "cols": 38, "rows": 26},
	{"id": "rift_yard", "name": "Rift Yard Arena", "cols": 72, "rows": 48},
]

const WEAPONS := AssetCatalog.WEAPONS

# Phases: TITLE | LOBBY | PLAYING | PAUSED | DIALOGUE | GAME_OVER | VICTORY | PVP_END
var phase: String = "TITLE"
var selected_hero: String = "fox"
var player_name: String = "Ranger"
var player_color_idx: int = 0
var selected_map_idx: int = 0

# Strict PvP match state (zero NPCs/AI when true!)
var is_pvp_mode: bool = false
var pvp_win_mode: String = "kills"     # "kills" | "time"
var pvp_kill_limit: int = 10
var pvp_duration_sec: int = 180        # Default 3:00
var pvp_time_left: float = 180.0
var pvp_drop_freq: String = "medium"   # "very_low" | "medium" | "high" (controls medkit respawn speed)
var pvp_scores: Dictionary = {}        # peer_id (int) -> {"kills": int, "deaths": int}
var pvp_winner_peer: int = -1
var pvp_end_reason: String = ""
var pvp_final_roster: Array = []

var hp: int = 100
var max_hp: int = 100
var stamina: float = 100.0
var max_stamina: float = 100.0
var coins: int = 30 # Offline-only currency
var score: int = 0
var high_score: int = 0
var kills: int = 0
var deaths: int = 0

# Mini Militia-style 3-slot loadout: [primary_0, primary_1 ("" = empty), melee_2]
# Each slot owns its OWN mag and reserve ammo — no global bullet pool or ammo drops!
var loadout: Array[String] = ["pistol", "", "knife"]
var slot_mags: Array[int] = [12, 0, 0]
var slot_reserves: Array[int] = [36, 0, 0]
var active_slot: int = 0
var is_reloading: bool = false
var reload_progress: float = 0.0
var is_melee_cooling: bool = false
var melee_cd_progress: float = 1.0
var last_damage_source: String = ""

var wave: int = 1
var max_waves: int = 4
var ally_boosted: bool = false

var quest_state: String = "available" # available | active | ready | done
var quest_progress: int = 0
var quest_target: int = 8
var quest_reward: int = 60

func _ready() -> void:
	load_save()

func get_player_color(idx: int = -1) -> Color:
	var use_idx: int = player_color_idx if idx < 0 else idx
	return PLAYER_COLORS[clampi(use_idx, 0, PLAYER_COLORS.size() - 1)]["color"] as Color

func get_sanitized_name(raw: String) -> String:
	var s: String = raw.strip_edges()
	if s.length() > 14:
		s = s.substr(0, 14)
	return s

func reset_run(hero_id: String = "", pvp: bool = false) -> void:
	if hero_id != "":
		selected_hero = hero_id
	is_pvp_mode = pvp
	var h: Dictionary = HEROES.get(selected_hero, HEROES["fox"])
	max_hp = 100 if pvp else int(h["hp"])
	hp = max_hp
	stamina = max_stamina
	coins = 0 if pvp else 30
	score = 0
	kills = 0
	deaths = 0
	wave = 1
	ally_boosted = false
	pvp_scores = {}
	pvp_winner_peer = -1
	pvp_end_reason = ""
	pvp_final_roster = []
	pvp_time_left = float(pvp_duration_sec)
	loadout = ["pistol", "", "knife"]
	var pistol_data: Dictionary = AssetCatalog.get_weapon_data("pistol")
	slot_mags = [int(pistol_data["mag"]), 0, 0]
	slot_reserves = [int(pistol_data["reserve"]), 0, 0]
	active_slot = 0
	is_reloading = false
	reload_progress = 0.0
	is_melee_cooling = false
	melee_cd_progress = 1.0
	last_damage_source = ""
	quest_state = "done" if pvp else "available"
	quest_progress = 0
	quest_target = 8
	quest_reward = 60
	emit_signal("slot_warning_cleared")
	emit_signal("weapon_changed", get_active_weapon_id())
	emit_signal("hud_updated")

func respawn_reset() -> void:
	var h: Dictionary = HEROES.get(selected_hero, HEROES["fox"])
	max_hp = 100 if is_pvp_mode else int(h["hp"])
	hp = max_hp
	stamina = max_stamina
	is_reloading = false
	reload_progress = 0.0
	is_melee_cooling = false
	melee_cd_progress = 1.0
	var pistol_data: Dictionary = AssetCatalog.get_weapon_data("pistol")
	if is_pvp_mode:
		# Fresh Mini Militia PvP spawn loadout
		loadout = ["pistol", "", "knife"]
		slot_mags = [int(pistol_data["mag"]), 0, 0]
		slot_reserves = [int(pistol_data["reserve"]), 0, 0]
		active_slot = 0
	else:
		# Offline respawn ensures the player isn't stranded with zero ammo
		if loadout[0] == "" and loadout[1] == "":
			loadout[0] = "pistol"
			slot_mags[0] = int(pistol_data["mag"])
			slot_reserves[0] = int(pistol_data["reserve"])
			active_slot = 0
		elif active_slot < 2 and is_slot_empty_ammo(active_slot):
			var w: Dictionary = AssetCatalog.get_weapon_data(loadout[active_slot])
			slot_mags[active_slot] = int(w["mag"])
			slot_reserves[active_slot] = int(w["reserve"])
	emit_signal("slot_warning_cleared")
	emit_signal("weapon_changed", get_active_weapon_id())
	emit_signal("hud_updated")

func get_active_weapon_id() -> String:
	var idx: int = clampi(active_slot, 0, loadout.size() - 1)
	var wid: String = loadout[idx]
	if wid == "":
		return "knife"
	return wid

func get_active_mag() -> int:
	return slot_mags[clampi(active_slot, 0, slot_mags.size() - 1)]

func get_active_reserve() -> int:
	return slot_reserves[clampi(active_slot, 0, slot_reserves.size() - 1)]

func is_slot_empty_ammo(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= 2:
		return false
	var wid: String = loadout[slot_idx]
	if wid == "":
		return false
	var w: Dictionary = AssetCatalog.get_weapon_data(wid)
	if bool(w["melee"]):
		return false
	return slot_mags[slot_idx] <= 0 and slot_reserves[slot_idx] <= 0

func consume_slot_reserve(slot_idx: int, count: int) -> int:
	if slot_idx < 0 or slot_idx >= 2:
		return 0
	var taken: int = mini(count, maxi(0, slot_reserves[slot_idx]))
	slot_reserves[slot_idx] = maxi(0, slot_reserves[slot_idx] - taken)
	return taken

func get_active_map() -> Dictionary:
	return MAPS[clampi(selected_map_idx, 0, MAPS.size() - 1)]

func get_active_map_id() -> String:
	return str(get_active_map()["id"])

func add_score(points: int) -> void:
	if is_pvp_mode:
		return
	score += points
	if score > high_score:
		high_score = score
		save_data()
	emit_signal("hud_updated")

func register_kill() -> void:
	kills += 1
	if not is_pvp_mode and quest_state == "active":
		quest_progress = mini(quest_target, quest_progress + 1)
		if quest_progress >= quest_target:
			quest_state = "ready"
	emit_signal("hit_confirmed", true)
	emit_signal("hud_updated")

func is_touch_ui() -> bool:
	return SettingsManager.is_touch_active()

func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "high_score", high_score)
	cfg.set_value("progress", "selected_map_idx", selected_map_idx)
	cfg.set_value("profile", "player_name", player_name)
	cfg.set_value("profile", "selected_hero", selected_hero)
	cfg.set_value("profile", "player_color_idx", player_color_idx)
	cfg.save(SAVE_PATH)

func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		high_score = int(cfg.get_value("progress", "high_score", 0))
		selected_map_idx = clampi(int(cfg.get_value("progress", "selected_map_idx", 0)), 0, MAPS.size() - 1)
		var loaded_name: String = get_sanitized_name(str(cfg.get_value("profile", "player_name", "Ranger")))
		player_name = loaded_name if loaded_name != "" else "Ranger"
		var lh: String = str(cfg.get_value("profile", "selected_hero", "fox"))
		if HEROES.has(lh):
			selected_hero = lh
		player_color_idx = clampi(int(cfg.get_value("profile", "player_color_idx", 0)), 0, PLAYER_COLORS.size() - 1)
