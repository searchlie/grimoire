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


## criss-cross：画面全体のチェック柄と、最良の共通祖先それぞれの位置に光の輪を出す。
## bases は祖先の位置。祖先ごとに少しずつずらして出す
const CROSS_STAGGER := 0.15

func criss_cross(bases: Array, ruby_color: Color, sapphire_color: Color) -> void:
	_criss_cross_pattern(ruby_color, sapphire_color)
	for i in bases.size():
		var base: Vector2 = bases[i]
		if i == 0:
			_ring(base, Color.WHITE, 30.0, 0.5)
		else:
			get_tree().create_timer(CROSS_STAGGER * i).timeout.connect(_ring.bind(base, Color.WHITE, 30.0, 0.5))

const CRISS_CROSS_SHADER := preload("res://effects/criss_cross.gdshader")
## 画面全体の柄の重なり順：部屋とプレイヤーより上、詠唱（z 20）より下
const CROSS_PATTERN_Z := 10
const CROSS_SWEEP := 0.35
const CROSS_PATTERN_HOLD := 0.8
const CROSS_PATTERN_FADE := 0.5
## 画面（640×352）全体
const SCREEN_SIZE := Vector2(640, 352)

## 画面全体に、2 色の斜めの縞が反対側から流れ込んで交差するチェック柄を出し、少し留めて消す
func _criss_cross_pattern(ruby_color: Color, sapphire_color: Color) -> void:
	var rect := ColorRect.new()
	rect.z_index = CROSS_PATTERN_Z
	rect.size = SCREEN_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = CRISS_CROSS_SHADER
	mat.set_shader_parameter("ruby_color", ruby_color)
	mat.set_shader_parameter("sapphire_color", sapphire_color)
	mat.set_shader_parameter("size", SCREEN_SIZE)
	mat.set_shader_parameter("reveal_ruby", 0.0)
	mat.set_shader_parameter("reveal_sapphire", 0.0)
	mat.set_shader_parameter("alpha", 0.6)
	rect.material = mat
	add_child(rect)
	# カメラが動く部屋でも画面に重ねる
	var cam := get_viewport().get_camera_2d()
	if cam:
		rect.global_position = cam.get_screen_center_position() - SCREEN_SIZE / 2.0
	var t := rect.create_tween()
	t.tween_method(func(v: float): mat.set_shader_parameter("reveal_ruby", v), 0.0, 1.0, CROSS_SWEEP) 		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_method(func(v: float): mat.set_shader_parameter("reveal_sapphire", v), 0.0, 1.0, CROSS_SWEEP) 		.set_delay(CROSS_STAGGER).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_interval(CROSS_PATTERN_HOLD)
	t.tween_method(func(v: float): mat.set_shader_parameter("alpha", v), 0.6, 0.0, CROSS_PATTERN_FADE)
	t.tween_callback(rect.queue_free)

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


## 削除の溜め（震える）・飛び散る・飛ぶ、それぞれの長さ
const SHATTER_SHAKE := 0.18
const SHATTER_BURST := 0.15
const SHATTER_FLY := 0.55
## 粒子ごとの飛び立ちのばらつき
const SHATTER_STAGGER := 0.1
## 1 粒子にまとめる元画像のピクセル数（一辺）
const SHATTER_BLOCK := 2

## 削除：ゴースト（の複製）が from で震えて砕け、color の粒子が targets（のノード）へ分かれて飛ぶ。
## 飛ぶ先は毎フレーム読み直すので、演出中にプレイヤーが動いても追いかける。
## 各 target に届いたところで ring_color のリングを出す。最後の粒子が届くまでの秒数を返す
func shatter(texture: Texture2D, from: Vector2, sprite_scale: Vector2, sprite_rotation: float,
		color: Color, targets: Array[Node2D], ring_color: Color) -> float:
	var arrive := SHATTER_SHAKE + SHATTER_BURST + SHATTER_STAGGER + SHATTER_FLY
	# 溜め：複製が小刻みに震える
	var s := _sprite(texture, from, sprite_scale, sprite_rotation, Color(color, 0.7))
	var shake := s.create_tween()
	for i in 6:
		var off := Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
		shake.tween_property(s, "position", from + off, SHATTER_SHAKE / 6.0)
	shake.tween_callback(s.queue_free)
	shake.tween_callback(_burst.bind(texture, from, sprite_scale, sprite_rotation, color, targets))
	for to in targets:
		get_tree().create_timer(arrive, false).timeout.connect(func():
			if is_instance_valid(to):
				_ring(to.global_position, ring_color, 28.0, 0.3))
	return arrive


