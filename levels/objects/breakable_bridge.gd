class_name BreakableBridge extends BreakableFloor
## 数マス幅の壊れる橋。幅が広いので跳び越えられず、乗ると崩れる。
## 状態の保存・戻し方は BreakableFloor と同じ（グループ "versioned"）。
## ノードの位置は橋の左端のタイルの中心。そこから右へ tiles マス並ぶ。

const TILE := 32.0
## 板の絵（decorations_32.png の行 1：左端・中・右端）
const REGION_LEFT := Rect2(64, 32, 32, 32)
const REGION_MID := Rect2(96, 32, 32, 32)
const REGION_RIGHT := Rect2(128, 32, 32, 32)

## 橋の幅（マス数）。2 以上
@export_range(2, 16) var tiles := 4

func _ready() -> void:
	super()
	var width := tiles * TILE
	var cx := (tiles - 1) * TILE / 2.0
	# 当たり判定と上のセンサーを橋の幅に広げる（形は橋ごとに複製する）
	var body: CollisionShape2D = $CollisionShape2D
	body.shape = body.shape.duplicate()
	(body.shape as RectangleShape2D).size.x = width
	body.position.x = cx
	var top: CollisionShape2D = $TopSensor/CollisionShape2D
	top.shape = top.shape.duplicate()
	(top.shape as RectangleShape2D).size.x = width
	top.position.x = cx
	# 端に足を掛けただけでも崩れる（橋のどこに立っても）
	break_half_width = width / 2.0 + 6.5
	# 絵を左端・中・右端の板で並べる
	var tex: Texture2D = $Sprite2D.texture
	$Sprite2D.queue_free()
	for i in tiles:
		var s := Sprite2D.new()
		s.texture = tex
		s.region_enabled = true
		s.region_rect = REGION_LEFT if i == 0 else (REGION_RIGHT if i == tiles - 1 else REGION_MID)
		s.position.x = i * TILE
		s.name = "Plank%d" % i
		add_child(s)

## 判定は中心（橋の真ん中）から測る
func _physics_process(_delta: float) -> void:
	if broken:
		return
	var center_x := global_position.x + (tiles - 1) * TILE / 2.0
	for body in $TopSensor.get_overlapping_bodies():
		if not body is CharacterBody2D:
			continue
		var cb := body as CharacterBody2D
		if not _is_standing_on(cb):
			continue
		if absf(cb.global_position.x - center_x) > break_half_width:
			continue
		broken = true
		_play_break()
		return

## 演出：板が 1 枚ずつばらばらに傾きながら落ちる
func _play_break() -> void:
	_clear_debris()
	var host := get_parent()
	for i in tiles:
		var plank: Sprite2D = get_node("Plank%d" % i)
		var piece := Sprite2D.new()
		piece.texture = plank.texture
		piece.region_enabled = true
		piece.region_rect = plank.region_rect
		piece.position = position + plank.position
		host.add_child(piece)
		_debris.append(piece)
		# 左半分は右回り、右半分は左回り。中ほどから先に落ちる
		var dir := 1.0 if i < tiles / 2.0 else -1.0
		var from_center := absf(i - (tiles - 1) / 2.0)
		var tw := piece.create_tween()
		tw.tween_interval(0.04 * from_center)
		tw.tween_property(piece, "rotation", 0.3 * dir, BEND_TIME).set_ease(Tween.EASE_OUT)
		tw.set_parallel()
		tw.tween_property(piece, "position:y", piece.position.y + FALL_DISTANCE, FALL_TIME) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(piece, "position:x", piece.position.x + randf_range(-8.0, 8.0), FALL_TIME)
		tw.tween_property(piece, "rotation", 1.2 * dir, FALL_TIME).set_ease(Tween.EASE_IN)
		tw.tween_property(piece, "modulate:a", 0.0, FALL_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
		tw.chain().tween_callback(_free_debris.bind(piece))
	# 木くずは板の継ぎ目ごとに散らす
	for i in range(1, tiles):
		_spawn_chips_at(host, position + Vector2((i - 0.5) * TILE, 0))
	_crack_player.play()

func _spawn_chips_at(host: Node, at: Vector2) -> void:
	var saved := position
	position = at
	_spawn_chips(host)
	position = saved
