extends Node

const INK := Color("#1b2a3f")
const MUTED := Color("#6b7c93")
const PAPER := Color("#f5f8fc")
const LINE := Color("#c9d5e2")
const TRACK := Color("#dfe6ee")
const ORANGE := Color("#f0553a")
const GOLD := Color("#ffc928")
const NAVY := Color("#14233a")

# [キー, 名前, 略称, 色]。SKILL_DEFS はスタミナを除く8能力
const SKILL_DEFS := [
	["spike", "スパイク", "スパ", Color("#e8453c")],
	["receive", "レシーブ", "レシ", Color("#2f80ed")],
	["block", "ブロック", "ブロ", Color("#9b51e0")],
	["serve", "サーブ", "サー", Color("#f2994a")],
	["toss", "トス", "トス", Color("#1a7a3a")],
	["power", "パワー", "パワ", Color("#c2410c")],
	["speed", "スピード", "スピ", Color("#0ea5b7")],
	["technique", "テクニック", "テク", Color("#d4a106")],
]
const STAT_DEFS := [
	["spike", "スパイク", "スパ", Color("#e8453c")],
	["receive", "レシーブ", "レシ", Color("#2f80ed")],
	["block", "ブロック", "ブロ", Color("#9b51e0")],
	["serve", "サーブ", "サー", Color("#f2994a")],
	["toss", "トス", "トス", Color("#1a7a3a")],
	["power", "パワー", "パワ", Color("#c2410c")],
	["speed", "スピード", "スピ", Color("#0ea5b7")],
	["technique", "テクニック", "テク", Color("#d4a106")],
	["stamina", "スタミナ", "スタ", Color("#27ae60")],
]

# 練習メニューの分類: [表示名, 色, アイコン]
const PRACTICE_CAT := {
	"spike": ["スパイク", Color("#e8453c"), "🏐"],
	"block": ["ブロック", Color("#9b51e0"), "🙌"],
	"receive": ["レシーブ", Color("#2f80ed"), "🤲"],
	"toss": ["トス", Color("#1a7a3a"), "👐"],
	"serve": ["サーブ", Color("#f2994a"), "💫"],
	"physical": ["体力", Color("#27ae60"), "💪"],
	"rest": ["休養", Color("#d6336c"), "🌙"],
	"none": ["なし", Color("#6b7c93"), "—"],
}

func cat_name(cat: String) -> String:
	return PRACTICE_CAT.get(cat, ["練習"])[0]

func cat_color(cat: String) -> Color:
	return PRACTICE_CAT.get(cat, ["", MUTED])[1]

func cat_icon(cat: String) -> String:
	return PRACTICE_CAT.get(cat, ["", MUTED, "🏐"])[2]

func stat_name(key: String) -> String:
	for s in STAT_DEFS:
		if s[0] == key:
			return s[1]
	return key
const POS_COLOR := {
	"OH": Color("#1a5fa8"), "MB": Color("#9b2a10"), "OP": Color("#c2410c"), "Se": Color("#1a7a3a"), "Li": Color("#6a1a9a"),
}
const POS_NAME := {
	"OH": "アウトサイド", "MB": "ミドル", "OP": "オポジット", "Se": "セッター", "Li": "リベロ",
}

const _BTN := {
	"primary":   [Color("#f0553a"), Color("#a8321c"), Color.WHITE],
	"secondary": [Color.WHITE, INK, INK],
	"accent":    [Color("#ffc928"), Color("#b8860b"), Color("#3a2a00")],
	"success":   [Color("#27ae60"), Color("#1b7a43"), Color.WHITE],
	"dark":      [Color("#2c4a73"), Color("#14233a"), Color.WHITE],
}

const DRAG_SCROLL := preload("res://scripts/ui/DragScroll.gd")

var ui_theme: Theme = null

func _ready() -> void:
	ui_theme = _build_theme()
	get_tree().root.theme = ui_theme

# CanvasLayer や素の Node を挟むとウィンドウのテーマが継承されないため、画面ルートに直接付ける
func apply_to(node: Node) -> void:
	if node is Control:
		(node as Control).theme = ui_theme

