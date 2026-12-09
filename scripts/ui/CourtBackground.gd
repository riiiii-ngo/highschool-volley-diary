extends Node2D

# 画面サイズ 360×720 前提
# コート頂点（手前広く・奥狭い台形パース）
const FL := Vector2(75,  195)   # far-left
const FR := Vector2(285, 195)   # far-right
const NR := Vector2(355, 415)   # near-right
const NL := Vector2(5,   415)   # near-left

# ネット位置（左辺・右辺の中点）
const NET_L := Vector2(40,  305)
const NET_R := Vector2(320, 305)

# カラー
const C_BG      := Color("#38c8d0")
const C_WALL    := Color("#28a8b0")
const C_FLOOR   := Color("#e09838")
const C_SIDE_L  := Color("#b87828")
const C_SIDE_R  := Color("#a06820")
const C_LINE    := Color(1, 1, 1, 0.9)
const C_NET_COL := Color(0.75, 0.75, 0.75, 0.85)
const C_NET_TOP := Color("#e03030")

# プレースホルダーキャラ: [位置, 色, ジャンプするか, アニメ遅延]
const CHAR_DEFS := [
	[Vector2(118, 292), Color("#d02020"), true,  0.0],  # スパイカー（奥コート）
	[Vector2(200, 268), Color("#d02020"), false, 0.5],  # セッター
	[Vector2(108, 370), Color("#2050c0"), false, 0.3],  # 守備A（手前）
	[Vector2(205, 385), Color("#2050c0"), false, 0.8],  # 守備B（手前）
	[Vector2(280, 358), Color("#c03000"), false, 1.1],  # リベロ（手前）
]

var _y_offsets: Array[float] = []

func _ready() -> void:
	_y_offsets.resize(CHAR_DEFS.size())
	_y_offsets.fill(0.0)
	for i in CHAR_DEFS.size():
		_start_char_anim(i)

