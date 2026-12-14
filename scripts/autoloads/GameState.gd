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
var match_speed: int = 0  # 試合スピード 0: 普通 / 1: はやい / 2: 高速（次の試合にも引き継ぐ）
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
	"interhi_prefectural": 5, "qualifier": 10, "interhi_nationals": 15, "nationals": 20,
}
const REP_LOSS := 5
# 大会の試合に勝ったときのコイン（準決勝×2・決勝×4）。練習試合ではもらえない
const COIN_PER_WIN := {
	"interhi_prefectural": 100, "qualifier": 200, "interhi_nationals": 300, "nationals": 400,
}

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
	ensure_practice_groups()
	generate_weekly_menus()

func advance_week() -> void:
	current_week += 1
	if current_week > 4:
		current_week = 1
		current_month += 1
		if current_month > 12:
			current_month = 1
		# 4月で年度が変わる（「○年目」は年度。春高は1月だがその年度の大会）。何年でも続く
		if current_month == 4:
			current_year += 1
			_start_school_year()
	_update_phase()
	weekly_action_points = max_action_points()
	_growth_system.tick_week(player_team)
	ensure_practice_groups()
	generate_weekly_menus()
	_check_weekly_events()
	EventBus.week_advanced.emit(get_current_date())

# 予選を勝ち抜いて出場権を得たときだけ出られる大会
## 毎年入部する新入生は 6〜8人（スカウト分を含む）。評判が高いほど多くなりやすい
const MIN_FRESHMEN := 6
const MAX_FRESHMEN := 8
## 評判ごとの [6人, 7人, 8人] になる確率（合計100）
const FRESHMEN_COUNT_WEIGHTS := [
	[60, 30, 10],  # 弱小
	[45, 35, 20],  # 普通
	[30, 40, 30],  # 強豪
	[15, 40, 45],  # 名門
	[5, 35, 60],   # プロ養成校
]
## スカウトで確保できる人数。8人目をスカウトしたら誰かを諦める必要がある
const MAX_SCOUTS := 7

func roll_freshmen_count() -> int:
	var weights: Array = FRESHMEN_COUNT_WEIGHTS[player_team.reputation()]
	var roll := randf() * 100.0
	for i in weights.size():
		roll -= weights[i]
		if roll <= 0.0:
			return MIN_FRESHMEN + i
	return MIN_FRESHMEN

const QUALIFY_ONLY_TOURNAMENTS := ["interhi_nationals", "nationals"]

func _check_weekly_events() -> void:
	var events := DataLoader.get_fixed_events()
	for ev_data in events:
		if ev_data.get("month") == current_month and ev_data.get("week") == current_week:
			# 出場権が必要な大会の準備イベントは、出場する場合だけ表示する
			var need_qualified: String = ev_data.get("requires_qualified", "")
			if not need_qualified.is_empty() and qualified_tournament_id != need_qualified:
				continue
			var is_tournament: bool = ev_data.get("is_tournament", false)
			if is_tournament:
				var tid: String = ev_data.get("tournament_id", "")
				if tid in QUALIFY_ONLY_TOURNAMENTS:
					# 出場権がなければこの大会はスキップ
					if qualified_tournament_id != tid:
						continue
					qualified_tournament_id = ""
				active_tournament_id = tid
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

## 春高への道が終わったとき（予選敗退・本戦敗退・優勝）に3年生が引退する。
## その年の大会戦績に応じて引退ボーナスのコインを受け取る
func retire_third_years() -> void:
	var retired: Array[String] = []
	var remaining: Array[PlayerData] = []
	for p in player_team.roster:
		if p.year >= 3:
			retired.append(p.full_name)
		else:
			remaining.append(p)
	if retired.is_empty():
		return
	var bonus := retirement_bonus()
	var total: int = bonus.total
	player_team.coins += total
	player_team.retired_results_index = player_team.tournament_results.size()
	player_team.roster = remaining
	player_team.auto_set_starters()

	var bonus_text := ""
	if total > 0:
		bonus_text = "\n\n🪙 引退ボーナス +%d\n%s" % [total, "\n".join(bonus.lines)]
	else:
		bonus_text = "\n\n🪙 引退ボーナスなし（今年は大会で勝てなかった）"
	var ev := CalendarEvent.new()
	ev.event_id = "retire_%d_%d" % [current_year, current_month]
	ev.title = "3年生の引退"
	ev.description = "%s が引退しました。\nこれからは1・2年生の新チームだ。%s" % ["、".join(retired), bonus_text]
	ev.month = current_month
	ev.phase_tag = current_phase
	ev.choices = [{"label": "はい", "action_id": "acknowledge", "consequence_preview": ""}]
	pending_events.append(ev)