## 画像の不透明なピクセルを SHATTER_BLOCK 四方ごとに 1 粒子にし、外へ散らしてから targets へ飛ばす
func _burst(texture: Texture2D, from: Vector2, sprite_scale: Vector2, sprite_rotation: float,
		color: Color, targets: Array[Node2D]) -> void:
	var img := texture.get_image()
	if img == null or targets.is_empty():
		return
	var xf := Transform2D(sprite_rotation, sprite_scale, 0.0, from)
	var half := Vector2(img.get_width(), img.get_height()) / 2.0
	var parts: Array[Dictionary] = []
	for y in range(0, img.get_height(), SHATTER_BLOCK):
		for x in range(0, img.get_width(), SHATTER_BLOCK):
			if img.get_pixel(x, y).a < 0.5:
				continue
			var p0 := xf * (Vector2(x, y) + Vector2.ONE * SHATTER_BLOCK / 2.0 - half)
			var dir := (p0 - from).normalized() if p0 != from else Vector2.UP
			parts.append({
				"p0": p0,
				"p1": p0 + dir.rotated(randf_range(-0.6, 0.6)) * randf_range(4.0, 12.0),
				"to": targets[parts.size() % targets.size()],
				"start": randf() * SHATTER_STAGGER,
			})
	var size := SHATTER_BLOCK * absf(sprite_scale.x) * 1.5
	var node := Node2D.new()
	node.z_index = Z
	node.set_meta("t", 0.0)
	node.draw.connect(func():
		var t: float = node.get_meta("t")
		for p in parts:
			var pos: Vector2
			var k := 1.0
			if t < SHATTER_BURST:
				var u := ease(t / SHATTER_BURST, 0.4)  # 速く飛び出して減速
				pos = (p.p0 as Vector2).lerp(p.p1, u)
			else:
				var u := clampf((t - SHATTER_BURST - p.start) / SHATTER_FLY, 0.0, 1.0)
				u = u * u * u  # 加速しながら吸い込まれる
				var to: Node2D = p.to
				if not is_instance_valid(to):
					continue
				pos = (p.p1 as Vector2).lerp(to.global_position, u)
				k = 1.0 - 0.6 * u
			var sz := size * k
			node.draw_rect(Rect2(pos - Vector2.ONE * sz / 2.0, Vector2.ONE * sz), Color(color.lerp(Color.WHITE, 0.2), 1.0)))
	add_child(node)
	var total := SHATTER_BURST + SHATTER_STAGGER + SHATTER_FLY
	var t := node.create_tween()
	t.tween_method(func(v: float):
		node.set_meta("t", v)
		node.queue_redraw(), 0.0, total, total)
	t.tween_callback(node.queue_free)


## 別の部屋のブランチを消したときの、湧く・留まる・集まる、それぞれの長さ
const GATHER_APPEAR := 0.2
const GATHER_HOLD := 0.15
const GATHER_FLY := 0.55
## 粒子ごとの集まり始めのばらつき
const GATHER_STAGGER := 0.1
## 1 つの target の周りに湧く粒子の数と、湧く距離
const GATHER_COUNT := 24
const GATHER_RADIUS_MIN := 22.0
const GATHER_RADIUS_MAX := 40.0
const GATHER_SIZE := 4.0

## 削除（消えるゴーストが別の部屋）：targets（のノード）それぞれの周りに color の粒子が等方的に湧き、
## 少し留まってからその target へ吸い込まれる。届いたところで ring_color のリングを出す。
## 粒子は target からの相対位置で持つので、演出中にプレイヤーが動いても一緒についてくる。
## 最後の粒子が届くまでの秒数を返す
func gather(targets: Array[Node2D], color: Color, ring_color: Color) -> float:
	var arrive := GATHER_APPEAR + GATHER_HOLD + GATHER_STAGGER + GATHER_FLY
	var parts: Array[Dictionary] = []
	for to in targets:
		for i in GATHER_COUNT:
			# 角度は等間隔に少し揺らぎを足して、偏りなく全方向から来るようにする
			var a := TAU * (i + randf_range(-0.3, 0.3)) / GATHER_COUNT
			parts.append({
				"off": Vector2.from_angle(a) * randf_range(GATHER_RADIUS_MIN, GATHER_RADIUS_MAX),
				"to": to,
				"start": randf() * GATHER_STAGGER,
			})
	var node := Node2D.new()
	node.z_index = Z
	node.set_meta("t", 0.0)
	node.draw.connect(func():
		var t: float = node.get_meta("t")
		var c := Color(color.lerp(Color.WHITE, 0.35), 1.0)
		for p in parts:
			var to: Node2D = p.to
			if not is_instance_valid(to):
				continue
			var off: Vector2 = p.off
			var k := 1.0
			if t < GATHER_APPEAR:
				# 湧く：小さい点から膨らみ、少し外へ漂う
				var u := t / GATHER_APPEAR
				k = u
				off *= 0.85 + 0.15 * u
				c.a = u
			else:
				var u := clampf((t - GATHER_APPEAR - GATHER_HOLD - p.start) / GATHER_FLY, 0.0, 1.0)
				u = u * u * u  # 加速しながら吸い込まれる
				off *= 1.0 - u
				k = 1.0 - 0.6 * u
				c.a = 1.0
			var sz := GATHER_SIZE * k
			node.draw_rect(Rect2(to.global_position + off - Vector2.ONE * sz / 2.0, Vector2.ONE * sz), c))
	add_child(node)
	var tw := node.create_tween()
	tw.tween_method(func(v: float):
		node.set_meta("t", v)
		node.queue_redraw(), 0.0, arrive, arrive)
	tw.tween_callback(node.queue_free)
	for to in targets:
		get_tree().create_timer(arrive, false).timeout.connect(func():
			if is_instance_valid(to):
				_ring(to.global_position, ring_color, 28.0, 0.3))
	return arrive
