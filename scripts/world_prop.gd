extends StaticBody2D
class_name WorldProp
## Interactive destructible explosive barrels:
##   barrel_red  -> (4, 11) explosive red barrel
##   barrel_blue -> (5, 11) shockwave EMP blue barrel

@export_enum("barrel_red", "barrel_blue")
var prop_kind: String = "barrel_red"

var hp: int = 22
var max_hp: int = 22
var _is_destroyed: bool = false
var _flash: float = 0.0

signal destroyed(kind: String, pos: Vector2)

const TILES_TEX := preload("res://assets/PNG/Tiles/Tilemap/tilemap_packed.png")

@onready var sprite: Sprite2D = $Sprite2D
@onready var col_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	max_hp = 22
	hp = max_hp
	_apply_visual()
	add_to_group("props")

func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 5.0)
		sprite.modulate = Color(1.9, 1.9, 1.9) if _flash > 0.25 else Color.WHITE

func _apply_visual() -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = TILES_TEX
	if prop_kind == "barrel_blue":
		atlas.region = Rect2(5 * 16, 11 * 16, 16, 16)
	else:
		atlas.region = Rect2(4 * 16, 11 * 16, 16, 16)
	sprite.texture = atlas

func is_destroyed() -> bool:
	return _is_destroyed

func take_damage(amount: int) -> void:
	if _is_destroyed:
		return
	hp -= amount
	_flash = 1.0
	if hp > 0:
		return
	_is_destroyed = true
	remove_from_group("props")
	set_deferred("collision_layer", 0)
	if col_shape:
		col_shape.set_deferred("disabled", true)
	visible = false
	emit_signal("destroyed", prop_kind, global_position)
	queue_free()
