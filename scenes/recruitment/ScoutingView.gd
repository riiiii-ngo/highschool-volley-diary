extends Control

const POSITIONS := ["random", "OH", "MB", "OP", "Se", "Li"]

var _prefer := "random"
var _ticket_chip: PanelContainer
var _gold_chip: PanelContainer
var _pos_row: HFlowContainer
var _scout_btn: Button
var _gold_btn: Button
var _pending_title: HBoxContainer
var _pending: VBoxContainer

func _ready() -> void:
	var team := GameState.player_team
	var v := UITheme.screen(self, "スカウト", SceneManager.go_back)
	var right: HBoxContainer = v.get_meta("header_right")
	_ticket_chip = UITheme.chip("", Color("#2f80ed"), Color.WHITE, 12)
	right.add_child(_ticket_chip)
	_gold_chip = UITheme.chip("", Color("#c9a227"), Color.WHITE, 12)
	right.add_child(_gold_chip)

	var list := UITheme.scroll_list(v, 8)

	# 評判と出やすいランク
	var rep_card := UITheme.card(10)
	list.add_child(rep_card)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rep_card.add_child(rv)
	var rep_row := HBoxContainer.new()
	rep_row.add_theme_constant_override("separation", 6)
	rv.add_child(rep_row)
	rep_row.add_child(UITheme.label("評判", 13, UITheme.INK))
	rep_row.add_child(UITheme.chip(team.reputation_name(), team.reputation_color(), Color.WHITE, 13))
	rep_row.add_child(UITheme.label(_next_rep_text(team), 11, UITheme.MUTED))
	rv.add_child(UITheme.label("出やすいランク（評判が上がるほど高ランクが出やすい）", 11, UITheme.MUTED))
	var odds := HFlowContainer.new()
	odds.add_theme_constant_override("h_separation", 4)
	odds.add_theme_constant_override("v_separation", 4)
	rv.add_child(odds)
	var weights := GameState.scout_rank_weights()
	for i in weights.size():
		var w: int = weights[i]
		if w > 0:
			odds.add_child(UITheme.chip("%s %d%%" % [UITheme.stars(i + 1), w], _rank_color(i + 1), Color.WHITE, 11))

	# ポジション指定とチケット
	var act := UITheme.card(10, UITheme.PAPER, UITheme.ORANGE, 3)
	list.add_child(act)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 8)
	act.add_child(av)
	av.add_child(UITheme.section("ポジション指定"))
	_pos_row = HFlowContainer.new()
	_pos_row.add_theme_constant_override("h_separation", 5)
	_pos_row.add_theme_constant_override("v_separation", 5)
	av.add_child(_pos_row)
	var note := UITheme.label("ランダムにすると、天才（練習の伸び+50%）が少し出やすくなります。", 11, UITheme.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	av.add_child(note)
	_scout_btn = UITheme.button("", "primary", 52, 16)
	_scout_btn.pressed.connect(_on_scout.bind(false))
	av.add_child(_scout_btn)
	_gold_btn = UITheme.button("", "accent", 52, 15)
	_gold_btn.pressed.connect(_on_scout.bind(true))
	av.add_child(_gold_btn)
	var how := UITheme.label("チケットは毎年4月に2枚。大会で2勝以上すると1枚、優勝すると金のチケットを1枚もらえます。\n新入部員は毎年6〜8人（評判が高いほど多くなりやすい）。スカウトは7人までで、8人目は誰かをあきらめる必要があります。", 11, UITheme.MUTED)
	how.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	av.add_child(how)

	# 来年度入部予定
	_pending_title = UITheme.section("来年度入部予定", true)
	list.add_child(_pending_title)
	_pending = VBoxContainer.new()
	_pending.add_theme_constant_override("separation", 6)
	list.add_child(_pending)

	_refresh()

func _next_rep_text(team: TeamData) -> String:
	var lv := team.reputation()
	if lv >= TeamData.REPUTATION_THRESHOLDS.size() - 1:
		return "%dpt（最高）" % team.rep_points
	var next: int = TeamData.REPUTATION_THRESHOLDS[lv + 1]
	return "%dpt（次の「%s」まで %d）" % [team.rep_points, TeamData.REPUTATION_NAMES[lv + 1], next - team.rep_points]

func _rank_color(rank: int) -> Color:
	return [Color("#9aa7b6"), Color("#27ae60"), Color("#2f80ed"), Color("#f2994a"), Color("#e8453c")][clampi(rank - 1, 0, 4)]

func _refresh() -> void:
	var team := GameState.player_team
	(_ticket_chip.get_child(0) as Label).text = "🎫 %d" % team.scout_tickets
	(_gold_chip.get_child(0) as Label).text = "🥇 %d" % team.gold_scout_tickets

	UITheme.clear(_pos_row)
	for pos: String in POSITIONS:
		var label_text := "ランダム" if pos == "random" else pos
		var b := UITheme.button(label_text, "accent" if pos == _prefer else "secondary", 36, 13)
		b.custom_minimum_size = Vector2(56 if pos != "random" else 84, 36)
		b.pressed.connect(_on_pick_position.bind(pos))
		_pos_row.add_child(b)

	var overflow := team.pending_scouts.size() > GameState.MAX_SCOUTS
	_scout_btn.text = "🎫 スカウトチケットを使う（残%d）" % team.scout_tickets
	_scout_btn.disabled = team.scout_tickets <= 0 or overflow
	_gold_btn.text = "🥇 金のチケット：必ず天才（残%d）" % team.gold_scout_tickets
	_gold_btn.disabled = team.gold_scout_tickets <= 0 or overflow

	UITheme.clear(_pending)
	(_pending_title.get_child(0).get_child(0) as Label).text = "来年度入部予定（%d人）" % team.pending_scouts.size()
	if team.pending_scouts.is_empty():
		_pending.add_child(UITheme.label("まだスカウトした選手はいません", 12, Color.WHITE))
	if overflow:
		var warn := UITheme.label("スカウトは%d人まで。入部をあきらめる選手を1人選んでください。" % GameState.MAX_SCOUTS, 12, Color("#ffd34d"))
		warn.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		warn.add_theme_color_override("font_outline_color", UITheme.INK)
		warn.add_theme_constant_override("outline_size", 4)
		_pending.add_child(warn)
	for p in team.pending_scouts:
		_pending.add_child(_player_card(p, overflow))

func _player_card(p: PlayerData, can_give_up: bool = false) -> Control:
	var card := UITheme.card(8, Color.WHITE, Color("#c9a227") if p.personality == "genius" else UITheme.LINE, 2)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)
	hb.add_child(UITheme.avatar(p.position, 44))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	hb.add_child(info)
	var head := HFlowContainer.new()
	head.add_theme_constant_override("h_separation", 5)
	info.add_child(head)
	head.add_child(UITheme.label(p.full_name, 15, UITheme.INK))
	head.add_child(UITheme.chip(UITheme.stars(p.scout_rank), _rank_color(p.scout_rank), Color.WHITE, 10))
	head.add_child(UITheme.chip(p.personality_name(), p.personality_color(), Color.WHITE, 10))
	info.add_child(_grade_flow(p))
	if can_give_up:
		var give := UITheme.button("あきらめる", "secondary", 34, 12)
		give.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		give.pressed.connect(_on_give_up.bind(p))
		hb.add_child(give)
	return card

