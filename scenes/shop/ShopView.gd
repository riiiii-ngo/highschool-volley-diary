extends Control
## ショップ：コインで施設を強化する（レベルごとに担当能力の練習効率が上がる）

const TABS := [["item", "🎒 アイテム"], ["facility", "🏠 施設"], ["staff", "🧑 スタッフ"]]

var _coin_chip: PanelContainer
var _tab_row: HBoxContainer
var _info: Label
var _summary_card: PanelContainer
var _summary: HFlowContainer
var _list: VBoxContainer
var _tab := "item"

func _ready() -> void:
	var v := UITheme.screen(self, "ショップ", SceneManager.go_back)
	var right: HBoxContainer = v.get_meta("header_right")
	_coin_chip = UITheme.chip("", Color("#c9a227"), Color.WHITE, 13)
	right.add_child(_coin_chip)

	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 6)
	v.add_child(_tab_row)

	_info = UITheme.label("", 12, Color.WHITE)
	_info.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_info.add_theme_color_override("font_outline_color", UITheme.INK)
	_info.add_theme_constant_override("outline_size", 4)
	v.add_child(_info)

	# 施設タブ：能力ごとの今の練習効率
	_summary_card = UITheme.card(8)
	v.add_child(_summary_card)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	_summary_card.add_child(sv)
	sv.add_child(UITheme.label("練習効率（全施設を最大にすると全能力 ×2.0）", 11, UITheme.MUTED))
	_summary = HFlowContainer.new()
	_summary.alignment = FlowContainer.ALIGNMENT_CENTER
	_summary.add_theme_constant_override("h_separation", 4)
	_summary.add_theme_constant_override("v_separation", 4)
	sv.add_child(_summary)

	_list = UITheme.scroll_list(v, 8)
	_rebuild()

func _rebuild() -> void:
	var team := GameState.player_team
	(_coin_chip.get_child(0) as Label).text = "🪙 %d" % team.coins
	UITheme.clear(_tab_row)
	for t in TABS:
		var b := Button.new()
		b.text = t[1]
		b.custom_minimum_size = Vector2(0, 42)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(b, "primary" if t[0] == _tab else "secondary", 14)
		b.pressed.connect(_on_tab.bind(t[0]))
		_tab_row.add_child(b)
	_summary_card.visible = _tab == "facility"
	UITheme.clear(_list)
	match _tab:
		"facility":
			_info.text = "施設はレベルを上げるほど、担当する能力の練習の伸びが上がります。"
			UITheme.clear(_summary)
			for key: String in PlayerData.PARAM_KEYS:
				var m := Facilities.param_mult(key)
				var col: Color = PlayerData.PARAM_COLOR[key] if m > 1.0 else Color("#b7bfca")
				_summary.add_child(UITheme.chip("%s ×%.1f" % [PlayerData.PARAM_SHORT[key], m], col, Color.WHITE, 11))
			for f in Facilities.all():
				_list.add_child(_facility_card(f))
		"item":
			_info.text = "アイテムは買うとすぐに使います。"
			if team.practice_boost_weeks > 0:
				_list.add_child(UITheme.chip("✨ 練習の伸び +%d%%（あと%d週）" % [roundi(team.practice_boost * 100), team.practice_boost_weeks], UITheme.ORANGE, Color.WHITE, 12))
			for it in Facilities.items():
				_list.add_child(_shop_card(it, false))
		"staff":
			_info.text = "スタッフは人数を増やすほど効果が大きくなります。一度雇うと、ずっと続きます。"
			for st in Facilities.staff():
				_list.add_child(_staff_card(st))

func _on_tab(tab: String) -> void:
	_tab = tab
	_rebuild()

