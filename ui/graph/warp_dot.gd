## ポーズメニューで、フォーカス中のコミットに戻ったときのプレイヤーの位置を示す光る点。
## Dimmer（暗幕）より手前、CommitGraph より奥に置く。位置はポーズメニューのローカル座標。
class_name WarpDot
extends Control

## 芯の半径（px）
@export var core_radius := 3.0
## にじみの半径（px）
@export var glow_radius := 9.0
## にじみの不透明度
@export_range(0.0, 1.0) var glow_alpha := 0.35
## 明滅の周期（秒）
@export var pulse_period := 1.0
## 明滅で一番暗くなるときの明るさ
@export_range(0.0, 1.0) var pulse_min := 0.4

var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## point（ポーズメニューのローカル座標）に点を出す
func show_at(point: Vector2) -> void:
	position = point
	_time = 0.0
	visible = true
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var t := (1.0 - cos(TAU * _time / pulse_period)) / 2.0  # 0 → 1 → 0
	var a := lerpf(1.0, pulse_min, t)
	draw_circle(Vector2.ZERO, glow_radius, Color(1, 1, 1, glow_alpha * a), true, -1.0, true)
	draw_circle(Vector2.ZERO, glow_radius * 0.55, Color(1, 1, 1, glow_alpha * a), true, -1.0, true)
	draw_circle(Vector2.ZERO, core_radius, Color(1, 1, 1, a), true, -1.0, true)
