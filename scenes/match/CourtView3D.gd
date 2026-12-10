extends Control
## バレーコートを斜め上（エンドライン後方・上空）から見た透視投影で描く。
## 実寸（メートル）のワールド座標で配置し、仮想カメラで画面に投影する。
## 座標系: x = コート幅方向（右が+）, y = 高さ, z = コート長さ方向（手前が+）
## コート中心（ネット直下）が原点。

# --- 実寸（m） ---
const COURT_HALF_W := 4.5        # 9m / 2
const COURT_HALF_L := 9.0        # 18m / 2
const ATTACK_LINE_Z := 3.0
const LINE_W := 0.05
const FREE_ZONE := 3.0           # コート外のフリーゾーン
const GYM_HALF_W := 16.0         # 体育館の床（壁までの距離）
const GYM_HALF_L := 20.0
const WALL_H := 10.0
const NET_TOP := 2.40            # 一般男子・高校男子
const NET_HEIGHT := 1.0
const NET_HALF_SPAN := 5.0       # 支柱位置（サイドラインから0.5m外）
const ANTENNA_X := 4.5
const ANTENNA_EXTRA := 0.8       # ネット上端から出る長さ

# --- カメラ ---
const CAM_POS := Vector3(-17.0, 12.0, -7.0)
const CAM_TARGET := Vector3(0.0, 0.0, 0.0)
const SCREEN_MARGIN := 4.0
const FIT_MARGIN := 1.2           # 画面に収めるコート外の余白（m）
const FIT_MARGIN_END := 3.2       # エンドライン外（サーバーの立ち位置まで）

# --- カラー ---
const C_WALL      := Color("#2d6f8a")
const C_WALL_LOW  := Color("#23586e")
const C_GYM_FLOOR := Color("#c98a4b")
const C_FREE_ZONE := Color("#3a8f6a")
const C_COURT     := Color("#e0913a")
const C_LINE      := Color(1, 1, 1, 0.95)
const C_NET       := Color(0.92, 0.92, 0.92, 0.55)
const C_NET_TAPE  := Color(1, 1, 1, 1)
const C_POST      := Color("#9aa3ab")
const C_POST_DARK := Color("#6c757d")
const C_ANT_RED   := Color("#e03030")
const C_ANT_WHITE := Color("#f5f5f5")

## コートを収める領域の上下余白（px）。上下にUIが重なる画面で使う
@export var fit_top := 0.0
@export var fit_bottom := 0.0

var _cam_inv: Transform3D
var _ci: CanvasItem = self          # ネットを描く先（選手との前後関係のため別レイヤー）
var _far_layer: Node2D               # ネットより奥の選手
var _net_layer: Node2D
var _near_layer: Node2D              # ネットより手前の選手
var _ball_layer: Node2D              # ボール（最前面）
var _focal := 1.0
var _offset := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cam := Transform3D(Basis(), CAM_POS).looking_at(CAM_TARGET, Vector3.UP)
	_cam_inv = cam.affine_inverse()
	_far_layer = _make_layer("FarPlayers", true)
	_net_layer = _make_layer("Net", false)
	_net_layer.draw.connect(_on_net_layer_draw)
	_near_layer = _make_layer("NearPlayers", true)
	_ball_layer = _make_layer("Balls", false)
	resized.connect(_fit_to_rect)
	_fit_to_rect()

func _make_layer(n: String, y_sort: bool) -> Node2D:
	var layer := Node2D.new()
	layer.name = n
	layer.y_sort_enabled = y_sort
	add_child(layer)
	return layer

func _on_net_layer_draw() -> void:
	_ci = _net_layer
	_draw_net()
	_ci = self

# --- 選手 ---

## カメラ側のコート半面の符号（z<0 側が手前なら -1）
func near_side() -> float:
	return -1.0 if CAM_POS.z < 0.0 else 1.0

## 選手をコート上（ワールド座標 m）に置く
func add_player(world_pos: Vector3, height_m: float, jersey: Color, shorts: Color = Color("#1d2a44")) -> CourtPlayer:
	var pl := CourtPlayer.new()
	pl.world_pos = world_pos
	pl.height_m = height_m
	pl.jersey = jersey
	pl.shorts = shorts
	# ネットの方を向く（画面上の左右で表現）
	var to_net := project(Vector3(world_pos.x, 0, 0)).x - project(world_pos).x
	pl.facing = 1.0 if to_net >= 0.0 else -1.0
	var near := signf(world_pos.z) == near_side() or world_pos.z == 0.0
	(_near_layer if near else _far_layer).add_child(pl)
	pl.set_projection(self)
	return pl

func add_ball() -> CourtBall:
	var ball := CourtBall.new()
	_ball_layer.add_child(ball)
	ball.setup(self)
	return ball

func clear_players() -> void:
	for layer in [_far_layer, _near_layer, _ball_layer]:
		for c in layer.get_children():
			c.queue_free()

