class_name CourtPlayer
extends Node2D
## コート上の選手1人。CourtView3D の透視投影に合わせて足元位置と身長(px)を決める。
## いまは図形で描いた仮の人型。スプライト素材ができたら AnimatedSprite2D に差し替える前提で、
## 外から触るのは world_pos / height_m / lift_m / pose / 色 / set_projection() だけにしている。

## ポーズ
## "receive": レシーブの構え / "ready": ボールを胸の前で持つ / "toss": トスを上げた直後
## "hit": 腕を振り上げてヒット / "follow": 振り抜き / "set": オーバーハンドでトス / "block": ブロック
var pose := "receive"

var world_pos := Vector3.ZERO      # 足元のワールド座標（m）
var height_m := 1.75
var lift_m := 0.0                  # ジャンプの高さ（m）
var jersey := Color("#d02020")
var shorts := Color("#1d2a44")
var hair := Color("#2a1d14")
var skin := Color("#e8c39e")
var facing := 1.0                  # 1: 画面右向き, -1: 左向き

var _court: Control
var _h_px := 30.0                  # 画面上の身長（px）
var _shadow_off := Vector2.ZERO    # 足元から影（床）までのずれ（ジャンプ中）
var _t := 0.0
var _phase := 0.0

func _ready() -> void:
	_phase = randf() * TAU

## court.project() を使って画面上の位置と大きさを更新する
func set_projection(court: Control) -> void:
	_court = court
	var base := world_pos + Vector3(0, lift_m, 0)
	var foot: Vector2 = court.project(base)
	var head: Vector2 = court.project(base + Vector3(0, height_m, 0))
	position = foot
	_h_px = maxf(foot.y - head.y, 4.0)
	_shadow_off = court.project(world_pos) - foot
	queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	if _court:
		set_projection(_court)
	else:
		queue_redraw()

func _draw() -> void:
	var h := _h_px
	var u := h / 8.0  # 頭身ベースの単位
	var crouch := pose == "receive"
	# 待機中の軽い上下動（膝の屈伸）
	var bob := sin(_t * 3.0 + _phase) * h * (0.015 if crouch else 0.006)
	var airborne := lift_m > 0.02

	# 影（ジャンプ中は床に残して小さく）
	var sh_scale := clampf(1.0 - lift_m * 0.8, 0.5, 1.0)
	_ellipse(_shadow_off, Vector2(u * 1.6, u * 0.5) * sh_scale, Color(0, 0, 0, 0.25 * sh_scale))

	var hip_y := -h * (0.47 if crouch else 0.5) + bob
	var shoulder_y := -h * (0.80 if crouch else 0.83) + bob
	var head_r := u * 0.62
	var head_c := Vector2(facing * u * 0.08, shoulder_y - head_r * 1.15)

	# 脚
	var leg_w := maxf(u * 0.42, 1.0)
	for side: float in [-1.0, 1.0]:
		var hip := Vector2(side * u * 0.35, hip_y)
		var knee_fwd := u * (0.15 if crouch else 0.05)
		var knee := Vector2(side * u * 0.42 + facing * knee_fwd, -h * 0.25 + bob * 0.5)
		var foot := Vector2(side * u * 0.4, -u * 0.12)
		if airborne:
			# 空中では足先を後ろへ流す
			foot += Vector2(-facing * u * 0.5, -u * 0.3)
		draw_line(hip, knee, skin, leg_w)
		draw_line(knee, foot, skin, leg_w)
		draw_line(foot, foot + Vector2(facing * u * 0.35, 0), Color.WHITE, leg_w * 1.1)
		draw_circle(knee, leg_w * 0.6, Color(0.15, 0.15, 0.15))

	# ショーツ
	draw_colored_polygon(PackedVector2Array([
		Vector2(-u * 0.8, hip_y - u * 0.45), Vector2(u * 0.8, hip_y - u * 0.45),
		Vector2(u * 0.85, hip_y + u * 0.55), Vector2(-u * 0.85, hip_y + u * 0.55)]), shorts)

	# 胴（ユニフォーム）
	draw_colored_polygon(PackedVector2Array([
		Vector2(-u * 0.95, shoulder_y), Vector2(u * 0.95, shoulder_y),
		Vector2(u * 0.75, hip_y - u * 0.3), Vector2(-u * 0.75, hip_y - u * 0.3)]), jersey)

	# 腕
	var arm_w := maxf(u * 0.32, 1.0)
	var arms := _arm_targets(u)
	var sides := [-facing, facing]  # [奥側の肩, 手前側の肩]（手前側をヒッティングアームとする）
	for i in 2:
		var sh := Vector2(sides[i] * u * 0.9, shoulder_y + u * 0.2)
		var hand: Vector2 = sh + arms[i]
		# 肘は肩と手の中間から少し外へ
		var mid := (sh + hand) * 0.5
		var perp := (hand - sh).orthogonal().normalized() * u * 0.25 * -facing
		var el := mid + perp
		draw_line(sh, el, jersey.darkened(0.1), arm_w * 1.2)
		draw_line(el, hand, skin, arm_w)

	# 頭・髪
	draw_circle(head_c, head_r, skin)
	draw_arc(head_c + Vector2(0, -head_r * 0.15), head_r, PI * 1.05, PI * 1.95, 10, hair, head_r * 0.7)

## 肩から手までのベクトル [トス側の腕, ヒッティングアーム]
func _arm_targets(u: float) -> Array:
	var f := facing
	match pose:
		"ready":
			return [Vector2(f * u * 0.9, u * 1.4), Vector2(f * u * 0.5, u * 1.5)]
		"toss":
			return [Vector2(f * u * 0.4, -u * 2.2), Vector2(-f * u * 0.6, -u * 1.5)]
		"hit":
			return [Vector2(f * u * 0.6, u * 1.6), Vector2(f * u * 0.7, -u * 2.2)]
		"set":
			return [Vector2(f * u * 0.6, -u * 2.0), Vector2(f * u * 0.3, -u * 2.1)]
		"block":
			return [Vector2(f * u * 0.35, -u * 2.5), Vector2(f * u * 0.15, -u * 2.5)]
		"follow":
			return [Vector2(-f * u * 0.3, u * 1.8), Vector2(f * u * 1.4, u * 1.2)]
		_:  # receive
			return [Vector2(f * u * 0.9, u * 2.1), Vector2(f * u * 0.6, u * 2.1)]

func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, col)
