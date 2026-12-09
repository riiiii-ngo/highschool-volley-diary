extends Control

const C_WALL_TOP := Color("#28a8b0")
const C_WALL := Color("#38c8d0")
const C_FLOOR := Color("#e09838")
const C_FLOOR_DARK := Color("#c98428")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var w := size.x
	var h := size.y
	var floor_y := h * 0.62

	draw_rect(Rect2(0, 0, w, floor_y), C_WALL)
	draw_rect(Rect2(0, 0, w, h * 0.26), C_WALL_TOP)
	draw_line(Vector2(0, h * 0.26), Vector2(w, h * 0.26), Color("#1a9098"), 2)

	var win_w := w * 0.16
	var x := w * 0.06
	while x + win_w < w:
		var r := Rect2(x, h * 0.05, win_w, h * 0.1)
		draw_rect(r, Color("#b0e8f0", 0.55))
		draw_rect(r, Color("#80c8d8", 0.7), false, 1.0)
		draw_line(Vector2(r.position.x + win_w / 2.0, r.position.y), Vector2(r.position.x + win_w / 2.0, r.end.y), Color("#80c8d8", 0.7), 1.0)
		x += win_w + w * 0.1

	draw_rect(Rect2(0, floor_y, w, h - floor_y), C_FLOOR)
	draw_rect(Rect2(0, floor_y, w, 6), C_FLOOR_DARK)
	var plank := 22.0
	var y := floor_y + 6 + plank
	while y < h:
		draw_line(Vector2(0, y), Vector2(w, y), Color(0.62, 0.38, 0.05, 0.25), 1.0)
		y += plank
	draw_line(Vector2(0, floor_y + 40), Vector2(w, floor_y + 40), Color(1, 1, 1, 0.7), 2.0)