## 4月の新年度。進級して新入部員が入る
func _start_school_year() -> void:
	# 念のため：春高の結果を経ずに年度が変わった場合はここで引退させる
	retire_third_years()

	var freshmen: Array[String] = []
	for p in player_team.roster:
		p.year += 1
		p.current_stamina = p.stamina
	# 念のため：諦めずに上限を超えている場合は、ランクの低い選手から外す
	while player_team.pending_scouts.size() > MAX_SCOUTS:
		var worst := 0
		for i in player_team.pending_scouts.size():
			if player_team.pending_scouts[i].scout_rank < player_team.pending_scouts[worst].scout_rank:
				worst = i
		player_team.pending_scouts.remove_at(worst)
	# スカウトした選手が入部し、その年の新入生の人数（6〜8人）に満たない分は一般入部で補う
	for p in player_team.pending_scouts:
		p.year = 1
		player_team.roster.append(p)
		freshmen.append(p.full_name)
	var walk_ins := maxi(0, roll_freshmen_count() - player_team.pending_scouts.size())
	for i in walk_ins:
		var p := PlayerData.generate(1, _lacking_position(), BASE_STAT)
		player_team.roster.append(p)
		freshmen.append(p.full_name)
	player_team.pending_scouts.clear()
	player_team.auto_set_starters()

	var extra_tickets := int(Facilities.staff_value("yearly_scout"))
	player_team.scout_tickets += 2 + extra_tickets
	player_team.season_wins = 0
	player_team.season_losses = 0
	qualified_tournament_id = ""

	var ev := CalendarEvent.new()
	ev.event_id = "new_school_year_%d" % current_year
	ev.title = "新年度・新入部員"
	ev.description = "新年度が始まり、全員が1学年上がりました。\n\n新入部員: %s\n\nスカウトチケットを%d枚受け取りました。" % ["、".join(freshmen), 2 + extra_tickets]
	ev.month = current_month
	ev.phase_tag = "recruitment"
	ev.choices = [{"label": "はい", "action_id": "acknowledge", "consequence_preview": ""}]
	pending_events.append(ev)

# 部員数の目安（全体で18人）。一般入部では現在の部員を数えて、目安に対して最も足りないポジションが来る
const POSITION_TARGET := {"OH": 5, "MB": 5, "OP": 3, "Se": 3, "Li": 2}

func _lacking_position() -> String:
	var counts := {}
	for pos in POSITION_TARGET:
		counts[pos] = 0
	for p in player_team.roster:
		if counts.has(p.position):
			counts[p.position] += 1
	var worst: Array[String] = []
	var worst_gap := 0
	for pos in POSITION_TARGET:
		var gap: int = int(POSITION_TARGET[pos]) - int(counts[pos])
		if gap > worst_gap:
			worst_gap = gap
			worst = [pos]
		elif gap == worst_gap and gap > 0:
			worst.append(pos)
	if worst.is_empty():
		# 目安を満たしているときは OH・MB が多めに来る
		var positions: Array = ["OH", "OH", "MB", "MB", "OP", "Se", "Li"]
		return positions[randi() % positions.size()]
	return worst[randi() % worst.size()]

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

## 週を一意に表す数（同じ週かどうかの判定用）
func week_key() -> int:
	return current_year * 1000 + current_month * 10 + current_week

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
	if loaded.practice_slots.size() >= 2:
		practice_slots.assign(loaded.practice_slots)
	sync_practice_slot_count()
	weekly_menu_ids.assign(loaded.weekly_menu_ids)
	bonus_menu_id = loaded.bonus_menu_id
	if weekly_menu_ids.is_empty():
		generate_weekly_menus()
	ensure_practice_groups()
	pending_events.clear()
	return true

# ── 練習グループ ───────────────────────────────────────────────────

## 毎週のAPの上限（基本値＋トレーナー）
func max_action_points() -> int:
	return player_team.training_budget + int(Facilities.staff_value("practice_ap"))

## 設定できるグループ数の上限（評判が強豪以上なら3、それ未満は2）
func max_practice_groups() -> int:
	return 3 if player_team.reputation() >= 2 else 2

## 評判に合わせてグループ数を整える（増えたら未使用の枠を追加、減ったら末尾を削除）
func sync_practice_slot_count() -> void:
	var n := max_practice_groups()
	while practice_slots.size() < n:
		practice_slots.append("")
	if practice_slots.size() > n:
		practice_slots.resize(n)

## グループ未所属の選手（新入部員・スカウト加入など）を人数の少ないグループへ入れる
func ensure_practice_groups() -> void:
	sync_practice_slot_count()
	var n := practice_slots.size()
	var counts: Array[int] = []
	counts.resize(n)
	counts.fill(0)
	for p in player_team.roster:
		if p.practice_group >= 0 and p.practice_group < n:
			counts[p.practice_group] += 1
	for p in player_team.roster:
		if p.practice_group < 0 or p.practice_group >= n:
			var g := counts.find(counts.min())
			p.practice_group = g
			counts[g] += 1

