class_name PlayerData
extends Resource

# パラメータ・成長式は Web版「バレー部育成ゲーム」(js/player.js, js/config.js) に準拠

const PARAM_KEYS := ["spike", "receive", "block", "serve", "toss", "power", "speed", "technique", "stamina"]
const SKILL_KEYS := ["spike", "receive", "block", "serve", "toss", "power", "speed", "technique"]
const PARAM_NAMES := {
	"spike": "スパイク", "receive": "レシーブ", "block": "ブロック", "serve": "サーブ", "toss": "トス",
	"power": "パワー", "speed": "スピード", "technique": "テクニック", "stamina": "スタミナ",
}
const PARAM_SHORT := {
	"spike": "スパ", "receive": "レシ", "block": "ブロ", "serve": "サー", "toss": "トス",
	"power": "パワ", "speed": "スピ", "technique": "テク", "stamina": "スタ",
}
const PARAM_COLOR := {
	"spike": Color("#e8453c"), "receive": Color("#2f80ed"), "block": Color("#9b51e0"),
	"serve": Color("#f2994a"), "toss": Color("#1a7a3a"), "power": Color("#c2410c"),
	"speed": Color("#0ea5b7"), "technique": Color("#d4a106"), "stamina": Color("#27ae60"),
}
# ポジションごとに伸びやすいパラメータ（成長1.3倍・初期値+10）
const POSITION_GROWTH := {
	"OH": ["spike", "power", "serve"],
	"MB": ["spike", "block", "speed"],
	"OP": ["spike", "receive", "serve"],
	"Se": ["receive", "toss", "technique"],
	"Li": ["receive", "technique", "speed"],
}
const POSITION_NAMES := {
	"OH": "アウトサイドヒッター", "MB": "ミドルブロッカー", "OP": "オポジット", "Se": "セッター", "Li": "リベロ",
}
# 性格: [表示名, その他の特徴, 色, 一般生成時の出やすさ, 伸びやすい能力, 伸びにくい能力, 初期能力ボーナス]
# 伸びやすい能力は練習で×1.3、伸びにくい能力は×0.7。"all" は全能力。天才はスカウトでのみ出る
const PERSONALITIES := {
	"normal": ["普通", "", Color("#6b7c93"), 36, [], [], 0],
	"hard_worker": ["努力家", "練習で使うスタミナが2/3になる", Color("#2f80ed"), 11, ["technique", "receive", "stamina"], ["power", "spike"], 0],
	"hasty": ["せっかち", "練習でスタミナを1.5倍使う", Color("#e8453c"), 11, ["speed", "spike", "serve"], ["technique", "toss", "receive"], 0],
	"easygoing": ["のんびり", "スタミナの回復量が2倍", Color("#27ae60"), 11, ["stamina", "receive", "toss"], ["speed", "power"], 0],
	"clutch": ["勝負強い", "試合での強さ+8%", Color("#f2994a"), 9, ["serve", "spike"], ["toss", "stamina"], 0],
	"mood_maker": ["ムードメーカー", "スタメンにいるとチーム全員の試合での強さ+3%", Color("#d6336c"), 8, ["toss", "stamina"], ["technique"], 0],
	"moody": ["気分屋", "試合での強さが週ごとに-15%〜+15%でぶれる", Color("#9b51e0"), 7, ["power", "spike", "block"], ["technique", "receive", "serve"], 0],
	"slacker": ["さぼり魔", "初期能力が高い（全能力+12）", Color("#8a6d3b"), 7, [], ["all"], 12],
	"genius": ["天才", "", Color("#c9a227"), 0, ["all"], [], 0],
}
const EASY_MULT := 1.3
const HARD_MULT := 0.7
const LAST_NAMES := [
	"田中", "鈴木", "佐藤", "高橋", "伊藤", "渡辺", "山本", "中村", "小林", "加藤",
	"吉田", "山田", "佐々木", "山口", "松本", "井上", "木村", "林", "清水", "山崎",
	"阿部", "池田", "橋本", "斎藤", "石川", "前田", "後藤", "岡田", "長谷川", "村田",
	"近藤", "藤田", "坂本", "遠藤", "青木", "福田", "三浦", "西村", "藤井", "岩崎",
]
const FIRST_NAMES := [
	"翔", "大輝", "蓮", "颯太", "悠", "拓海", "俊介", "健太", "雄大", "誠",
	"陸", "航", "智也", "和也", "剛", "亮", "純", "豊", "隆", "力",
	"颯", "碧", "湊", "蒼", "陽翔", "大和", "悠真", "晴人", "凌", "昂",
	"虎太郎", "一輝", "優斗", "裕太", "竜也", "修", "浩", "哲", "貴", "義",
]

