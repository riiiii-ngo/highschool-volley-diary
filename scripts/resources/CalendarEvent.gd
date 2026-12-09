class_name CalendarEvent
extends Resource

enum EventType { FIXED, OPTIONAL, RANDOM, MILESTONE }

@export var event_id: String = ""
@export var event_type: EventType = EventType.FIXED
@export var title: String = ""
@export var description: String = ""

@export var year: int = 1
@export var month: int = 4
@export var day: int = 1
@export var duration_days: int = 1

@export var phase_tag: String = ""
@export var choices: Array = []

@export var resolved: bool = false
@export var chosen_action_id: String = ""
@export var outcome_summary: String = ""

@export var match_id: String = ""
