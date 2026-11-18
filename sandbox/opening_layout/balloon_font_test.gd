extends Node2D
## 吹き出し（small_example_balloon）と、上書きなしの Label の見た目を確かめる。

func _ready() -> void:
	var l := Label.new()
	l.text = "Label 既定：魔術学院の禁書庫 ruby sapphire"
	l.position = Vector2(8, 8)
	add_child(l)
	var b := DialogueManager.show_dialogue_balloon_scene(
		"res://addons/dialogue_manager/example_balloon/small_example_balloon.tscn",
		load("res://dialogues/crystal_ball.dialogue"), "start")
	await get_tree().process_frame
	var balloon: Control = b.get_node("Balloon")
	balloon.theme = balloon.theme.duplicate()
	balloon.theme.default_font_size = 16
