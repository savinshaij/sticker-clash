extends RefCounted
class_name AssetCatalog
## Central pixel-verified mapping of every Kenney Desert Shooter Pack asset.
## Standard weapons ONLY (Row 0 — MK2 upgrades removed).
## Never uses Row 2 outlined aim icons (strictly uses Row 3 NO-OUTLINE aim icons).

const TILES_TEX := preload("res://assets/PNG/Tiles/Tilemap/tilemap_packed.png")
const WEAPONS_TEX := preload("res://assets/PNG/Weapons/Tilemap/tilemap_packed.png")
const INTERFACE_TEX := preload("res://assets/PNG/Interface/Tilemap/tilemap_packed.png")
const PLAYERS_TEX := preload("res://assets/PNG/Players/Tilemap/tilemap_packed.png")
const ENEMIES_TEX := preload("res://assets/PNG/Enemies/Tilemap/tilemap_packed.png")

# Interface sheet (18x11 of 16x16) verified icon coordinates
const UI_RADAR_CIRCLE := Vector2i(0, 0)   # 3x3 circular amber radar bezel
const UI_RADAR_SQUARE := Vector2i(3, 0)   # 3x3 square amber radar bezel
const UI_PANEL_CRIMSON := Vector2i(6, 0)  # 3x3 crimson dialogue / boss frame
const UI_PANEL_SLATE := Vector2i(9, 0)    # 3x3 slate panel / secondary button
const UI_BTN_CRIMSON := Vector2i(12, 0)   # 3x3 crimson primary button
const UI_PANEL_BLUE := Vector2i(15, 0)    # 3x3 slate-blue weapon bar frame

const UI_SKULL_SMALL := Vector2i(0, 3)
const UI_SKULL_BIG := Vector2i(1, 3)
const UI_HOME_SMALL := Vector2i(2, 3)
const UI_HOME_BIG := Vector2i(3, 3)
const UI_ROCKET_ICON := Vector2i(4, 3)    # Rocket Launcher ammo & projectile glyph
const UI_SPEECH_BUBBLE := Vector2i(5, 3)  # "..." NPC bubble
const UI_QUEST_BUBBLE := Vector2i(6, 3)   # "!" Quest bubble

const UI_X_SMALL := Vector2i(0, 4)
const UI_X_BIG := Vector2i(1, 4)
const UI_ARROW_UP_SMALL := Vector2i(2, 4)
const UI_ARROW_UP_BIG := Vector2i(3, 4)
const UI_CARTRIDGE_ICON := Vector2i(4, 4) # Cartridge bullet glyph on weapon bar
const UI_CURSOR_HAND := Vector2i(5, 4)
const UI_CURSOR_ARROW := Vector2i(6, 4)   # Selection hover arrow

# Outlined Kenney Bitmap Alphabet (16x16 per glyph, rows 5..7, cols 0..12)
const FONT_SYMBOLS_ROW := 5 # % + - 0 1 2 3 4 5 6 7 8 9
const FONT_UPPER_AM_ROW := 6 # A..M
const FONT_UPPER_NZ_ROW := 7 # N..Z

# Complete 10 standard weapons catalog (Row 0 only — zero MK2 upgrades!)
# Every weapon has self-contained mag + reserve ammo and a Mini Militia-style spawn_weight.
# Higher spawn_weight = more common; lower spawn_weight = rarer power weapon.
const WEAPON_ORDER: Array[String] = [
	"pistol", "revolver", "smg", "rifle", "mg", "shotgun", "sniper", "launcher", "knife", "axe"
]

