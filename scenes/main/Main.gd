extends Control

func _ready() -> void:
	SceneManager.init($SceneContainer, $OverlayLayer)
	SceneManager.go_to("res://scenes/main/TitleView.tscn")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		SceneManager.go_back()
