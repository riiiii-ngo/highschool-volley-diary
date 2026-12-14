extends Control

const PHASE_JP := {
	"recruitment": "勧誘期", "interhi": "インターハイ", "summer_camp": "夏合宿",
	"qualifier": "春高予選", "nationals": "春高", "offseason": "オフ",
}
const PHASE_COLOR := {
	"recruitment": Color("#2f9e6e"), "interhi": Color("#e8453c"), "summer_camp": Color("#f2994a"),
	"qualifier": Color("#2f80ed"), "nationals": Color("#c9a227"), "offseason": Color("#6b7c93"),
}
const PHASE_GOAL := {
	"recruitment": "新入部員を勧誘してチームを固めよう",
	"interhi": "インターハイ予選に向けてチームを強化",
	"summer_camp": "夏合宿で一気にレベルアップ",
	"qualifier": "春高予選を勝ち抜こう",
	"nationals": "いよいよ春高本番！",
	"offseason": "新チームの土台を作ろう",
}
const C_INK := Color("#1b2a3f")
const C_MUTED := Color("#6b7c93")

var _training: TrainingSystem = TrainingSystem.new()
var _advance_after_popup: bool = false
var _shown_event: CalendarEvent = null  # 表示中のイベントポップアップ

var _ui: Control
var _school_lbl: Label
var _year_lbl: Label
var _date_lbl: Label
var _rep_chip: PanelContainer
var _phase_chip: PanelContainer
var _phase_lbl: Label
var _ap_lbl: Label
var _coin_lbl: Label
var _grade_row: HBoxContainer
var _mission_lbl: Label
var _ap_use_lbl: Label
var _hint_lbl: Label
var _practice_row: HBoxContainer
var _nav_match: Button
var _nav_scout: Button

func _ready() -> void:
	EventBus.week_advanced.connect(_on_week_advanced)
	EventBus.overlay_popped.connect(_on_overlay_popped)
	EventBus.random_event_triggered.connect(_on_random_event)
	_build_ui()
	_place_court_players()
	_refresh()
	_show_next_pending_event()

# ── コート上の部員（サーブ練習の風景） ─────────────────────────────

const C_JERSEY := Color("#d63a2f")
const C_JERSEY_LIBERO := Color("#f2c230")
const C_BIB := Color("#2f80ed")
const SERVERS_PER_END := 6

## 部員を両エンドの後ろに交互に振り分け、それぞれサーブを打たせる
## スタメンは赤、リベロは黄、それ以外はビブス（青）
func _place_court_players() -> void:
	var court := $CourtBg
	var team := GameState.player_team
	if team == null:
		return
	court.clear_players()
	var drill := ServeDrill.new()
	add_child(drill)
	drill.setup(court)
	var ends: Array = [[], []]
	var members := team.get_active_players()
	for i in mini(members.size(), SERVERS_PER_END * 2):
		ends[i % 2].append(members[i])
	for e in 2:
		var side: float = 1.0 if e == 0 else -1.0
		var group: Array = ends[e]
		for j in group.size():
			var p: PlayerData = group[j]
			# エンドラインの幅いっぱいに等間隔で並べる
			var x := lerpf(-3.8, 3.8, (j + 0.5) / group.size()) + randf_range(-0.2, 0.2)
			var col := C_BIB
			if team.libero_id == p.player_id:
				col = C_JERSEY_LIBERO
			elif team.starting_rotation.has(p.player_id):
				col = C_JERSEY
			drill.add_server(p.height_cm / 100.0, col, side, x)

# ── UI構築 ─────────────────────────────────────────────────────────

func _build_ui() -> void:
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UILayer.add_child(_ui)
	_build_top_panel()
	_build_mission_bar()
	_build_practice_panel()
	_build_nav_bar()

