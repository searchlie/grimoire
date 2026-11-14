extends Label

var _tween: Tween
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	modulate.a = 0

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func appear(pos, message_text, color) -> void:
	if _tween:
		_tween.kill()  # 古いTweenを即終了（途中の位置・透明度からスタート）
	
	text = message_text
	modulate = color
	modulate.a = 1.0
	position = pos
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "position:y", pos.y - 50, 0.8)
	_tween.tween_property(self, "modulate:a", 0.0, 0.8)
	
