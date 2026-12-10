class_name RallyAnimator
extends Node
## 試合のラリー演出。MatchSimulator が決めた結果（勝者・サーブ権・決まり手）を、
## サーブ → レシーブ → トス → スパイク（→ ブロック）の動きとしてコート上で再生する。
## 両チーム6人ずつをローテーションの位置に立たせ、ラリーごとに位置を回す。

signal finished

# ローテーション位置 1〜6 の [ネットを向いたときの右方向オフセット, ネットからの距離] (m)
const SPOTS := [
	Vector2(3.0, 6.5), Vector2(3.0, 2.0), Vector2(0.0, 2.0),
	Vector2(-3.0, 2.0), Vector2(-3.0, 6.5), Vector2(0.0, 6.5),
]
const FRONT := [1, 2, 3]
const BACK := [0, 4, 5]
const COURT_HALF_L := 9.0
const COURT_HALF_W := 4.5
const NET_CLEAR_Y := 2.75

var _court: Control
var _ball: CourtBall
var _tween: Tween
# "home" / "away" → { side, players: Array[CourtPlayer], data: Array[PlayerData], rot }
var _teams := {}
## 演出の再生速度（1: 普通, 2: はやい）
var speed_scale := 1.0

func setup(court: Control, home: Array[PlayerData], away: Array[PlayerData], home_col: Color, away_col: Color) -> void:
	_court = court
	var near: float = court.near_side()
	_teams["home"] = _make_team(home, near, home_col)
	_teams["away"] = _make_team(away, -near, away_col)
	_ball = court.add_ball()
	_ball.visible = false

func _make_team(lineup: Array[PlayerData], side: float, col: Color) -> Dictionary:
	var players: Array[CourtPlayer] = []
	for i in 6:
		var h := 1.75
		if i < lineup.size() and lineup[i] != null:
			h = lineup[i].height_cm / 100.0
		var pl: CourtPlayer = _court.add_player(_spot_pos(side, i), h, col)
		players.append(pl)
	return {"side": side, "players": players, "data": lineup, "rot": 0}

func _spot_pos(side: float, spot: int) -> Vector3:
	var s: Vector2 = SPOTS[spot]
	# ネットを向いたときの右手方向は x 軸の side 側
	return Vector3(s.x * side, 0, s.y * side)

## そのローテ位置に立っている選手
func _at(team: String, spot: int) -> CourtPlayer:
	var t: Dictionary = _teams[team]
	return t.players[(spot + t.rot) % 6]

func _data_at(team: String, spot: int) -> PlayerData:
	var t: Dictionary = _teams[team]
	var i: int = (spot + t.rot) % 6
	return t.data[i] if i < t.data.size() else null

func _side(team: String) -> float:
	return _teams[team].side

static func _other(team: String) -> String:
	return "away" if team == "home" else "home"

## ローテを反映して全員を定位置へ戻す。サーブ権のあるチームのサーバー（ローテ位置1）は
## エンドライン後ろのサーブ位置へ。ブレイク（サーブ側の得点）ならローテが変わらないので同じ選手が続けて打つ
func set_rotation(home_rot: int, away_rot: int, server_is_home: bool, instant: bool = false) -> void:
	_teams["home"].rot = posmod(home_rot, 6)
	_teams["away"].rot = posmod(away_rot, 6)
	var server_team := "home" if server_is_home else "away"
	var t: Tween = null
	if not instant:
		t = create_tween().set_parallel()
		t.set_speed_scale(speed_scale)
	for team in ["home", "away"]:
		for spot in 6:
			var pl := _at(team, spot)
			pl.lift_m = 0.0
			var to := _spot_pos(_side(team), spot)
			if team == server_team and spot == 0:
				to = _serve_pos(team)
				pl.pose = "ready"
			else:
				pl.pose = "receive"
			if instant:
				pl.world_pos = to
			else:
				t.tween_property(pl, "world_pos", to, 0.45)

func _serve_pos(team: String) -> Vector3:
	var s := _side(team)
	return Vector3(SPOTS[0].x * s, 0, s * (COURT_HALF_L + 1.3))