func _build_top_panel() -> void:
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _box(Color("#f5f8fc"), 10, C_INK, 2, 0))
	_place_top(top, 6, 112, 6)
	_ui.add_child(top)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 0)
	top.add_child(hbox)

	# 左: 年度・日付タグ
	var tag := PanelContainer.new()
	var tag_st := _box(Color("#22324a"), 0, Color(0, 0, 0, 0), 0, 6)
	tag_st.corner_radius_top_left = 8
	tag_st.corner_radius_bottom_left = 8
	tag.add_theme_stylebox_override("panel", tag_st)
	tag.custom_minimum_size = Vector2(98, 0)
	hbox.add_child(tag)

	var tag_v := VBoxContainer.new()
	tag_v.alignment = BoxContainer.ALIGNMENT_CENTER
	tag_v.add_theme_constant_override("separation", 3)
	tag.add_child(tag_v)

	_rep_chip = _chip("弱小", Color("#8e8e93"), Color.WHITE, 11)
	_rep_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tag_v.add_child(_rep_chip)
	_year_lbl = _label("1年目", 13, Color.WHITE)
	_year_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_v.add_child(_year_lbl)
	_date_lbl = _label("4月 第1週", 15, Color("#ffd34d"))
	_date_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_v.add_child(_date_lbl)
	_phase_chip = _chip("勧誘期", Color("#2f9e6e"), Color.WHITE, 10)
	_phase_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_phase_lbl = _phase_chip.get_child(0) as Label
	tag_v.add_child(_phase_chip)

	# 右: 学校情報
	var right := MarginContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("margin_left", 8)
	right.add_theme_constant_override("margin_right", 8)
	right.add_theme_constant_override("margin_top", 6)
	right.add_theme_constant_override("margin_bottom", 6)
	hbox.add_child(right)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 5)
	right.add_child(rv)

	var row1 := HBoxContainer.new()
	rv.add_child(row1)
	_school_lbl = _label("---", 18, C_INK)
	_school_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_school_lbl.clip_text = true
	row1.add_child(_school_lbl)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	rv.add_child(row2)
	_ap_lbl = _pill(row2, Color("#fff3d6"), Color("#a86a00"), "⚡ AP 5/5")
	_coin_lbl = _pill(row2, Color("#fdf1c7"), Color("#8a6a00"), "🪙 0")

	var grade_frame := PanelContainer.new()
	grade_frame.add_theme_stylebox_override("panel", _box(Color("#e6edf5"), 8, Color("#9fb3c8"), 1, 3))
	rv.add_child(grade_frame)
	_grade_row = HBoxContainer.new()
	_grade_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_grade_row.add_theme_constant_override("separation", 4)
	grade_frame.add_child(_grade_row)

func _build_mission_bar() -> void:
	var bar := Button.new()
	bar.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		bar.add_theme_stylebox_override(state, _box(Color(1, 1, 1, 0.9), 8, C_INK, 2, 4))
	_place_top(bar, 124, 34, 6)
	bar.pressed.connect(_show_next_pending_event)
	_ui.add_child(bar)

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(hb)

	var chip := _chip("今週の目標", C_INK, Color.WHITE, 11)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(chip)
	_mission_lbl = _label("", 12, C_INK)
	_mission_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mission_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mission_lbl.clip_text = true
	_mission_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_mission_lbl)

func _build_practice_panel() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.94), 12, C_INK, 2, 8))
	_place_bottom(panel, 84, 156, 6)
	_ui.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	panel.add_child(v)

	var header := HBoxContainer.new()
	v.add_child(header)
	header.add_child(_chip("今週の練習", C_INK, Color.WHITE, 12))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_ap_use_lbl = _pill(header, Color("#ffd34d"), C_INK, "AP 0 / 5")

	_hint_lbl = _label("↓ タップすると練習メニューを変更できます", 11, C_MUTED)
	v.add_child(_hint_lbl)

	_practice_row = HBoxContainer.new()
	_practice_row.add_theme_constant_override("separation", 6)
	_practice_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_practice_row)

