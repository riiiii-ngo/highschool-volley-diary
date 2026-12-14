class_name TeamData
extends Resource

# 評判（Web版準拠）: 0=弱小 〜 4=プロ養成校
const REPUTATION_NAMES := ["弱小", "普通", "強豪", "名門", "プロ養成校"]
const REPUTATION_THRESHOLDS := [0, 50, 150, 300, 500]
const REPUTATION_COLORS := [Color("#8e8e93"), Color("#34c759"), Color("#007aff"), Color("#ff9500"), Color("#ff2d55")]

# 5-1システムの基本配置（①にセッター）。rotation_offset だけ回した位置が担当になる
const ROTATION_POS := ["Se", "OH", "MB", "OP", "OH", "MB"]

@export var team_name: String = "〇〇高校"
@export var school_id: String = ""
@export var prefecture: String = ""

@export var roster: Array[PlayerData] = []
@export var starting_rotation: Array[String] = []  # 6 player_ids in rotation order
@export var libero_id: String = ""
@export var rotation_offset: int = 0  # ローテを回した回数（0〜5）。枠の担当ポジション表示に使う

@export var offense_style: String = "balanced"
@export var defense_style: String = "balanced"

@export var training_budget: int = 5

@export var rep_points: int = 0
@export var coins: int = 0  # 大会の試合に勝つともらえるお金（アイテム購入用）
@export var facility_levels: Dictionary = {}  # 施設ID → レベル（ショップで強化）
@export var staff: Array[String] = []  # 雇ったことのあるスタッフのID（旧セーブ用。人数は staff_levels）
@export var staff_levels: Dictionary = {}  # スタッフID → 人数（レベル）
@export var practice_boost: float = 0.0  # アイテムによる練習の伸びの上乗せ（0.15 = +15%）
@export var practice_boost_weeks: int = 0  # その残り週数
@export var scout_tickets: int = 2
@export var gold_scout_tickets: int = 0
@export var pending_scouts: Array[PlayerData] = []  # 来年度入部予定

@export var season_wins: int = 0
@export var season_losses: int = 0
@export var tournament_results: Array = []
@export var retired_results_index: int = 0  # 前回の引退時点の tournament_results の件数（引退ボーナスの集計開始位置）

func get_player_by_id(id: String) -> PlayerData:
	for p in roster:
		if p.player_id == id:
			return p
	return null

func get_active_players() -> Array[PlayerData]:
	return roster.filter(func(p): return not p.is_injured)

func reputation() -> int:
	var level := 0
	for i in REPUTATION_THRESHOLDS.size():
		if rep_points >= REPUTATION_THRESHOLDS[i]:
			level = i
	return level

func reputation_name() -> String:
	return REPUTATION_NAMES[reputation()]

func reputation_color() -> Color:
	return REPUTATION_COLORS[reputation()]

func add_rep(delta: int) -> void:
	rep_points = maxi(0, rep_points + delta)

func slot_position(slot: int) -> String:
	return ROTATION_POS[posmod(slot + rotation_offset, 6)]

# 各枠の担当ポジションに、学年が上 → 総合が高い順で選手を入れる（ケガ人は除く）
func auto_set_starters() -> void:
	var used := {}
	starting_rotation.clear()
	for i in 6:
		var pick := _best_for(slot_position(i), used)
		if pick == null:
			starting_rotation.clear()
			break
		starting_rotation.append(pick.player_id)
		used[pick.player_id] = true
	var li := _best_for("Li", used)
	libero_id = li.player_id if li else ""

func _best_for(pos: String, used: Dictionary) -> PlayerData:
	var best: PlayerData = null
	for p in roster:
		if p.is_injured or used.has(p.player_id):
			continue
		if p.position != pos:
			continue
		if best == null or p.year > best.year or (p.year == best.year and p.get_overall() > best.get_overall()):
			best = p
	return best
