class_name Hint extends Node2D
## 「↑で調べられる」ことを示す三角マーク。表示中は上下にふわふわ揺れる。
## 見た目はこのシーン（hint.tscn）を直せば、置いてある全オブジェクトに反映される。
## 位置（position）は置いた側で物の高さに合わせて上書きする。

## 揺れ幅（px）
@export var amplitude := 1.5
## 1 往復の秒数
@export var period := 0.9

var _t := 0.0

@onready var _body: Node2D = $Body

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_t = 0.0
		_body.position.y = 0.0
		return
	_t += delta
	# ピクセルアートなので整数 px に丸める
	_body.position.y = roundf(sin(_t * TAU / period) * amplitude)