func _build_nav_bar() -> void:
	var bar := PanelContainer.new()
	var st := _box(Color("#14233a"), 0, Color("#ff9f1a"), 0, 6)
	st.border_width_top = 3
	bar.add_theme_stylebox_override("panel", st)
	_place_bottom(bar, 0, 80, 0)
	_ui.add_child(bar)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	bar.add_child(hb)

	var practice := _nav_button(hb, "🏐", "練習", true)
	practice.pressed.connect(_open_practice_menu.bind(0))
	var team := _nav_button(hb, "👥", "チーム", false)
	team.pressed.connect(func(): SceneManager.go_to("res://scenes/team/TeamView.tscn"))
	_nav_match = _nav_button(hb, "⚔", "練習試合", false)
	_nav_match.pressed.connect(_on_scrimmage_pressed)
	_nav_scout = _nav_button(hb, "🔍", "スカウト", false)
	_nav_scout.pressed.connect(_on_scout_pressed)
	var shop := _nav_button(hb, "🛒", "ショップ", false)
	shop.pressed.connect(func(): SceneManager.go_to("res://scenes/shop/ShopView.tscn"))

func _nav_button(parent: Container, icon: String, text: String, active: bool) -> Button:
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 64)
	btn.focus_mode = Control.FOCUS_NONE
	var bg := Color("#2c4a73") if active else Color("#1e3350")
	var border := Color("#ffb020") if active else Color("#3a5a80")
	var bw := 2 if active else 1
	btn.add_theme_stylebox_override("normal", _box(bg, 10, border, bw, 2))
	btn.add_theme_stylebox_override("hover", _box(bg.lightened(0.12), 10, border, bw, 2))
	btn.add_theme_stylebox_override("pressed", _box(bg.darkened(0.2), 10, border, bw, 2))
	btn.add_theme_stylebox_override("disabled", _box(Color("#18263a"), 10, Color("#25364d"), 1, 2))
	parent.add_child(btn)

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)
	var icon_lbl := _label(icon, 22, Color.WHITE)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(icon_lbl)
	var text_lbl := _label(text, 10, Color("#ffd34d") if active else Color("#cfe0f2"))
	text_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(text_lbl)
	return btn

# ── 表示更新 ───────────────────────────────────────────────────────

func _refresh() -> void:
	var team := GameState.player_team
	if team == null:
		return
	var d: Dictionary = GameState.get_current_date()
	var phase: String = d.get("phase", "")

	_school_lbl.text = team.team_name
	_year_lbl.text = "%d年目" % GameState.current_year
	_date_lbl.text = "%d月 第%d週" % [GameState.current_month, GameState.current_week]
	_phase_lbl.text = PHASE_JP.get(phase, phase)
	var phase_col: Color = PHASE_COLOR.get(phase, C_MUTED)
	_phase_chip.add_theme_stylebox_override("panel", _chip_box(phase_col))
	_ap_lbl.text = "⚡ AP %d/%d" % [GameState.weekly_action_points, GameState.max_action_points()]
	_coin_lbl.text = "🪙 %d" % team.coins
	(_rep_chip.get_child(0) as Label).text = team.reputation_name()
	_rep_chip.add_theme_stylebox_override("panel", _chip_box(team.reputation_color()))
	_rebuild_grades(team)

	var has_tournament := not GameState.active_tournament_id.is_empty()
	var t_name := _tournament_name(GameState.active_tournament_id)

	if not GameState.pending_events.is_empty():
		_mission_lbl.text = "📌 %s（タップで確認）" % GameState.pending_events[0].title
	elif has_tournament:
		_mission_lbl.text = "🏆 今週は %s！" % t_name
	else:
		_mission_lbl.text = PHASE_GOAL.get(phase, "")

	_rebuild_practice_row(has_tournament, t_name)
	_nav_match.disabled = has_tournament
	_nav_scout.disabled = has_tournament

# チーム総合（スタメンの試合での強さ）・平均スタミナ・評判ポイント
func _rebuild_grades(team: TeamData) -> void:
	UITheme.clear(_grade_row)
	var strength := GameState.team_strength(team)
	_grade_row.add_child(_label("総合", 11, C_INK))
	_grade_row.add_child(UITheme.grade_chip(strength, 11))
	var ratio_sum := 0.0
	for p in team.roster:
		ratio_sum += p.stamina_ratio()
	var avg_ratio := ratio_sum / team.roster.size() if not team.roster.is_empty() else 0.0
	var st_col := Color("#27ae60") if avg_ratio >= 0.7 else (Color("#f2994a") if avg_ratio >= 0.4 else Color("#e8453c"))
	_grade_row.add_child(_label("  スタミナ", 11, C_INK))
	_grade_row.add_child(_chip("%d%%" % roundi(avg_ratio * 100), st_col, Color.WHITE, 11))
	_grade_row.add_child(_label("  評判", 11, C_INK))
	_grade_row.add_child(_chip("%dpt" % team.rep_points, team.reputation_color(), Color.WHITE, 11))

