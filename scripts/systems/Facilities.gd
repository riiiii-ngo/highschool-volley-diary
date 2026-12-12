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
