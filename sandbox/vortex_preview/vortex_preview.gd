extends Node2D
## 渦エフェクトの見た目確認用。スチルと並べて、ループ再生する。

func _ready() -> void:
	var still := Sprite2D.new()
	still.texture = load("res://assets/stills/still2.png")
	still.centered = false
	still.position = Vector2(16, 90)
	add_child(still)
	var v: ColorRect = load("res://effects/vortex.tscn").instantiate()
	v.position = Vector2(260, 160)
	v.scale = Vector2(2, 2)
	add_child(v)
	var v2: ColorRect = load("res://effects/vortex.tscn").instantiate()
	v2.position = Vector2(400, 160)
	add_child(v2)
	while true:
		v2.play()
		await v.play()