func _rebuild_practice_row(has_tournament: bool, t_name: String) -> void:
	for c in _practice_row.get_children():
		_practice_row.remove_child(c)
		c.queue_free()

	if has_tournament:
		_hint_lbl.text = "大会の週は練習できません。全力で挑もう！"
		_ap_use_lbl.text = "大会週"
		var tbtn := Button.new()
		tbtn.text = "🏆  %s に出場する" % t_name
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.add_theme_font_size_override("font_size", 17)
		tbtn.add_theme_color_override("font_color", Color("#3a2a00"))
		tbtn.add_theme_color_override("font_hover_color", Color("#3a2a00"))
		tbtn.add_theme_color_override("font_pressed_color", Color("#3a2a00"))
		tbtn.add_theme_stylebox_override("normal", _box(Color("#ffc928"), 10, Color("#b8860b"), 3, 6))
		tbtn.add_theme_stylebox_override("hover", _box(Color("#ffd75a"), 10, Color("#b8860b"), 3, 6))
		tbtn.add_theme_stylebox_override("pressed", _box(Color("#e6b000"), 10, Color("#b8860b"), 3, 6))
		tbtn.pressed.connect(_on_tournament_pressed)
		_practice_row.add_child(tbtn)
		return

	_hint_lbl.text = "↓ タップすると練習メニューを変更できます"
	var total_cost := 0
	var any := false
	for i in GameState.practice_slots.size():
		var menu := _find_menu(GameState.practice_slots[i])
		if not menu.is_empty():
			any = true
			var cost: int = menu.get("ap_cost", 0)
			total_cost += cost
		_practice_row.add_child(_make_slot_card(i, menu))

	var ap := GameState.weekly_action_points
	var over := total_cost > ap
	_ap_use_lbl.text = "AP %d / %d" % [total_cost, ap]
	_ap_use_lbl.add_theme_color_override("font_color", Color("#c0304a") if over else C_INK)

	var start := Button.new()
	var compact := GameState.practice_slots.size() >= 3
	start.text = "練習\n開始"
	start.custom_minimum_size = Vector2(64 if compact else 92, 0)
	start.focus_mode = Control.FOCUS_NONE
	start.add_theme_font_size_override("font_size", 16 if compact else 19)
	start.add_theme_stylebox_override("normal", _box(Color("#f0553a"), 10, Color("#a8321c"), 3, 4))
	start.add_theme_stylebox_override("hover", _box(Color("#ff6a4d"), 10, Color("#a8321c"), 3, 4))
	start.add_theme_stylebox_override("pressed", _box(Color("#cc3f27"), 10, Color("#a8321c"), 3, 4))
	start.add_theme_stylebox_override("disabled", _box(Color("#b7bfca"), 10, Color("#8a94a3"), 3, 4))
	start.disabled = over or not any
	start.pressed.connect(_on_start_practice)
	_practice_row.add_child(start)

