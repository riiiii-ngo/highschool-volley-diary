class_name Facilities
extends RefCounted
## ショップで強化する施設（レベル制・恒久効果）。定義は data/shop/facilities.json
## 施設ごとに担当する能力があり、レベル1つにつき担当能力の練習効率が上がる。
## 各能力はちょうど2つの施設が担当するので、全施設を最大にすると全能力の効率が2倍になる

static func data() -> Dictionary:
	return DataLoader.get_facility_data()

static func all() -> Array:
	return data().get("facilities", [])

static func max_level() -> int:
	return int(data().get("max_level", 5))

static func level(id: String) -> int:
	var team := GameState.player_team
	return int(team.facility_levels.get(id, 0)) if team else 0

## 次のレベルへの強化費用（最大なら -1）
static func next_cost(id: String) -> int:
	var lv := level(id)
	var costs: Array = data().get("level_costs", [])
	return int(costs[lv]) if lv < costs.size() and lv < max_level() else -1

## 次のレベルに必要な評判
static func next_min_rep(id: String) -> int:
	var lv := level(id)
	var reps: Array = data().get("level_min_rep", [])
	return int(reps[lv]) if lv < reps.size() else 0

## 能力ごとの練習効率の倍率（1.0 = 効果なし、全施設最大で 2.0）
static func param_mult(param: String) -> float:
	var per: float = float(data().get("bonus_per_level", 0.1))
	var bonus := 0.0
	for f in all():
		if param in f.get("params", []):
			bonus += per * level(f.get("id", ""))
	return 1.0 + bonus

# ── アイテム（消耗品） ─────────────────────────────────────────────

static func items() -> Array:
	return DataLoader.get_shop_items()

static func find_item(id: String) -> Dictionary:
	for it in items():
		if it.get("id", "") == id:
			return it
	return {}

## 練習ブースト（アイテム）の倍率。効果中でなければ 1.0
static func practice_boost_mult() -> float:
	var team := GameState.player_team
	if team == null or team.practice_boost_weeks <= 0:
		return 1.0
	return 1.0 + team.practice_boost

# ── スタッフ（雇うとずっと効果が続く） ─────────────────────────────

static func staff() -> Array:
	return DataLoader.get_shop_staff()

static func find_staff(id: String) -> Dictionary:
	for s in staff():
		if s.get("id", "") == id:
			return s
	return {}

## スタッフの人数（レベル）。旧セーブで雇っていたスタッフは1人として数える
static func staff_level(id: String) -> int:
	var team := GameState.player_team
	if team == null:
		return 0
	if team.staff_levels.has(id):
		return int(team.staff_levels[id])
	return 1 if id in team.staff else 0

static func staff_max_level(s: Dictionary) -> int:
	return (s.get("levels", []) as Array).size()

## 次の1人を雇う費用（最大人数なら -1）
static func staff_next_cost(s: Dictionary) -> int:
	var lv := staff_level(s.get("id", ""))
	var levels: Array = s.get("levels", [])
	return int((levels[lv] as Dictionary).get("cost", 0)) if lv < levels.size() else -1

static func staff_next_min_rep(s: Dictionary) -> int:
	var lv := staff_level(s.get("id", ""))
	var levels: Array = s.get("levels", [])
	return int((levels[lv] as Dictionary).get("min_rep", 0)) if lv < levels.size() else 0

## 人数 lv のときの効果の値
static func staff_effect_value(s: Dictionary, lv: int) -> float:
	return float(s.get("value_per_level", 0.0)) * lv

## 雇っているスタッフの、ある効果の値の合計
static func staff_value(effect: String) -> float:
	var total := 0.0
	for s in staff():
		if s.get("effect", "") == effect:
			total += staff_effect_value(s, staff_level(s.get("id", "")))
	return total