func _relayout_players() -> void:
	for layer in [_far_layer, _near_layer]:
		if layer == null:
			continue
		for c in layer.get_children():
			if c is CourtPlayer:
				c.set_projection(self)

## コート＋少しの余白が画面幅に収まるよう焦点距離と中心を決める
func _fit_to_rect() -> void:
	var fx := COURT_HALF_W + FIT_MARGIN
	var fz := COURT_HALF_L + FIT_MARGIN_END
	var pts := [
		Vector3(-fx, 0, -fz), Vector3(fx, 0, -fz),
		Vector3(fx, 0, fz), Vector3(-fx, 0, fz),
		Vector3(-NET_HALF_SPAN, NET_TOP + ANTENNA_EXTRA, 0),
		Vector3(NET_HALF_SPAN, NET_TOP + ANTENNA_EXTRA, 0),
	]
	var bmin := Vector2(INF, INF)
	var bmax := Vector2(-INF, -INF)
	for p: Vector3 in pts:
		var s := _raw(p)
		bmin = bmin.min(s)
		bmax = bmax.max(s)
	var avail := size - Vector2.ONE * SCREEN_MARGIN * 2.0 - Vector2(0, fit_top + fit_bottom)
	var ext := bmax - bmin
	if ext.x <= 0.0 or ext.y <= 0.0 or avail.x <= 0.0:
		return
	_focal = minf(avail.x / ext.x, avail.y / ext.y)
	var center_raw := (bmin + bmax) * 0.5
	var area_center := Vector2(size.x * 0.5, fit_top + (size.y - fit_top - fit_bottom) * 0.5)
	_offset = area_center - center_raw * _focal
	queue_redraw()
	if _net_layer:
		_net_layer.queue_redraw()
	_relayout_players()

## 正規化スクリーン座標（焦点距離1）
func _raw(p: Vector3) -> Vector2:
	var l := _cam_inv * p
	var depth := maxf(-l.z, 0.01)
	return Vector2(l.x / depth, -l.y / depth)

func project(p: Vector3) -> Vector2:
	return _offset + _raw(p) * _focal

func _floor_rect(x0: float, z0: float, x1: float, z1: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		project(Vector3(x0, 0, z0)), project(Vector3(x1, 0, z0)),
		project(Vector3(x1, 0, z1)), project(Vector3(x0, 0, z1)),
	]), col)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), C_WALL)
	_draw_walls()

	# 体育館の床（カメラが壁の外にいる場合も足元まで床を延ばす）
	_floor_rect(minf(-GYM_HALF_W, CAM_POS.x - 1.0), minf(-GYM_HALF_L, CAM_POS.z - 1.0),
		maxf(GYM_HALF_W, CAM_POS.x + 1.0), maxf(GYM_HALF_L, CAM_POS.z + 1.0), C_GYM_FLOOR)
	_draw_floor_planks()

	# フリーゾーン・コート
	var fx := COURT_HALF_W + FREE_ZONE
	var fz := COURT_HALF_L + FREE_ZONE
	_floor_rect(-fx, -fz, fx, fz, C_FREE_ZONE)
	_floor_rect(-COURT_HALF_W, -COURT_HALF_L, COURT_HALF_W, COURT_HALF_L, C_COURT)

	_draw_court_lines()
	# ネットは _net_layer で描く（奥の選手より手前、手前の選手より奥）

## カメラから見て奥にある壁（カメラと反対側の面）を描く
func _draw_walls() -> void:
	var W := GYM_HALF_W
	var L := GYM_HALF_L
	# [床の端点A, 端点B]。カメラが壁の内側にいるときだけ描く
	var walls := []
	if CAM_POS.x < W: walls.append([Vector3(W, 0, -L), Vector3(W, 0, L)])
	if CAM_POS.x > -W: walls.append([Vector3(-W, 0, L), Vector3(-W, 0, -L)])
	if CAM_POS.z < L: walls.append([Vector3(W, 0, L), Vector3(-W, 0, L)])
	if CAM_POS.z > -L: walls.append([Vector3(-W, 0, -L), Vector3(W, 0, -L)])
	var up := Vector3(0, WALL_H, 0)
	var skirt := Vector3(0, 1.2, 0)
	for w in walls:
		var a: Vector3 = w[0]
		var b: Vector3 = w[1]
		# 背面（カメラに背を向けている面）は描かない
		var n := Vector3(0, 1, 0).cross(b - a)
		if n.dot(CAM_POS - a) > 0.0:
			continue
		draw_colored_polygon(PackedVector2Array([project(a), project(b), project(b + up), project(a + up)]), C_WALL)
		draw_colored_polygon(PackedVector2Array([project(a), project(b), project(b + skirt), project(a + skirt)]), C_WALL_LOW)

