extends ScrollContainer

# 指（マウス）のドラッグで縦スクロールする ScrollContainer。
# ボタンの上から始めたドラッグでもスクロールし、その場合ボタンの押下は取り消す。
# meta "drag_item" を持つ子の上から始めたドラッグは無視する（ドラッグ＆ドロップ用）。

const THRESHOLD := 10.0
const DECAY := 0.003

var _tracking := false
var _dragging := false
var _start := Vector2.ZERO
var _start_scroll := 0.0
var _last_y := 0.0
var _last_t := 0
var _velocity := 0.0
var _pos := 0.0

func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_velocity = 0.0
			if get_global_rect().has_point(mb.position) and _is_on_top() and _find_drag_item(self, mb.position) == null:
				_tracking = true
				_dragging = false
				_start = mb.position
				_start_scroll = scroll_vertical
				_pos = scroll_vertical
				_last_y = mb.position.y
				_last_t = Time.get_ticks_msec()
		elif _tracking:
			_tracking = false
			if _dragging:
				_dragging = false
				if Time.get_ticks_msec() - _last_t > 80:
					_velocity = 0.0
	elif event is InputEventMouseMotion and _tracking:
		var pos := (event as InputEventMouseMotion).position
		if not _dragging and pos.distance_to(_start) > THRESHOLD and absf(pos.y - _start.y) >= absf(pos.x - _start.x):
			_dragging = true
			_cancel_press(self, _start)
		if _dragging:
			_pos = _start_scroll - (pos.y - _start.y)
			scroll_vertical = int(_pos)
			var now := Time.get_ticks_msec()
			var dt := maxf(1.0, float(now - _last_t)) / 1000.0
			_velocity = lerpf(_velocity, (pos.y - _last_y) / dt, 0.4)
			_last_y = pos.y
			_last_t = now
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _tracking or absf(_velocity) < 20.0:
		return
	_pos -= _velocity * delta
	var max_scroll := get_v_scroll_bar().max_value - size.y
	if _pos <= 0.0 or _pos >= max_scroll:
		_pos = clampf(_pos, 0.0, maxf(0.0, max_scroll))
		_velocity = 0.0
	scroll_vertical = int(_pos)
	_velocity *= pow(DECAY, delta)

func _is_on_top() -> bool:
	var top := SceneManager.top_overlay()
	return top == null or top == self or top.is_ancestor_of(self)

func _find_drag_item(node: Node, pos: Vector2) -> Control:
	for c in node.get_children():
		if c is Control and (c as Control).is_visible_in_tree():
			var ctrl := c as Control
			if ctrl.has_meta("drag_item") and ctrl.get_global_rect().has_point(pos):
				return ctrl
			var found := _find_drag_item(c, pos)
			if found:
				return found
	return null

# disabled を一瞬立てると BaseButton の押下状態が解除され、離しても pressed が発火しない
func _cancel_press(node: Node, pos: Vector2) -> void:
	for c in node.get_children():
		if c is BaseButton:
			var b := c as BaseButton
			if not b.disabled and b.get_global_rect().has_point(pos):
				b.disabled = true
				b.set_deferred("disabled", false)
		_cancel_press(c, pos)