const WEAPONS := {
	"pistol": {
		"name": "Pistol", "category": "pistol", "col": 0, "aim_col": 0, "aim_col_fire": 1,
		"ammo_type": "cartridge", "damage": 20, "rate": 4.0, "mag": 12, "reserve": 36,
		"reload": 0.85, "speed": 295.0, "range": 215.0, "spread": 0.04, "recoil": 0.45,
		"pellets": 1, "pierce": 1, "melee": false, "auto": false, "proj_type": "bullet",
		"blast_radius": 0.0, "knockback": 55.0, "sfx": "shoot-a",
		"aim_style": "bracket", "laser": false, "weight": 0, "spawn_weight": 22
	},
	"revolver": {
		"name": "Revolver", "category": "pistol", "col": 1, "aim_col": 4, "aim_col_fire": 1,
		"ammo_type": "cartridge", "damage": 38, "rate": 2.2, "mag": 6, "reserve": 18,
		"reload": 1.15, "speed": 330.0, "range": 245.0, "spread": 0.025, "recoil": 0.85,
		"pellets": 1, "pierce": 1, "melee": false, "auto": false, "proj_type": "heavy",
		"blast_radius": 0.0, "knockback": 90.0, "sfx": "shoot-b",
		"aim_style": "plus", "laser": false, "weight": 1, "spawn_weight": 14
	},
	"smg": {
		"name": "Micro SMG", "category": "smg", "col": 2, "aim_col": 2, "aim_col_fire": 0,
		"ammo_type": "cartridge", "damage": 12, "rate": 10.5, "mag": 28, "reserve": 56,
		"reload": 1.2, "speed": 275.0, "range": 170.0, "spread": 0.14, "recoil": 0.35,
		"pellets": 1, "pierce": 1, "melee": false, "auto": true, "proj_type": "bullet",
		"blast_radius": 0.0, "knockback": 35.0, "sfx": "shoot-c",
		"aim_style": "diamond", "laser": false, "weight": 1, "spawn_weight": 18
	},
	"rifle": {
		"name": "Assault Rifle", "category": "rifle", "col": 5, "aim_col": 1, "aim_col_fire": 2,
		"ammo_type": "cartridge", "damage": 22, "rate": 6.8, "mag": 24, "reserve": 48,
		"reload": 1.35, "speed": 325.0, "range": 260.0, "spread": 0.06, "recoil": 0.55,
		"pellets": 1, "pierce": 1, "melee": false, "auto": true, "proj_type": "bullet",
		"blast_radius": 0.0, "knockback": 55.0, "sfx": "shoot-d",
		"aim_style": "bracket_wide", "laser": false, "weight": 2, "spawn_weight": 12
	},
	"mg": {
		"name": "Machine Gun", "category": "mg", "col": 6, "aim_col": 7, "aim_col_fire": 1,
		"ammo_type": "cartridge", "damage": 17, "rate": 9.2, "mag": 45, "reserve": 45,
		"reload": 2.0, "speed": 300.0, "range": 240.0, "spread": 0.11, "recoil": 0.65,
		"pellets": 1, "pierce": 1, "melee": false, "auto": true, "proj_type": "heavy",
		"blast_radius": 0.0, "knockback": 65.0, "sfx": "shoot-h",
		"aim_style": "open_plus", "laser": false, "weight": 3, "spawn_weight": 5
	},
	"shotgun": {
		"name": "Shotgun", "category": "shotgun", "col": 7, "aim_col": 6, "aim_col_fire": 8,
		"ammo_type": "cartridge", "damage": 14, "rate": 1.35, "mag": 6, "reserve": 18,
		"reload": 1.45, "speed": 260.0, "range": 125.0, "spread": 0.38, "recoil": 1.15,
		"pellets": 6, "pierce": 1, "melee": false, "auto": false, "proj_type": "pellet",
		"blast_radius": 0.0, "knockback": 95.0, "sfx": "shoot-e",
		"aim_style": "scatter", "laser": false, "weight": 2, "spawn_weight": 12
	},
	"sniper": {
		"name": "Sniper Rifle", "category": "sniper", "col": 3, "aim_col": 3, "aim_col_fire": 4,
		"ammo_type": "cartridge", "damage": 80, "rate": 0.9, "mag": 5, "reserve": 10,
		"reload": 1.65, "speed": 470.0, "range": 410.0, "spread": 0.004, "recoil": 1.25,
		"pellets": 1, "pierce": 3, "melee": false, "auto": false, "proj_type": "sniper",
		"blast_radius": 0.0, "knockback": 135.0, "sfx": "shoot-g",
		"aim_style": "precision", "laser": true, "weight": 3, "spawn_weight": 4
	},
	"launcher": {
		"name": "Rocket Launcher", "category": "launcher", "col": 4, "aim_col": 5, "aim_col_fire": 5,
		"ammo_type": "rocket", "damage": 95, "rate": 0.68, "mag": 2, "reserve": 4,
		"reload": 1.95, "speed": 205.0, "range": 310.0, "spread": 0.025, "recoil": 1.5,
		"pellets": 1, "pierce": 1, "melee": false, "auto": false, "proj_type": "rocket",
		"blast_radius": 68.0, "knockback": 175.0, "sfx": "shoot-f",
		"aim_style": "rocket_lock", "laser": false, "weight": 4, "spawn_weight": 2
	},
	"knife": {
		"name": "Knife", "category": "melee", "col": 8, "aim_col": 8, "aim_col_fire": 9,
		"ammo_type": "none", "damage": 32, "rate": 0.9, "mag": 0, "reserve": 0,
		"reload": 0.0, "speed": 0.0, "range": 32.0, "spread": 0.0, "recoil": 0.5,
		"pellets": 1, "pierce": 1, "melee": true, "auto": false, "proj_type": "melee",
		"blast_radius": 0.0, "knockback": 95.0, "sfx": "jump-b",
		"aim_style": "melee", "laser": false, "weight": 0, "spawn_weight": 12
	},
	"axe": {
		"name": "Battle Axe", "category": "melee", "col": 9, "aim_col": 9, "aim_col_fire": 8,
		"ammo_type": "none", "damage": 58, "rate": 0.65, "mag": 0, "reserve": 0,
		"reload": 0.0, "speed": 0.0, "range": 44.0, "spread": 0.0, "recoil": 0.95,
		"pellets": 1, "pierce": 1, "melee": true, "auto": false, "proj_type": "melee",
		"blast_radius": 0.0, "knockback": 135.0, "sfx": "jump-d",
		"aim_style": "melee_heavy", "laser": false, "weight": 1, "spawn_weight": 8
	},
}

