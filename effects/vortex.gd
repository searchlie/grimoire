extends ColorRect
## 魔法の罠の渦。open() で開き、close() で縮んで消える（閉じきると自分を消す）。play() は 開く→保つ→閉じる を続けて行う。
## 見た目は vortex.gdshader。size を変えると dot_resolution も同じ値になる（1px = 1ドット）。

signal finished

@export var open_time := 0.5
@export var hold_time := 1.2
@export var close_time := 0.4

func _ready() -> void:
	_set_progress(0.0)
	(material as ShaderMaterial).set_shader_parameter("dot_resolution", size)

func open() -> void:
	show()
	var tw := create_tween()
	tw.tween_method(_set_progress, 0.0, 1.0, open_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished

func close() -> void:
	var tw := create_tween()
	tw.tween_method(_set_progress, 1.0, 0.0, close_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	finished.emit()
	queue_free()

func play() -> void:
	await open()
	await get_tree().create_timer(hold_time).timeout
	await close()

func _set_progress(v: float) -> void:
	(material as ShaderMaterial).set_shader_parameter("progress", clampf(v, 0.0, 1.0))
