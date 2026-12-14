extends Control

const SLOT_LABELS := ["①", "②", "③", "④", "⑤", "⑥", "Li"]
# 5-1システムの基本配置（①にセッター）。ローテを回すと担当も選手と一緒に移動する
const BASE_POS := ["Se", "OH", "MB", "OP", "OH", "MB"]
const LIBERO := 6
# コート上の並び（ネット側が前衛）: 前衛 ④③② / 後衛 ⑤⑥①
const FRONT_ROW := [3, 2, 1]
const BACK_ROW := [4, 5, 0]
const C_LIBERO := Color("#6a1a9a")

var _lineup: Array[String] = []
var _offset: int = 0
var _court_rows: VBoxContainer
var _selected_slot: int = -1
var _selected_pid: String = ""

var _status_chip: PanelContainer
var _hint_lbl: Label
var _front: HBoxContainer
var _back: HBoxContainer
var _libero_row: HBoxContainer
var _bench_card: PanelContainer
var _bench_scroll: ScrollContainer
var _bench_grid: GridContainer

func _ready() -> void:
	var team := GameState.player_team
	_lineup.resize(7)
	_lineup.fill("")
	for i in mini(team.starting_rotation.size(), 6):
		_lineup[i] = team.starting_rotation[i]
	if not team.libero_id.is_empty() and not team.libero_id in _lineup:
		_lineup[LIBERO] = team.libero_id
	_offset = posmod(team.rotation_offset, 6)

	var v := UITheme.screen(self, "スターティング編成", SceneManager.go_back)
	var right: HBoxContainer = v.get_meta("header_right")
	_status_chip = UITheme.chip("", UITheme.MUTED, Color.WHITE, 12)
	right.add_child(_status_chip)

	_hint_lbl = UITheme.label("", 11, Color.WHITE)
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.add_theme_color_override("font_outline_color", UITheme.INK)
	_hint_lbl.add_theme_constant_override("outline_size", 4)
	v.add_child(_hint_lbl)

	# コート
	var court := PanelContainer.new()
	court.add_theme_stylebox_override("panel", UITheme.box(Color("#e09838"), 12, Color.WHITE, 3, 8))
	v.add_child(court)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	court.add_child(cv)
	var net := HBoxContainer.new()
	net.add_theme_constant_override("separation", 6)
	cv.add_child(net)
	var net_line := ColorRect.new()
	net_line.color = Color.WHITE
	net_line.custom_minimum_size = Vector2(0, 4)
	net_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	net_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	net.add_child(net_line)
	net.add_child(UITheme.chip("ネット", UITheme.INK, Color.WHITE, 10))
	var net_line2 := ColorRect.new()
	net_line2.color = Color.WHITE
	net_line2.custom_minimum_size = Vector2(0, 4)
	net_line2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	net_line2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	net.add_child(net_line2)
	_court_rows = VBoxContainer.new()
	_court_rows.add_theme_constant_override("separation", 6)
	cv.add_child(_court_rows)
	_front = _row()
	_court_rows.add_child(_front)
	_back = _row()
	_court_rows.add_child(_back)

	var rot_row := HBoxContainer.new()
	rot_row.add_theme_constant_override("separation", 6)
	cv.add_child(rot_row)
	var serve := UITheme.chip("🏐 ①の選手からサーブ", UITheme.INK, Color.WHITE, 11)
	serve.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rot_row.add_child(serve)
	var undo := UITheme.button("↺", "secondary", 40, 18)
	undo.custom_minimum_size = Vector2(44, 40)
	undo.pressed.connect(_rotate.bind(-1))
	rot_row.add_child(undo)
	var rot := UITheme.button("↻ ローテを回す", "dark", 40, 14)
	rot.pressed.connect(_rotate.bind(1))
	rot_row.add_child(rot)

	# リベロ
	var lib_card := UITheme.card(6, UITheme.PAPER, C_LIBERO, 3)
	v.add_child(lib_card)
	_libero_row = HBoxContainer.new()
	_libero_row.add_theme_constant_override("separation", 8)
	lib_card.add_child(_libero_row)

	# ベンチ
	_bench_card = UITheme.card(8)
	_bench_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_set_drop_target(_bench_card, -1)
	v.add_child(_bench_card)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	_bench_card.add_child(bv)
	bv.add_child(UITheme.section("ベンチ（ドラッグしてコートへ）"))
	_bench_scroll = UITheme.drag_scroll()
	_bench_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_set_drop_target(_bench_scroll, -1)
	bv.add_child(_bench_scroll)
	_bench_grid = GridContainer.new()
	_bench_grid.columns = 3
	_bench_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bench_grid.add_theme_constant_override("h_separation", 5)
	_bench_grid.add_theme_constant_override("v_separation", 5)
	_set_drop_target(_bench_grid, -1)
	_bench_scroll.add_child(_bench_grid)

	_build()

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and is_inside_tree() and _bench_grid != null:
		call_deferred("_build")