func _build_theme() -> Theme:
	var t := Theme.new()
	var c: Array = _BTN["primary"]
	t.set_stylebox("normal", "Button", box(c[0], 10, c[1], 2, 8))
	t.set_stylebox("hover", "Button", box(Color(c[0]).lightened(0.1), 10, c[1], 2, 8))
	t.set_stylebox("pressed", "Button", box(Color(c[0]).darkened(0.15), 10, c[1], 2, 8))
	t.set_stylebox("disabled", "Button", box(Color("#b7bfca"), 10, Color("#8a94a3"), 2, 8))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(k, "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("#eef2f7"))
	t.set_font_size("font_size", "Button", 15)

	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", box(PAPER, 12, INK, 2, 10))
	t.set_stylebox("panel", "Panel", box(PAPER, 12, INK, 2, 10))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())

	t.set_stylebox("background", "ProgressBar", box(TRACK, 4, Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("fill", "ProgressBar", box(ORANGE, 4, Color(0, 0, 0, 0), 0, 0))

	t.set_stylebox("normal", "LineEdit", box(Color.WHITE, 10, INK, 2, 10))
	t.set_stylebox("focus", "LineEdit", box(Color.WHITE, 10, ORANGE, 3, 10))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", MUTED)
	t.set_color("caret_color", "LineEdit", ORANGE)

	var sep := StyleBoxFlat.new()
	sep.bg_color = LINE
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_constant("separation", "HSeparator", 2)
	return t

# ── 部品 ───────────────────────────────────────────────────────────

func box(bg: Color, radius: int, border_col: Color = Color(0, 0, 0, 0), border: int = 0, margin: int = 6) -> StyleBoxFlat:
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

func label(text: String, font_size: int = 13, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l

func chip(text: String, bg: Color, fg: Color = Color.WHITE, font_size: int = 11) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(bg, 6, Color(0, 0, 0, 0), 0, 0)
	s.content_margin_left = 7
	s.content_margin_right = 7
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(text, font_size, fg)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p

func card(margin: int = 10, bg: Color = PAPER, border_col: Color = INK, border: int = 2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, 12, border_col, border, margin))
	return p

func section(text: String, on_dark: bool = false) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.add_child(chip(text, INK, Color.WHITE, 12))
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.6) if on_dark else LINE
	line.custom_minimum_size = Vector2(0, 2)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(line)
	return hb

func style_button(btn: Button, kind: String = "primary", font_size: int = 15) -> void:
	var c: Array = _BTN.get(kind, _BTN["primary"])
	var bg: Color = c[0]
	var border: Color = c[1]
	var fg: Color = c[2]
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", box(bg, 10, border, 2, 8))
	btn.add_theme_stylebox_override("hover", box(bg.lightened(0.1) if kind != "secondary" else Color("#eef3f9"), 10, border, 2, 8))
	btn.add_theme_stylebox_override("pressed", box(bg.darkened(0.15), 10, border, 2, 8))
	btn.add_theme_stylebox_override("disabled", box(Color("#b7bfca"), 10, Color("#8a94a3"), 2, 8))
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(k, fg)
	btn.add_theme_color_override("font_disabled_color", Color("#eef2f7"))
	btn.add_theme_font_size_override("font_size", font_size)

func button(text: String, kind: String = "primary", min_h: int = 48, font_size: int = 15) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	style_button(b, kind, font_size)
	return b

func avatar(pos: String, d: int = 40) -> PanelContainer:
	var av := PanelContainer.new()
	av.custom_minimum_size = Vector2(d, d)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	av.add_theme_stylebox_override("panel", box(POS_COLOR.get(pos, MUTED), d / 2, Color.WHITE, 2, 0))
	var l := label(pos, 12 if d >= 40 else 10, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av.add_child(l)
	return av

func stat_bar(short: String, value: int, color: Color, max_value: int = 100) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_lbl := label(short, 10, MUTED)
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(name_lbl)
	# 能力は「数値＋ランク」で示す（ゲージは体力だけ）
	var val_lbl := label(str(value), 12, color.darkened(0.25))
	val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(val_lbl)
	var g := grade_chip(value, 9)
	g.custom_minimum_size = Vector2(22, 0)
	(g.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hb.add_child(g)
	return hb

# 能力値の文字ランク（Web版 getRank 準拠）
func grade_letter(v: float) -> String:
	if v >= 120: return "SSS"
	if v >= 110: return "SS"
	if v >= 100: return "S"
	if v >= 85: return "A"
	if v >= 70: return "B"
	if v >= 55: return "C"
	if v >= 40: return "D"
	if v >= 25: return "E"
	if v >= 10: return "F"
	return "G"

func grade_color(letter: String) -> Color:
	match letter:
		"SSS": return Color("#ff8c00")
		"SS": return Color("#c9a227")
		"S": return Color("#e8453c")
		"A": return Color("#f2994a")
		"B": return Color("#27ae60")
		"C": return Color("#2f80ed")
		"D": return Color("#6b7c93")
		"E": return Color("#9aa7b6")
	return Color("#b7bfca")

## 体力（残りスタミナ）のゲージ。「体力 [■■■□] 26/31」
func stamina_gauge(p: PlayerData, font_size: int = 10) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(label("体力", font_size, INK))
	var bar := ProgressBar.new()
	bar.max_value = maxi(1, p.stamina)
	bar.value = p.current_stamina
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("fill", box(p.stamina_color(), 5, Color(0, 0, 0, 0), 0, 0))
	bar.add_theme_stylebox_override("background", box(TRACK, 5, Color(0, 0, 0, 0), 0, 0))
	hb.add_child(bar)
	hb.add_child(label("%d/%d %s" % [p.current_stamina, p.stamina, p.stamina_label()], font_size, p.stamina_color().darkened(0.2)))
	return hb

## ランクの文字をランク色で書いたラベル（数値の代わりに使う）
func grade_label(v: float, font_size: int = 13) -> Label:
	var letter := grade_letter(v)
	var l := label(letter, font_size, grade_color(letter))
	l.add_theme_color_override("font_outline_color", Color.WHITE)
	l.add_theme_constant_override("outline_size", 3)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func grade_chip(v: float, font_size: int = 11) -> PanelContainer:
	var letter := grade_letter(v)
	return chip(letter, grade_color(letter), Color.WHITE, font_size)

func stars(n: int, total: int = 5) -> String:
	return "★".repeat(n) + "☆".repeat(maxi(0, total - n))

func scroll_list(parent: Control, separation: int = 6) -> VBoxContainer:
	var scroll := drag_scroll()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", separation)
	scroll.add_child(list)
	return list

func drag_scroll() -> ScrollContainer:
	var s: ScrollContainer = DRAG_SCROLL.new()
	return s

func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

# ── 画面フレーム ───────────────────────────────────────────────────

# 体育館背景 + 見出しカード。中身を入れる VBox を返す（見出し右側は meta "header_right"）
func screen(root: Control, title: String, on_back: Callable = Callable()) -> VBoxContainer:
	var bg := Control.new()
	bg.set_script(load("res://scripts/ui/ScreenBackground.gd"))
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	root.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	margin.add_child(v)

	var header := card(6)
	v.add_child(header)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	header.add_child(hb)
	if on_back.is_valid():
		var back := button("←", "secondary", 40, 18)
		back.custom_minimum_size = Vector2(44, 40)
		back.pressed.connect(on_back)
		hb.add_child(back)
	var title_lbl := label(title, 18, INK)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.clip_text = true
	hb.add_child(title_lbl)
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	hb.add_child(right)
	v.set_meta("header_right", right)
	v.set_meta("title_label", title_lbl)
	return v

# 暗幕 + 白カードのポップアップ。中身を入れる VBox を返す
func modal(root: Control, title: String, ribbon_color: Color = ORANGE, compact: bool = false) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	var c := card(12, PAPER, INK, 3)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 12
	c.offset_right = -12
	c.offset_top = 40
	c.offset_bottom = -24
	if compact:
		c.anchor_top = 0.5
		c.anchor_bottom = 0.5
		c.offset_top = 0
		c.offset_bottom = 0
		c.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(c)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	c.add_child(v)

	var ribbon := PanelContainer.new()
	ribbon.add_theme_stylebox_override("panel", box(ribbon_color, 10, ribbon_color.darkened(0.3), 3, 6))
	v.add_child(ribbon)
	var t := label(title, 22, Color.WHITE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	ribbon.add_child(t)
	v.set_meta("title_label", t)
	v.set_meta("card", c)
	return v

func pop_in(c: Control) -> void:
	c.modulate.a = 0.0
	c.scale = Vector2(0.92, 0.92)
	await c.get_tree().process_frame
	if not is_instance_valid(c):
		return
	c.pivot_offset = c.size / 2.0
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "modulate:a", 1.0, 0.18)
	tw.tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func fade_in(item: CanvasItem, delay: float) -> void:
	item.modulate.a = 0.0
	var tw := item.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(item, "modulate:a", 1.0, 0.25)
