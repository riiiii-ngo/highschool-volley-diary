class_name MatchState
extends Resource

@export var match_id: String = ""
@export var home_team_id: String = ""
@export var away_team_id: String = ""
@export var is_player_team_home: bool = true

@export var best_of_sets: int = 5
@export var tournament_id: String = ""
@export var tournament_round: String = ""

@export var current_set: int = 1
@export var home_set_wins: int = 0
@export var away_set_wins: int = 0
@export var home_score: int = 0
@export var away_score: int = 0
@export var current_server_is_home: bool = true
@export var home_rotation_index: int = 0
@export var away_rotation_index: int = 0

@export var home_subs_used: int = 0
@export var away_subs_used: int = 0
@export var home_substitutions: Array = []
@export var home_timeouts_used: int = 0
@export var away_timeouts_used: int = 0

@export var rally_log: Array = []

@export var match_complete: bool = false
@export var winner_team_id: String = ""
@export var set_scores: Array = []
@export var mvp_player_id: String = ""