func is_playing() -> bool:
	return _tween != null and _tween.is_running()

## 演出の早送り（ボタン連打用）
func hurry() -> void:
	if is_playing():
		_tween.set_speed_scale(6.0)

# ── ラリー再生 ────────────────────────────────────────────────────

func play(rally: Dictionary) -> void:
	var server: String = rally.get("server", "home")
	var winner: String = rally.get("winner", "home")
	var loser := _other(winner)
	var receiver := _other(server)
	var kind: String = rally.get("kind", "spike")
	if kind == "serve" and winner != server:
		kind = "spike"

	_tween = create_tween()
	_tween.set_speed_scale(speed_scale)
	var t := _tween

	# --- サーブ ---
	var sv := _at(server, 0)
	var s_side := _side(server)
	var to_net := Vector3(0, 0, -s_side)
	var serve_spot := _serve_pos(server)
	var hand := serve_spot + to_net * 0.35 + Vector3(0, sv.height_m * 0.6, 0)
	var jump := randf() < 0.4
	var toss_top := serve_spot + to_net * (0.9 if jump else 0.4) + Vector3(0, sv.height_m + (2.0 if jump else 0.9), 0)
	var hit_pt := toss_top - Vector3(0, 0.5, 0) + to_net * (0.3 if jump else 0.0)

	t.tween_callback(func(): sv.pose = "ready")
	t.tween_property(sv, "world_pos", serve_spot, 0.1)  # 通常はすでにサーブ位置にいる
	t.tween_callback(func():
		_ball.modulate.a = 1.0
		_ball.world_pos = hand
		_ball.visible = true)
	t.tween_interval(0.35)
	t.tween_callback(func(): sv.pose = "toss")
	_move_ball(t, hand, toss_top, 0.0, 0.45, Tween.EASE_OUT)
	_move_ball(t, toss_top, hit_pt, 0.0, 0.22, Tween.EASE_IN)
	if jump:
		t.parallel().tween_property(sv, "lift_m", 0.6, 0.22)
	t.tween_callback(func(): sv.pose = "hit")

	var serve_dur := 0.8 if jump else 1.05
	var from := hit_pt

	if kind == "serve" and winner == server:
		# サービスエース：レシーバーが飛びつくが届かない
		var land := _random_floor(receiver, 3.0, 8.0)
		var digger := _nearest(receiver, BACK, land)
		_fly(t, from, land, serve_dur, digger, _stand_near(receiver, land, 0.9))
		_after_serve(t, sv, jump)
		_land(t, land, from)
		_finish(t)
		return

	# 時短のため、ラリーは最長でも
	# サーブ → レシーブ → スパイク → レシーブ → スパイク で終わる（スパイクは2本まで）。
	# 最後に打つチーム：ブロックで決まる場合は負けた側のスパイクがはじかれる
	var final_attacker := loser if kind == "block" else winner
	var possessions := 1 if receiver == final_attacker else 2

	var team := receiver
	var dig_pt := _dig_point(team)
	var digger := _nearest(team, BACK, dig_pt)
	_fly(t, from, dig_pt, serve_dur, digger, _stand_near(team, dig_pt, 0.3))
	_after_serve(t, sv, jump)

	for i in possessions:
		var last := i == possessions - 1
		# レシーブ
		t.tween_callback(func(): digger.pose = "receive")
		# セッターへ
		var setter_spot := _setter_spot(team)
		var setter := _at(team, setter_spot)
		if setter == digger:
			setter = _at(team, 2)
		var set_pt := Vector3(1.0 * _side(team), 2.3, 0.8 * _side(team))
		_fly(t, dig_pt, set_pt, 0.6, setter, _stand_near(team, set_pt, 0.25), 2.2)
		t.tween_callback(func(): setter.pose = "set")
		# アタッカーへトス
		var attacker := _pick_attacker(team, setter, digger)
		var atk_x := clampf(attacker.world_pos.x, -3.5, 3.5)
		var atk_pt := Vector3(atk_x, attacker.height_m + 1.25, 1.2 * _side(team))
		var approach_from := Vector3(atk_x, 0, 3.6 * _side(team))
		var approach_to := _stand_near(team, atk_pt, 0.35)
		t.tween_callback(func(): attacker.pose = "ready")
		_move_ball(t, set_pt, atk_pt, 2.0, 0.6, Tween.EASE_IN_OUT)
		t.parallel().tween_method(func(k: float): attacker.world_pos = approach_from.lerp(approach_to, k), 0.0, 1.0, 0.45)
		t.parallel().tween_property(attacker, "lift_m", 0.75, 0.25).set_delay(0.35) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_callback(func(): attacker.pose = "toss").set_delay(0.35)
		var opp := _other(team)
		# ブロックで決まる場合は、トスが上がっている間にブロッカーが寄って跳ぶ
		# （スパイクと同時にブロックが完成しているので、打った瞬間にはじかれる）
		var blockers: Array[CourtPlayer] = []
		if last and kind == "block":
			blockers = _blockers(opp, atk_x)
			for b in blockers:
				var bp := Vector3(clampf(b.world_pos.x * 0.3 + atk_x * 0.7, -4.0, 4.0), 0, 0.5 * _side(opp))
				t.parallel().tween_property(b, "world_pos", bp, 0.35)
				t.parallel().tween_callback(func(): b.pose = "block").set_delay(0.38)
				t.parallel().tween_property(b, "lift_m", 0.55, 0.22).set_delay(0.38) \
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_callback(func():
			attacker.pose = "hit"
			setter.pose = "receive")

		if not last:
			# 相手が拾ってつなぐ
			var next_dig := _dig_point(opp)
			var next_digger := _nearest(opp, BACK, next_dig)
			_fly(t, atk_pt, next_dig, 0.4, next_digger, _stand_near(opp, next_dig, 0.3))
			_land_attacker(t, attacker)
			team = opp
			dig_pt = next_dig
			digger = next_digger
			continue

		if kind == "block":
			# 相手の前衛2人のブロックにはじかれ、ボールは打った側のコートへ落ちる
			var block_pt := Vector3(atk_x, 2.9, 0.25 * _side(opp))
			_move_ball(t, atk_pt, block_pt, 0.0, 0.12, Tween.EASE_IN)
			var drop := Vector3(atk_x + randf_range(-1.0, 1.0), CourtBall.RADIUS_M, randf_range(1.0, 2.5) * _side(team))
			_land_attacker(t, attacker)
			for b in blockers:
				t.parallel().tween_property(b, "lift_m", 0.0, 0.3).set_delay(0.1)
			_move_ball(t, block_pt, drop, 0.6, 0.5, Tween.EASE_IN)
			_land(t, drop, block_pt)
		elif kind == "feint":
			var land := Vector3(randf_range(-3.0, 3.0), CourtBall.RADIUS_M, randf_range(1.0, 2.2) * _side(opp))
			_fly(t, atk_pt, land, 0.7, _nearest(opp, FRONT, land), _stand_near(opp, land, 1.2), 0.9)
			_land_attacker(t, attacker)
			_land(t, land, atk_pt)
		else:
			var land := _random_floor(opp, 3.0, 8.3)
			var dig_try := _nearest(opp, BACK, land)
			_fly(t, atk_pt, land, 0.38, dig_try, _stand_near(opp, land, 0.9), 0.2)
			t.tween_callback(func(): dig_try.pose = "receive")
			_land_attacker(t, attacker)
			_land(t, land, atk_pt)
	_finish(t)

