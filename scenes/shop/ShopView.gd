extends Control
## ショップ：コインで施設を強化する（レベルごとに担当能力の練習効率が上がる）

var _coin_chip: PanelContainer
var _summary: HFlowContainer
var _list: VBoxContainer

func _ready() -> void:
	var v := UITheme.screen(self, "ショップ", SceneManager.go_back)
	var right: HBoxContainer = v.get_meta("header_right")
	_coin_chip = UITheme.chip("", Color("#c9a227"), Color.WHITE, 13)
	right.add_child(_coin_chip)

	# 能力ごとの今の練習効率
	var sum_card := UITheme.card(8)
	v.add_child(sum_card)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	sum_card.add_child(sv)
	sv.add_child(UITheme.label("練習効率（全施設を最大にすると全能力 ×2.0）", 11, UITheme.MUTED))
	_summary = HFlowContainer.new()
	_summary.alignment = FlowContainer.ALIGNMENT_CENTER
	_summary.add_theme_constant_override("h_separation", 4)
	_summary.add_theme_constant_override("v_separation", 4)
	sv.add_child(_summary)

	v.add_child(UITheme.section("施設", true))
	_list = UITheme.scroll_list(v, 8)
	_rebuild()

func _rebuild() -> void:
	var team := GameState.player_team
	(_coin_chip.get_child(0) as Label).text = "🪙 %d" % team.coins
	UITheme.clear(_summary)
	for key: String in PlayerData.PARAM_KEYS:
		var m := Facilities.param_mult(key)
		var col: Color = PlayerData.PARAM_COLOR[key] if m > 1.0 else Color("#b7bfca")
		var chip := UITheme.chip("%s ×%.1f" % [PlayerData.PARAM_SHORT[key], m], col, Color.WHITE, 11)
		_summary.add_child(chip)
	UITheme.clear(_list)
	for f in Facilities.all():
		_list.add_child(_facility_card(f))

func _facility_card(f: Dictionary) -> Control:
	var team := GameState.player_team
	var id: String = f.get("id", "")
	var lv := Facilities.level(id)
	var max_lv := Facilities.max_level()
	var is_max := lv >= max_lv
	var per: float = float(Facilities.data().get("bonus_per_level", 0.1))

	var card := UITheme.card(10, Color("#fff3d6") if is_max else UITheme.PAPER, Color("#c9a227") if is_max else UITheme.INK, 3 if is_max else 2)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	card.add_child(hb)
	var icon := UITheme.label(f.get("icon", "🏠"), 28, UITheme.INK)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(icon)

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 3)
	hb.add_child(mid)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	mid.add_child(name_row)
	name_row.add_child(UITheme.label(f.get("name", ""), 15, UITheme.INK))
	name_row.add_child(UITheme.chip("Lv %d/%d" % [lv, max_lv], UITheme.ORANGE if lv > 0 else UITheme.MUTED, Color.WHITE, 10))
	# レベルの目盛り
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 3)
	mid.add_child(pips)
	for i in max_lv:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(22, 6)
		pip.color = UITheme.ORANGE if i < lv else Color("#dfe6ee")
		pips.add_child(pip)
	var desc := UITheme.label(f.get("desc", ""), 11, UITheme.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	mid.add_child(desc)
	# 担当する能力と、今の上乗せ（次のレベルでの値）
	var params := HFlowContainer.new()
	params.add_theme_constant_override("h_separation", 4)
	params.add_theme_constant_override("v_separation", 3)
	mid.add_child(params)
	for key: String in f.get("params", []):
		var now := roundi(per * lv * 100)
		var text := "%s +%d%%" % [PlayerData.PARAM_NAMES[key], now]
		if not is_max:
			text += " → +%d%%" % roundi(per * (lv + 1) * 100)
		params.add_child(UITheme.chip(text, PlayerData.PARAM_COLOR[key], Color.WHITE, 10))

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(84, 52)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if is_max:
		btn.text = "最大"
		UITheme.style_button(btn, "secondary", 13)
		btn.disabled = true
	else:
		var cost := Facilities.next_cost(id)
		var min_rep := Facilities.next_min_rep(id)
		if team.reputation() < min_rep:
			btn.text = "🔒 評判\n「%s」" % TeamData.REPUTATION_NAMES[min_rep]
			UITheme.style_button(btn, "secondary", 11)
			btn.disabled = true
		else:
			btn.text = "🪙 %d\n%s" % [cost, "設置" if lv == 0 else "強化"]
			UITheme.style_button(btn, "primary", 13)
			btn.disabled = team.coins < cost
			btn.pressed.connect(_on_upgrade.bind(id))
	hb.add_child(btn)
	return card

func _on_upgrade(id: String) -> void:
	if GameState.upgrade_facility(id):
		_rebuild()
