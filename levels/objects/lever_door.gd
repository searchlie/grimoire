class_name LeverDoor extends Area2D
## レバーで開く扉（1x2 タイル）。閉じている間は StaticBody2D でプレイヤーを通さない。
## 状態はコミットに記録する（シャッターと同じく "versioned" グループで save_state / load_state）。
## スプライトはフレーム 0 = 閉（正面）、1 = 開（細い側面）。枠は左＋上辺がプレイヤーの奥（FrameBack）、右がプレイヤーの手前（FrameFront, z_index 1）。

var opened := false

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _blocker: CollisionShape2D = $Blocker/CollisionShape2D

func _ready() -> void:
	add_to_group("versioned")
	_apply()

func open() -> void:
	set_opened(true)

func close() -> void:
	set_opened(false)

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
## レバーが開け閉めするので、レバーの側で書く
func describe_change(_old: Variant, _new: Variant) -> String:
	return ""

func save_state() -> Variant:
	return opened

func load_state(v: Variant) -> void:
	opened = bool(v)
	_apply()
