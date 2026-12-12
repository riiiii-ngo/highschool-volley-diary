class_name GrowthSystem
extends RefCounted

const WEEKLY_STAMINA_RECOVERY := 8

func tick_week(team: TeamData) -> void:
	for player in team.roster:
		_tick_player(player)
	if team.practice_boost_weeks > 0:
		team.practice_boost_weeks -= 1
		if team.practice_boost_weeks == 0:
			team.practice_boost = 0.0
	_try_random_event(team)

func _try_random_event(team: TeamData) -> void:
	var d := GameState.get_current_date()
	if d.phase != "summer_camp":
		return
	if randf() > 0.4:
		return

	var events := DataLoader.get_camp_events()
	if events.is_empty():
		return

	var total_weight := 0
	for ev in events:
		total_weight += ev.get("weight", 10)
	var roll := randi() % total_weight
	var picked: Dictionary = {}
	var cumul := 0
	for ev in events:
		cumul += ev.get("weight", 10)
		if roll < cumul:
			picked = ev
			break
	if picked.is_empty():
		return

	var active := team.get_active_players()
	if active.is_empty():
		return
	var target_player: PlayerData = active[randi() % active.size()]

	_apply_camp_event(picked, team, target_player)

	var title: String = picked.get("title", "")
	var desc: String = picked.get("description", "").replace("{player}", target_player.nickname)
	EventBus.random_event_triggered.emit({"title": title, "description": desc}, target_player.full_name)

func _apply_camp_event(ev: Dictionary, team: TeamData, target: PlayerData) -> void:
	var effect: String = ev.get("effect", "")
	var params: Dictionary = ev.get("effect_params", {})
	match effect:
		"stat_boost":
			var stat: String = params.get("stat", "technique")
			if stat == "random" or not stat in PlayerData.PARAM_KEYS:
				stat = PlayerData.SKILL_KEYS[randi() % PlayerData.SKILL_KEYS.size()]
			var delta: int = params.get("delta", 1)
			var old_val: int = target.get(stat)
			target.set(stat, old_val + delta)
			EventBus.player_stat_changed.emit(target.player_id, stat, old_val, old_val + delta)
		"stat_boost_all":
			# 全員の能力を1つずつ（stat が random なら選手ごとにランダム）
			var delta: int = params.get("delta", 1)
			for p in team.get_active_players():
				var st: String = params.get("stat", "random")
				if st == "random" or not st in PlayerData.PARAM_KEYS:
					st = PlayerData.SKILL_KEYS[randi() % PlayerData.SKILL_KEYS.size()]
				var old_v: int = p.get(st)
				p.set(st, old_v + delta)
				EventBus.player_stat_changed.emit(p.player_id, st, old_v, old_v + delta)
		"minor_injury":
			var weeks: int = params.get("weeks", 1)
			target.is_injured = true
			target.injury_weeks_remaining = weeks
			EventBus.player_injured.emit(target.player_id, weeks)
		"stamina_down_all":
			var delta: int = params.get("delta", 10)
			for p in team.roster:
				p.consume_stamina(delta)
		"stamina_up_all":
			var delta: int = params.get("delta", 10)
			for p in team.roster:
				p.recover_stamina(delta)

func _tick_player(player: PlayerData) -> void:
	# トレーナーを雇っていると回復量が増える
	player.recover_stamina(roundi(WEEKLY_STAMINA_RECOVERY * player.weekly_recovery_mult()) + int(Facilities.staff_value("stamina_recovery")))
	if player.is_injured:
		player.injury_weeks_remaining -= 1
		if player.injury_weeks_remaining <= 0:
			player.is_injured = false
			player.injury_weeks_remaining = 0
	_record_stats(player)

func _record_stats(player: PlayerData) -> void:
	var d := GameState.get_current_date()
	if player.stat_history.size() >= 52:
		player.stat_history.pop_front()
	var week_total: int = (d.year - 1) * 48 + (d.month - 4 + 12) % 12 * 4 + d.week
	var entry := {"year": d.year, "month": d.month, "week": d.week, "week_total": week_total, "overall": player.get_overall()}
	for k in PlayerData.PARAM_KEYS:
		entry[k] = player.get(k)
	player.stat_history.append(entry)
