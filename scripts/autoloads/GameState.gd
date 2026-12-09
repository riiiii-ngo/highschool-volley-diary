extends Node

const SAVE_DIR := "user://saves/"
const SAVE_EXT := ".tres"
const SAVE_FILE := "save.tres"

var player_team: TeamData = null
var _growth_system: GrowthSystem = GrowthSystem.new()
var current_year: int = 1
var current_month: int = 4
var current_week: int = 1
var current_phase: String = "recruitment"
var weekly_action_points: int = 5
var pending_events: Array[CalendarEvent] = []
var active_match: MatchState = null
var active_match_opponent: TeamData = null
var active_tournament_id: String = ""
var qualified_tournament_id: String = ""
var active_event: CalendarEvent = null
var training_plan: String = "balanced"
var selected_player_id: String = ""
var active_bracket: Dictionary = {}
var last_match_recorded: bool = true
var practice_slots: Array[String] = ["spike1", "receive1"]
var editing_practice_slot: int = 0
# 今週選べる練習メニュー（解放済みから抽選）と、伸びが1.5倍になるおすすめ
var weekly_menu_ids: Array[String] = []
var bonus_menu_id: String = ""
const WEEKLY_MENU_COUNT := 4
const BONUS_MULTIPLIER := 1.5

# 能力が9種になったため、これより古いセーブは読み込まない
const SAVE_VERSION := 2

# 初期部員（各学年6人）。能力は弱小校ベース22＋学年ボーナス
const INITIAL_LINEUP := {
	3: ["OH", "OH", "MB", "OP", "Se", "Li"],
	2: ["OH", "MB", "MB", "OP", "Se", "Li"],
	1: ["OH", "OH", "MB", "MB", "OP", "Se"],
}
const BASE_STAT := 22

# 大会で1勝したときの評判ポイント（準決勝は×2、決勝は×4）
const REP_PER_WIN := {
	"interhi_prefectural": 5, "qualifier_block": 5, "qualifier_prefectural": 10,
	"interhi_nationals": 15, "nationals": 20,
}
const REP_LOSS := 5

# スカウトで出るランク★1〜5の重み（評判ごと、合計100）とランク別の能力ベース
const SCOUT_RANK_WEIGHTS := [
	[60, 30, 10, 0, 0],   # 弱小
	[40, 35, 20, 5, 0],   # 普通
	[20, 30, 35, 15, 0],  # 強豪
	[5, 20, 35, 30, 10],  # 名門
	[0, 5, 25, 40, 30],   # プロ養成校
]
const SCOUT_RANK_BASE := [25, 35, 45, 55, 65]

func _ready() -> void:
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	_init_new_game()

func _init_new_game() -> void:
	player_team = TeamData.new()
	player_team.team_name = "向陽高校"
	player_team.school_id = _generate_id()
	current_year = 1
	current_month = 4
	current_week = 1
	current_phase = "recruitment"
	weekly_action_points = 5
	pending_events.clear()
	active_match = null
	active_match_opponent = null
	active_tournament_id = ""
	qualified_tournament_id = ""
	active_event = null
	training_plan = "balanced"
	selected_player_id = ""
	active_bracket = {}
	last_match_recorded = true
	practice_slots = ["spike1", "receive1"]
	for grade: int in [3, 2, 1]:
		for pos: String in INITIAL_LINEUP[grade]:
			player_team.roster.append(PlayerData.generate(grade, pos, BASE_STAT + (grade - 1) * 5))
	player_team.auto_set_starters()
	generate_weekly_menus()

func advance_week() -> void:
	current_week += 1
	if current_week > 4:
		current_week = 1
		current_month += 1
		if current_month > 12:
			current_month = 1
			current_year += 1
			_advance_year()
	_update_phase()
	weekly_action_points = player_team.training_budget
	_growth_system.tick_week(player_team)
	generate_weekly_menus()
	_check_weekly_events()
	EventBus.week_advanced.emit(get_current_date())