@export var player_id: String = ""
@export var full_name: String = ""
@export var nickname: String = ""
@export var year: int = 1
@export var position: String = "OH"  # "OH","MB","OP","Se","Li"
@export var height_cm: float = 175.0

@export var spike: int = 30
@export var receive: int = 30
@export var block: int = 30
@export var serve: int = 30
@export var toss: int = 30
@export var power: int = 30
@export var speed: int = 30
@export var technique: int = 30
@export var stamina: int = 30  # スタミナの最大値
@export var current_stamina: int = 30
@export var exp_points: Dictionary = {}

@export var personality: String = "normal"
@export var potential: int = 1  # 1〜3（潜在能力。表示のみ）
@export var scout_rank: int = 0  # スカウト選手のみ 1〜5

@export var is_injured: bool = false
## 練習グループ（0始まり。-1 は未所属で、次に整理するとき人数の少ないグループへ入る）
@export var practice_group: int = -1
## 今週の練習を個別に休む（練習を実行すると解除される）
@export var practice_rest: bool = false
@export var injury_weeks_remaining: int = 0
@export var stat_history: Array = []

# ── 能力 ───────────────────────────────────────────────────────────

func get_overall() -> int:
	var sum := 0
	for k in SKILL_KEYS:
		var v: int = get(k)
		sum += v
	return roundi(float(sum) / SKILL_KEYS.size())

func is_strong_param(key: String) -> bool:
	var strong: Array = POSITION_GROWTH.get(position, [])
	return key in strong

# ── 性格 ───────────────────────────────────────────────────────────

func personality_name() -> String:
	return PERSONALITIES.get(personality, PERSONALITIES["normal"])[0]

func personality_color() -> Color:
	return PERSONALITIES.get(personality, PERSONALITIES["normal"])[2]

func _pdef() -> Array:
	return PERSONALITIES.get(personality, PERSONALITIES["normal"])

func is_easy_param(key: String) -> bool:
	var easy: Array = _pdef()[4]
	return "all" in easy or key in easy

func is_hard_param(key: String) -> bool:
	var hard: Array = _pdef()[5]
	return "all" in hard or key in hard

# 性格による伸びやすさ（×1.3 / ×0.7 / ×1.0）
func personality_growth_mult(key: String) -> float:
	if is_easy_param(key):
		return EASY_MULT
	if is_hard_param(key):
		return HARD_MULT
	return 1.0

# 「伸びやすい: スパ・サー ／ 伸びにくい: テク」＋その他の特徴
func personality_desc() -> String:
	var d := _pdef()
	if (d[4] as Array).is_empty() and (d[5] as Array).is_empty() and (d[1] as String).is_empty():
		return "能力の伸びやすさに偏りなし"
	var parts: Array[String] = []
	parts.append("伸びやすい: " + _param_list(d[4]))
	parts.append("伸びにくい: " + _param_list(d[5]))
	var extra: String = d[1]
	if not extra.is_empty():
		parts.append(extra)
	return "／".join(parts)

func _param_list(keys: Array) -> String:
	if keys.is_empty():
		return "なし"
	if "all" in keys:
		return "全能力"
	var names: Array[String] = []
	for k in keys:
		names.append(PARAM_NAMES.get(k, k))
	return "・".join(names)

func practice_stamina_mult() -> float:
	match personality:
		"hasty":
			return 1.5
		"hard_worker":
			return 1.0 / 1.5
	return 1.0

func recovery_mult() -> float:
	return 2.0 if personality == "easygoing" else 1.0

# 気分屋の調子。選手と週ごとに決まり、同じ週の試合中は変わらない（0.85〜1.15）
func _mood_factor() -> float:
	var week_key := GameState.current_year * 100 + GameState.current_month * 10 + GameState.current_week
	var h := absi(hash(player_id + str(week_key))) % 1000
	return 0.85 + 0.3 * h / 1000.0

static func random_personality() -> String:
	var total := 0
	for k in PERSONALITIES:
		total += int(PERSONALITIES[k][3])
	var roll := randi() % total
	for k in PERSONALITIES:
		roll -= int(PERSONALITIES[k][3])
		if roll < 0:
			return k
	return "normal"

func stamina_ratio() -> float:
	return float(current_stamina) / stamina if stamina > 0 else 0.0

# 「良好 / 普通 / 疲労 / 限界」
func stamina_label() -> String:
	var r := stamina_ratio()
	if r >= 0.7:
		return "良好"
	if r >= 0.4:
		return "普通"
	if r >= 0.1:
		return "疲労"
	return "限界"