func _start_char_anim(i: int) -> void:
	var is_jump: bool = CHAR_DEFS[i][2]
	var delay: float  = CHAR_DEFS[i][3]
	var tw := create_tween().set_loops()
	if is_jump:
		tw.tween_interval(delay)
		tw.tween_method(func(v: float): _y_offsets[i] = v; queue_redraw(),
			0.0, -22.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(v: float): _y_offsets[i] = v; queue_redraw(),
			-22.0, 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_interval(1.1)
	else:
		tw.tween_interval(delay)
		tw.tween_method(func(v: float): _y_offsets[i] = v; queue_redraw(),
			0.0, -4.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_method(func(v: float): _y_offsets[i] = v; queue_redraw(),
			-4.0, 0.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _draw() -> void:
	var vp := get_viewport_rect().size

	# 体育館背景
	draw_rect(Rect2(Vector2.ZERO, vp), C_BG)
	draw_rect(Rect2(0, 0, vp.x, 185), C_WALL)
	draw_line(Vector2(0, 185), Vector2(vp.x, 185), Color("#1a9098"), 2)

	# 窓
	for wx in [22, 100, 240]:
		draw_rect(Rect2(wx, 22, 50, 32), Color("#b0e8f0", 0.55), true)
		draw_rect(Rect2(wx, 22, 50, 32), Color("#80c8d8", 0.6), false, 1)
		draw_line(Vector2(wx, 38), Vector2(wx + 50, 38), Color("#80c8d8", 0.7), 0.8)
		draw_line(Vector2(wx + 25, 22), Vector2(wx + 25, 54), Color("#80c8d8", 0.7), 0.8)

	# コート側面（3D奥行き感）
	draw_colored_polygon(PackedVector2Array([FL, NL, NL + Vector2(0,12), FL + Vector2(0,12)]), C_SIDE_L)
	draw_colored_polygon(PackedVector2Array([FR, NR, NR + Vector2(0,12), FR + Vector2(0,12)]), C_SIDE_R)

	# コート床
	draw_colored_polygon(PackedVector2Array([FL, FR, NR, NL]), C_FLOOR)

	# 木目
	var grain_xs: Array[float] = [100.0, 135.0, 170.0, 205.0, 240.0]
	for gx: float in grain_xs:
		# 奥点から手前点へ補間（コート内で縦に流れる線）
		var t_top: float = (gx - FL.x) / (FR.x - FL.x)
		var t_bot: float = (gx - NL.x) / (NR.x - NL.x)
		if t_top >= 0.0 and t_top <= 1.0 and t_bot >= 0.0 and t_bot <= 1.0:
			draw_line(Vector2(gx, FL.y), Vector2(NL.x + t_bot * (NR.x - NL.x), NL.y),
				Color(0.62, 0.38, 0.05, 0.3), 0.9)

	# コートライン外枠
	draw_polyline(PackedVector2Array([FL + Vector2(5,4), FR + Vector2(-5,4),
		NR + Vector2(-5,-5), NL + Vector2(5,-5), FL + Vector2(5,4)]), C_LINE, 2.0)

	# センターライン（縦・コート長辺を2分割）
	draw_line(Vector2(180, FL.y + 4), Vector2(180, NL.y - 5), C_LINE, 1.5)

	# アタックライン（破線）
	_draw_dashed_line(Vector2(53, 258), Vector2(307, 258), Color(1,1,1,0.55), 1.2, 7, 4)
	_draw_dashed_line(Vector2(23, 352), Vector2(337, 352), Color(1,1,1,0.55), 1.2, 7, 4)

	# ネット支柱
	draw_rect(Rect2(NET_L.x - 3, NET_L.y - 20, 5, 46), Color("#666666"), true)
	draw_rect(Rect2(NET_R.x - 2, NET_R.y - 20, 5, 46), Color("#555555"), true)

	# ネット
	for ny in [NET_L.y - 18, NET_L.y - 7, NET_L.y + 4, NET_L.y + 15]:
		draw_line(Vector2(NET_L.x, ny), Vector2(NET_R.x, ny), C_NET_COL, 0.8)
	var net_x := NET_L.x
	while net_x <= NET_R.x:
		draw_line(Vector2(net_x, NET_L.y - 20), Vector2(net_x, NET_L.y + 18), C_NET_COL, 0.7)
		net_x += 22
	# トップテープ
	draw_line(Vector2(NET_L.x, NET_L.y - 20), Vector2(NET_R.x, NET_R.y - 20), C_NET_TOP, 3.0)
	draw_line(Vector2(NET_L.x, NET_L.y - 16), Vector2(NET_R.x, NET_R.y - 16), C_LINE, 2.0)

	# キャラクター
	for i in CHAR_DEFS.size():
		var pos: Vector2 = CHAR_DEFS[i][0]
		var col: Color   = CHAR_DEFS[i][1]
		var is_jump: bool = CHAR_DEFS[i][2]
		var dy := _y_offsets[i]
		_draw_chibi(pos + Vector2(0, dy), col, is_jump and dy < -8.0)

func _draw_chibi(pos: Vector2, col: Color, arm_up: bool) -> void:
	var shadow_alpha := remap(pos.y, 190, 420, 0.1, 0.25)
	draw_ellipse_approx(pos + Vector2(0, 14), Vector2(10, 4), Color(0, 0, 0, shadow_alpha))

	# 足
	var leg := col.darkened(0.35)
	draw_rect(Rect2(pos.x - 8, pos.y + 2, 6, 14), leg, true)
	draw_rect(Rect2(pos.x + 2, pos.y + 2, 6, 14), leg, true)

	# 体
	draw_rect(Rect2(pos.x - 9, pos.y - 14, 18, 17), col, true)

	# 腕
	if arm_up:
		draw_rect(Rect2(pos.x - 15, pos.y - 16, 6, 10), col.lightened(0.1), true)
		draw_rect(Rect2(pos.x + 9,  pos.y - 24, 6, 14), col.lightened(0.1), true)
	else:
		draw_rect(Rect2(pos.x - 15, pos.y - 12, 6, 10), col.lightened(0.1), true)
		draw_rect(Rect2(pos.x + 9,  pos.y - 12, 6, 10), col.lightened(0.1), true)

	# 頭
	var skin := Color("#c8a878")
	draw_circle(pos + Vector2(0, -22), 11, skin)
	# 髪
	draw_arc(pos + Vector2(0, -28), 11, deg_to_rad(195), deg_to_rad(345), 12, col.darkened(0.4), 10, true)

func draw_ellipse_approx(center: Vector2, radii: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(pts, color)

func _draw_dashed_line(from: Vector2, to: Vector2, color: Color, width: float, dash: float, gap: float) -> void:
	var dir := (to - from).normalized()
	var total := from.distance_to(to)
	var d := 0.0
	while d < total:
		var a := from + dir * d
		var b := from + dir * minf(d + dash, total)
		draw_line(a, b, color, width)
		d += dash + gap
