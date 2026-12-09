class_name SaveData
extends Resource

@export var save_version: int = 1
@export var player_team: TeamData = null
@export var current_year: int = 1
@export var current_month: int = 4
@export var current_week: int = 1
@export var current_phase: String = "recruitment"
@export var weekly_action_points: int = 5
@export var active_tournament_id: String = ""
@export var qualified_tournament_id: String = ""
@export var training_plan: String = "balanced"
@export var active_bracket: Dictionary = {}
@export var last_match_recorded: bool = true
@export var practice_slots: Array[String] = []
@export var weekly_menu_ids: Array[String] = []
@export var bonus_menu_id: String = ""
@export var save_timestamp: int = 0
