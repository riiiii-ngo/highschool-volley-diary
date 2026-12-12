extends Control

func _ready() -> void:
	var p: PlayerData = GameState.player_team.get_player_by_id(GameState.selected_player_id)
	var v := UITheme.screen(self, p.full_name if p else "選手詳細", SceneManager.go_back)
	if p == null:
		v.add_child(UITheme.label("選手が見つかりません", 14, Color.WHITE))
		return

	var list := UITheme.scroll_list(v, 8)

	# プロフィール
	var prof := UITheme.card(10)
	list.add_child(prof)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 12)
	prof.add_child(ph)
	ph.add_child(UITheme.avatar(p.position, 60))
	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 6)
	ph.add_child(pv)
	pv.add_child(UITheme.label(p.full_name, 18, UITheme.INK))
	pv.add_child(UITheme.label(PlayerData.POSITION_NAMES.get(p.position, p.position), 12, UITheme.MUTED))
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 4)
	tags.add_theme_constant_override("v_separation", 4)
	pv.add_child(tags)
	tags.add_child(UITheme.chip("%d年" % p.year, UITheme.INK, Color.WHITE, 11))
	tags.add_child(UITheme.chip("%dcm" % int(p.height_cm), Color("#2f80ed"), Color.WHITE, 11))
	tags.add_child(UITheme.chip("潜在 " + UITheme.stars(p.potential, 3), Color("#9b51e0"), Color.WHITE, 11))
	tags.add_child(UITheme.chip("性格: " + p.personality_name(), p.personality_color(), Color.WHITE, 11))
	if p.scout_rank > 0:
		tags.add_child(UITheme.chip("スカウト " + UITheme.stars(p.scout_rank), Color("#f2994a"), Color.WHITE, 11))
	if p.is_injured:
		tags.add_child(UITheme.chip("負傷中 残%d週" % p.injury_weeks_remaining, Color("#e8453c"), Color.WHITE, 11))
	var pdesc := UITheme.label("%s：%s" % [p.personality_name(), p.personality_desc()], 11, UITheme.MUTED)
	pdesc.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	pv.add_child(pdesc)

	# 能力
	var ab := UITheme.card(10)
	list.add_child(ab)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 7)
	ab.add_child(av)
	var ah := HBoxContainer.new()
	av.add_child(ah)
	var sec := UITheme.section("能力")
	sec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ah.add_child(sec)
	ah.add_child(UITheme.chip("試合での強さ %d" % roundi(p.combat_score()), UITheme.ORANGE, Color.WHITE, 13))
	for s in UITheme.SKILL_DEFS:
		var val: int = p.get(s[0])
		av.add_child(_ability_row(p, s[0], s[1], val, s[3]))
	var note := UITheme.label("◆ ポジションで伸びやすい（×1.3）　▲ 性格で伸びやすい（×1.3）　▼ 性格で伸びにくい（×0.7）", 10, UITheme.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	av.add_child(note)

	# スタミナ
	var st := UITheme.card(10)
	list.add_child(st)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	st.add_child(sv)
	var sh := HBoxContainer.new()
	sv.add_child(sh)
	var ssec := UITheme.section("スタミナ")
	ssec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(ssec)
	sh.add_child(UITheme.chip(p.stamina_label(), p.stamina_color(), Color.WHITE, 12))
	sv.add_child(_bar_row("残り", p.current_stamina, p.stamina, p.stamina_color(), "%d/%d" % [p.current_stamina, p.stamina]))
	var snote := UITheme.label("練習で減り、毎週%d回復します。少ないと練習の伸びと試合での力が下がります。" % GrowthSystem.WEEKLY_STAMINA_RECOVERY, 10, UITheme.MUTED)
	snote.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	sv.add_child(snote)

	# 成長履歴
	var hist := UITheme.card(10)
	list.add_child(hist)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	hist.add_child(hv)
	hv.add_child(UITheme.section("成長履歴（総合）"))
	if p.stat_history.is_empty():
		hv.add_child(UITheme.label("まだ記録がありません", 12, UITheme.MUTED))
	else:
		var recent := p.stat_history.slice(maxi(0, p.stat_history.size() - 8))
		recent.reverse()
		for entry in recent:
			var m: int = entry.get("month", 0)
			var w: int = entry.get("week", 0)
			var ovr: int = entry.get("overall", 0)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			row.add_child(UITheme.chip("%d月第%d週" % [m, w], UITheme.INK, Color.WHITE, 10))
			row.add_child(UITheme.label("総合 %d" % ovr, 12, UITheme.INK))
			row.add_child(UITheme.grade_chip(ovr, 10))
			hv.add_child(row)

func _ability_row(p: PlayerData, key: String, name_text: String, val: int, color: Color) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	var strong := p.is_strong_param(key)
	var marks := HBoxContainer.new()
	marks.add_theme_constant_override("separation", 0)
	marks.custom_minimum_size = Vector2(26, 0)
	hb.add_child(marks)
	if strong:
		marks.add_child(UITheme.label("◆", 11, UITheme.INK))
	if p.is_easy_param(key):
		marks.add_child(UITheme.label("▲", 11, Color("#e8453c")))
	elif p.is_hard_param(key):
		marks.add_child(UITheme.label("▼", 11, Color("#2f80ed")))
	var n := UITheme.label(name_text, 13, UITheme.INK if strong or p.is_easy_param(key) else UITheme.MUTED)
	n.custom_minimum_size = Vector2(72, 0)
	hb.add_child(n)
	var bar := ProgressBar.new()
	bar.max_value = 99
	bar.value = val
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("fill", UITheme.box(color, 6, Color(0, 0, 0, 0), 0, 0))
	bar.add_theme_stylebox_override("background", UITheme.box(UITheme.TRACK, 6, Color(0, 0, 0, 0), 0, 0))
	hb.add_child(bar)
	var vl := UITheme.label(str(val), 13, color.darkened(0.2))
	vl.custom_minimum_size = Vector2(26, 0)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(vl)
	var g := UITheme.grade_chip(val, 10)
	g.custom_minimum_size = Vector2(30, 0)
	hb.add_child(g)
	return hb

func _bar_row(name_text: String, val: int, max_val: int, color: Color, text: String) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var n := UITheme.label(name_text, 13, UITheme.INK)
	n.custom_minimum_size = Vector2(40, 0)
	hb.add_child(n)
	var bar := ProgressBar.new()
	bar.max_value = maxi(1, max_val)
	bar.value = val
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 14)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("fill", UITheme.box(color, 6, Color(0, 0, 0, 0), 0, 0))
	bar.add_theme_stylebox_override("background", UITheme.box(UITheme.TRACK, 6, Color(0, 0, 0, 0), 0, 0))
	hb.add_child(bar)
	hb.add_child(UITheme.label(text, 13, UITheme.INK))
	return hb
