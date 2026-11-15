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
## ゴーストに重ならないよう、終点（ゴースト側）の手前で線を止める距離（px）。
## 横線は x 方向、縦線は y 方向の値を使う（プレイヤーは 32x40 なので半分＋余白）
@export var end_margin_x := 22.0
@export var end_margin_y := 26.0

var from := Vector2.ZERO
var to := Vector2.ZERO
var _phase := 0.0


func set_points(a: Vector2, b: Vector2) -> void:
	from = a
	var d := b - a
	# 主に動いている軸の余白だけ手前で止める（真横／真縦の線を想定）
	var margin := end_margin_x if absf(d.x) >= absf(d.y) else end_margin_y
	var length := d.length()
	to = a + d * maxf(length - margin, 0.0) / length if length > 0.0 else a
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
