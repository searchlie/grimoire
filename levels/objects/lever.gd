class_name Lever extends Area2D
## 近くで ↑（move_up）を押すと倒れ、door に指定した LeverDoor を開ける（Issue #43、B エリア向け）。
## duration_frames > 0 のときはタイマー付き：倒してからそのフレーム数が経つと、ひとりでに戻って扉が閉まる。
## 倒れている間は ↑ で戻せない（戻るのを待つ）。duration_frames = 0 なら ↑ のたびに倒す／戻すを切り替える。
## 状態は「残りフレーム数」（整数）だけをコミットに記録する（"versioned"）。0 = 戻っている。
## タイマーなしで倒しっぱなしのときは -1。時間は今の作業ツリーでだけ減る（ポーズ中・別ブランチにいる間は止まる）。
## 扉の開け閉めはレバーの状態から決まるので、扉の側は記録しない（マージで扉とレバーが食い違わないように）。
## 残り時間の表示は HourglassTimer（扉の上に置く砂時計）がこのレバーを読んで行う。
## スプライトはフレーム 0 = 戻した状態、1 = 倒した状態。

signal pulled  ## プレイ中に ↑ で倒したとき（ロード・マージでは出さない。砂時計を回す演出用）

## 倒してからひとりでに戻るまでのフレーム数（60 = 1 秒）。0 ならタイマーなし
@export var duration_frames := 0
## 開け閉めする扉（LeverDoor）
@export var door: NodePath

## 残りフレーム数。0 = 戻っている、-1 = タイマーなしで倒れている
var remaining := 0
var _player: CharacterBody2D

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _hint: Hint = $Hint

func is_pulled() -> bool:
	return remaining != 0

func _ready() -> void:
	add_to_group("versioned")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	# 扉の状態はこのレバーから決まるので、扉は記録しない（扉の _ready の後で外す）
	_detach_door.call_deferred()
	_apply()

func _detach_door() -> void:
	var d := _door()
	if d:
		d.remove_from_group("versioned")
	_apply()

func _door() -> LeverDoor:
	return get_node_or_null(door) as LeverDoor

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		_player = body
		_apply()

func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null
		_apply()

# SubViewport の中にあるため、水晶玉と同じく Input をポーリングする
func _physics_process(_delta: float) -> void:
	if remaining > 0:
		remaining -= 1
		if remaining == 0:
			_apply()
		return
	if _player and not CrystalBall.talking and Input.is_action_just_pressed("move_up"):
		toggle()

## 倒す（タイマー付きなら戻っているときだけ）。タイマーなしなら倒す／戻すを切り替える
func toggle() -> void:
	if duration_frames > 0:
		if remaining != 0:
			return
		remaining = duration_frames
	else:
		remaining = 0 if remaining != 0 else -1
	_apply()
	if remaining != 0:
		pulled.emit()

func _apply() -> void:
	_sprite.frame = 1 if is_pulled() else 0
	# タイマー付きで倒れている間は操作できないので、ヒントを出さない
	_hint.visible = _player != null and (duration_frames == 0 or remaining == 0)
	var d := _door()
	if d:
		d.set_opened(is_pulled())

## コミットメッセージに書く、この物の変化（old → new）。書かない変化なら ""（原文。表示時に tr する）
func describe_change(old: Variant, new: Variant) -> String:
	var was := old != null and int(old) != 0
	var now := new != null and int(new) != 0
	if was == now:
		return ""
	return "レバーを倒した" if now else "レバーを戻した"

func save_state() -> Variant:
	return remaining

func load_state(v: Variant) -> void:
	remaining = int(v) if v != null else 0
	if duration_frames > 0:
		remaining = maxi(remaining, 0)
	_apply()
