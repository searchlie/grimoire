class_name TreasureChest extends Area2D
## 宝箱。近くで ↑（move_up）を押すと開き、中の品（item_texture）が飛び出してキラリと光り、
## 「<item_name>を手に入れた！」と出す。開けたかどうか（＝品を持っているか）はコミットに記録する（"versioned"）。
## 原点は足元（床の高さ）。

signal item_obtained(item_name: String)

## 表示名（原文。「〜を手に入れた！」に使う）
@export var item_name := "鏡の指輪"
## 記録に使う品の ID。持っている間は "item/<item_id>" = true を記録する
@export var item_id := "mirror_ring"
@export var item_texture: Texture2D = preload("res://assets/sprites/mirror_ring.png")

## 飛び出す高さ（px）と時間（秒）
const POP_HEIGHT := 20.0
const POP_TIME := 0.45
## 光ってからメッセージまでの間（秒）
const SPARKLE_TIME := 0.5
const BALLOON_SCENE := "res://addons/dialogue_manager/example_balloon/small_example_balloon.tscn"
const BALLOON_FONT_SIZE := 16
## 品が飛び出すときの音（鍵の入手と同じ）
const PICKUP_SOUND := preload("res://assets/sfx/key_pickup.wav")

## 記録する状態の文字列。開けたら "OPEN"、まだなら "CLOSED"（以前のセーブは "OPEN:<品名>"）
const STATE_CLOSED := "CLOSED"
const STATE_OPEN := "OPEN"

## 開けたか（＝中の品を持っているか）。コミットに記録する（"versioned"）
var opened := false

## 品を持っているか。開けた宝箱の記録（main.world_state。別の部屋の宝箱も含む）と、今の部屋の宝箱を見る。
## コミットを戻すと記録ごと戻るので、持っていない状態に戻る
static func has_item(tree: SceneTree, id: String) -> bool:
	for n in tree.get_nodes_in_group("treasure_chests"):
		if n.opened and n.item_id == id:
			return true
	var main := tree.current_scene
	return main != null and "world_state" in main and main.world_state.has("item/" + id)

var _player: CharacterBody2D
var _busy := false
var _dialogue: DialogueResource

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _hint: Hint = $Hint

func _ready() -> void:
	add_to_group("versioned")
	add_to_group("treasure_chests")
	_hint.visible = false
	_apply()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _apply() -> void:
	_sprite.frame = 1 if opened else 0
	if _hint:
		_hint.visible = _player != null and not _busy and not opened

## コミットメッセージに書く、この物の変化（old → new）。書かない変化なら ""（原文。表示時に tr する）
func describe_change(old: Variant, new: Variant) -> String:
	return "宝箱を開けた" if _is_open(new) and not _is_open(old) else ""

static func _is_open(v: Variant) -> bool:
	return v is String and String(v).begins_with(STATE_OPEN)

func save_state() -> Variant:
	return STATE_OPEN if opened else STATE_CLOSED

## 所持品の記録のキー（main._save_item）
func item_key(_state_key: String) -> String:
	return "item/" + item_id

func holds_item() -> bool:
	return opened

## コミットから戻すときは演出なしで切り替える
func load_state(v: Variant) -> void:
	opened = _is_open(v)
	_apply()

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		_player = body
		_hint.visible = not _busy and not opened

func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null
		_hint.visible = false

# SubViewport の中にあるため Input をポーリングする（crystal_ball.gd と同じ）
func _physics_process(_delta: float) -> void:
	if _player == null or _busy or opened or _player.in_wall:
		return
	if Input.is_action_just_pressed("move_up"):
		_open()

func _open() -> void:
	_busy = true
	opened = true
	# 演出中は C / R / Shift / ポーズなどを止める（水晶玉の会話中フラグを借りる）
	CrystalBall.talking = true
	_hint.visible = false
	var player := _player
	player.stop()
	player.set_physics_process(false)
	_sprite.frame = 1

	# 飛び出す：箱のふちから上へ、勢いよく出てふわっと止まる
	var item := Sprite2D.new()
	item.texture = item_texture
	item.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	item.position = Vector2(0, -12)
	item.z_index = 1
	add_child(item)
	var sound := AudioStreamPlayer.new()
	sound.stream = PICKUP_SOUND
	sound.finished.connect(sound.queue_free)
	add_child(sound)
	sound.play()
	var tw := create_tween()
	tw.tween_property(item, "position:y", -12.0 - POP_HEIGHT, POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished

	# キラリ：指輪の右上に十字の光
	var sparkle := Sparkle.new()
	sparkle.position = item.position + Vector2(4, -4)
	sparkle.z_index = 2
	add_child(sparkle)
	await get_tree().create_timer(SPARKLE_TIME).timeout

	if _dialogue == null:
		_dialogue = DialogueManager.create_resource_from_text("~ start\n%sを手に入れた！\n=> END" % item_name)
	var balloon_root := DialogueManager.show_dialogue_balloon_scene(BALLOON_SCENE, _dialogue, "start")
	var balloon: Control = balloon_root.get_node("Balloon")
	balloon.theme = balloon.theme.duplicate()
	balloon.theme.default_font_size = BALLOON_FONT_SIZE
	await DialogueManager.dialogue_ended
	# 閉じた Space がジャンプにならないよう、少し待ってから動けるようにする
	await get_tree().physics_frame
	await get_tree().physics_frame
	item.queue_free()
	sparkle.queue_free()
	CrystalBall.talking = false
	_busy = false
	if is_instance_valid(player):
		player.set_physics_process(true)
	item_obtained.emit(item_name)

func _exit_tree() -> void:
	if _busy:
		CrystalBall.talking = false


## 十字のキラリ。0 → 最大 → 0 と伸び縮みし、終わったら消えない（呼び出し側が消す）
class Sparkle extends Node2D:
	const COLOR := Color(1, 1, 1)
	const LENGTH := 5
	var _len := 0.0

	func _ready() -> void:
		var tw := create_tween()
		tw.tween_method(_set_len, 0.0, float(LENGTH), 0.12)
		tw.tween_method(_set_len, float(LENGTH), 0.0, 0.25)

	func _set_len(v: float) -> void:
		_len = v
		queue_redraw()

	func _draw() -> void:
		var n := int(round(_len))
		if n <= 0:
			return
		draw_rect(Rect2(0, 0, 1, 1), COLOR)
		for i in range(1, n + 1):
			var c := COLOR if i < n else Color(COLOR, 0.6)
			for d in [Vector2(i, 0), Vector2(-i, 0), Vector2(0, i), Vector2(0, -i)]:
				draw_rect(Rect2(d, Vector2.ONE), c)
		if n >= 2:
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_rect(Rect2(d, Vector2.ONE), Color(COLOR, 0.6))
