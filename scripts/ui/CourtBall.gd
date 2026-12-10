class_name CourtBall
extends Node2D
## コート上のボール。ワールド座標（m）で動かし、床には影を落とす。

const RADIUS_M := 0.2   # 実物(0.105m)より大きめにして見やすく

var world_pos := Vector3.ZERO:
	set(v):
		world_pos = v
		_update()

var _court: Control
var _r_px := 3.0
var _shadow_off := Vector2.ZERO
var _height := 0.0

func setup(court: Control) -> void:
	_court = court
	_update()

func _update() -> void:
	if _court == null:
		return
	var p: Vector2 = _court.project(world_pos)
	position = p
	_r_px = maxf(_court.project(world_pos + Vector3(0, RADIUS_M, 0)).distance_to(p), 1.5)
	_shadow_off = _court.project(Vector3(world_pos.x, 0, world_pos.z)) - p
	_height = world_pos.y
	queue_redraw()

func _draw() -> void:
	# 影：高いほど薄く小さく
	var k := clampf(1.0 - _height / 6.0, 0.3, 1.0)
	var pts := PackedVector2Array()
	for i in 12:
		var a := TAU * i / 12.0
		pts.append(_shadow_off + Vector2(cos(a) * _r_px * 1.2 * k, sin(a) * _r_px * 0.45 * k))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.3 * k))
	# ボール（黄と青のパネル風）
	draw_circle(Vector2.ZERO, _r_px, Color("#f6d23a"))
	draw_arc(Vector2.ZERO, _r_px * 0.7, -0.6, 1.4, 6, Color("#2b5fd9"), maxf(_r_px * 0.45, 1.0))
	draw_arc(Vector2.ZERO, _r_px, 0, TAU, 12, Color(0, 0, 0, 0.35), 1.0)