static func pick_random_weapon_id(include_melee: bool = true) -> String:
	var total: int = 0
	for wid: String in WEAPON_ORDER:
		var w: Dictionary = WEAPONS[wid]
		if not include_melee and bool(w["melee"]):
			continue
		total += maxi(0, int(w.get("spawn_weight", 1)))
	if total <= 0:
		return "pistol"
	var roll: int = randi() % total
	var accum: int = 0
	for wid: String in WEAPON_ORDER:
		var w: Dictionary = WEAPONS[wid]
		if not include_melee and bool(w["melee"]):
			continue
		accum += maxi(0, int(w.get("spawn_weight", 1)))
		if roll < accum:
			return wid
	return "pistol"

static func make_icon_tex(sheet: Texture2D, col: int, row: int, size: int) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = sheet
	at.region = Rect2(col * size, row * size, size, size)
	at.filter_clip = true
	return at

static func get_weapon_tex(weapon_id: String) -> AtlasTexture:
	var w: Dictionary = WEAPONS.get(weapon_id, WEAPONS["pistol"])
	return make_icon_tex(WEAPONS_TEX, int(w["col"]), 0, 24)

static func get_aim_icon_tex(weapon_id: String, firing_frame: bool = false) -> AtlasTexture:
	# Strictly Row 3 = NO-OUTLINE aim icons!
	var w: Dictionary = WEAPONS.get(weapon_id, WEAPONS["pistol"])
	var c: int = int(w["aim_col_fire"]) if firing_frame else int(w["aim_col"])
	return make_icon_tex(WEAPONS_TEX, c, 3, 24)

static func get_ammo_icon_tex(ammo_type: String) -> AtlasTexture:
	if ammo_type == "rocket":
		return make_icon_tex(INTERFACE_TEX, UI_ROCKET_ICON.x, UI_ROCKET_ICON.y, 16)
	return make_icon_tex(INTERFACE_TEX, UI_CARTRIDGE_ICON.x, UI_CARTRIDGE_ICON.y, 16)

static func get_ui_icon(cell: Vector2i) -> AtlasTexture:
	return make_icon_tex(INTERFACE_TEX, cell.x, cell.y, 16)

static func get_alpha_badge_tex(letter_idx: int) -> AtlasTexture:
	# Returns real Kenney outlined bitmap glyph for A..Z enemy indicator badges
	var idx: int = clampi(letter_idx, 0, 25)
	var row: int = FONT_UPPER_AM_ROW if idx < 13 else FONT_UPPER_NZ_ROW
	var col: int = idx if idx < 13 else idx - 13
	return make_icon_tex(INTERFACE_TEX, col, row, 16)

static func get_weapon_data(weapon_id: String) -> Dictionary:
	return WEAPONS.get(weapon_id, WEAPONS["pistol"])