func _make_slot_card(slot: int, menu: Dictionary) -> Button:
	var empty := menu.is_empty()
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	var bg := Color("#e9eef4") if empty else Color.WHITE
	var border := Color("#9fb3c8") if empty else Color("#2f80ed")
	btn.add_theme_stylebox_override("normal", _box(bg, 8, border, 2, 4))
	btn.add_theme_stylebox_override("hover", _box(bg.darkened(0.04), 8, border, 2, 4))
	btn.add_theme_stylebox_override("pressed", _box(bg.darkened(0.1), 8, border, 2, 4))
	btn.pressed.connect(_open_practice_menu.bind(slot))

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)

	if empty:
		var head := _chip("グループ%d" % (slot + 1), C_MUTED, Color.WHITE, 10)
		head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(head)
		var none := _label("未使用", 14, C_MUTED)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(none)
		return btn

	var cat: String = menu.get("category", "")
	var cat_chip := _chip(UITheme.cat_name(cat), UITheme.cat_color(cat), Color.WHITE, 10)
	cat_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(cat_chip)
	var is_bonus: bool = menu.get("menu_id", "") == GameState.bonus_menu_id
	var name_lbl := _label(("★" if is_bonus else "") + str(menu.get("name", "")), 13, Color("#b8860b") if is_bonus else C_INK)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	if GameState.practice_slots.size() >= 3:
		name_lbl.add_theme_font_size_override("font_size", 11)
	v.add_child(name_lbl)
	var cost: int = menu.get("ap_cost", 0)
	var st: int = menu.get("stamina_cost", 0)
	var n_members := GameState.practice_group_members(slot).filter(func(p: PlayerData): return not p.practice_rest).size()
	var compact := GameState.practice_slots.size() >= 3
	var cost_text := "👥%d人\nAP%d  スタ%+d" % [n_members, cost, -st] if compact else "👥%d人  AP%d  スタミナ%+d" % [n_members, cost, -st]
	var cost_lbl := _label(cost_text, 10, C_MUTED if n_members > 0 else Color("#c0304a"))
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cost_lbl)
	return btn

# ── 操作 ───────────────────────────────────────────────────────────

func _open_practice_menu(slot: int) -> void:
	if not GameState.active_tournament_id.is_empty():
		return
	GameState.editing_practice_slot = slot
	SceneManager.go_to("res://scenes/practice/PracticeMenuView.tscn")

func _on_start_practice() -> void:
	var team := GameState.player_team
	var menus: Array = []
	var all_results: Array = []
	var stamina_before := _total_stamina(team)
	# 個別に休む選手は練習せず、休息メニューと同じだけスタミナを回復する
	var rest_menu := _find_menu("rest")
	var rest_gain: int = -int(rest_menu.get("stamina_cost", -30))
	var resters: Array = team.roster.filter(func(p: PlayerData): return p.practice_rest)
	for p: PlayerData in resters:
		if not p.is_injured:
			p.recover_stamina(rest_gain)
	for i in GameState.practice_slots.size():
		var id: String = GameState.practice_slots[i]
		if id.is_empty():
			continue
		var members := GameState.practice_group_members(i).filter(func(p: PlayerData): return not p.practice_rest)
		if members.is_empty():
			continue
		var menu := _find_menu(id)
		var res: Dictionary = _training.execute_practice(id, team, members)
		if not res.get("success", false):
			continue
		menus.append(menu)
		var results: Array = res.get("results", [])
		all_results.append_array(results)
	for p: PlayerData in resters:
		p.practice_rest = false
	if menus.is_empty():
		return
	var active :=maxi(1, team.get_active_players().size())
	var stamina_delta := roundi(float(_total_stamina(team) - stamina_before) / active)

	_advance_after_popup = true
	var scene: PackedScene = load("res://scenes/practice/PracticeResultPopup.tscn")
	var popup = scene.instantiate()
	SceneManager.push_overlay_node(popup)
	popup.setup({
		"menus": menus,
		"results": all_results,
		"stamina_delta": stamina_delta,
	})

func _total_stamina(team: TeamData) -> int:
	var sum := 0
	for p in team.get_active_players():
		sum += p.current_stamina
	return sum

## オンライン対戦にする予定なので、今は「開発中」とだけ出す（試合は始めない）
func _on_scrimmage_pressed() -> void:
	var ev := CalendarEvent.new()
	ev.event_id = "online_match_wip"
	ev.title = "🚧 開発中"
	ev.description = "オンライン対戦（ほかのプレイヤーのチームと戦うモード）を開発中です。\nもうしばらくお待ちください。"
	ev.choices = [{"label": "閉じる", "action_id": "close", "consequence_preview": ""}]
	_push_popup(ev)

func _on_scout_pressed() -> void:
	SceneManager.go_to("res://scenes/recruitment/ScoutingView.tscn")

func _on_tournament_pressed() -> void:
	if GameState.player_team.starting_rotation.size() < 6:
		_show_rotation_warning()
		return
	SceneManager.go_to("res://scenes/tournament/TournamentBracket.tscn")

