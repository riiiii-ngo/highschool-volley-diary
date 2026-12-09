extends Node

signal player_stat_changed(player_id: String, stat_name: String, old_val: int, new_val: int)
signal week_advanced(new_date: Dictionary)
signal match_rally_resolved(rally_data: Dictionary)
signal match_completed(match_state: MatchState)
signal event_triggered(calendar_event: CalendarEvent)
signal player_injured(player_id: String, weeks: int)
signal recruitment_offer_accepted(player_data: PlayerData)
signal scene_transition_requested(scene_path: String, transition: String)
signal practice_executed(menu_id: String, affected_player_ids: Array)
signal morale_changed(old_val: int, new_val: int)
signal overlay_popped
signal random_event_triggered(event_data: Dictionary, player_name: String)
