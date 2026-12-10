class_name ServeDrill
extends Node
## サーブ練習の風景。両エンドの後ろに並んだ選手が、それぞれ間隔をあけてサーブを打ち続ける。
## 流れ: 構え → トス → (ジャンプして) ヒット → ボールが相手コートに落ちて弾む → 待機

const COURT_HALF_L := 9.0
const COURT_HALF_W := 4.5
const NET_CLEAR_Y := 2.9

var _court: Control

func setup(court: Control) -> void:
	_court = court

## 1人をエンドライン後ろに立たせてサーブを打たせ続ける
## end_side: どちらのエンドか（+1 / -1）, x: 横位置(m)
func add_server(height_m: float, jersey: Color, end_side: float, x: float) -> void:
	var pos := Vector3(x, 0, end_side * (COURT_HALF_L + randf_range(1.2, 2.6)))
	var pl: CourtPlayer = _court.add_player(pos, height_m, jersey)
	pl.pose = "ready"
	var ball: CourtBall = _court.add_ball()
	ball.visible = false
	var jump := randf() < 0.5  # 半分はジャンプサーブ、残りはフローター
	_schedule(pl, ball, end_side, jump, randf_range(0.2, 3.5))

func _schedule(pl: CourtPlayer, ball: CourtBall, side: float, jump: bool, wait: float) -> void:
	var toward_net := Vector3(0, 0, -side)
	var hand := pl.world_pos + toward_net * 0.35 + Vector3(0, pl.height_m * 0.6, 0)
	var toss_top := pl.world_pos + toward_net * (0.9 if jump else 0.4) + Vector3(0, pl.height_m + (2.0 if jump else 0.9), 0)
	var hit_pt := toss_top - Vector3(0, 0.5, 0) + toward_net * (0.3 if jump else 0.0)
	var target := Vector3(randf_range(-COURT_HALF_W + 0.5, COURT_HALF_W - 0.5), CourtBall.RADIUS_M, -side * randf_range(1.5, COURT_HALF_L - 0.5))
	var flight := randf_range(0.75, 0.95) if jump else randf_range(1.1, 1.35)
	var arc := 1.2 if jump else 2.2
	# ネット上端（2.43m）を確実に越える高さまで弧を持ち上げる
	var k_net := absf(hit_pt.z) / (absf(hit_pt.z) + absf(target.z))
	var y_lin := lerpf(hit_pt.y, target.y, k_net)
	arc = maxf(arc, (NET_CLEAR_Y - y_lin) / (4.0 * k_net * (1.0 - k_net)))

	var t := create_tween()
	t.tween_interval(wait)
	# 構え
	t.tween_callback(func():
		pl.pose = "ready"
		ball.modulate.a = 1.0
		ball.world_pos = hand
		ball.visible = true)
	t.tween_interval(randf_range(0.6, 1.2))
	# トス
	t.tween_callback(func(): pl.pose = "toss")
	t.tween_method(func(k: float): ball.world_pos = hand.lerp(toss_top, k), 0.0, 1.0, 0.55) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# 落ちてくるボールに合わせて踏み込み・ジャンプ
	if jump:
		t.tween_method(func(k: float): ball.world_pos = toss_top.lerp(hit_pt, k), 0.0, 1.0, 0.3) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(pl, "lift_m", 0.6, 0.3) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		t.tween_method(func(k: float): ball.world_pos = toss_top.lerp(hit_pt, k), 0.0, 1.0, 0.25) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# ヒット
	t.tween_callback(func(): pl.pose = "hit")
	t.tween_method(func(k: float): ball.world_pos = _arc_point(hit_pt, target, arc, k), 0.0, 1.0, flight)
	t.parallel().tween_callback(func(): pl.pose = "follow").set_delay(0.12)
	if jump:
		t.parallel().tween_property(pl, "lift_m", 0.0, 0.35) \
			.set_delay(0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_callback(func(): pl.pose = "ready").set_delay(0.7)
	# 着地して小さく弾み、消える
	var bounce_to := target + Vector3(target.x - hit_pt.x, 0, target.z - hit_pt.z).normalized() * 1.6
	t.tween_method(func(k: float): ball.world_pos = _arc_point(target, bounce_to, 0.6, k), 0.0, 1.0, 0.45)
	t.tween_property(ball, "modulate:a", 0.0, 0.3)
	t.tween_callback(func(): ball.visible = false)
	# 次のサーブ
	t.tween_callback(func(): _schedule(pl, ball, side, jump, randf_range(1.2, 3.0)))

## from→to を結ぶ放物線（arc は直線より上に持ち上げる最大量 m）
static func _arc_point(from: Vector3, to: Vector3, arc: float, k: float) -> Vector3:
	return from.lerp(to, k) + Vector3(0, 4.0 * arc * k * (1.0 - k), 0)
