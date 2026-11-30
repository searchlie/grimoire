class_name HeldRing extends Sprite2D
## 鏡の指輪を持っている間、プレイヤーの頭上に浮かんでついてくる（鍵の所持表示と同じ見せ方）。
## 持っているかは TreasureChest.has_item で毎フレーム見るので、reset で消え、マージで現れる。
## プレイヤーの子に置く。top_level にして、少し遅れて追いかける。

const ITEM_ID := "mirror_ring"
## 頭上での位置（プレイヤーの足元からの距離。Key.HOLD_OFFSET と同じ）
const HOLD_OFFSET := Vector2(0, -38)
const FOLLOW_SPEED := 10.0
const BOB_AMPLITUDE := 1.5
const BOB_PERIOD := 0.9
## 跳ね返すときの音
const REFLECT_SOUND := preload("res://assets/sfx/reflect.wav")

var _t := 0.0
var _shown := false

@onready var _holder: CharacterBody2D = get_parent()

func _ready() -> void:
	texture = preload("res://assets/sprites/mirror_ring.png")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_level = true
	z_index = 1
	visible = false

func _process(delta: float) -> void:
	var has := TreasureChest.has_item(get_tree(), ITEM_ID)
	# 宝箱の演出中（指輪が箱から飛び出している間）は出さない
	if has and CrystalBall.talking and not _shown:
		has = false
	visible = has
	if not has:
		_shown = false
		return
	if not _holder.get("in_wall"):
		_t += delta
	var bob := sin(_t * TAU / BOB_PERIOD) * BOB_AMPLITUDE
	var target := _holder.global_position + HOLD_OFFSET + Vector2(0, bob)
	if not _shown:
		# 現れた瞬間（部屋に入った直後・マージ直後）は飛んでこないよう定位置に置く
		_shown = true
		_pos = target
	_pos = _pos.lerp(target, 1.0 - exp(-FOLLOW_SPEED * delta))
	global_position = _pos.round()

var _pos := Vector2.ZERO

## 追いかけずに今すぐ頭上の定位置へ置く（部屋に入った直後。前の部屋の位置から飛んでこないように。Key.snap_to_holder と同じ）
func snap_to_holder() -> void:
	_pos = _holder.global_position + HOLD_OFFSET
	global_position = _pos.round()

## 魔法を跳ね返す：「カキーン」と鳴らし、指輪がキラリと光って白く瞬く。終わるまで待てる
func reflect() -> void:
	var sound := AudioStreamPlayer.new()
	sound.stream = REFLECT_SOUND
	sound.finished.connect(sound.queue_free)
	add_child(sound)
	sound.play()
	var sparkle := TreasureChest.Sparkle.new()
	sparkle.position = Vector2(4, -4)
	sparkle.z_index = 1
	add_child(sparkle)
	modulate = Color(3, 3, 3)
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color.WHITE, 0.3)
	await get_tree().create_timer(0.5).timeout
	sparkle.queue_free()