func _check_weekly_events() -> void:
	var events := DataLoader.get_fixed_events()
	for ev_data in events:
		if ev_data.get("month") == current_month and ev_data.get("week") == current_week:
			var is_tournament: bool = ev_data.get("is_tournament", false)
			if is_tournament:
				active_tournament_id = ev_data.get("tournament_id", "")
			else:
				var ev := CalendarEvent.new()
				ev.event_id = ev_data.get("event_id", "")
				ev.title = ev_data.get("title", "")
				ev.description = ev_data.get("description", "")
				ev.month = ev_data.get("month", 1)
				ev.phase_tag = ev_data.get("phase_tag", "")
				ev.choices = ev_data.get("choices", [])
				pending_events.append(ev)
				EventBus.event_triggered.emit(ev)

func _advance_year() -> void:
	var graduated: Array[String] = []
	var remaining: Array[PlayerData] = []
	for p in player_team.roster:
		if p.year >= 3:
			graduated.append(p.full_name)
		else:
			p.year += 1
			p.current_stamina = p.stamina
			remaining.append(p)

	# スカウトした選手が入部し、4人に満たない分は一般入部で補う
	var freshmen: Array[String] = []
	for p in player_team.pending_scouts:
		p.year = 1
		remaining.append(p)
		freshmen.append(p.full_name)
	var walk_ins := maxi(0, 4 - player_team.pending_scouts.size())
	var positions: Array = ["OH", "MB", "OP", "Se", "Li"]
	for i in walk_ins:
		var p := PlayerData.generate(1, positions[randi() % positions.size()], BASE_STAT)
		remaining.append(p)
		freshmen.append(p.full_name)
	player_team.pending_scouts.clear()
	player_team.roster = remaining
	player_team.auto_set_starters()

	player_team.scout_tickets += 2
	player_team.season_wins = 0
	player_team.season_losses = 0
	qualified_tournament_id = ""

	if not graduated.is_empty():
		var ev := CalendarEvent.new()
		ev.event_id = "graduation_%d" % current_year
		ev.title = "卒業と入部"
		ev.description = "%s が卒業しました。\n\n新入部員: %s\n\nスカウトチケットを2枚受け取りました。" % ["、".join(graduated), "、".join(freshmen)]
		ev.month = current_month
		ev.phase_tag = "offseason"
		ev.choices = [{"label": "はい", "action_id": "acknowledge", "consequence_preview": ""}]
		pending_events.append(ev)

	# 春高に出場権がある場合はseason_endを出さない（nationals後にEndingViewへ遷移）
	if current_year > 3 and active_tournament_id.is_empty():
		var ev2 := CalendarEvent.new()
		ev2.event_id = "season_end_%d" % current_year
		ev2.title = "監督生活3年間終了"
		ev2.description = "3年間の監督生活が終わりました。結果を振り返りましょう。"
		ev2.month = current_month
		ev2.phase_tag = "offseason"
		ev2.choices = [{"label": "振り返る", "action_id": "go_ending", "consequence_preview": ""}]
		pending_events.append(ev2)

func _update_phase() -> void:
	if current_month == 4:
		current_phase = "recruitment"
	elif current_month in [5, 6]:
		current_phase = "interhi"
	elif current_month in [7, 8]:
		current_phase = "summer_camp"
	elif current_month in [9, 10, 11]:
		current_phase = "qualifier"
	elif current_month == 1:
		current_phase = "nationals"
	else:
		current_phase = "offseason"

func get_current_date() -> Dictionary:
	return {
		"year": current_year,
		"month": current_month,
		"week": current_week,
		"phase": current_phase
	}

func use_action_point(cost: int = 1) -> bool:
	if weekly_action_points < cost:
		return false
	weekly_action_points -= cost
	return true

func delete_save() -> void:
	var paths: Array[String] = [SAVE_DIR + SAVE_FILE]
	for i in 4:
		paths.append(SAVE_DIR + "slot_%d%s" % [i, SAVE_EXT])
	for path in paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

func has_save() -> bool:
	return _read_save() != null

func _read_save() -> SaveData:
	var path := _existing_save_path()
	if path.is_empty():
		return null
	var loaded = ResourceLoader.load(path)
	if loaded is SaveData and loaded.save_version >= SAVE_VERSION and loaded.player_team != null:
		return loaded
	return null

