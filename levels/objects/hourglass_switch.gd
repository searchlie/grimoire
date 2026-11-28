class_name HourglassSwitch extends Area2D
## 砂時計のタイマースイッチ（試作、Issue #42 の B エリア向け）。近くで ↑ を押すとひっくり返り、
## 砂が落ちきるまで door の扉が開く。
## 状態は「残りフレーム数」（整数）だけをコミットに記録する（"versioned"）。0 = 止まっている（砂は下）。
## 時間は今の作業ツリーでだけ減る（ポーズ中・別ブランチにいる間は止まる）。
## 扉の開け閉めは残りフレーム数から決まるので、扉の側は記録しない（記録が 2 か所で食い違わないように）。
## スプライトは hourglass_timer.png（9 コマ）：0 = 上が満杯 … 8 = 下に溜まった（止まっている）。
## ひっくり返す回転は見た目だけの演出で、記録しない。ロード・マージの直後は回さずにコマだけ合わせる。

## 砂が落ちきるまでのフレーム数（60 = 1 秒）
@export var duration_frames := 60
## 開け閉めする扉（LeverDoor）
@export var door: NodePath
## ひっくり返す回転の秒数
@export var flip_seconds := 0.25

const LAST_FRAME := 8

var remaining := 0
var _player: CharacterBody2D
var _tween: Tween

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _hint: Hint = $Hint

func _ready() -> void:
	add_to_group("versioned")
	_hint.visible = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	# 扉の状態はこのスイッチから決まるので、扉は記録しない（扉の _ready の後で外す）
	_detach_door.call_deferred()
	_apply()

func _detach_door() -> void:
	var d := _door()
	if d:
		d.remove_from_group("versioned")
		d.set_opened(remaining > 0)

func _door() -> LeverDoor:
	return get_node_or_null(door) as LeverDoor

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		_player = body
		_hint.visible = remaining == 0

func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null
		_hint.visible = false

# SubViewport の中にあるため、水晶玉と同じく Input をポーリングする
func _physics_process(_delta: float) -> void:
	if remaining > 0:
		remaining -= 1
		if remaining == 0:
			_apply()
		else:
			_apply_sprite()
		return
	if _player and not CrystalBall.talking and Input.is_action_just_pressed("move_up"):
		flip()

## ひっくり返して砂を落とし始める（止まっているときだけ）
func flip() -> void:
	if remaining > 0:
		return
	remaining = duration_frames
	_apply()
	# 下に溜まった絵（8）を 180° 回すと、上が満杯の絵（0）とほぼ同じになる。回し終えたら 0 に差し替える
	_kill_tween()
	_sprite.frame = LAST_FRAME
	_sprite.rotation = 0.0
	_tween = create_tween()
	_tween.tween_property(_sprite, "rotation", PI, flip_seconds) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void:
		_sprite.rotation = 0.0
		_tween = null
		_apply_sprite())

func _apply() -> void:
	var d := _door()
	if d:
		d.set_opened(remaining > 0)
	_hint.visible = _player != null and remaining == 0
	_apply_sprite()

## 残りの割合でコマを選ぶ（満杯 = 0、残りわずか = 7、止まっている = 8）
func _apply_sprite() -> void:
	if _tween:
		return  # 回している途中は回し終えるまで絵を変えない
	if remaining <= 0:
		_sprite.frame = LAST_FRAME
	else:
		var r := float(remaining) / float(duration_frames)
		_sprite.frame = clampi(LAST_FRAME - ceili(r * LAST_FRAME), 0, LAST_FRAME - 1)

func _kill_tween() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	_sprite.rotation = 0.0

## コミットメッセージに書く、この物の変化（old → new）。書かない変化なら ""（原文。表示時に tr する）
func describe_change(old: Variant, new: Variant) -> String:
	var was := 0 if old == null else int(old)
	var now := 0 if new == null else int(new)
	return "砂時計をひっくり返した" if was == 0 and now > 0 else ""

func save_state() -> Variant:
	return remaining

## コミットから戻すときは回さずに切り替える
func load_state(v: Variant) -> void:
	_kill_tween()
	remaining = maxi(int(v), 0)
	_apply()
