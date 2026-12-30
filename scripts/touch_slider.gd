extends HSlider
## Mobile-only slider. In Godot 4.8 buttons react to real touch events, but
## Slider still only understands mouse input, and Android emulates a mouse for
## the FIRST finger only. This handles touch directly, so any finger works.

const EDGE_PAD := 8.0 # half the width of the 16 px grabber

var _finger: int = -1
var _start_value: float = 0.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		# Ignore the mouse copy of a touch, or the slider would be driven twice.
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			accept_event()
		return
	if not editable:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_finger = event.index
			_start_value = value
			drag_started.emit()
			_set_from_x(event.position.x)
			accept_event()
		elif not event.pressed and event.index == _finger:
			_end_drag()
			accept_event()
	elif event is InputEventScreenDrag and event.index == _finger:
		_set_from_x(event.position.x)
		accept_event()

func _notification(what: int) -> void:
	# A hidden slider may never receive the release, so drop the finger here.
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_finger = -1

func _end_drag() -> void:
	_finger = -1
	drag_ended.emit(not is_equal_approx(_start_value, value))

func _set_from_x(x: float) -> void:
	var usable: float = maxf(1.0, size.x - EDGE_PAD * 2.0)
	value = min_value + clampf((x - EDGE_PAD) / usable, 0.0, 1.0) * (max_value - min_value)
