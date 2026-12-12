extends Control

signal substitution_made(out_id: String, in_id: String)

var _selected_out_id: String = ""
var _title_lbl: Label
var _court: VBoxContainer
var _bench: VBoxContainer
var _hint: Label

func _ready() -> void:
	var v := UITheme.modal(self, "選手交代")
	_title_lbl = v.get_meta("title_label")
	_hint = UITheme.label("", 12, UITheme.MUTED)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_hint)
	v.add_child(UITheme.section("コート"))
	_court = UITheme.scroll_list(v, 4)
	v.add_child(UITheme.section("ベンチ"))
	_bench = UITheme.scroll_list(v, 4)
	var cancel := UITheme.button("キャンセル", "secondary", 48, 15)
	cancel.pressed.connect(func(): SceneManager.pop_overlay())
	v.add_child(cancel)
	_build()
	UITheme.pop_in(v.get_meta("card"))

func _build() -> void:
	var state := GameState.active_match
	var team := GameState.player_team
	_title_lbl.text = "選手交代（残%d回）" % (6 - state.home_subs_used)
	_hint.text = "ベンチから入れる選手を選んでください" if not _selected_out_id.is_empty() else "下げる選手を選んでください"
	UITheme.clear(_court)
	UITheme.clear(_bench)

	var subbed_out: Array = []
	for s in state.home_substitutions:
		subbed_out.append(s.get("out", ""))

	for pid in team.starting_rotation:
		if pid in subbed_out:
			continue
		var p := team.get_player_by_id(pid)
		if p:
			_court.add_child(_row(p, true))

	for p in team.roster:
		if p.player_id in team.starting_rotation or p.player_id in subbed_out:
			continue
		_bench.add_child(_row(p, false))

func _row(p: PlayerData, on_court: bool) -> Control:
	var selected := on_court and _selected_out_id == p.player_id
	var card := UITheme.card(6, Color("#fff3d6") if selected else Color.WHITE, Color("#ffb020") if selected else UITheme.LINE, 2)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	card.add_child(hb)
	hb.add_child(UITheme.avatar(p.position, 34))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	hb.add_child(info)
	info.add_child(UITheme.label(p.full_name, 13, UITheme.INK))
	info.add_child(UITheme.label("総合 %d %s  体力 %d/%d" % [p.get_overall(), UITheme.grade_letter(p.get_overall()), p.current_stamina, p.stamina], 10, p.stamina_color()))
	if on_court:
		var out_btn := UITheme.button("OUT", "accent" if selected else "secondary", 34, 12)
		out_btn.custom_minimum_size = Vector2(58, 34)
		out_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		out_btn.pressed.connect(_on_select_out.bind(p.player_id))
		hb.add_child(out_btn)
	elif not _selected_out_id.is_empty():
		var in_btn := UITheme.button("IN", "success", 34, 12)
		in_btn.custom_minimum_size = Vector2(58, 34)
		in_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		in_btn.pressed.connect(_on_confirm_sub.bind(p.player_id))
		hb.add_child(in_btn)
	return card

func _on_select_out(pid: String) -> void:
	_selected_out_id = "" if _selected_out_id == pid else pid
	_build()

func _on_confirm_sub(in_id: String) -> void:
	if _selected_out_id.is_empty():
		return
	var state := GameState.active_match
	state.home_subs_used += 1
	state.home_substitutions.append({"out": _selected_out_id, "in": in_id, "set": state.current_set})
	var rotation := GameState.player_team.starting_rotation
	var idx := rotation.find(_selected_out_id)
	if idx >= 0:
		rotation[idx] = in_id
	substitution_made.emit(_selected_out_id, in_id)
	SceneManager.pop_overlay()