# ── 部品 ──────────────────────────────────────────────────────────

## ボールを from→to へ（arc: 放物線の持ち上げ量 m）。ネットをまたぐときは越えるまで持ち上げる
func _move_ball(t: Tween, from: Vector3, to: Vector3, arc: float, dur: float, ease := -1) -> void:
	if signf(from.z) != signf(to.z) and from.z != 0.0 and to.z != 0.0:
		var k_net := absf(from.z) / (absf(from.z) + absf(to.z))
		var y_lin := lerpf(from.y, to.y, k_net)
		arc = maxf(arc, (NET_CLEAR_Y - y_lin) / (4.0 * k_net * (1.0 - k_net)))
	var tw := t.tween_method(func(k: float): _ball.world_pos = _arc(from, to, arc, k), 0.0, 1.0, dur)
	if ease >= 0:
		tw.set_trans(Tween.TRANS_QUAD).set_ease(ease)

## ボールを飛ばしつつ、受ける選手をその地点へ走らせる
func _fly(t: Tween, from: Vector3, to: Vector3, dur: float, mover: CourtPlayer, move_to: Vector3, arc := 1.0) -> void:
	_move_ball(t, from, to, arc, dur)
	if mover:
		t.parallel().tween_property(mover, "world_pos", move_to, dur * 0.85) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _after_serve(t: Tween, sv: CourtPlayer, jump: bool) -> void:
	t.parallel().tween_callback(func(): sv.pose = "follow").set_delay(0.1)
	if jump:
		t.parallel().tween_property(sv, "lift_m", 0.0, 0.3).set_delay(0.05)
	t.parallel().tween_callback(func(): sv.pose = "receive").set_delay(0.5)

