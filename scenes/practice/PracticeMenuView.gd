extends Control

const _EMPTY_MENU := {
	"menu_id": "", "name": "未使用にする", "category": "none",
	"ap_cost": 0, "stamina_cost": 0, "params": [], "tier": 1, "min_rep": 0,
	"description_ja": "このグループでは練習を行いません。",
}
const TIER_NAME := {1: "基礎", 2: "強化", 3: "実戦"}

var _slot: int = 0
var _available_ap: int = 0
var _selected_menu: Dictionary = {}
var _grid: GridContainer
var _name_lbl: Label
var _desc_lbl: Label
var _cost_row: HBoxContainer
var _set_btn: Button

func _ready() -> void:
	_slot = GameState.editing_practice_slot
	_available_ap = GameState.weekly_action_points - _other_slots_cost()

	var v := UITheme.screen(self, "練習メニュー（グループ%d）" % (_slot + 1), SceneManager.go_back)
	var right: HBoxContainer = v.get_meta("header_right")
	right.add_child(UITheme.chip("残AP %d" % _available_ap, Color("#ffd34d"), UITheme.INK, 13))

	var info := UITheme.label("今週の練習メニュー（毎週入れ替わります）", 12, Color.WHITE)
	info.add_theme_color_override("font_outline_color", UITheme.INK)
	info.add_theme_constant_override("outline_size", 4)
	v.add_child(info)

	var scroll := UITheme.drag_scroll()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_grid)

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
	_set_btn = UITheme.button("✔  グループ%dに設定する" % (_slot + 1), "primary", 52, 17)
	_set_btn.disabled = true
	_set_btn.pressed.connect(_on_execute)
	dv.add_child(_set_btn)

	var current_id: String = GameState.practice_slots[_slot]
	for m in _all_menus():
		var mid: String = m.get("menu_id", "")
		if mid == current_id:
			_selected_menu = m
	_build_cards()
	_refresh_detail()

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
	for i in GameState.practice_slots.size():
		if i == _slot:
			continue
		var m := _find_menu(GameState.practice_slots[i])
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
	_build_cards()
	_refresh_detail()

func _refresh_detail() -> void:
	UITheme.clear(_cost_row)
	if _selected_menu.is_empty():
		_set_btn.disabled = true
		return
	_name_lbl.text = _selected_menu.get("name", "")
	_desc_lbl.text = _selected_menu.get("description_ja", "")
	var params: Array = _selected_menu.get("params", [])
	for key in params:
		for s in UITheme.STAT_DEFS:
			if s[0] == key:
				_cost_row.add_child(UITheme.chip("▲ %s" % s[1], s[3], Color.WHITE, 11))
	var ap_cost: int = _selected_menu.get("ap_cost", 0)
	_set_btn.disabled = ap_cost > _available_ap or not _unlocked(_selected_menu)

func _on_execute() -> void:
	if _selected_menu.is_empty():
		return
	GameState.practice_slots[_slot] = _selected_menu.get("menu_id", "")
	SceneManager.go_back()