func stamina_color() -> Color:
	var r := stamina_ratio()
	if r >= 0.7:
		return Color("#27ae60")
	if r >= 0.4:
		return Color("#f2994a")
	if r >= 0.1:
		return Color("#e8453c")
	return Color("#9b51e0")

# ポジション別の重み付き平均（スタミナ・性格の補正なし。編成画面の比較用）
func position_score() -> float:
	match position:
		"OH": return (spike * 2 + power + serve + receive) / 5.0
		"MB": return (spike * 2 + block * 2 + speed) / 5.0
		"OP": return (spike * 2 + serve + receive + power) / 5.0
		"Se": return (toss * 2 + technique * 2 + receive) / 5.0
		"Li": return (receive * 3 + technique + speed) / 5.0
	return float(get_overall())

# 試合での強さ（ポジション別の重み付き平均。スタミナ不足で低下）
func combat_score() -> float:
	var r := stamina_ratio()
	var mod := 0.6 if r < 0.1 else (0.8 if r < 0.3 else 1.0)
	var score := position_score()
	if personality == "clutch":
		mod *= 1.08
	elif personality == "moody":
		mod *= _mood_factor()
	return score * mod

# ── 成長（経験値制。高い能力ほど上がりにくい） ─────────────────────

static func need_exp(stat: int) -> int:
	return floori(20 + stat * 3 + pow(stat, 1.7))

static func exp_multiplier(stat: int) -> float:
	if stat >= 120:
		return 0.1
	if stat >= 110:
		return 0.2
	if stat >= 100:
		return 0.4
	return 1.0

# 練習1回分の成長。{stat: {old, new, delta}} を返す
func apply_growth(params: Array, base_growth: float, efficiency: float) -> Dictionary:
	var changes := {}
	if params.is_empty():
		return changes
	var multi_factor := 1.0 / sqrt(params.size())
	for key: String in params:
		var cur: int = get(key)
		# 施設のレベルで能力ごとに効率が上がる（全施設最大で2倍）
		var gain := base_growth * 500.0 * multi_factor * efficiency * personality_growth_mult(key) * Facilities.param_mult(key)
		if is_strong_param(key):
			gain *= 1.3
		gain *= randf_range(0.8, 1.2)
		gain *= exp_multiplier(cur)
		var g := floori(gain)
		if g <= 0:
			continue
		var pool: int = exp_points.get(key, 0) + g
		var val := cur
		while pool >= need_exp(val):
			pool -= need_exp(val)
			val += 1
		exp_points[key] = pool
		if val != cur:
			set(key, val)
			if key == "stamina":
				current_stamina += val - cur
			changes[key] = {"old": cur, "new": val, "delta": val - cur}
	return changes

func consume_stamina(amount: int) -> void:
	current_stamina = maxi(0, current_stamina - amount)

func recover_stamina(amount: int) -> void:
	current_stamina = mini(stamina, current_stamina + roundi(amount * recovery_mult()))

# ── 生成 ───────────────────────────────────────────────────────────

# personality を空にすると、出やすさに従ってランダムに決める（天才は出ない）
static func generate(grade: int, pos: String, stat_base: int, personality_id: String = "") -> PlayerData:
	var p := PlayerData.new()
	p.player_id = "%d_%d" % [Time.get_unix_time_from_system(), randi()]
	var last: String = LAST_NAMES[randi() % LAST_NAMES.size()]
	var first: String = FIRST_NAMES[randi() % FIRST_NAMES.size()]
	p.full_name = "%s %s" % [last, first]
	p.nickname = first
	p.year = grade
	p.position = pos
	p.potential = randi_range(1, 3)
	p.height_cm = _random_height(pos)
	for k in PARAM_KEYS:
		p.set(k, _clamp_stat(stat_base + randi_range(-8, 7)))
	for k in POSITION_GROWTH.get(pos, []):
		var v: int = p.get(k)
		p.set(k, _clamp_stat(v + 10))
	p.personality = personality_id if not personality_id.is_empty() else random_personality()
	var bonus: int = p._pdef()[6]
	if bonus != 0:
		for k in PARAM_KEYS:
			var v: int = p.get(k)
			p.set(k, _clamp_stat(v + bonus))
	p.current_stamina = p.stamina
	return p

static func _clamp_stat(v: int) -> int:
	return clampi(v, 1, 99)

static func _random_height(pos: String) -> float:
	match pos:
		"MB": return float(randi_range(184, 196))
		"OH", "OP": return float(randi_range(176, 190))
		"Se": return float(randi_range(170, 183))
		"Li": return float(randi_range(163, 176))
	return 175.0
