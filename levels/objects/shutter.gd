class_name Shutter extends Node2D
## 下りて左右の部屋を仕切る柱（3 面）。柱の出っ張りに乗ったら下りる。
## 状態はコミットに記録するので、R・Shift などで戻すと開いた状態にも戻る（壊れる床と同じ、仕様 項目14）。
## main はグループ "versioned" のノードの save_state / load_state を使う。

const CLOSE_SOUND := preload("res://assets/sfx/crack.wav")
## 下りる距離（px）。柱の下の隙間（1 タイル）をふさぐ
@export var drop := 32.0
## 下りきるまでの時間（秒）
@export var duration := 0.35

var closed := false
var _tween: Tween
var _sound: AudioStreamPlayer

@onready var _body: TileMapLayer = $Body
@onready var _triggers: Array[Area2D] = [$TriggerLeft, $TriggerRight]

func _ready() -> void:
	add_to_group("versioned")
	_sound = AudioStreamPlayer.new()
	_sound.stream = CLOSE_SOUND
	add_child(_sound)

## 柱の出っ張り（左右）に立ったら下りる。トリガーは出っ張りの上の薄い範囲（跳んで通り過ぎただけでは下りない）
func _physics_process(_delta: float) -> void:
	if closed:
		return
	for trigger in _triggers:
		for body in trigger.get_overlapping_bodies():
			if body is CharacterBody2D and (body as CharacterBody2D).is_on_floor():
				close()
				return

func close() -> void:
	closed = true
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(_body, "position:y", drop, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_sound.play()

func save_state() -> Variant:
	return closed

## コミットから戻すときは演出なしで切り替える
func load_state(v: Variant) -> void:
	_kill_tween()
	closed = bool(v)
	_body.position.y = drop if closed else 0.0

func _kill_tween() -> void:
	if _tween:
		_tween.kill()
		_tween = null