# ── イベント ───────────────────────────────────────────────────────

func _on_overlay_popped() -> void:
	# 選ばずに×（または戻る）で閉じたイベントは、すぐには開き直さない
	var dismissed := _shown_event != null and not _shown_event.resolved
	_shown_event = null
	if _advance_after_popup:
		_advance_after_popup = false
		GameState.advance_week()
		GameState.save_game()
	_refresh()
	if not dismissed:
		_show_next_pending_event()

func _show_next_pending_event() -> void:
	if GameState.pending_events.is_empty() or SceneManager.has_overlay():
		return
	_push_popup(GameState.pending_events[0])

func _push_popup(ev: CalendarEvent) -> void:
	var scene: PackedScene = load("res://scenes/calendar/EventDetailPopup.tscn")
	var popup = scene.instantiate()
	SceneManager.push_overlay_node(popup)
	popup.setup(ev)
	_shown_event = ev

func _on_random_event(event_data: Dictionary, _player_name: String) -> void:
	var ev := CalendarEvent.new()
	ev.event_id = "random_%d" % Time.get_unix_time_from_system()
	ev.title = event_data.get("title", "ランダムイベント")
	ev.description = event_data.get("description", "")
	ev.phase_tag = "summer_camp"
	ev.choices = [{"label": "了解", "action_id": "acknowledge", "consequence_preview": ""}]
	GameState.pending_events.append(ev)
	_show_next_pending_event()

func _show_rotation_warning() -> void:
	var ev := CalendarEvent.new()
	ev.event_id = "rotation_warning"
	ev.title = "スターティングメンバー未設定"
	ev.description = "試合に出るには6名のスターティングメンバーを設定してください。\nチーム確認 → フォーメーション編集 から設定できます。"
	ev.choices = [{"label": "チームを確認する", "action_id": "open_team", "consequence_preview": ""},
				  {"label": "あとで設定する", "action_id": "close", "consequence_preview": ""}]
	_push_popup(ev)

func _on_week_advanced(_date: Dictionary) -> void:
	_refresh()

# ── ヘルパー ───────────────────────────────────────────────────────

func _find_menu(id: String) -> Dictionary:
	if id.is_empty():
		return {}
	for m in DataLoader.get_practice_menus():
		if m.get("menu_id", "") == id:
			return m
	return {}

func _tournament_name(tid: String) -> String:
	if tid.is_empty():
		return ""
	for t in DataLoader.get_tournament_schedule():
		if t.get("tournament_id") == tid:
			return t.get("short_name", t.get("name", "大会"))
	return "大会"

func _place_top(c: Control, top: float, h: float, mx: float) -> void:
	c.anchor_left = 0.0
	c.anchor_right = 1.0
	c.anchor_top = 0.0
	c.anchor_bottom = 0.0
	c.offset_left = mx
	c.offset_right = -mx
	c.offset_top = top
	c.offset_bottom = top + h

func _place_bottom(c: Control, bottom: float, h: float, mx: float) -> void:
	c.anchor_left = 0.0
	c.anchor_right = 1.0
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = mx
	c.offset_right = -mx
	c.offset_top = -bottom - h
	c.offset_bottom = -bottom

func _box(bg: Color, radius: int, border_col: Color = Color(0, 0, 0, 0), border: int = 0, margin: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.border_width_left = border
	s.border_width_right = border
	s.border_width_top = border
	s.border_width_bottom = border
	s.border_color = border_col
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin
	s.content_margin_bottom = margin
	return s

func _chip_box(bg: Color) -> StyleBoxFlat:
	var s := _box(bg, 6, Color(0, 0, 0, 0), 0, 0)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	return s

func _chip(text: String, bg: Color, fg: Color, size: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _chip_box(bg))
	p.add_child(_label(text, size, fg))
	return p

func _pill(parent: Container, bg: Color, fg: Color, text: String) -> Label:
	var p := PanelContainer.new()
	var s := _box(bg, 10, Color(0, 0, 0, 0), 0, 0)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(p)
	var lbl := _label(text, 12, fg)
	p.add_child(lbl)
	return lbl

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
