class_name TrainingSystem
extends RefCounted

# 練習1回分を全員（ケガ人以外）に適用する。成長式は PlayerData.apply_growth（Web版準拠）
## members を渡すとその選手だけが練習する（練習グループ）。省略時はチーム全員
func execute_practice(menu_id: String, team: TeamData, members: Array = []) -> Dictionary:
	var menu := _find_menu(menu_id)
	if menu.is_empty():
		return {"success": false, "error": "unknown_menu"}
	var players: Array = team.get_active_players() if members.is_empty() else members.filter(func(p: PlayerData): return not p.is_injured)
	if players.is_empty():
		return {"success": false, "error": "no_members"}

	var ap_cost: int = menu.get("ap_cost", 1)
	if not GameState.use_action_point(ap_cost):
		return {"success": false, "error": "not_enough_ap"}

	var params: Array = menu.get("params", [])
	var tier: int = menu.get("tier", 1)
	var growth_table: Dictionary = DataLoader.get_practice_growth()
	var base_growth: float = growth_table.get(str(tier), 2)
	if menu_id == GameState.bonus_menu_id:
		base_growth *= GameState.BONUS_MULTIPLIER
	var stamina_cost: int = menu.get("stamina_cost", 0)
	# アイテムの練習ブーストと、戦術コーチ（全練習の伸びアップ）
	var efficiency := _plan_efficiency(menu.get("category", "")) * Facilities.practice_boost_mult() * (1.0 + Facilities.staff_value("practice_all"))
	# 栄養士がいると練習で減るスタミナが少ない
	var stamina_mult := 1.0 - Facilities.staff_value("practice_stamina")

	var affected_ids: Array = []
	var results: Array = []
	for player: PlayerData in players:
		var changes := player.apply_growth(params, base_growth, efficiency)
		if stamina_cost >= 0:
			player.consume_stamina(roundi(stamina_cost * player.practice_stamina_mult() * stamina_mult))
		else:
			player.recover_stamina(-stamina_cost)
		for stat in changes:
			var c: Dictionary = changes[stat]
			EventBus.player_stat_changed.emit(player.player_id, stat, c["old"], c["new"])
		if not changes.is_empty():
			results.append({"player_id": player.player_id, "name": player.full_name, "changes": changes})
			affected_ids.append(player.player_id)

	EventBus.practice_executed.emit(menu_id, affected_ids)
	return {"success": true, "menu_id": menu_id, "results": results}

# 年間練習計画（4月のイベントで選ぶ方針）による練習効率
func _plan_efficiency(category: String) -> float:
	match GameState.training_plan:
		"offense":
			return 1.1 if category in ["spike", "serve", "toss"] else 1.0
		"defense":
			return 1.1 if category in ["receive", "block"] else 1.0
		"balanced":
			return 1.05
	return 1.0

func _find_menu(menu_id: String) -> Dictionary:
	for m in DataLoader.get_practice_menus():
		if m.get("menu_id", "") == menu_id:
			return m
	return {}
