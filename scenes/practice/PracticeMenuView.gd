extends Control

const _EMPTY_MENU := {
	"menu_id": "", "name": "未使用にする", "category": "none",
	"ap_cost": 0, "stamina_cost": 0, "params": [], "tier": 1, "min_rep": 0,
	"description_ja": "このグループでは練習を行いません。",
}
const TIER_NAME := {1: "基礎", 2: "強化", 3: "実戦"}

var _slot: int = 0
## 画面内で選んでいる各グループのメニュー（「設定する」でまとめて反映）
var _pending: Array[String] = []
var _available_ap: int = 0
var _ap_chip: PanelContainer
var _tab_row: HBoxContainer
var _selected_menu: Dictionary = {}
var _grid: GridContainer
var _name_lbl: Label
var _desc_lbl: Label
var _cost_row: HBoxContainer
var _set_btn: Button
var _members_box: VBoxContainer

func _ready() -> void:
	GameState.ensure_practice_groups()
	_slot = mini(GameState.editing_practice_slot, GameState.practice_slots.size() - 1)
	_pending.assign(GameState.practice_slots)

	var v := UITheme.screen(self, "練習メニュー", SceneManager.go_back)
	var right: HBoxContainer = v.get_meta("header_right")
	_ap_chip = UITheme.chip("", Color("#ffd34d"), UITheme.INK, 13)
	right.add_child(_ap_chip)

	# グループの切り替え
	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 6)
	v.add_child(_tab_row)

	var info := UITheme.label("今週の練習メニュー（毎週入れ替わります）", 12, Color.WHITE)
	info.add_theme_color_override("font_outline_color", UITheme.INK)
	info.add_theme_constant_override("outline_size", 4)
	v.add_child(info)

	var scroll := UITheme.drag_scroll()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	content.add_child(_grid)
	_members_box = VBoxContainer.new()
	_members_box.add_theme_constant_override("separation", 6)
	content.add_child(_members_box)

	var detail := UITheme.card(12, UITheme.PAPER, UITheme.INK, 3)
	v.add_child(detail)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	detail.add_child(dv)
	_name_lbl = UITheme.label("メニューを選んでください", 17, UITheme.INK)
	dv.add_child(_name_lbl)
	_desc_lbl = UITheme.label("", 12, UITheme.MUTED)
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	dv.add_child(_desc_lbl)
	_cost_row = HBoxContainer.new()
	_cost_row.add_theme_constant_override("separation", 6)
	dv.add_child(_cost_row)
	_set_btn = UITheme.button("✔  この内容で設定する", "primary", 52, 17)
	_set_btn.disabled = true
	_set_btn.pressed.connect(_on_execute)
	dv.add_child(_set_btn)

	_select_slot(_slot)

## 編集するグループを切り替える
func _select_slot(slot: int) -> void:
	_slot = slot
	_selected_menu = {}
	var current_id: String = _pending[_slot]
	for m in _all_menus():
		if m.get("menu_id", "") == current_id:
			_selected_menu = m
	_refresh_ap()
	_build_tabs()
	_build_cards()
	_build_members()
	_refresh_detail()

func _refresh_ap() -> void:
	_available_ap = GameState.weekly_action_points - _other_slots_cost()
	var used := GameState.weekly_action_points - _available_ap + int(_find_menu(_pending[_slot]).get("ap_cost", 0))
	(_ap_chip.get_child(0) as Label).text = "AP %d / %d" % [used, GameState.weekly_action_points]

func _build_tabs() -> void:
	UITheme.clear(_tab_row)
	for i in _pending.size():
		var active := i == _slot
		var m := _find_menu(_pending[i])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 50)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		var bg := Color("#fff3d6") if active else Color.WHITE
		var border := UITheme.ORANGE if active else Color("#9fb3c8")
		btn.add_theme_stylebox_override("normal", UITheme.box(bg, 10, border, 4 if active else 2, 4))
		btn.add_theme_stylebox_override("hover", UITheme.box(bg.darkened(0.03), 10, border, 4 if active else 2, 4))
		btn.add_theme_stylebox_override("pressed", UITheme.box(bg.darkened(0.08), 10, border, 4 if active else 2, 4))
		btn.pressed.connect(_select_slot.bind(i))
		var vb := VBoxContainer.new()
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 0)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(vb)
		var head := UITheme.label(("G%d 👥%d人" if _pending.size() >= 3 else "グループ%d  👥%d人") % [i + 1, GameState.practice_group_members(i).size()], 11, UITheme.MUTED)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(head)
		var name_lbl := UITheme.label(m.get("name", "未使用"), 14, UITheme.INK if not m.is_empty() else UITheme.MUTED)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(name_lbl)
		_tab_row.add_child(btn)

