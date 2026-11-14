extends Polygon2D


var blink_tween: Tween

# Called when the node enters the scene tree for the first time.

func _ready():
	pass

func start_blink():
	if blink_tween:
		blink_tween.kill()  # 古いTweenを先に破棄
	blink_tween = create_tween().set_loops()
	blink_tween.tween_property(self, "modulate:a", 0.0, 0.5)
	blink_tween.tween_property(self, "modulate:a", 1.0, 0.5)

func stop_blink():
	if blink_tween:
		blink_tween.kill()        # Tweenを破棄
		modulate.a = 1.0          # 透明度を元に戻す

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
