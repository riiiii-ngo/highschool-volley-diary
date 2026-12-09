extends Control

var _started := false

func _ready() -> void:
	var bg := Control.new()
	bg.set_script(load("res://scripts/ui/ScreenBackground.gd"))
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 24
	v.offset_right = -24
	v.offset_top = 90
	v.offset_bottom = -70
	v.add_theme_constant_override("separation", 14)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)

	var ball := UITheme.label("🏐", 64, Color.WHITE)
	ball.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ball)

	var logo := UITheme.card(14, UITheme.PAPER, UITheme.INK, 4)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(logo)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	logo.add_child(lv)
	var sub := UITheme.chip("高校バレー", UITheme.ORANGE, Color.WHITE, 16)
	sub.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lv.add_child(sub)
	var title := UITheme.label("監督日誌", 44, UITheme.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(title)
	var tag := UITheme.label("― 目指せ、春高のてっぺん ―", 13, UITheme.MUTED)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(tag)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(spacer)

	var tap := UITheme.chip("画面をタップしてスタート", UITheme.INK, Color.WHITE, 18)
	tap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(tap)
	var info := GameState.save_info()
	if not info.is_empty():
		var info_lbl := UITheme.label(info, 12, Color.WHITE)
		info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info_lbl.add_theme_color_override("font_outline_color", UITheme.INK)
		info_lbl.add_theme_constant_override("outline_size", 4)
		v.add_child(info_lbl)

	# 画面全体を覆う透明ボタン（どこをタップしても開始）
	var touch := Button.new()
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch.flat = true
	touch.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "focus"]:
		touch.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	touch.pressed.connect(_on_start)
	add_child(touch)

	UITheme.pop_in(logo)
	var tw := create_tween().set_loops()
	tw.tween_property(ball, "position:y", -10.0, 0.45).as_relative().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(ball, "position:y", 10.0, 0.45).as_relative().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	var blink := create_tween().set_loops()
	blink.tween_property(tap, "modulate:a", 0.35, 0.7)
	blink.tween_property(tap, "modulate:a", 1.0, 0.7)

func _on_start() -> void:
	if _started:
		return
	_started = true
	if GameState.has_save() and GameState.load_game():
		SceneManager.go_to("res://scenes/calendar/CalendarView.tscn")
	else:
		GameState._init_new_game()
		SceneManager.go_to("res://scenes/main/TeamSetupView.tscn")
