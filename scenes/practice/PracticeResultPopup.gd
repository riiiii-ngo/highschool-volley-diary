extends Control

const C_INK := Color("#1b2a3f")
const C_MUTED := Color("#6b7c93")
const C_GAUGE_BASE := Color("#5b7fa6")   # 練習前の値
const C_GAUGE_GAIN := Color("#ff8a00")   # 今回伸びた分
const C_GAUGE_BG := Color("#e3e9f0")
const GAUGE_MAX := 100.0

## 能力ゲージ：練習前の値を青、今回伸びた分をオレンジで描く（伸びた分は少し遅れて伸びる）
class StatGauge extends Control:
	var before := 0.0
	var after := 0.0
	var max_val := 100.0
	var grow := 0.0:  # 0→1 で伸びた分が現れる
		set(v):
			grow = v
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2(0, size.y * 0.2), Vector2(size.x, size.y * 0.6))
		draw_rect(r, C_GAUGE_BG)
		var w_before := size.x * clampf(before / max_val, 0.0, 1.0)
		var w_after := size.x * clampf(after / max_val, 0.0, 1.0)
		draw_rect(Rect2(r.position, Vector2(w_before, r.size.y)), C_GAUGE_BASE)
		if w_after > w_before:
			var w_gain := (w_after - w_before) * grow
			draw_rect(Rect2(r.position + Vector2(w_before, 0), Vector2(w_gain, r.size.y)), C_GAUGE_GAIN)

var _card: PanelContainer

# data: {menus: Array[Dictionary], results: Array, stamina_delta: int}
func setup(data: Dictionary) -> void:
	var menus: Array = data.get("menus", [])
	var results: Array = data.get("results", [])
	var stamina_delta: int = data.get("stamina_delta", 0)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", _box(Color("#f5f8fc"), 14, C_INK, 3, 12))
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.offset_left = 12
	_card.offset_right = -12
	_card.offset_top = 40
	_card.offset_bottom = -24
	add_child(_card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_card.add_child(v)

	# タイトルリボン
	var ribbon := PanelContainer.new()
	ribbon.add_theme_stylebox_override("panel", _box(Color("#f0553a"), 10, Color("#a8321c"), 3, 6))
	v.add_child(ribbon)
	var title := _label("練習完了！", 26, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ribbon.add_child(title)

	var menu_row := HBoxContainer.new()
	menu_row.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_row.add_theme_constant_override("separation", 6)
	v.add_child(menu_row)
	for m in menus:
		var cat: String = m.get("category", "")
		var chip := _chip(m.get("name", ""), UITheme.cat_color(cat), Color.WHITE, 11)
		menu_row.add_child(chip)

	# 能力アップ合計（9能力を5列×2段）
	var totals := _stat_totals(results)
	v.add_child(_section("能力アップ（全員の合計）"))
	var tiles := GridContainer.new()
	tiles.columns = 5
	tiles.add_theme_constant_override("h_separation", 4)
	tiles.add_theme_constant_override("v_separation", 4)
	v.add_child(tiles)
	var delay := 0.25
	for s in UITheme.STAT_DEFS:
		var stat: String = s[0]
		var amount: int = totals.get(stat, 0)
		tiles.add_child(_stat_tile(s[2], s[3], amount, delay))
		delay += 0.05

	if stamina_delta != 0:
		var cond_row := HBoxContainer.new()
		cond_row.alignment = BoxContainer.ALIGNMENT_CENTER
		cond_row.add_theme_constant_override("separation", 8)
		v.add_child(cond_row)
		if stamina_delta != 0:
			var st_col := Color("#c0304a") if stamina_delta < 0 else Color("#1f7a4d")
			cond_row.add_child(_chip("💦 スタミナ %+d（1人平均）" % stamina_delta, st_col, Color.WHITE, 12))

	# 成長した選手
	var growers := _player_growth(results)
	v.add_child(_section("成長した選手（%d人）" % growers.size()))
	var scroll := UITheme.drag_scroll()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	if growers.is_empty():
		var none := _label("今回は能力が伸びた選手はいなかった", 13, C_MUTED)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(none)
	for i in growers.size():
		var d := 0.7 + i * 0.07
		var row := _player_row(growers[i], i == 0, d)
		list.add_child(row)
		_fade_in(row, d)

	var next_btn := Button.new()
	next_btn.text = "次の週へ  ▶"
	next_btn.custom_minimum_size = Vector2(0, 54)
	next_btn.focus_mode = Control.FOCUS_NONE
	next_btn.add_theme_font_size_override("font_size", 18)
	next_btn.add_theme_stylebox_override("normal", _box(Color("#f0553a"), 10, Color("#a8321c"), 3, 6))
	next_btn.add_theme_stylebox_override("hover", _box(Color("#ff6a4d"), 10, Color("#a8321c"), 3, 6))
	next_btn.add_theme_stylebox_override("pressed", _box(Color("#cc3f27"), 10, Color("#a8321c"), 3, 6))
	next_btn.pressed.connect(func(): SceneManager.pop_overlay())
	v.add_child(next_btn)

	_play_intro()

# ── 集計 ───────────────────────────────────────────────────────────

func _stat_totals(results: Array) -> Dictionary:
	var totals := {}
	for r in results:
		var changes: Dictionary = r.get("changes", {})
		for stat in changes:
			var c: Dictionary = changes[stat]
			var d: int = c.get("delta", 0)
			var prev: int = totals.get(stat, 0)
			totals[stat] = prev + d
	return totals

func _player_growth(results: Array) -> Array:
	var by_id := {}
	for r in results:
		var pid: String = r.get("player_id", "")
		if not by_id.has(pid):
			var p := GameState.player_team.get_player_by_id(pid)
			by_id[pid] = {
				"id": pid,
				"name": r.get("name", "?"),
				"pos": p.position if p else "",
				"year": p.year if p else 0,
				"stats": {},
				"total": 0,
			}
		var entry: Dictionary = by_id[pid]
		var stats: Dictionary = entry["stats"]
		var changes: Dictionary = r.get("changes", {})
		for stat in changes:
			var c: Dictionary = changes[stat]
			var d: int = c.get("delta", 0)
			var prev: int = stats.get(stat, 0)
			stats[stat] = prev + d
			entry["total"] = int(entry["total"]) + d
	var list: Array = by_id.values().filter(func(e): return int(e["total"]) > 0)
	list.sort_custom(func(a, b): return int(a["total"]) > int(b["total"]))
	return list

# ── 部品 ───────────────────────────────────────────────────────────

func _stat_tile(stat_name: String, col: Color, amount: int, delay: float) -> Control:
	var active := amount > 0
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := col if active else Color("#dfe6ee")
	tile.add_theme_stylebox_override("panel", _box(bg, 10, bg.darkened(0.25), 2, 4))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tile.add_child(tv)
	var name_lbl := _label(stat_name, 10, Color.WHITE if active else C_MUTED)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(name_lbl)
	var num := _label("+0" if active else "−", 18, Color.WHITE if active else Color("#a9b6c5"))
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(num)
	_fade_in(tile, delay)
	if active:
		var tw := create_tween()
		tw.tween_interval(delay + 0.1)
		tw.tween_method(func(x: float): num.text = "+%d" % roundi(x), 0.0, float(amount), 0.6)
	return tile

## 選手カード：全能力をゲージで表示し、今回伸びた分はオレンジのゲージと「+x」で示す
func _player_row(e: Dictionary, is_top: bool, delay: float) -> Control:
	var row := PanelContainer.new()
	var border := Color("#ffb020") if is_top else Color("#c9d5e2")
	row.add_theme_stylebox_override("panel", _box(Color.WHITE, 10, border, 3 if is_top else 1, 6))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	row.add_child(v)

	# 名前の行
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	v.add_child(hb)
	hb.add_child(UITheme.avatar(e.get("pos", ""), 30))
	hb.add_child(_label(e.get("name", ""), 14, C_INK))
	if is_top:
		hb.add_child(_chip("👑 一番伸びた", Color("#ffb020"), C_INK, 10))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)
	var total_lbl := _label("+%d" % int(e.get("total", 0)), 20, C_GAUGE_GAIN)
	hb.add_child(total_lbl)

	# 全能力（2列）
	var p := GameState.player_team.get_player_by_id(e.get("id", ""))
	var stats: Dictionary = e.get("stats", {})
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 2)
	v.add_child(grid)
	for key: String in PlayerData.PARAM_KEYS:
		var now: int = p.get(key) if p else 0
		var d: int = stats.get(key, 0)
		grid.add_child(_stat_line(PlayerData.PARAM_SHORT[key], now - d, now, d, delay))
	return row