func practice_group_members(slot: int) -> Array[PlayerData]:
	ensure_practice_groups()
	return player_team.roster.filter(func(p: PlayerData): return p.practice_group == slot)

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

## 施設を1レベル強化する。コイン不足・評判不足・最大レベルなら false
func upgrade_facility(id: String) -> bool:
	var cost := Facilities.next_cost(id)
	if cost < 0 or player_team.coins < cost or player_team.reputation() < Facilities.next_min_rep(id):
		return false
	player_team.coins -= cost
	player_team.facility_levels[id] = Facilities.level(id) + 1
	save_game()
	return true

## アイテムを買ってすぐ使う。コイン不足・評判不足なら false
func buy_item(id: String) -> bool:
	var it := Facilities.find_item(id)
	if it.is_empty():
		return false
	var cost: int = it.get("cost", 0)
	if player_team.coins < cost or player_team.reputation() < int(it.get("min_rep", 0)):
		return false
	player_team.coins -= cost
	match it.get("effect", ""):
		"stamina_all":
			for p in player_team.roster:
				p.recover_stamina(int(it.get("value", 0)))
		"stamina_full":
			for p in player_team.roster:
				p.recover_stamina(p.stamina)
		"practice_boost":
			# 効果の高いほうが残り、週数は足し合わせる
			player_team.practice_boost = maxf(player_team.practice_boost, float(it.get("value", 0.0)))
			player_team.practice_boost_weeks += int(it.get("weeks", 1))
		"scout_ticket":
			player_team.scout_tickets += 1
		"gold_scout_ticket":
			player_team.gold_scout_tickets += 1
	save_game()
	return true

## スタッフを1人増やす。最大人数・コイン不足・評判不足なら false
func hire_staff(id: String) -> bool:
	var s := Facilities.find_staff(id)
	if s.is_empty():
		return false
	var cost := Facilities.staff_next_cost(s)
	if cost < 0 or player_team.coins < cost or player_team.reputation() < Facilities.staff_next_min_rep(s):
		return false
	player_team.coins -= cost
	player_team.staff_levels[id] = Facilities.staff_level(id) + 1
	if not id in player_team.staff:
		player_team.staff.append(id)
	if s.get("effect", "") == "practice_ap":
		weekly_action_points += int(s.get("value_per_level", 0))
	save_game()
	return true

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

# 3年生の引退ボーナス（その年の大会戦績から計算。練習試合は含めない）
const RETIRE_COIN_PER_WIN := 50        # 大会での1勝ごと
const RETIRE_COIN_QUALIFIED := 200     # 上位大会への出場権を獲得
const RETIRE_COIN_CHAMPION := {        # 優勝
	"interhi_prefectural": 500, "qualifier": 800, "interhi_nationals": 1500, "nationals": 2000,
}

## 前回の引退以降（＝今の3年生の最後のシーズン）の大会戦績から引退ボーナスを計算する。
## {"total": int, "lines": Array[String]}
func retirement_bonus() -> Dictionary:
	var total := 0
	var lines: Array[String] = []
	var results := player_team.tournament_results
	for i in range(mini(player_team.retired_results_index, results.size()), results.size()):
		var r: Dictionary = results[i]
		if r.get("type", "") == "scrimmage":
			continue
		var t_name: String = r.get("name", "大会")
		var wins: int = r.get("rounds_won", 0)
		var coins := wins * RETIRE_COIN_PER_WIN
		var notes: Array[String] = ["%d勝" % wins]
		if r.get("won_all", false):
			coins += RETIRE_COIN_CHAMPION.get(r.get("tournament_id", ""), 500)
			notes.append("優勝")
		elif r.get("qualified", false):
			coins += RETIRE_COIN_QUALIFIED
			notes.append("上位大会へ")
		if coins > 0:
			lines.append("・%s（%s）+%d" % [t_name, "・".join(notes), coins])
			total += coins
	return {"total": total, "lines": lines}

# 大会の1試合に勝ったときのコイン（負けたら0）
func tournament_coin_reward(tournament_id: String, round_index: int, round_count: int, won: bool) -> int:
	if not won:
		return 0
	var coins: int = COIN_PER_WIN.get(tournament_id, 100)
	if round_index == round_count - 1:
		coins *= 4
	elif round_index == round_count - 2:
		coins *= 2
	return coins

# ── スカウト ───────────────────────────────────────────────────────

# チケットを1枚使って中学生を1人スカウトし、来年度入部予定に加える。失敗時は null
# prefer_position: "random" か "OH" などのポジション
func scout_player(gold: bool, prefer_position: String) -> PlayerData:
	var team := player_team
	# 8人目を確保している間は、誰かを諦めるまで次のスカウトはできない
	if team.pending_scouts.size() > MAX_SCOUTS:
		return null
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

## スカウト済みの選手を諦める（チケットは戻らない）
func give_up_scout(p: PlayerData) -> void:
	player_team.pending_scouts.erase(p)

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