# 未使用 ＋ 今週のメニュー（毎週抽選、解放済みのみ）＋ 休息
func _all_menus() -> Array:
	var menus: Array = [_EMPTY_MENU]
	for id in GameState.weekly_menu_ids:
		var m := _find_menu(id)
		if not m.is_empty():
			menus.append(m)
	var rest := _find_menu("rest")
	if not rest.is_empty():
		menus.append(rest)
	return menus

func _other_slots_cost() -> int:
	var cost := 0
	for i in _pending.size():
		if i == _slot:
			continue
		var m := _find_menu(_pending[i])
		var c: int = m.get("ap_cost", 0)
		cost += c
	return cost

func _find_menu(id: String) -> Dictionary:
	if id.is_empty():
		return {}
	for m in DataLoader.get_practice_menus():
		if m.get("menu_id", "") == id:
			return m
	return {}

func _build_cards() -> void:
	UITheme.clear(_grid)
	for m in _all_menus():
		_grid.add_child(_make_card(m))

# ── 個別休憩（タップした選手は今週の練習を休んで回復する） ─────────────

func _build_members() -> void:
	UITheme.clear(_members_box)
	var resting := GameState.player_team.roster.filter(func(p: PlayerData): return p.practice_rest).size()
	_members_box.add_child(UITheme.section("個別に休憩（%d人）" % resting, true))
	var hint := UITheme.label("選手をタップすると今週の練習を休んでスタミナを回復します（もう一度タップで解除）", 11, Color.WHITE)
	hint.add_theme_color_override("font_outline_color", UITheme.INK)
	hint.add_theme_constant_override("outline_size", 4)
	hint.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_members_box.add_child(hint)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	_members_box.add_child(grid)
	var roster: Array = GameState.player_team.roster.duplicate()
	# スタメン（先発6人とリベロ）を先頭に、そのあとは学年の高い順
	var team := GameState.player_team
	var is_starter := func(p: PlayerData) -> bool:
		return p.player_id in team.starting_rotation or p.player_id == team.libero_id
	roster.sort_custom(func(a: PlayerData, b: PlayerData):
		var sa: bool = is_starter.call(a)
		var sb: bool = is_starter.call(b)
		if sa != sb:
			return sa
		return a.year > b.year if a.year != b.year else a.position < b.position)
	for p: PlayerData in roster:
		grid.add_child(_member_button(p, is_starter.call(p)))

func _member_button(p: PlayerData, starter: bool = false) -> Button:
	var resting := p.practice_rest
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 52)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.disabled = p.is_injured
	var bg := Color("#ffe3ee") if resting else Color.WHITE
	var border := Color("#d6336c") if resting else Color("#b7bfca")
	btn.add_theme_stylebox_override("normal", UITheme.box(bg, 8, border, 3 if resting else 1, 4))
	btn.add_theme_stylebox_override("hover", UITheme.box(bg.darkened(0.03), 8, border, 3 if resting else 1, 4))
	btn.add_theme_stylebox_override("pressed", UITheme.box(bg.darkened(0.08), 8, border, 3 if resting else 1, 4))
	btn.add_theme_stylebox_override("disabled", UITheme.box(Color("#e3e8ee"), 8, Color("#b7bfca"), 1, 4))
	btn.pressed.connect(_on_member_toggled.bind(p))
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	hb.add_theme_constant_override("separation", 4)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)
	var av := UITheme.avatar(p.position, 26)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(av)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(col)
	var name_lbl := UITheme.label("%s%s %d年" % ["★" if starter else "", p.full_name, p.year], 12, UITheme.INK)
	name_lbl.clip_text = true
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(name_lbl)

	var st_lbl := UITheme.label("スタミナ %d/%d" % [p.current_stamina, p.stamina], 10, p.stamina_color().darkened(0.2))
	st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(st_lbl)
	if p.is_injured:
		hb.add_child(UITheme.chip("負傷", Color("#e8453c"), Color.WHITE, 9))
	elif resting:
		hb.add_child(UITheme.chip("🌙休憩", Color("#d6336c"), Color.WHITE, 9))
	else:
		hb.add_child(UITheme.chip("G%d" % (p.practice_group + 1), UITheme.MUTED, Color.WHITE, 9))
	return btn

func _on_member_toggled(p: PlayerData) -> void:
	p.practice_rest = not p.practice_rest
	_build_members()