func _slot_pos(i: int) -> String:
	if i == LIBERO:
		return "Li"
	return BASE_POS[(i + _offset) % 6]

# 時計回り（dir=1）: ②→① ③→② … ①→⑥。dir=-1 で1つ戻す
func _rotate(dir: int) -> void:
	var old := _lineup.duplicate()
	for i in 6:
		_lineup[i] = old[posmod(i + dir, 6)]
	_offset = posmod(_offset + dir, 6)
	_selected_slot = -1
	_selected_pid = ""
	_build()
	_court_rows.modulate.a = 0.3
	create_tween().tween_property(_court_rows, "modulate:a", 1.0, 0.25)

func _row() -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	return hb

# ── 表示 ───────────────────────────────────────────────────────────

func _build() -> void:
	UITheme.clear(_front)
	UITheme.clear(_back)
	UITheme.clear(_libero_row)
	UITheme.clear(_bench_grid)

	for i in FRONT_ROW:
		_front.add_child(_slot_button(i))
	for i in BACK_ROW:
		_back.add_child(_slot_button(i))

	var lib_info := VBoxContainer.new()
	lib_info.custom_minimum_size = Vector2(96, 0)
	lib_info.alignment = BoxContainer.ALIGNMENT_CENTER
	_libero_row.add_child(lib_info)
	lib_info.add_child(UITheme.chip("リベロ", C_LIBERO, Color.WHITE, 13))
	var lib_note := UITheme.label("Liの選手のみ", 10, UITheme.MUTED)
	lib_info.add_child(lib_note)
	_libero_row.add_child(_slot_button(LIBERO))

	# ベンチはポジション順、同じポジションなら総合が高い順に並べる
	var bench: Array = GameState.player_team.roster.filter(func(p: PlayerData): return not p.player_id in _lineup)
	var pos_order := ["Se", "OH", "MB", "OP", "Li"]
	bench.sort_custom(func(a: PlayerData, b: PlayerData):
		if a.position != b.position:
			return pos_order.find(a.position) < pos_order.find(b.position)
		return a.get_overall() > b.get_overall())
	for p: PlayerData in bench:
		_bench_grid.add_child(_bench_token(p))

	_apply()

## 総合値（全能力の平均）を数値とランクで示す
func _strength_row(p: PlayerData, font_size: int) -> HBoxContainer:
	var score := float(p.get_overall())
	var letter := UITheme.grade_letter(score)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 3)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var val := UITheme.label(str(roundi(score)), font_size, UITheme.grade_color(letter).darkened(0.25))
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(val)
	var g := UITheme.grade_chip(score, 9)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(g)
	return hb

## 9能力を3×3で全部見せる（得意能力は濃い字）
func _param_grid(p: PlayerData) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 0)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s in UITheme.STAT_DEFS:
		var val: int = p.get(s[0])
		var col: Color = (s[3] as Color).darkened(0.25) if p.is_strong_param(s[0]) else UITheme.MUTED
		var l := UITheme.label("%s%d" % [s[2], val], 9, col)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(l)
	return grid