func _stat_line(short_name: String, before: int, after: int, gain: int, delay: float) -> Control:
	var hb := HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 3)
	var name_lbl := _label(short_name, 10, C_MUTED)
	name_lbl.custom_minimum_size = Vector2(22, 0)
	hb.add_child(name_lbl)
	var g := StatGauge.new()
	g.before = before
	g.after = after
	g.max_val = maxf(GAUGE_MAX, after)
	g.custom_minimum_size = Vector2(0, 12)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(g)
	var val := _label(str(after), 11, C_INK)
	val.custom_minimum_size = Vector2(18, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(val)
	var plus := _label("+%d" % gain if gain > 0 else "", 11, C_GAUGE_GAIN)
	plus.custom_minimum_size = Vector2(20, 0)
	hb.add_child(plus)
	if gain > 0:
		var tw := create_tween()
		tw.tween_interval(delay + 0.2)
		tw.tween_property(g, "grow", 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		g.grow = 1.0
	return hb

func _section(text: String) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.add_child(_chip(text, C_INK, Color.WHITE, 12))
	var line := ColorRect.new()
	line.color = Color("#c9d5e2")
	line.custom_minimum_size = Vector2(0, 2)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(line)
	return hb

# ── アニメーション ─────────────────────────────────────────────────

func _fade_in(item: CanvasItem, delay: float) -> void:
	item.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(item, "modulate:a", 1.0, 0.25)

func _play_intro() -> void:
	_card.modulate.a = 0.0
	_card.scale = Vector2(0.92, 0.92)
	await get_tree().process_frame
	_card.pivot_offset = _card.size / 2.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_card, "modulate:a", 1.0, 0.18)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ── ヘルパー ───────────────────────────────────────────────────────

func _box(bg: Color, radius: int, border_col: Color, border: int, margin: int) -> StyleBoxFlat:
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

func _chip(text: String, bg: Color, fg: Color, size: int) -> PanelContainer:
	var p := PanelContainer.new()
	var s := _box(bg, 6, Color(0, 0, 0, 0), 0, 0)
	s.content_margin_left = 7
	s.content_margin_right = 7
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(_label(text, size, fg))
	return p

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
