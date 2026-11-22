## 部屋の番号と名前の表示。入室時に画面上部へ大きく出し、少ししてから左上に小さく縮めて残す。
extends Control

const BIG_SIZE := 32
const SMALL_SIZE := 16
const BIG_TOP := 128.0
const SMALL_POS := Vector2(6, 4)
const HOLD_TIME := 1.2
const SHRINK_TIME := 0.4
const SMALL_ALPHA := 1.0#0.7

var _label: Label
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 0)#6
	add_child(_label)


## 入室時：大きく出してから左上へ縮める
func announce(title: String) -> void:
	if _tween:
		_tween.kill()
	_label.text = title
	_label.scale = Vector2.ONE
	_label.add_theme_font_size_override("font_size", BIG_SIZE)
	_label.size = Vector2.ZERO  # 文字に合わせて縮める
	var big_size := _label.get_combined_minimum_size()
	var big_pos := Vector2((size.x - big_size.x) / 2.0, BIG_TOP)
	_label.position = big_pos
	_label.modulate.a = 0.0
	# 縮めるときは scale ではなくフォントサイズを 1 ずつ変える。毎フレームその大きさで描き直すので、
	# 縮み終わりと _settle_small の見た目が一致する（scale だと最後の差し替えで 1px ほどずれる）
	_tween = create_tween()
	_tween.tween_property(_label, "modulate:a", 1.0, 0.25)
	_tween.tween_interval(HOLD_TIME)
	_tween.set_parallel()
	_tween.tween_method(_shrink_step.bind(big_pos), 0.0, 1.0, SHRINK_TIME) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_label, "modulate:a", SMALL_ALPHA, SHRINK_TIME)
	_tween.set_parallel(false)
	_tween.tween_callback(_settle_small)


## 縮める途中の 1 フレーム。t = 0（大）→ 1（小）。位置は整数ピクセルにそろえる
func _shrink_step(t: float, big_pos: Vector2) -> void:
	_label.add_theme_font_size_override("font_size", roundi(lerpf(BIG_SIZE, SMALL_SIZE, t)))
	_label.size = Vector2.ZERO
	_label.position = big_pos.lerp(SMALL_POS, t).round()


## 演出なしで左上に小さく出す（チェックアウトで部屋が変わったときなど）
func show_small(title: String) -> void:
	if _tween:
		_tween.kill()
	_label.text = title
	_settle_small()


func _settle_small() -> void:
	_label.scale = Vector2.ONE
	_label.add_theme_font_size_override("font_size", SMALL_SIZE)
	_label.size = Vector2.ZERO
	_label.position = SMALL_POS
	_label.modulate.a = SMALL_ALPHA
