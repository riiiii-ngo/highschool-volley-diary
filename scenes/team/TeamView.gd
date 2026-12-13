extends Control

func _ready() -> void:
	GameState.ensure_practice_groups()
	var team := GameState.player_team
	var v := UITheme.screen(self, team.team_name, SceneManager.go_back)

	# チーム概要
	var summary := UITheme.card(10)
	v.add_child(summary)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	summary.add_child(sv)

	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	sv.add_child(chips)
	chips.add_child(UITheme.chip("部員 %d人" % team.roster.size(), UITheme.INK, Color.WHITE, 12))
	var starters := team.starting_rotation.size()
	var st_col := Color("#27ae60") if starters >= 6 else Color("#e8453c")
	chips.add_child(UITheme.chip("スタメン %d/6" % starters, st_col, Color.WHITE, 12))

	chips.add_child(UITheme.chip(team.reputation_name(), team.reputation_color(), Color.WHITE, 12))

	var grades := HFlowContainer.new()
	grades.alignment = FlowContainer.ALIGNMENT_CENTER
	grades.add_theme_constant_override("h_separation", 6)
	grades.add_theme_constant_override("v_separation", 4)
	sv.add_child(grades)
	for s in UITheme.SKILL_DEFS:
		grades.add_child(_grade_badge(s[2], _stat_avg(team, s[0])))
	grades.add_child(_grade_badge("総合", GameState.team_strength(team)))

	var form_btn := UITheme.button("☰  スターティング編成を編集", "primary", 46, 15)
	form_btn.pressed.connect(func(): SceneManager.go_to("res://scenes/team/FormationEditor.tscn"))
	sv.add_child(form_btn)

	v.add_child(UITheme.section("部員一覧", true))
	var list := UITheme.scroll_list(v)
	var i := 0
	for p in team.roster:
		var row := _make_player_card(p)
		list.add_child(row)
		UITheme.fade_in(row, 0.05 * i)
		i += 1

func _stat_avg(team: TeamData, stat: String) -> float:
	if team.roster.is_empty():
		return 0.0
	var sum := 0
	for p in team.roster:
		var val: int = p.get(stat)
		sum += val
	return float(sum) / team.roster.size()

func _grade_badge(short: String, value: float) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 2)
	hb.add_child(UITheme.label(short, 12, UITheme.INK))
	hb.add_child(UITheme.grade_chip(value, 12))
	return hb

func _make_player_card(p: PlayerData) -> Control:
	var starters := GameState.player_team.starting_rotation
	var slot_idx := starters.find(p.player_id)
	var is_starter := slot_idx >= 0

	var card := UITheme.card(8, Color.WHITE, Color("#2f80ed") if is_starter else UITheme.LINE, 2)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	# 上段: アイコン・名前・総合・詳細
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	top.add_child(UITheme.avatar(p.position, 40))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	top.add_child(info)
	var name_lbl := UITheme.label(p.full_name, 15, UITheme.INK)
	name_lbl.clip_text = true
	info.add_child(name_lbl)
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 4)
	info.add_child(tags)
	tags.add_child(UITheme.chip("%d年" % p.year, UITheme.MUTED, Color.WHITE, 10))
	if is_starter:
		tags.add_child(UITheme.chip("先発#%d" % (slot_idx + 1), Color("#2f80ed"), Color.WHITE, 10))
	elif p.player_id == GameState.player_team.libero_id:
		tags.add_child(UITheme.chip("リベロ", Color("#6a1a9a"), Color.WHITE, 10))
	tags.add_child(UITheme.chip(p.personality_name(), p.personality_color(), Color.WHITE, 10))
	if p.is_injured:
		tags.add_child(UITheme.chip("負傷", Color("#e8453c"), Color.WHITE, 10))
	var ovr_box := VBoxContainer.new()
	ovr_box.add_theme_constant_override("separation", 0)
	top.add_child(ovr_box)
	var ovr_row := HBoxContainer.new()
	ovr_row.add_theme_constant_override("separation", 2)
	ovr_box.add_child(ovr_row)
	ovr_row.add_child(UITheme.label(str(p.get_overall()), 18, UITheme.ORANGE))
	ovr_row.add_child(UITheme.grade_chip(p.get_overall(), 11))
	var ovr_sub := UITheme.label("総合", 9, UITheme.MUTED)
	ovr_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ovr_box.add_child(ovr_sub)
	var detail := UITheme.button("詳細", "secondary", 34, 12)
	detail.custom_minimum_size = Vector2(52, 34)
	detail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	detail.pressed.connect(_on_player_detail.bind(p.player_id))
	top.add_child(detail)

	# 能力バー（4列×2段、得意能力は名前を濃く）
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 3)
	v.add_child(grid)
	for s in UITheme.SKILL_DEFS:
		var val: int = p.get(s[0])
		var bar := UITheme.stat_bar(s[2], val, s[3])
		if p.is_strong_param(s[0]):
			(bar.get_child(0) as Label).add_theme_color_override("font_color", UITheme.INK)
		grid.add_child(bar)

	v.add_child(UITheme.stamina_gauge(p))

	# 練習グループの設定（評判が強豪以上なら3グループまで）
	var group_row := HBoxContainer.new()
	group_row.add_theme_constant_override("separation", 4)
	v.add_child(group_row)
	_build_group_row(group_row, p)
	return card

func _build_group_row(row: HBoxContainer, p: PlayerData) -> void:
	UITheme.clear(row)
	row.add_child(UITheme.label("練習グループ", 11, UITheme.MUTED))
	for g in GameState.practice_slots.size():
		var on := p.practice_group == g
		var btn := Button.new()
		btn.text = "G%d" % (g + 1)
		btn.custom_minimum_size = Vector2(0, 30)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 12)
		var fg := Color.WHITE if on else UITheme.MUTED
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			btn.add_theme_color_override(c, fg)
		var bg := UITheme.ORANGE if on else Color("#e3e8ee")
		var border := UITheme.ORANGE if on else Color("#b7bfca")
		btn.add_theme_stylebox_override("normal", UITheme.box(bg, 8, border, 2, 2))
		btn.add_theme_stylebox_override("hover", UITheme.box(bg.darkened(0.03), 8, border, 2, 2))
		btn.add_theme_stylebox_override("pressed", UITheme.box(bg.darkened(0.08), 8, border, 2, 2))
		btn.pressed.connect(func():
			p.practice_group = g
			_build_group_row(row, p))
		row.add_child(btn)

func _on_player_detail(player_id: String) -> void:
	GameState.selected_player_id = player_id
	SceneManager.go_to("res://scenes/team/PlayerDetailView.tscn")