func _grade_flow(p: PlayerData) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 3)
	for s in UITheme.SKILL_DEFS:
		var val: int = p.get(s[0])
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 2)
		hb.add_child(UITheme.label(s[2], 10, UITheme.INK if p.is_strong_param(s[0]) else UITheme.MUTED))
		hb.add_child(UITheme.grade_chip(val, 10))
		flow.add_child(hb)
	return flow

func _on_pick_position(pos: String) -> void:
	_prefer = pos
	_refresh()

func _on_give_up(p: PlayerData) -> void:
	GameState.give_up_scout(p)
	_refresh()

func _on_scout(gold: bool) -> void:
	var p := GameState.scout_player(gold, _prefer)
	if p == null:
		return
	_refresh()
	_show_result(p)

func _show_result(p: PlayerData) -> void:
	var popup := Control.new()
	popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := UITheme.modal(popup, "スカウト成功！", UITheme.ORANGE, true)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	head.add_child(UITheme.avatar(p.position, 60))
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	hv.add_child(UITheme.label(p.full_name, 20, UITheme.INK))
	hv.add_child(UITheme.label("%s  %dcm" % [PlayerData.POSITION_NAMES.get(p.position, p.position), int(p.height_cm)], 12, UITheme.MUTED))
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 4)
	hv.add_child(tags)
	tags.add_child(UITheme.chip("ランク " + UITheme.stars(p.scout_rank), _rank_color(p.scout_rank), Color.WHITE, 12))
	tags.add_child(UITheme.chip("性格: " + p.personality_name(), p.personality_color(), Color.WHITE, 12))
	var pdesc := UITheme.label(p.personality_desc(), 11, UITheme.MUTED)
	pdesc.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	hv.add_child(pdesc)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	for s in UITheme.STAT_DEFS:
		var val: int = p.get(s[0])
		var cell := UITheme.card(4, Color.WHITE, s[3] if p.is_strong_param(s[0]) else UITheme.LINE, 2)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 0)
		cell.add_child(cv)
		var mark := ""
		if p.is_easy_param(s[0]):
			mark = "▲"
		elif p.is_hard_param(s[0]):
			mark = "▼"
		var n := UITheme.label(mark + s[1], 10, Color("#e8453c") if mark == "▲" else (Color("#2f80ed") if mark == "▼" else UITheme.MUTED))
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(n)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 4)
		row.add_child(UITheme.label(str(val), 16, UITheme.INK))
		row.add_child(UITheme.grade_chip(val, 10))
		cv.add_child(row)
		grid.add_child(cell)

	var note := UITheme.label("来年度の4月に入部します。", 12, UITheme.MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(note)
	var ok := UITheme.button("OK", "primary", 50, 17)
	ok.pressed.connect(func(): SceneManager.pop_overlay())
	v.add_child(ok)
	SceneManager.push_overlay_node(popup)
	UITheme.pop_in(v.get_meta("card"))
