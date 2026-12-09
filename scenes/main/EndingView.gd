extends Control

# 大会IDの表示優先度（1年の実績を上の大会から順に表示）
const TOURNAMENT_ORDER := [
	"interhi_prefectural",
	"interhi_nationals",
	"qualifier_block",
	"qualifier_prefectural",
	"nationals"
]

func _ready() -> void:
	# 3年間が終わったので、次に起動したときは新しい監督生活から始める
	GameState.delete_save()
	var team := GameState.player_team
	var won_nationals := false
	for r in team.tournament_results:
		if r.get("tournament_id", "") == "nationals" and r.get("won_all", false):
			won_nationals = true
			break

	var bg := Control.new()
	bg.set_script(load("res://scripts/ui/ScreenBackground.gd"))
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var card := UITheme.card(14, UITheme.PAPER, UITheme.INK, 3)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.offset_left = 12
	card.offset_right = -12
	card.offset_top = 30
	card.offset_bottom = -24
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	var ribbon_col := Color("#c9a227") if won_nationals else UITheme.ORANGE
	var ribbon := PanelContainer.new()
	ribbon.add_theme_stylebox_override("panel", UITheme.box(ribbon_col, 10, ribbon_col.darkened(0.3), 3, 8))
	v.add_child(ribbon)
	var title := UITheme.label("🏆 春高バレー 優勝！" if won_nationals else "監督生活 3年間終了", 24, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ribbon.add_child(title)

	var msg_text := "全国の頂点に立った。\n%s の名は、全国に刻まれた。" % team.team_name if won_nationals \
		else "3年間、お疲れ様でした。\nきっとこの経験は次へ続く。"
	var msg := UITheme.label(msg_text, 14, UITheme.INK)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	v.add_child(msg)

	var list := UITheme.scroll_list(v, 8)
	var results_by_year: Dictionary = {}
	for r in team.tournament_results:
		if r.get("type", "") == "scrimmage":
			continue
		var yr: int = r.get("year", 1)
		if not results_by_year.has(yr):
			results_by_year[yr] = []
		results_by_year[yr].append(r)
	for yr in range(1, 4):
		var rs: Array = results_by_year.get(yr, [])
		list.add_child(_year_panel(yr, rs))

	var btn := UITheme.button("タイトルへ", "primary", 56, 18)
	btn.pressed.connect(func(): SceneManager.go_to("res://scenes/main/TitleView.tscn"))
	v.add_child(btn)
	UITheme.pop_in(card)

func _year_panel(yr: int, results: Array) -> Control:
	var panel := UITheme.card(8, Color.WHITE, UITheme.LINE, 2)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	panel.add_child(pv)
	pv.add_child(UITheme.section("%d年目" % yr))
	if results.is_empty():
		pv.add_child(UITheme.label("大会出場なし", 12, UITheme.MUTED))
		return panel

	var sorted_results := []
	for tid in TOURNAMENT_ORDER:
		for r in results:
			if r.get("tournament_id", "") == tid:
				sorted_results.append(r)
				break
	for r in results:
		if not sorted_results.has(r):
			sorted_results.append(r)

	for r in sorted_results:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(_result_chip(r))
		var n := UITheme.label(str(r.get("name", "不明な大会")), 13, UITheme.INK)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		row.add_child(n)
		pv.add_child(row)
	return panel

func _result_chip(r: Dictionary) -> Control:
	var won_all: bool = r.get("won_all", false)
	var qualified: bool = r.get("qualified", false)
	var rounds_won: int = r.get("rounds_won", 0)
	var last_round: String = r.get("last_round", "")
	if won_all:
		return UITheme.chip("🏆 優勝", Color("#c9a227"), Color.WHITE, 11)
	if qualified:
		return UITheme.chip("%s突破" % last_round, Color("#27ae60"), Color.WHITE, 11)
	if rounds_won == 0:
		return UITheme.chip("1回戦敗退", UITheme.MUTED, Color.WHITE, 11)
	return UITheme.chip("%s敗退" % last_round, Color("#2f80ed"), Color.WHITE, 11)
