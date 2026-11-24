class_name Lever extends Area2D
## 近くで ↑（move_up）を押すたびに倒す／戻すを切り替え、door に指定した LeverDoor を開け閉めする。
## door 未指定なら、同じ親の中でいちばん近い LeverDoor を使う。
## 状態はコミットに記録する（"versioned"）。スプライトはフレーム 0 = 戻した状態、1 = 倒した状態。

@export var door: LeverDoor

var pulled := false
var _player: CharacterBody2D

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _hint: Hint = $Hint

func _ready() -> void:
	add_to_group("versioned")
	if door == null:
		door = _find_nearest_door()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_apply()

func _find_nearest_door() -> LeverDoor:
	var best: LeverDoor = null
	for n in get_parent().get_children():
		if n is LeverDoor and (best == null \
				or global_position.distance_to(n.global_position) < global_position.distance_to(best.global_position)):
			best = n
	return best

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		_player = body
		_apply()

func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null
		_apply()

# SubViewport 内なので水晶玉と同じく Input をポーリングする
func _physics_process(_delta: float) -> void:
	if _player == null or CrystalBall.talking:
		return
	if Input.is_action_just_pressed("move_up"):
		toggle()

func toggle() -> void:
	pulled = not pulled
	_apply()
	if door:
		door.set_opened(pulled)

func _apply() -> void:
	_sprite.stop()
	_sprite.frame = 1 if pulled else 0
	_hint.visible = _player != null

## コミットメッセージに書く、この物の変化（old → new）。書かない変化なら ""（原文。表示時に tr する）
func describe_change(old: Variant, new: Variant) -> String:
	if (old == true) == (new == true):
		return ""
	return "レバーを倒した" if (new == true) else "レバーを戻した"

func save_state() -> Variant:
	return pulled

## 扉側も自分の状態を記録しているので、ここでは見た目だけ戻す
func load_state(v: Variant) -> void:
	pulled = bool(v)
	_apply()