func save_info() -> String:
	var d := _read_save()
	if d == null:
		return ""
	return "%s  %d年目 %d月 第%d週" % [d.player_team.team_name, d.current_year, d.current_month, d.current_week]

# save.tres が無ければ、旧形式の複数スロット（slot_0〜3）のうち最も新しいものを使う
func _existing_save_path() -> String:
	var path := SAVE_DIR + SAVE_FILE
	if FileAccess.file_exists(path):
		return path
	var newest := ""
	var newest_time := 0
	for i in 4:
		var legacy := SAVE_DIR + "slot_%d%s" % [i, SAVE_EXT]
		if FileAccess.file_exists(legacy):
			var t := FileAccess.get_modified_time(legacy)
			if t >= newest_time:
				newest_time = t
				newest = legacy
	return newest

func save_game() -> void:
	var path := SAVE_DIR + SAVE_FILE
	var data := SaveData.new()
	data.save_version = SAVE_VERSION
	data.player_team = player_team
	data.practice_slots = practice_slots.duplicate()
	data.weekly_menu_ids = weekly_menu_ids.duplicate()
	data.bonus_menu_id = bonus_menu_id
	data.current_year = current_year
	data.current_month = current_month
	data.current_week = current_week
	data.current_phase = current_phase
	data.weekly_action_points = weekly_action_points
	data.active_tournament_id = active_tournament_id
	data.qualified_tournament_id = qualified_tournament_id
	data.training_plan = training_plan
	data.active_bracket = active_bracket.duplicate(true)
	data.last_match_recorded = last_match_recorded
	data.save_timestamp = Time.get_unix_time_from_system()
	ResourceSaver.save(data, path)
	print("[GameState] Saved to %s" % path)

func load_game() -> bool:
	var loaded := _read_save()
	if loaded == null:
		return false
	player_team = loaded.player_team
	current_year = loaded.current_year
	current_month = loaded.current_month
	current_week = loaded.current_week
	current_phase = loaded.current_phase
	weekly_action_points = loaded.weekly_action_points
	active_tournament_id = loaded.active_tournament_id
	qualified_tournament_id = loaded.qualified_tournament_id
	training_plan = loaded.training_plan
	active_bracket = loaded.active_bracket.duplicate(true)
	last_match_recorded = loaded.last_match_recorded
	if loaded.practice_slots.size() == 2:
		practice_slots.assign(loaded.practice_slots)
	weekly_menu_ids.assign(loaded.weekly_menu_ids)
	bonus_menu_id = loaded.bonus_menu_id
	if weekly_menu_ids.is_empty():
		generate_weekly_menus()
	pending_events.clear()
	return true

# ── 今週の練習メニュー ─────────────────────────────────────────────

# 解放済みのメニュー（休息を除く）から WEEKLY_MENU_COUNT 個を抽選し、1つをおすすめにする（Web版準拠）
func generate_weekly_menus() -> void:
	var rep := player_team.reputation()
	var available: Array[String] = []
	for m in DataLoader.get_practice_menus():
		var min_rep: int = m.get("min_rep", 0)
		var id: String = m.get("menu_id", "")
		if min_rep <= rep and id != "rest":
			available.append(id)
	available.shuffle()
	weekly_menu_ids.assign(available.slice(0, mini(WEEKLY_MENU_COUNT, available.size())))
	bonus_menu_id = weekly_menu_ids[randi() % weekly_menu_ids.size()] if not weekly_menu_ids.is_empty() else ""
	# 今週選べなくなった枠は、今週のメニューで埋め直す
	for i in practice_slots.size():
		var id := practice_slots[i]
		if id.is_empty() or id == "rest" or id in weekly_menu_ids:
			continue
		var pick := ""
		for cand in weekly_menu_ids:
			if not cand in practice_slots:
				pick = cand
				break
		practice_slots[i] = pick

func is_menu_available(id: String) -> bool:
	return id == "rest" or id in weekly_menu_ids

