extends Control

func _ready() -> void:
	SceneManager.init($SceneContainer, $OverlayLayer)
	# 開発用: `godot --path . -- --match` で練習試合の画面から始める
	if "--match" in OS.get_cmdline_user_args():
		GameState.start_scrimmage()
		SceneManager.go_to("res://scenes/match/MatchSimView.tscn")
		return
	SceneManager.go_to("res://scenes/main/TitleView.tscn")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		SceneManager.go_back()