func _slot_button(i: int) -> Button:
	var pid: String = _lineup[i]
	var p: PlayerData = null
	if not pid.is_empty():
		p = GameState.player_team.get_player_by_id(pid)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 94)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var kind := "accent" if _selected_slot == i else "secondary"
	UITheme.style_button(btn, kind, 12)
	if p == null:
		var empty_bg := Color("#fff3d6") if _selected_slot == i else Color(1, 1, 1, 0.55)
		var border := C_LIBERO if i == LIBERO else UITheme.INK
		btn.add_theme_stylebox_override("normal", UITheme.box(empty_bg, 10, border, 2, 4))
		btn.add_theme_stylebox_override("hover", UITheme.box(Color(1, 1, 1, 0.75), 10, border, 2, 4))
	btn.pressed.connect(_on_slot_pressed.bind(i))
	_set_drop_target(btn, i)
	if p:
		btn.set_drag_forwarding(_drag_data.bind(pid, i), _can_drop.bind(i), _drop.bind(i))

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)
	var slot_pos := _slot_pos(i)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 3)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)
	if i != LIBERO:
		var no := UITheme.label(SLOT_LABELS[i], 11, UITheme.MUTED)
		no.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(no)
	if p == null:
		head.add_child(UITheme.chip(slot_pos, UITheme.POS_COLOR.get(slot_pos, UITheme.MUTED), Color.WHITE, 10))
		var ghost := UITheme.avatar(slot_pos, 30)
		ghost.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ghost.modulate = Color(1, 1, 1, 0.3)
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(ghost)
		var hint := UITheme.label(UITheme.POS_NAME.get(slot_pos, slot_pos), 10, UITheme.MUTED)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(hint)
	else:
		# ポジションの丸は小さく端に置き、能力を全部見せる
		var av := UITheme.avatar(p.position, 22)
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(av)
		var n := UITheme.label(p.nickname, 12, UITheme.INK)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(n)
		vb.add_child(_strength_row(p, 14))
		vb.add_child(_param_grid(p))
	return btn

func _bench_token(p: PlayerData) -> Button:
	var selected := _selected_pid == p.player_id
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 90)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(btn, "accent" if selected else "secondary", 11)
	btn.set_meta("drag_item", true)
	btn.pressed.connect(_on_token_pressed.bind(p.player_id))
	# 長押しするとドラッグできる合図（少し明るくなる）。すぐ動かすとリストがスクロールする
	btn.button_down.connect(_arm_hold.bind(btn))
	btn.button_up.connect(func(): btn.modulate = Color.WHITE)
	btn.set_drag_forwarding(_drag_data.bind(p.player_id, -1), _can_drop.bind(-1), _drop.bind(-1))

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 3)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)
	var av := UITheme.avatar(p.position, 22)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(av)
	var n := UITheme.label(p.nickname, 11, UITheme.INK)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.clip_text = true
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(n)
	vb.add_child(_strength_row(p, 14))
	vb.add_child(_param_grid(p))
	return btn

# ── ドラッグ＆ドロップ ─────────────────────────────────────────────

func _arm_hold(btn: Button) -> void:
	await get_tree().create_timer(UITheme.DRAG_SCROLL.HOLD_MS / 1000.0).timeout
	if is_instance_valid(btn) and btn.button_pressed:
		btn.modulate = Color(1.0, 1.0, 0.8)

func _set_drop_target(c: Control, slot: int) -> void:
	c.set_drag_forwarding(Callable(), _can_drop.bind(slot), _drop.bind(slot))

func _drag_data(_at: Vector2, pid: String, from_slot: int) -> Variant:
	var p := GameState.player_team.get_player_by_id(pid)
	if p == null:
		return null
	var preview := UITheme.avatar(p.position, 52)
	preview.modulate = Color(1, 1, 1, 0.85)
	var holder := Control.new()
	holder.add_child(preview)
	preview.position = Vector2(-26, -26)
	set_drag_preview(holder)
	return {"pid": pid, "from": from_slot}

