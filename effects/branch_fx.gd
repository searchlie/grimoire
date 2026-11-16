## ブランチの「作る・移る・消える」を見せる一時的な演出（Issue #22）。
## 見た目だけを担当し、状態（Store・プレイヤー位置）には触らない。演出中も入力は止めない。
## 色の軸：紫が赤＋青に割れる（作る）、赤⇔青へ光が走る（移る）、赤＋青が紫に戻る（消える）
class_name BranchFx
extends Node2D

## ゴーストより手前・プレイヤーより奥に出したいので、Stage の中で z を少しだけ上げる
const Z := 1


## 作成：pos から赤と青の残像が左右に割れ、赤は ruby_pos（ゴースト）、青は sapphire_pos（プレイヤー）に収まる
func split(texture: Texture2D, pos: Vector2, sprite_scale: Vector2, sprite_rotation: float, ruby_color: Color, sapphire_color: Color) -> void:
	for side in [[-1.0, ruby_color], [1.0, sapphire_color]]:
		var s := _sprite(texture, pos, sprite_scale, sprite_rotation, Color(side[1], 0.7))
		var out := pos + Vector2(10.0 * side[0], 0.0)
		# 白フラッシュ（0.2 秒）に埋もれないよう、少し開いたまま留めてから戻す
		var t := s.create_tween()
		t.tween_property(s, "position", out, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.tween_interval(0.12)
		t.tween_property(s, "position", pos, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.parallel().tween_property(s, "modulate:a", 0.0, 0.16)
		t.tween_callback(s.queue_free)


## 新しくできたゴーストを、大きく濃い状態から通常の大きさ・薄さへ落ち着かせる
func pop_in(ghost: Sprite2D) -> void:
	var base_scale := ghost.scale
	var base_alpha := ghost.modulate.a
	ghost.scale = base_scale * 1.3
	ghost.modulate.a = 0.8
	stop_pop(ghost)
	var t := ghost.create_tween().set_parallel()
	ghost.set_meta("pop_tween", t)
	t.tween_property(ghost, "scale", base_scale, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.tween_property(ghost, "modulate:a", base_alpha, 0.35)



## pop_in を途中で止める（ゴーストを消す・置き直すときに、Tween が値を上書きしないように）
static func stop_pop(ghost: Sprite2D) -> void:
	if ghost.has_meta("pop_tween"):
		var t: Tween = ghost.get_meta("pop_tween")
		if t and t.is_valid():
			t.kill()
		ghost.remove_meta("pop_tween")


## 切替：from → to へ光の筋を走らせる（先端が先に進み、尾が追いかけて消える）
func trail(from: Vector2, to: Vector2, color: Color) -> void:
	if from.distance_to(to) < 1.0:
		_ring(to, color, 18.0, 0.2)
		return
	var line := Line2D.new()
	line.z_index = Z
	line.width = 4.0
	line.default_color = Color(color.lerp(Color.WHITE, 0.4), 0.9)
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.points = PackedVector2Array([from, from])
	add_child(line)
	var t := line.create_tween()
	t.tween_method(func(v: float): line.set_point_position(1, from.lerp(to, v)), 0.0, 1.0, 0.15) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_method(func(v: float): line.set_point_position(0, from.lerp(to, v)), 0.0, 1.0, 0.12)
	t.parallel().tween_property(line, "modulate:a", 0.0, 0.12)
	t.tween_callback(line.queue_free)
	_ring.call_deferred(to, color, 18.0, 0.2)


## 未コミットの移動が消えることを見せる：from の残像が to（自分のゴースト）へ引き戻されて消える
func snap_back(texture: Texture2D, from: Vector2, to: Vector2, sprite_scale: Vector2, sprite_rotation: float, color: Color) -> void:
	var s := _sprite(texture, from, sprite_scale, sprite_rotation, Color(color, 0.5))
	var t := s.create_tween()
	t.tween_property(s, "position", to, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(s, "modulate:a", 0.0, 0.2).set_ease(Tween.EASE_IN)
	t.tween_callback(s.queue_free)


## マージ：取り込まれるゴースト（の複製）が from から to へ加速しながら縮んで飛び込み、
## 到着時に ring_color のリングを広げる（ring_color.a が 0 ならリングなし）
func absorb(texture: Texture2D, from: Vector2, to: Vector2, sprite_scale: Vector2, sprite_rotation: float, color: Color, ring_color: Color) -> void:
	var s := _sprite(texture, from, sprite_scale, sprite_rotation, Color(color, 0.6))
	var t := s.create_tween()
	t.tween_property(s, "position", to, 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	t.parallel().tween_property(s, "scale", sprite_scale * 0.3, 0.25).set_ease(Tween.EASE_IN)
	t.tween_callback(s.queue_free)
	if ring_color.a > 0.0:
		t.tween_callback(_ring.bind(to, ring_color, 36.0, 0.35))


## pos から半径 radius まで広がって消えるリング
func _ring(pos: Vector2, color: Color, radius: float, duration: float) -> void:
	var ring := Node2D.new()
	ring.z_index = Z
	ring.position = pos
	ring.set_meta("r", 4.0)
	ring.draw.connect(func():
		var r: float = ring.get_meta("r")
		ring.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(color, 0.35), 6.0)
		ring.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(color.lerp(Color.WHITE, 0.5), 1.0), 2.0))
	add_child(ring)
	var t := ring.create_tween().set_parallel()
	t.tween_method(func(v: float):
		ring.set_meta("r", v)
		ring.queue_redraw(), 4.0, radius, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(ring, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(ring.queue_free)


## 左向きは scale.y = -1 と rotation = PI の組み合わせで表すので、scale と rotation は必ず両方渡す
func _sprite(texture: Texture2D, pos: Vector2, sprite_scale: Vector2, sprite_rotation: float, color: Color) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.position = pos
	s.scale = sprite_scale
	s.rotation = sprite_rotation
	s.modulate = color
	s.z_index = Z
	add_child(s)
	return s
