extends Node

var _scene_stack: Array[String] = []
var _scene_container: Node = null
var _overlay_layer: CanvasLayer = null
var _current_scene: Node = null
var _overlays: Array[Node] = []
## true の間は「戻る」で画面を離れられない（試合中など）。画面が切り替わると解除される。
## ロック中の画面は戻り先の履歴にも積まない
var lock_back := false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		go_back()

func init(container: Node, overlay: CanvasLayer) -> void:
	_scene_container = container
	_overlay_layer = overlay

# 起点となる画面。ここへ移ったら戻り先の履歴をリセットする
const HUB_SCENES := [
	"res://scenes/calendar/CalendarView.tscn",
	"res://scenes/main/TitleView.tscn",
]

func go_to(scene_path: String, _transition: String = "fade") -> void:
	_change_scene(scene_path, true, _transition)

func _change_scene(scene_path: String, push_history: bool, _transition: String = "fade") -> void:
	if _scene_container == null:
		push_error("[SceneManager] Call init() before go_to()")
		return
	if _current_scene != null:
		if push_history and not lock_back and not _current_scene.scene_file_path.is_empty():
			_scene_stack.append(_current_scene.scene_file_path)
		_current_scene.queue_free()
		_current_scene = null
	lock_back = false
	if scene_path in HUB_SCENES:
		_scene_stack.clear()
	var packed = load(scene_path)
	if packed == null:
		push_error("[SceneManager] Could not load: %s" % scene_path)
		return
	_current_scene = packed.instantiate()
	UITheme.apply_to(_current_scene)
	_scene_container.add_child(_current_scene)
	EventBus.scene_transition_requested.emit(scene_path, _transition)

func go_back() -> void:
	if not _overlays.is_empty():
		pop_overlay()
		return
	if lock_back or _scene_stack.is_empty():
		return
	_change_scene(_scene_stack.pop_back(), false)

func push_overlay(scene_path: String) -> void:
	if _overlay_layer == null:
		return
	var packed = load(scene_path)
	if packed == null:
		return
	var overlay = packed.instantiate()
	UITheme.apply_to(overlay)
	_overlay_layer.add_child(overlay)
	_overlays.append(overlay)

func push_overlay_node(node: Node) -> void:
	if _overlay_layer == null:
		return
	UITheme.apply_to(node)
	_overlay_layer.add_child(node)
	_overlays.append(node)

func has_overlay() -> bool:
	return not _overlays.is_empty()

func top_overlay() -> Node:
	return null if _overlays.is_empty() else _overlays[_overlays.size() - 1]

func pop_overlay() -> void:
	if _overlays.is_empty():
		return
	_overlays.pop_back().queue_free()
	EventBus.overlay_popped.emit()
