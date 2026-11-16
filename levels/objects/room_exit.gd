class_name RoomExit extends Area2D
## 部屋の出口。プレイヤーが入ると、行き先の部屋の指定した入口へ移る。
## 入口（Marker2D）は出口の Area2D と重ならない位置に置くこと（着いた瞬間にまた出てしまうため）

signal reached(target_room: String, target_entrance: StringName)

@export_file("*.tscn") var target_room: String
@export var target_entrance: StringName

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		reached.emit(target_room, target_entrance)
