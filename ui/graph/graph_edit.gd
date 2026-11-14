extends GraphEdit


func _ready():
	connection_drag_started.connect(_on_drag_started)

func _on_drag_started(from_node: StringName, from_port: int, is_output: bool):
	# ドラッグを即座にキャンセル
	force_connection_drag_end()
