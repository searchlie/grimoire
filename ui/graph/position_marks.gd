## ポーズメニューで、コミットに記録されたプレイヤーの位置を部屋の上に示す印。
## フォーカス中のコミット（今のブランチの色の +、明滅）、もう一方のブランチの先頭（その色の +）、
## 分岐点（紫の ×）を描く。Dimmer の上・CommitGraph の奥に置く（グラフの文字やノードを隠さないように。下部のボタン帯に重なる印は隠れる）。位置はポーズメニューのローカル座標。
class_name PositionMarks
extends Control

enum Shape { PLUS, CROSS }

## 腕の長さ（中心から先端まで、px）
@export var arm := 3
## 明滅の周期（秒）
@export var pulse_period := 1.0
## 明滅で一番暗くなるときの明るさ
@export_range(0.0, 1.0) var pulse_min := 0.4

## にじみの半径（px）
@export var glow_radius := 9.0
## にじみの不透明度
@export_range(0.0, 1.0) var glow_alpha := 0.35
## 芯を白に寄せる割合
@export_range(0.0, 1.0) var core_whiteness := 0.5

## {pos: Vector2, color: Color, shape: Shape, pulse: bool}。後ろのものほど手前に描く
var _marks: Array[Dictionary] = []
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_marks(marks: Array[Dictionary]) -> void:
	_marks = marks
	_time = 0.0
	queue_redraw()


func clear() -> void:
	_marks = []
	queue_redraw()


func _process(delta: float) -> void:
	if _marks.is_empty():
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var t := (1.0 - cos(TAU * _time / pulse_period)) / 2.0  # 0 → 1 → 0
	var pulse_a := lerpf(1.0, pulse_min, t)
	for m: Dictionary in _marks:
		var c: Color = m.color
		if m.pulse:
			c.a *= pulse_a
		var center := Vector2i(m.pos.round())
		var mid := Vector2(center) + Vector2(0.5, 0.5)
		# にじみ：印の色の半透明の円を 2 重に（前の白い光る点と同じ作り）
		draw_circle(mid, glow_radius, Color(c, glow_alpha * c.a), true, -1.0, true)
		draw_circle(mid, glow_radius * 0.55, Color(c, glow_alpha * c.a), true, -1.0, true)
		# 芯：白に寄せて明るくし、光って見えるようにする
		var core := Color(c.lerp(Color.WHITE, core_whiteness), c.a)
		for p: Vector2i in _pixels(m.shape):
			draw_rect(Rect2(center + p, Vector2.ONE), core)


## 印を作るピクセル（中心からの相対位置）
func _pixels(shape: Shape) -> Array[Vector2i]:
	var px: Array[Vector2i] = [Vector2i.ZERO]
	for i in range(1, arm + 1):
		if shape == Shape.PLUS:
			px.append_array([Vector2i(i, 0), Vector2i(-i, 0), Vector2i(0, i), Vector2i(0, -i)])
		else:
			px.append_array([Vector2i(i, i), Vector2i(-i, -i), Vector2i(i, -i), Vector2i(-i, i)])
	return px