# ── 評判 ───────────────────────────────────────────────────────────

# 大会の1試合の結果で評判を増減し、増減量を返す
func apply_tournament_rep(tournament_id: String, round_index: int, round_count: int, won: bool) -> int:
	var delta := 0
	if won:
		delta = REP_PER_WIN.get(tournament_id, 5)
		if round_index == round_count - 1:
			delta *= 4
		elif round_index == round_count - 2:
			delta *= 2
	else:
		delta = -REP_LOSS
	player_team.add_rep(delta)
	return delta

# ── スカウト ───────────────────────────────────────────────────────

# チケットを1枚使って中学生を1人スカウトし、来年度入部予定に加える。失敗時は null
# prefer_position: "random" か "OH" などのポジション
func scout_player(gold: bool, prefer_position: String) -> PlayerData:
	var team := player_team
	if gold:
		if team.gold_scout_tickets <= 0:
			return null
		team.gold_scout_tickets -= 1
	else:
		if team.scout_tickets <= 0:
			return null
		team.scout_tickets -= 1

	var weights: Array = SCOUT_RANK_WEIGHTS[team.reputation()]
	var roll := randf() * 100.0
	var rank := 0
	for i in weights.size():
		roll -= weights[i]
		if roll <= 0.0:
			rank = i
			break

	var pos := prefer_position
	if pos == "random":
		# リベロは少なめ
		var pool: Array = ["OH", "MB", "OP", "Se", "Li", "OH", "MB", "OP", "Se"]
		pos = pool[randi() % pool.size()]
	# 天才は金のチケットなら必ず。通常はランダム指定5%、ポジション指定2%
	var genius := gold or randf() * 100.0 < (5.0 if prefer_position == "random" else 2.0)

	var p := PlayerData.generate(1, pos, SCOUT_RANK_BASE[rank], "genius" if genius else "")
	p.scout_rank = rank + 1
	team.pending_scouts.append(p)
	return p

# 評判ごとのランク出現率（表示用）
func scout_rank_weights() -> Array:
	return SCOUT_RANK_WEIGHTS[player_team.reputation()]

# ── 対戦相手 ───────────────────────────────────────────────────────

func team_strength(team: TeamData) -> float:
	var sum := 0.0
	var n := 0
	for pid in team.starting_rotation:
		var p := team.get_player_by_id(pid)
		if p:
			sum += p.combat_score()
			n += 1
	if n == 0:
		for p in team.roster:
			sum += p.combat_score()
			n += 1
	return sum / n if n > 0 else 30.0

# stat_base を基準に、7人（スタメン6＋リベロ）の相手チームを作る
func make_opponent(team_name: String, stat_base: int) -> TeamData:
	var team := TeamData.new()
	team.team_name = team_name
	team.school_id = _generate_id()
	team.morale = randi_range(55, 80)
	for pos: String in ["Se", "OH", "OH", "MB", "MB", "OP", "Li"]:
		team.roster.append(PlayerData.generate(randi_range(1, 3), pos, stat_base))
	team.auto_set_starters()
	return team

func random_rival_name() -> String:
	var rivals := DataLoader.get_rival_teams()
	if rivals.is_empty():
		return "ライバル高校"
	var vals := rivals.values()
	var pick = vals[randi() % vals.size()]
	return pick.get("team_name", "ライバル高校") if pick is Dictionary else "ライバル高校"

func start_scrimmage() -> void:
	# 練習試合は自チームと同じくらいの強さ（生成時に得意能力+10されるぶんを差し引く）
	var base := roundi(team_strength(player_team)) - 6 + randi_range(-5, 5)
	active_match_opponent = make_opponent(random_rival_name(), clampi(base, 10, 95))
	var state := MatchState.new()
	state.match_id = _generate_id()
	state.home_team_id = player_team.school_id
	state.away_team_id = active_match_opponent.school_id
	state.is_player_team_home = true
	state.best_of_sets = 3
	state.current_server_is_home = true
	active_match = state

func _generate_id() -> String:
	return "%d_%d" % [Time.get_unix_time_from_system(), randi()]