func _can_drop(_at: Vector2, data: Variant, to_slot: int) -> bool:
	if not (data is Dictionary) or not data.has("pid"):
		return false
	var pid: String = data["pid"]
	var from_slot: int = data["from"]
	if to_slot == -1:
		return from_slot != -1
	if from_slot == to_slot:
		return false
	if not _fits(pid, to_slot):
		return false
	# 入れ替え先にいた選手が元の枠に入れるか
	if from_slot >= 0:
		return _fits(_lineup[to_slot], from_slot)
	return true

func _drop(_at: Vector2, data: Variant, to_slot: int) -> void:
	var pid: String = data["pid"]
	var from_slot: int = data["from"]
	_place(pid, from_slot, to_slot)

func _fits(pid: String, slot: int) -> bool:
	if slot != LIBERO or pid.is_empty():
		return true
	var p := GameState.player_team.get_player_by_id(pid)
	return p != null and p.position == "Li"

func _place(pid: String, from_slot: int, to_slot: int) -> void:
	if to_slot == -1:
		_lineup[from_slot] = ""
	elif from_slot == -1:
		_lineup[to_slot] = pid
	else:
		var other: String = _lineup[to_slot]
		_lineup[to_slot] = pid
		_lineup[from_slot] = other
	_selected_slot = -1
	_selected_pid = ""
	call_deferred("_build")

# ── タップ操作 ─────────────────────────────────────────────────────

func _on_slot_pressed(slot: int) -> void:
	if not _selected_pid.is_empty():
		if _fits(_selected_pid, slot):
			_place(_selected_pid, -1, slot)
		else:
			_flash_hint("リベロ枠にはLiの選手しか入れられません")
		return
	if _selected_slot == -1:
		_selected_slot = slot
	elif _selected_slot == slot:
		_selected_slot = -1
	else:
		var from := _selected_slot
		if _fits(_lineup[from], slot) and _fits(_lineup[slot], from):
			_place(_lineup[from], from, slot)
			return
		_flash_hint("リベロ枠にはLiの選手しか入れられません")
		_selected_slot = -1
	_build()

func _on_token_pressed(pid: String) -> void:
	if _selected_slot >= 0:
		if _fits(pid, _selected_slot):
			_place(pid, -1, _selected_slot)
		else:
			_flash_hint("リベロ枠にはLiの選手しか入れられません")
		return
	_selected_pid = "" if _selected_pid == pid else pid
	_build()

func _flash_hint(text: String) -> void:
	_hint_lbl.text = text
	_hint_lbl.add_theme_color_override("font_color", Color("#ffd34d"))

# ── 保存 ───────────────────────────────────────────────────────────

func _apply() -> void:
	var team := GameState.player_team
	var filled := 0
	for i in 6:
		if not _lineup[i].is_empty():
			filled += 1
	team.libero_id = _lineup[LIBERO]
	team.rotation_offset = _offset
	if filled == 6:
		team.starting_rotation.clear()
		for i in 6:
			team.starting_rotation.append(_lineup[i])
		_set_status("保存済み ✓", Color("#27ae60"))
	else:
		_set_status("あと%d人" % (6 - filled), Color("#e8453c"))

	_hint_lbl.remove_theme_color_override("font_color")
	_hint_lbl.add_theme_color_override("font_color", Color.WHITE)
	if not _selected_pid.is_empty():
		_hint_lbl.text = "入れる枠をタップ（またはドラッグ）"
	elif _selected_slot >= 0:
		_hint_lbl.text = "%s に入れる選手をタップ、または入れ替える枠をタップ" % SLOT_LABELS[_selected_slot]
	else:
		_hint_lbl.text = "選手をドラッグして枠へ ／ 枠どうしで入れ替え ／ ベンチへ戻す"

func _set_status(text: String, col: Color) -> void:
	_status_chip.add_theme_stylebox_override("panel", UITheme.box(col, 6, Color(0, 0, 0, 0), 0, 4))
	(_status_chip.get_child(0) as Label).text = text