func _unlocked(menu: Dictionary) -> bool:
	var min_rep: int = menu.get("min_rep", 0)
	return GameState.player_team.reputation() >= min_rep

func _make_card(menu: Dictionary) -> Button:
	var ap_cost: int = menu.get("ap_cost", 0)
	var st: int = menu.get("stamina_cost", 0)
	var cat: String = menu.get("category", "")
	var unlocked := _unlocked(menu)
	var can_afford := ap_cost <= _available_ap and unlocked
	var selected: bool = not _selected_menu.is_empty() and menu.get("menu_id", "") == _selected_menu.get("menu_id", "-")
	var col: Color = UITheme.cat_color(cat)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 122)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.disabled = not can_afford
	var border := UITheme.ORANGE if selected else col
	var bw := 4 if selected else 2
	var bg := Color("#fff3d6") if selected else Color.WHITE
	btn.add_theme_stylebox_override("normal", UITheme.box(bg, 10, border, bw, 8))
	btn.add_theme_stylebox_override("hover", UITheme.box(bg.darkened(0.03), 10, border, bw, 8))
	btn.add_theme_stylebox_override("pressed", UITheme.box(bg.darkened(0.08), 10, border, bw, 8))
	btn.add_theme_stylebox_override("disabled", UITheme.box(Color("#e3e8ee"), 10, Color("#b7bfca"), 2, 8))
	btn.pressed.connect(_on_card_selected.bind(menu))

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top)
	var icon := UITheme.label("🔒" if not unlocked else UITheme.cat_icon(cat), 20, UITheme.INK)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(icon)
	top.add_child(UITheme.chip(UITheme.cat_name(cat), col if can_afford else UITheme.MUTED, Color.WHITE, 10))
	var tier: int = menu.get("tier", 1)
	if cat != "none" and cat != "rest":
		top.add_child(UITheme.chip(TIER_NAME.get(tier, ""), UITheme.INK if can_afford else UITheme.MUTED, Color.WHITE, 10))
	if menu.get("menu_id", "") == GameState.bonus_menu_id:
		var bonus := UITheme.chip("★おすすめ ×1.5", UITheme.GOLD, UITheme.INK, 10)
		vb.add_child(bonus)
		bonus.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	var name_lbl := UITheme.label(menu.get("name", ""), 14, UITheme.INK if can_afford else UITheme.MUTED)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_lbl)

	var cost := HBoxContainer.new()
	cost.add_theme_constant_override("separation", 4)
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(cost)
	if not unlocked:
		var min_rep: int = menu.get("min_rep", 0)
		cost.add_child(UITheme.chip("評判「%s」で解放" % TeamData.REPUTATION_NAMES[min_rep], UITheme.MUTED, Color.WHITE, 10))
		return btn
	cost.add_child(UITheme.chip("AP %d" % ap_cost, Color("#ffd34d") if can_afford else UITheme.TRACK, UITheme.INK, 10))
	if cat != "none":
		cost.add_child(UITheme.chip("スタミナ %+d" % -st, Color("#e8453c") if st > 0 else Color("#27ae60"), Color.WHITE, 10))
	return btn

func _on_card_selected(menu: Dictionary) -> void:
	_selected_menu = menu
	_pending[_slot] = menu.get("menu_id", "")
	_refresh_ap()
	_build_tabs()
	_build_cards()
	_refresh_detail()

func _refresh_detail() -> void:
	UITheme.clear(_cost_row)
	_set_btn.disabled = not _can_apply()
	if _selected_menu.is_empty():
		_name_lbl.text = "メニューを選んでください"
		_desc_lbl.text = ""
		return
	_name_lbl.text = _selected_menu.get("name", "")
	_desc_lbl.text = _selected_menu.get("description_ja", "")
	var params: Array = _selected_menu.get("params", [])
	for key in params:
		for s in UITheme.STAT_DEFS:
			if s[0] == key:
				_cost_row.add_child(UITheme.chip("▲ %s" % s[1], s[3], Color.WHITE, 11))

## 全グループの合計APが予算内で、選んだメニューがすべて解放済みなら設定できる
func _can_apply() -> bool:
	var total := 0
	for id in _pending:
		var m := _find_menu(id)
		if not m.is_empty() and not _unlocked(m):
			return false
		total += int(m.get("ap_cost", 0))
	return total <= GameState.weekly_action_points

func _on_execute() -> void:
	if not _can_apply():
		return
	GameState.practice_slots.assign(_pending)
	SceneManager.go_back()
