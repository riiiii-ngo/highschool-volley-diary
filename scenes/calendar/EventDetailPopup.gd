extends Control

var title_lbl: Label
var desc_lbl: Label
var choice_container: VBoxContainer
var outcome_card: PanelContainer
var outcome_lbl: Label
var close_btn: Button

var _event: CalendarEvent = null

func _ready() -> void:
	var v := UITheme.modal(self, "イベント")
	title_lbl = v.get_meta("title_label")

	var desc_card := UITheme.card(10, Color.WHITE, UITheme.LINE, 2)
	v.add_child(desc_card)
	desc_lbl = UITheme.label("", 14, UITheme.INK)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	desc_card.add_child(desc_lbl)

	outcome_card = UITheme.card(10, Color("#e3f4ea"), Color("#27ae60"), 2)
	outcome_card.visible = false
	v.add_child(outcome_card)
	outcome_lbl = UITheme.label("", 14, Color("#1f7a4d"))
	outcome_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	outcome_card.add_child(outcome_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)

	choice_container = VBoxContainer.new()
	choice_container.add_theme_constant_override("separation", 8)
	v.add_child(choice_container)

	close_btn = UITheme.button("閉じる", "primary", 52, 17)
	close_btn.visible = false
	close_btn.pressed.connect(_on_close)
	v.add_child(close_btn)

	# 右上の×：選ばずに閉じる（イベントは未解決のまま残り、ホームの「タップで確認」から開き直せる）
	var x_btn := UITheme.button("×", "secondary", 36, 20)
	x_btn.custom_minimum_size = Vector2(36, 36)
	x_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	x_btn.offset_left = -60
	x_btn.offset_right = -24
	x_btn.offset_top = 50
	x_btn.offset_bottom = 86
	x_btn.pressed.connect(_on_close)
	add_child(x_btn)
	UITheme.pop_in(v.get_meta("card"))

func setup(ev: CalendarEvent) -> void:
	_event = ev
	title_lbl.text = ev.title
	desc_lbl.text = ev.description
	outcome_lbl.text = ""
	outcome_card.visible = false
	close_btn.visible = false

	UITheme.clear(choice_container)

	if ev.choices.is_empty():
		var btn := _make_choice_btn("確認", "acknowledge", "")
		choice_container.add_child(btn)
	else:
		for choice in ev.choices:
			var label: String = choice.get("label", "選択")
			var action_id: String = choice.get("action_id", "")
			var preview: String = choice.get("consequence_preview", "")
			var btn := _make_choice_btn(label, action_id, preview)
			choice_container.add_child(btn)

func _make_choice_btn(label: String, action_id: String, preview: String) -> Button:
	var btn := UITheme.button(label if preview.is_empty() else "%s\n（%s）" % [label, preview], "secondary", 50, 15)
	btn.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(_on_choice_selected.bind(action_id, label))
	return btn

func _on_choice_selected(action_id: String, label: String) -> void:
	if _event == null:
		return

	_event.resolved = true
	_event.chosen_action_id = action_id
	GameState.pending_events.erase(_event)

	UITheme.clear(choice_container)

	# 画面遷移を伴うアクションは別コルーチンで処理
	if action_id in ["go_ending", "open_team", "close"]:
		_navigate_async(action_id)
		return

	var outcome: String = _apply_outcome(action_id)
	_event.outcome_summary = outcome

	var display_text := outcome if not outcome.is_empty() else "完了"
	outcome_lbl.text = "「%s」\n%s" % [label, display_text]
	outcome_card.visible = true
	close_btn.visible = true

func _navigate_async(action_id: String) -> void:
	match action_id:
		"go_ending":
			await get_tree().create_timer(0.3).timeout
			SceneManager.pop_overlay()
			SceneManager.go_to("res://scenes/main/EndingView.tscn")
		"open_team":
			await get_tree().create_timer(0.2).timeout
			SceneManager.pop_overlay()
			SceneManager.go_to("res://scenes/team/TeamView.tscn")
		"close":
			SceneManager.pop_overlay()

func _apply_outcome(action_id: String) -> String:
	var team := GameState.player_team
	match action_id:
		"recruit_active":
			team.scout_tickets += 1
			for p in team.roster:
				p.consume_stamina(10)
			return "スカウトチケット +1（全員のスタミナ -10）"
		"recruit_normal":
			for p in team.get_active_players():
				p.recover_stamina(10)
			return "全員のスタミナ +10"
		"plan_offense":
			GameState.training_plan = "offense"
			return "攻撃力強化方針を設定"
		"plan_defense":
			GameState.training_plan = "defense"
			return "守備力強化方針を設定"
		"plan_balanced":
			GameState.training_plan = "balanced"
			return "バランス方針を設定"
		"camp_hard":
			_camp_growth(PlayerData.SKILL_KEYS, 6.0, 25)
			return "全員が大きく成長した！（スタミナ -25）"
		"camp_normal":
			_camp_growth(PlayerData.SKILL_KEYS, 3.0, 12)
			return "全員が成長した（スタミナ -12）"
		"camp_technical":
			_camp_growth(["technique", "toss", "receive"], 4.0, 6)
			return "テクニック・トス・レシーブが伸びた（スタミナ -6）"
		"camp_scrimmage":
			_camp_growth(PlayerData.SKILL_KEYS, 2.0, 8)
			return "練習試合で経験を積み、全員が成長した（スタミナ -8）"
		"camp_practice":
			GameState.weekly_action_points += 2
			return "AP +2"
		"enter_interhi", "enter_qualifier":
			return "エントリー完了"
		"review_positive":
			for p in team.get_active_players():
				p.recover_stamina(p.stamina)
			return "気持ちを切り替え、全員のスタミナが全回復した！"
		"review_critical":
			_camp_growth(PlayerData.SKILL_KEYS, 1.0, 0)
			return "課題を洗い出し、全員が少しずつ成長した"
		"acknowledge":
			return "確認しました"
		_:
			return ""

# 合宿などのまとまった練習。練習と同じ成長式で伸ばし、スタミナを消費する
func _camp_growth(params: Array, base_growth: float, stamina_cost: int) -> void:
	for p in GameState.player_team.get_active_players():
		p.apply_growth(params, base_growth, 1.0)
		p.consume_stamina(stamina_cost)

func _on_close() -> void:
	SceneManager.pop_overlay()
