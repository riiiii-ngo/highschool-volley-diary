extends Node

var _practice_menus: Array = []
var _practice_growth: Dictionary = {}
var _rival_teams: Dictionary = {}
var _tournament_schedule: Array = []
var _fixed_events: Array = []
var _camp_events: Array = []
var _dialogue: Dictionary = {}
var _ui_strings: Dictionary = {}
var _facility_data: Dictionary = {}
var _shop_items: Array = []
var _shop_staff: Array = []

func _ready() -> void:
	load_all()

func load_all() -> void:
	_practice_menus = _load_array("res://data/training/practice_menus.json", "menus")
	_practice_growth = _load_dict("res://data/training/practice_menus.json", "growth")
	_rival_teams = _load_dict("res://data/players/rival_teams.json", "teams")
	_camp_events = _load_array("res://data/training/camp_events.json", "events")
	_tournament_schedule = _load_array("res://data/calendar/tournament_schedule.json", "tournaments")
	_fixed_events = _load_array("res://data/calendar/fixed_events.json", "events")
	_dialogue = _load_dict("res://data/text/dialogue_ja.json", "dialogue")
	_ui_strings = _load_dict("res://data/text/ui_strings_ja.json", "strings")
	_facility_data = _parse_json("res://data/shop/facilities.json")
	_shop_items = _load_array("res://data/shop/items.json", "items")
	_shop_staff = _load_array("res://data/shop/staff.json", "staff")
	print("[DataLoader] Loaded. menus=%d events=%d" % [_practice_menus.size(), _fixed_events.size()])

func get_practice_menus() -> Array:
	return _practice_menus

func get_practice_growth() -> Dictionary:
	return _practice_growth

func get_rival_teams() -> Dictionary:
	return _rival_teams

func get_tournament_schedule() -> Array:
	return _tournament_schedule

func get_fixed_events() -> Array:
	return _fixed_events

func get_facility_data() -> Dictionary:
	return _facility_data

func get_shop_items() -> Array:
	return _shop_items

func get_shop_staff() -> Array:
	return _shop_staff

func get_camp_events() -> Array:
	return _camp_events

func get_dialogue(key: String) -> String:
	return _dialogue.get(key, key)

func get_ui_string(key: String) -> String:
	return _ui_strings.get(key, key)

func _load_array(path: String, key: String) -> Array:
	var data = _parse_json(path)
	if data.is_empty():
		return []
	return data.get(key, [])

func _load_dict(path: String, key: String) -> Dictionary:
	var data = _parse_json(path)
	if data.is_empty():
		return {}
	return data.get(key, {})

func _parse_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("[DataLoader] File not found: %s" % path)
		return {}
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("[DataLoader] Cannot open: %s" % path)
		return {}
	var json = JSON.new()
	var err = json.parse(file.get_as_text())
	file.close()
	if err != OK:
		push_error("[DataLoader] Parse error in %s line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	if not json.data is Dictionary:
		push_error("[DataLoader] Root must be object: %s" % path)
		return {}
	return json.data
