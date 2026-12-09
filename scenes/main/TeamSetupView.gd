extends Control

var _input: LineEdit
var _start_btn: Button
var _error_lbl: Label

func _ready() -> void:
	var v := UITheme.screen(self, "監督就任", SceneManager.go_back)

	var top_space := Control.new()
	top_space.custom_minimum_size = Vector2(0, 60)
	v.add_child(top_space)

	var card := UITheme.card(16, UITheme.PAPER, UITheme.INK, 3)
	v.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	card.add_child(cv)
	cv.add_child(UITheme.section("あなたの学校"))
	var msg := UITheme.label("監督を務める高校の名前を決めてください。", 13, UITheme.INK)
	msg.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	cv.add_child(msg)

	_input = LineEdit.new()
	_input.text = "向陽高校"
	_input.placeholder_text = "例: 向陽高校"
	_input.max_length = 16
	_input.custom_minimum_size = Vector2(0, 52)
	_input.add_theme_font_size_override("font_size", 20)
	_input.text_changed.connect(_on_text_changed)
	cv.add_child(_input)
	cv.add_child(UITheme.label("最大16文字", 11, UITheme.MUTED))
	_error_lbl = UITheme.label("", 13, Color("#e8453c"))
	_error_lbl.visible = false
	cv.add_child(_error_lbl)

	_start_btn = UITheme.button("監督就任！", "primary", 58, 20)
	_start_btn.pressed.connect(_on_start)
	cv.add_child(_start_btn)
	UITheme.pop_in(card)

func _on_text_changed(new_text: String) -> void:
	_start_btn.disabled = new_text.strip_edges().is_empty()
	_error_lbl.visible = false

func _on_start() -> void:
	var school := _input.text.strip_edges()
	if school.is_empty():
		_error_lbl.text = "学校名を入力してください"
		_error_lbl.visible = true
		return
	GameState.player_team.team_name = school
	SceneManager.go_to("res://scenes/calendar/CalendarView.tscn")
