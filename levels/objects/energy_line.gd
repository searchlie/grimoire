## LCA（アメジスト）からゴーストへ「エネルギーを送る」動く破線。
## from → to の向きに破線が流れる。賑やかすぎるときは dash / gap / speed を調整する。
extends Node2D

## 破線 1 本の長さ（px）
@export var dash_length := 6.0
## 破線どうしの隙間（px）
@export var gap_length := 10.0
## 流れる速さ（px/秒）。0 で止まる
@export var speed := 24.0
## 線の太さ（px）
@export var width := 2.0
@export var color := Color(1, 1, 1, 0.5)

var from := Vector2.ZERO
var to := Vector2.ZERO
var _phase := 0.0


func set_points(a: Vector2, b: Vector2) -> void:
	from = a
	to = b
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	var period := dash_length + gap_length
	if period <= 0.0:
		return
	_phase = fmod(_phase + speed * delta, period)
	queue_redraw()


func _draw() -> void:
	var length := from.distance_to(to)
	var period := dash_length + gap_length
	if length <= 0.0 or period <= 0.0:
		return
	var dir := (to - from) / length
	# _phase だけ先へずらして描くことで from → to へ流れて見える
	var start := _phase - period
	while start < length:
		var a := clampf(start, 0.0, length)
		var b := clampf(start + dash_length, 0.0, length)
		if b > a:
			draw_line(from + dir * a, from + dir * b, color, width)
		start += period
