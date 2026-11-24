class_name KeyDoor extends Area2D
## 鍵で開く扉（1x2 タイル）。鍵を持って近づくと Hint が出て、↑（move_up）で開く。
## 鍵は扉の鍵穴へ飛んでいって消え、扉は開きっぱなしになる（閉め直すにはコミットを戻す）。
## レバーで開く LeverDoor とは別クラスなので、レバーに勝手に操作されない。
## 状態はコミットに記録する（"versioned"）。スプライトはフレーム 0 = 閉（正面）、1 = 開（細い側面）。
## 枠は左＋上辺がプレイヤーの奥（FrameBack）、右がプレイヤーの手前（FrameFront, z_index 1）。鍵（z_index 2）はさらに手前

## 開いたときの「ガチャッ」（tools/gen_sfx.py で合成）
const UNLOCK_SOUND := preload("res://assets/sfx/key_unlock.wav")
## 鍵が飛んでいく先（扉の足元からの位置。錠前の位置に合わせる）
const KEYHOLE_OFFSET := Vector2(0, -12)

## 蝶番を右にする（開いた扉が右端に寄り、枠の奥・手前も左右反転する）
@export var hinge_right := false

var opened := false
var _player: CharacterBody2D
## 鍵が飛んでいる途中（二重に使わない）
var _unlocking := false
var _sound: AudioStreamPlayer

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _blocker: CollisionShape2D = $Blocker/CollisionShape2D
@onready var _hint: Hint = $Hint

func _ready() -> void:
	add_to_group("versioned")
	for s in [_sprite, $FrameBack, $FrameFront]:
		s.flip_h = hinge_right
	add_to_group("key_doors")
	_sound = AudioStreamPlayer.new()
	_sound.stream = UNLOCK_SOUND
	add_child(_sound)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_apply()

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		_player = body

func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null

# SubViewport 内なので水晶玉と同じく Input をポーリングする
func _physics_process(_delta: float) -> void:
	#_hint.visible = false
	# 鍵を持って触れるだけで自動で使う場合
	#if _can_unlock() and not CrystalBall.talking:
	_hint.visible = _can_unlock()
	if _can_unlock() and not CrystalBall.talking and Input.is_action_just_pressed("move_up"):
		_unlock()

func _can_unlock() -> bool:
	return is_waiting_for_key() and not Key.held_keys(get_tree()).is_empty()

## 閉じていて、プレイヤーが前にいて、鍵を使える状態（石の中でない）。持っている鍵を光らせるのに使う
func is_waiting_for_key() -> bool:
	return not opened and not _unlocking and _player != null 		and (not _player.has_method("can_use_keys") or _player.can_use_keys())

func _unlock() -> void:
	var key: Key = Key.held_keys(get_tree())[0]
	# 状態はすぐ「開」にする（鍵が飛んでいる間にコミットしても、鍵は使用済み・扉は開で揃う）。
	# 見た目と音だけ、鍵が鍵穴に着いた瞬間に切り替える
	opened = true
	_unlocking = true
	_blocker.set_deferred("disabled", true)
	key.use(global_position + KEYHOLE_OFFSET, func():
		if not _unlocking:
			return  # 飛んでいる間にコミットから戻された
		_unlocking = false
		_sound.play()
		_apply(), hinge_right)

func set_opened(v: bool) -> void:
	if opened == v:
		return
	opened = v
	_apply()

func _apply() -> void:
	_sprite.stop()
	_sprite.frame = 1 if opened else 0
	# 物理コールバック中に呼ばれても安全なように遅延で切り替える
	_blocker.set_deferred("disabled", opened)

## コミットメッセージに書く、この物の変化（old → new）。書かない変化なら ""（原文。表示時に tr する）
func describe_change(old: Variant, new: Variant) -> String:
	return "鍵で扉を開けた" if (new == true) and not (old == true) else ""

func save_state() -> Variant:
	return opened

func load_state(v: Variant) -> void:
	_unlocking = false
	opened = bool(v)
	_apply()
