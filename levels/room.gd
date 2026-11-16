class_name Room extends Node2D
## 1 画面 = 1 部屋。タイルとギミック、入口（Entrances）と出口（Exits）を持つ。
## コミット履歴は部屋の中には持たない（退室で破棄されるため）。main が部屋 ID ごとに保存する。

## プレイヤーが出口に触れた。main が受けて部屋を入れ替える
signal exit_reached(target_room: String, target_entrance: StringName)

func _ready() -> void:
	for exit in get_node("Exits").get_children():
		exit.reached.connect(func(room: String, entrance: StringName): exit_reached.emit(room, entrance))

## 入口の位置（Entrances の子の Marker2D を名前で引く）
func entrance_position(entrance_name: StringName) -> Vector2:
	var marker := get_node_or_null(NodePath("Entrances/" + String(entrance_name))) as Marker2D
	if marker == null:
		push_error("入口が無い: %s / %s" % [scene_file_path, entrance_name])
		return Vector2.ZERO
	return marker.position
