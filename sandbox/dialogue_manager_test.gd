extends Node2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_dialogue_button_pressed() -> void:
	#####ボタンが押されたらダイアログが表示されるようにしたい。#####
	
	# ダイアログリソースをロード
	var dialogue = load("res://dialogues/test.dialogue")

	# "this_is_a_node_title"タイトルから会話開始
	DialogueManager.show_dialogue_balloon(dialogue,"start")
