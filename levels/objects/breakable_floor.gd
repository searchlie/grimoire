class_name BreakableFloor extends StaticBody2D
## 踏むと壊れる床（すり抜け床と同じ当たり判定）。
## 状態はコミットに記録されるので、R・reset・Shift・マージで元に戻る（仕様 項目14）。
## main はグループ "versioned" のノードの save_state / load_state を使う。

const CRACK_SOUND := preload("res://assets/sfx/crack.wav")
## 板の上下の中心（タイルの中心からの y。当たり判定の中央）
const PLANK_Y := -10.0
## 折れてから割れて落ちるまでの演出の長さ
const BEND_TIME := 0.07
const FALL_TIME := 0.7
const FALL_DISTANCE := 220.0
## 床の中心からこの距離（px）以内にプレイヤーの中心が来たら壊れる。端を踏んだだけでは壊れない
@export var break_half_width := 6.0

var broken := false:
	set(v):
		broken = v
		visible = not v
		$CollisionShape2D.set_deferred("disabled", v)

## 演出中の破片（R などで戻ったら消す）
var _debris: Array[Node] = []
## 位置なしの再生にする（main の効果音と同じ。ゲーム画面は SubViewport の中なので、
## AudioStreamPlayer2D だと聞き手が無く鳴らない）
var _crack_player: AudioStreamPlayer

func _ready() -> void:
	add_to_group("versioned")
	_crack_player = AudioStreamPlayer.new()
	_crack_player.stream = CRACK_SOUND
	add_child(_crack_player)

## 上に乗っていて、中心近くまで来たら壊れる（下からすり抜けて跳び上がる途中では壊れない）
func _physics_process(_delta: float) -> void:
	if broken:
		return
	for body in $TopSensor.get_overlapping_bodies():
		if not body is CharacterBody2D:
			continue
		var cb := body as CharacterBody2D
		# この床の上に着地しているときだけ。下から跳び上がって頂点で床に重なっただけでは壊れない
		if not _is_standing_on(cb):
			continue
		if absf(cb.global_position.x - global_position.x) > break_half_width:
			continue
		broken = true
		_play_break()
		return

## 直前の move_and_slide でこの床に床として接したか
func _is_standing_on(cb: CharacterBody2D) -> bool:
	if not cb.is_on_floor():
		return false
	for i in cb.get_slide_collision_count():
		var c := cb.get_slide_collision(i)
		if c.get_collider() == self and c.get_normal().dot(cb.up_direction) > 0.7:
			return true
	return false

## コミットメッセージに書く、この物の変化（old → new）。書かない変化なら ""（原文。表示時に tr する）
func describe_change(old: Variant, new: Variant) -> String:
	return "床が崩れた" if (new == true) and not (old == true) else ""

func save_state() -> Variant:
	return broken

## コミットから戻すときは演出なしで切り替える
func load_state(v: Variant) -> void:
	_clear_debris()
	broken = bool(v)

# ---- 演出：バキッと真ん中で折れ、V 字に垂れてから 2 つに割れて落ちる ----

func _play_break() -> void:
	_clear_debris()
	# 床自体は非表示になるので、破片と音は親（部屋）に置く
	var host := get_parent()
	var sprite: Sprite2D = $Sprite2D
	var r: Rect2 = sprite.region_rect
	var half := r.size.x / 2.0
	# 左半分は左端、右半分は右端を支点に、内側の端が下がる
	var pieces := [
		{"region": Rect2(r.position, Vector2(half, r.size.y)), "pivot": Vector2(-half, PLANK_Y), "dir": 1.0},
		{"region": Rect2(r.position + Vector2(half, 0), Vector2(half, r.size.y)), "pivot": Vector2(half, PLANK_Y), "dir": -1.0},
	]
	for p in pieces:
		var piece := Sprite2D.new()
		piece.texture = sprite.texture
		piece.region_enabled = true
		piece.region_rect = p.region
		piece.position = position + p.pivot
		# 支点（外側の端）から見た破片の中心
		piece.offset = Vector2(half / 2.0 * p.dir, -PLANK_Y)
		host.add_child(piece)
		_debris.append(piece)
		var dir: float = p.dir
		var tw := piece.create_tween()
		tw.tween_property(piece, "rotation", 0.45 * dir, BEND_TIME).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.05)
		tw.set_parallel()
		tw.tween_property(piece, "position:y", piece.position.y + FALL_DISTANCE, FALL_TIME) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(piece, "position:x", piece.position.x - 10.0 * dir, FALL_TIME)
		tw.tween_property(piece, "rotation", 1.4 * dir, FALL_TIME).set_ease(Tween.EASE_IN)
		tw.tween_property(piece, "modulate:a", 0.0, FALL_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
		tw.chain().tween_callback(_free_debris.bind(piece))
	_spawn_chips(host)
	_crack_player.play()

## 折れ目から木くずを散らす
func _spawn_chips(host: Node) -> void:
	var colors := [Color(0.42, 0.27, 0.2), Color(0.62, 0.42, 0.3), Color(0.3, 0.2, 0.18)]
	for i in 7:
		var chip := ColorRect.new()
		chip.size = Vector2(2, 2) if i % 3 else Vector2(3, 2)
		chip.color = colors[i % colors.size()]
		chip.position = position + Vector2(randf_range(-4, 4), PLANK_Y)
		host.add_child(chip)
		_debris.append(chip)
		var vx := randf_range(-40, 40)
		var up := randf_range(-30, -12)
		var tw := chip.create_tween().set_parallel()
		tw.tween_property(chip, "position:x", chip.position.x + vx * 0.5, 0.5)
		tw.tween_property(chip, "position:y", chip.position.y + up, 0.12).set_ease(Tween.EASE_OUT)
		tw.tween_property(chip, "position:y", chip.position.y + up + 70.0, 0.38) \
			.set_delay(0.12).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(chip, "modulate:a", 0.0, 0.5).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(_free_debris.bind(chip))

func _free_debris(node: Node) -> void:
	_debris.erase(node)
	if is_instance_valid(node):
		node.queue_free()

func _clear_debris() -> void:
	for node in _debris:
		if is_instance_valid(node):
			node.queue_free()
	_debris.clear()