## アイテム・スタッフ共通のカード（done = 雇用済み）
func _shop_card(d: Dictionary, done: bool) -> Control:
	var team := GameState.player_team
	var cost: int = d.get("cost", 0)
	var min_rep: int = d.get("min_rep", 0)
	var card := UITheme.card(10, Color("#fff3d6") if done else UITheme.PAPER, Color("#27ae60") if done else UITheme.INK, 3 if done else 2)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)
	var icon := UITheme.label(d.get("icon", "🎁"), 28, UITheme.INK)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(icon)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 3)
	hb.add_child(mid)
	mid.add_child(UITheme.label(d.get("name", ""), 15, UITheme.INK))
	var desc := UITheme.label(d.get("desc", ""), 11, UITheme.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	mid.add_child(desc)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(84, 52)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var is_staff := _tab == "staff"
	if done:
		btn.text = "雇用中"
		UITheme.style_button(btn, "secondary", 13)
		btn.disabled = true
	elif team.reputation() < min_rep:
		btn.text = "🔒 評判\n「%s」" % TeamData.REPUTATION_NAMES[min_rep]
		UITheme.style_button(btn, "secondary", 11)
		btn.disabled = true
	else:
		btn.text = "🪙 %d\n%s" % [cost, "雇う" if is_staff else "買う"]
		UITheme.style_button(btn, "primary", 13)
		btn.disabled = team.coins < cost
		btn.pressed.connect(_on_buy.bind(d.get("id", ""), is_staff))
	hb.add_child(btn)
	return card

func _on_buy(id: String, is_staff: bool) -> void:
	var ok := GameState.hire_staff(id) if is_staff else GameState.buy_item(id)
	if ok:
		_rebuild()

## スタッフのカード（施設と同じレベル制。レベル＝人数）
func _staff_card(s: Dictionary) -> Control:
	var team := GameState.player_team
	var id: String = s.get("id", "")
	var lv := Facilities.staff_level(id)
	var max_lv := Facilities.staff_max_level(s)
	var is_max := lv >= max_lv
	var fmt: String = s.get("fmt", "%d")
	var scale: float = float(s.get("scale", 1))

	var card := UITheme.card(10, Color("#fff3d6") if is_max else UITheme.PAPER, Color("#c9a227") if is_max else UITheme.INK, 3 if is_max else 2)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	card.add_child(hb)
	var icon := UITheme.label(s.get("icon", "🧑"), 28, UITheme.INK)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(icon)

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 3)
	hb.add_child(mid)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	mid.add_child(name_row)
	name_row.add_child(UITheme.label(s.get("name", ""), 15, UITheme.INK))
	name_row.add_child(UITheme.chip("%d人 / %d人" % [lv, max_lv], UITheme.ORANGE if lv > 0 else UITheme.MUTED, Color.WHITE, 10))
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 3)
	mid.add_child(pips)
	for i in max_lv:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(22, 6)
		pip.color = UITheme.ORANGE if i < lv else Color("#dfe6ee")
		pips.add_child(pip)
	var desc := UITheme.label(s.get("desc", ""), 11, UITheme.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	mid.add_child(desc)
	# 今の効果（次の1人を雇ったときの効果）
	# 「毎週のAP +2 → +3」の形（符号と単位は fmt から取る）
	var parts := fmt.split("%d")
	var head: String = parts[0]
	var tail: String = parts[1] if parts.size() > 1 else ""
	var sign := head.substr(head.length() - 1)
	var now_text: String = fmt % roundi(Facilities.staff_effect_value(s, lv) * scale)
	if not is_max:
		now_text += " → %s%d%s" % [sign, roundi(Facilities.staff_effect_value(s, lv + 1) * scale), tail]
	var eff := UITheme.chip(now_text, UITheme.ORANGE if lv > 0 else UITheme.MUTED, Color.WHITE, 10)
	eff.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mid.add_child(eff)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(84, 52)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if is_max:
		btn.text = "最大"
		UITheme.style_button(btn, "secondary", 13)
		btn.disabled = true
	else:
		var cost := Facilities.staff_next_cost(s)
		var min_rep := Facilities.staff_next_min_rep(s)
		if team.reputation() < min_rep:
			btn.text = "🔒 評判\n「%s」" % TeamData.REPUTATION_NAMES[min_rep]
			UITheme.style_button(btn, "secondary", 11)
			btn.disabled = true
		else:
			btn.text = "🪙 %d\n%s" % [cost, "雇う" if lv == 0 else "増員"]
			UITheme.style_button(btn, "primary", 13)
			btn.disabled = team.coins < cost
			btn.pressed.connect(_on_buy.bind(id, true))
	hb.add_child(btn)
	return card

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