func _draw_floor_planks() -> void:
	var c := Color(0.45, 0.25, 0.05, 0.18)
	var x := -GYM_HALF_W
	while x <= GYM_HALF_W:
		draw_line(project(Vector3(x, 0, -GYM_HALF_L)), project(Vector3(x, 0, GYM_HALF_L)), c, 1.0)
		x += 1.0

func _draw_court_lines() -> void:
	var hw := COURT_HALF_W
	var hl := COURT_HALF_L
	var w := LINE_W
	# サイドライン・エンドライン（ラインはコート内に含まれる）
	_floor_rect(-hw, -hl, -hw + w * 2.0, hl, C_LINE)
	_floor_rect(hw - w * 2.0, -hl, hw, hl, C_LINE)
	_floor_rect(-hw, -hl, hw, -hl + w * 2.0, C_LINE)
	_floor_rect(-hw, hl - w * 2.0, hw, hl, C_LINE)
	# センターライン
	_floor_rect(-hw, -w, hw, w, C_LINE)
	# アタックライン（＋サイドライン外の破線延長）
	for sz: float in [-ATTACK_LINE_Z, ATTACK_LINE_Z]:
		_floor_rect(-hw, sz - w, hw, sz + w, C_LINE)
		for side: float in [-1.0, 1.0]:
			for i in 5:
				var x0 := side * (hw + 0.2 + i * 0.3)
				var x1 := side * (hw + 0.2 + i * 0.3 + 0.15)
				_floor_rect(minf(x0, x1), sz - w, maxf(x0, x1), sz + w, C_LINE)

func _draw_net() -> void:
	var top := NET_TOP
	var bottom := NET_TOP - NET_HEIGHT
	var span := NET_HALF_SPAN

	# 支柱の影（床）
	for sx: float in [-span - 0.5, span + 0.5]:
		_ci.draw_line(project(Vector3(sx, 0, 0)), project(Vector3(sx + 0.6, 0, -0.6)), Color(0, 0, 0, 0.2), 4.0)

	# ネットの床への影
	_ci.draw_colored_polygon(PackedVector2Array([
		project(Vector3(-span, 0, -0.05)), project(Vector3(span, 0, -0.05)),
		project(Vector3(span, 0, -0.35)), project(Vector3(-span, 0, -0.35)),
	]), Color(0, 0, 0, 0.12))

	# 網目
	var step := 0.25
	var x := -span
	while x <= span + 0.001:
		_ci.draw_line(project(Vector3(x, bottom, 0)), project(Vector3(x, top, 0)), C_NET, 1.0)
		x += step
	var y := bottom
	while y <= top + 0.001:
		_ci.draw_line(project(Vector3(-span, y, 0)), project(Vector3(span, y, 0)), C_NET, 1.0)
		y += step

	# 上下の白帯
	_draw_band(-span, span, top - 0.07, top, C_NET_TAPE)
	_draw_band(-span, span, bottom, bottom + 0.05, C_NET_TAPE.darkened(0.1))
	# サイドマーカー（サイドライン真上の白帯）
	for sx: float in [-COURT_HALF_W, COURT_HALF_W]:
		_draw_band(sx - 0.05 if sx > 0 else sx, sx if sx > 0 else sx + 0.05, bottom, top, C_NET_TAPE)

	# アンテナ（紅白）
	for ax: float in [-ANTENNA_X, ANTENNA_X]:
		var seg := (NET_HEIGHT + ANTENNA_EXTRA) / 10.0
		for i in 10:
			var y0 := bottom + i * seg
			var col := C_ANT_RED if i % 2 == 0 else C_ANT_WHITE
			_ci.draw_line(project(Vector3(ax, y0, 0)), project(Vector3(ax, y0 + seg, 0)), col, 3.0)

	# 支柱
	for sx: float in [-span - 0.5, span + 0.5]:
		var base := project(Vector3(sx, 0, 0))
		var head := project(Vector3(sx, top + 0.15, 0))
		_ci.draw_line(base, head, C_POST_DARK, 7.0)
		_ci.draw_line(base + Vector2(-1, 0), head + Vector2(-1, 0), C_POST, 4.0)
		# ネットのワイヤー（支柱〜ネット端）
		_ci.draw_line(project(Vector3(sx, top, 0)), project(Vector3(signf(sx) * span, top, 0)), C_NET_TAPE, 1.5)
		_ci.draw_line(project(Vector3(sx, bottom, 0)), project(Vector3(signf(sx) * span, bottom, 0)), C_NET_TAPE, 1.0)

func _draw_band(x0: float, x1: float, y0: float, y1: float, col: Color) -> void:
	_ci.draw_colored_polygon(PackedVector2Array([
		project(Vector3(x0, y0, 0)), project(Vector3(x1, y0, 0)),
		project(Vector3(x1, y1, 0)), project(Vector3(x0, y1, 0)),
	]), col)