func _land_attacker(t: Tween, attacker: CourtPlayer) -> void:
	t.parallel().tween_callback(func(): attacker.pose = "follow").set_delay(0.05)
	t.parallel().tween_property(attacker, "lift_m", 0.0, 0.3).set_delay(0.05) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

## 床に落ちて弾み、消える
func _land(t: Tween, land: Vector3, came_from: Vector3) -> void:
	var dir := Vector3(land.x - came_from.x, 0, land.z - came_from.z).normalized()
	var bounce := land + dir * 1.8
	_move_ball(t, land, bounce, 0.5, 0.4)
	t.tween_property(_ball, "modulate:a", 0.0, 0.25)
	t.tween_callback(func(): _ball.visible = false)

func _finish(t: Tween) -> void:
	t.tween_interval(0.15)
	t.tween_callback(func(): finished.emit())

static func _arc(from: Vector3, to: Vector3, arc: float, k: float) -> Vector3:
	return from.lerp(to, k) + Vector3(0, 4.0 * arc * k * (1.0 - k), 0)

func _dig_point(team: String) -> Vector3:
	var s := _side(team)
	return Vector3(randf_range(-3.0, 3.0), 0.75, randf_range(4.5, 7.0) * s)

func _random_floor(team: String, d0: float, d1: float) -> Vector3:
	return Vector3(randf_range(-COURT_HALF_W + 0.4, COURT_HALF_W - 0.4), CourtBall.RADIUS_M, randf_range(d0, d1) * _side(team))

## ボールの地点 p で受けるための立ち位置（自陣のエンド側へ少し下がる）
func _stand_near(team: String, p: Vector3, back: float) -> Vector3:
	return Vector3(p.x, 0, p.z + _side(team) * back)

func _nearest(team: String, spots: Array, p: Vector3) -> CourtPlayer:
	var best: CourtPlayer = null
	var best_d := INF
	for spot: int in spots:
		var pos := _spot_pos(_side(team), spot)
		var d := Vector2(pos.x - p.x, pos.z - p.z).length()
		if d < best_d:
			best_d = d
			best = _at(team, spot)
	return best

## セッターのいるローテ位置（いなければ前衛ライト）
func _setter_spot(team: String) -> int:
	for spot in 6:
		var d := _data_at(team, spot)
		if d != null and d.position == "Se":
			return spot
	return 1

func _pick_attacker(team: String, setter: CourtPlayer, digger: CourtPlayer) -> CourtPlayer:
	var cands: Array[CourtPlayer] = []
	for spot: int in FRONT:
		var pl := _at(team, spot)
		if pl != setter and pl != digger:
			cands.append(pl)
	if cands.is_empty():
		return _at(team, 3)
	return cands[randi() % cands.size()]

func _blockers(team: String, x: float) -> Array[CourtPlayer]:
	var list: Array[CourtPlayer] = []
	for spot: int in FRONT:
		list.append(_at(team, spot))
	list.sort_custom(func(a: CourtPlayer, b: CourtPlayer): return absf(a.world_pos.x - x) < absf(b.world_pos.x - x))
	return list.slice(0, 2)
