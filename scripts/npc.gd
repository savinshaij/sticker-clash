extends CharacterBody2D
class_name DesertNpc
## Friendly patrolling NPC using pixel-verified Kenney Interface bubbles:
##   Speech bubble (...) -> (5, 3) tile_0059
##   Quest bubble  (!)   -> (6, 3) tile_0060

@export var npc_id: String = "scout"
@export var npc_name: String = "Scout Pip"
@export var npc_title: String = "Outpost Ally"
@export var sprite_row: int = 2
@export var role: String = "scout" # quartermaster | scout | tinker
@export var can_fight: bool = true

const PLAYERS_TEX := AssetCatalog.PLAYERS_TEX
const WEAPONS_TEX := AssetCatalog.WEAPONS_TEX
const UI_TEX := AssetCatalog.INTERFACE_TEX
const PROJ_SCENE := preload("res://scenes/projectile.tscn")

var _home: Vector2 = Vector2.ZERO
var _patrol_dir: Vector2 = Vector2.RIGHT
var _patrol_timer: float = 1.6
var _fire_timer: float = 0.8
var _walk_phase: float = 0.0
var _time: float = 0.0
var _bubble_atlas: AtlasTexture = null
var _last_show_quest: int = -1

@onready var sprite: Sprite2D = $Sprite2D
@onready var bubble: Sprite2D = $Bubble
@onready var gun_sprite: Sprite2D = $GunSprite

func _ready() -> void:
	_home = global_position
	_time = randf() * TAU
	var atlas := AtlasTexture.new()
	atlas.atlas = PLAYERS_TEX
	atlas.region = Rect2(0, sprite_row * 24, 24, 24)
	sprite.texture = atlas

	var g_atlas := AtlasTexture.new()
	g_atlas.atlas = WEAPONS_TEX
	g_atlas.region = Rect2(1 * 24, 0, 24, 24) # Standard revolver sidearm for allies
	gun_sprite.texture = g_atlas
	gun_sprite.visible = can_fight

	_bubble_atlas = AtlasTexture.new()
	_bubble_atlas.atlas = UI_TEX
	bubble.texture = _bubble_atlas
	_update_bubble()
	add_to_group("npcs")

func _update_bubble() -> void:
	var show_quest: bool = role == "quartermaster" and (GameState.quest_state == "available" or GameState.quest_state == "ready")
	var flag: int = 1 if show_quest else 0
	if flag == _last_show_quest:
		return
	_last_show_quest = flag
	# VERIFIED coords: (6, 3) = tile_0060 amber '!', (5, 3) = tile_0059 white '...'
	if show_quest:
		_bubble_atlas.region = Rect2(6 * 16, 3 * 16, 16, 16)
	else:
		_bubble_atlas.region = Rect2(5 * 16, 3 * 16, 16, 16)

func _physics_process(delta: float) -> void:
	_time += delta
	bubble.position.y = -19.0 + sin(_time * 4.0) * 1.5
	_update_bubble()

	if GameState.phase != "PLAYING" and GameState.phase != "TITLE":
		velocity = Vector2.ZERO
		return

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and global_position.distance_to(player.global_position) < 48.0:
		velocity = Vector2.ZERO
		sprite.flip_h = player.global_position.x < global_position.x
	else:
		_patrol_timer -= delta
		if _patrol_timer <= 0.0:
			_patrol_timer = randf_range(1.6, 3.0)
			_patrol_dir = Vector2.RIGHT.rotated(randf() * TAU)
		var next_pos := global_position + _patrol_dir * 16.0 * delta
		if next_pos.distance_to(_home) < 26.0:
			velocity = _patrol_dir * 16.0
			move_and_slide()
			sprite.flip_h = _patrol_dir.x < 0.0
			_walk_phase += delta * 6.0
		else:
			velocity = Vector2.ZERO

	var p_atlas := sprite.texture as AtlasTexture
	if p_atlas:
		var fc := int(_walk_phase) % 2 if velocity.length() > 4.0 else 0
		p_atlas.region = Rect2(fc * 24, sprite_row * 24, 24, 24)

	# Ally cover fire!
	if can_fight and GameState.phase == "PLAYING":
		_fire_timer -= delta
		var target := _find_enemy(145.0 if GameState.ally_boosted else 115.0)
		if target:
			var ang := (target.global_position - global_position).angle()
			sprite.flip_h = cos(ang) < 0.0
			gun_sprite.rotation = ang
			gun_sprite.flip_v = cos(ang) < 0.0
			gun_sprite.position = Vector2.RIGHT.rotated(ang) * 9.0
			if _fire_timer <= 0.0:
				_fire_timer = 0.55 if GameState.ally_boosted else 1.05
				var bullet := PROJ_SCENE.instantiate() as Projectile
				bullet.position = global_position + Vector2.RIGHT.rotated(ang) * 11.0
				bullet.direction = Vector2.RIGHT.rotated(ang)
				bullet.speed = 230.0
				bullet.damage = 22 if GameState.ally_boosted else 13
				bullet.from_player = true
				bullet.max_range = 150.0
				bullet.color = Color("#6dd1b8")
				get_tree().current_scene.call_deferred("add_child", bullet)
				AudioManager.play_sfx("shoot-b", -10.0, 0.14)

func _find_enemy(max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_dist
	for e_node in get_tree().get_nodes_in_group("enemies"):
		var e := e_node as Node2D
		if e == null:
			continue
		var d: float = global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best
