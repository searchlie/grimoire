class_name GrimoireTrap extends Area2D
## 魔法の罠つきの魔導書（a_11 デスカルテスの部屋）。近くで ↑（move_up）を押すと、
## エヴェレッタの背後に渦（effects/vortex.tscn）が開いて吸い込み、暗転して target_room の target_entrance へ飛ぶ。
## 行き先の指定と遷移は RoomExit と同じ。部屋の Exits の子に置くと、Room が reached を拾って main が遷移する。
## 見た目（魔導書のスプライト）は持たない。部屋に置いた魔導書の絵に重ねて置く。

signal reached(target_room: String, target_entrance: StringName, twisted: bool)

@export_file("*.tscn") var target_room: String
@export var target_entrance: StringName

const VORTEX_SCENE := preload("res://effects/vortex.tscn")
## 渦の中心の、プレイヤーの足元からの位置。x は魔導書と反対側（背後）にずらす量
const VORTEX_OFFSET := Vector2(10, -16)
## 渦が開ききってから吸い込みを始めるまで（秒）
const SUCK_DELAY := 0.3
## 吸い込みの長さ（秒）と、その間の回転（ラジアン）
const SUCK_TIME := 0.7
const SUCK_SPIN := TAU * 2.0

var _player: CharacterBody2D
var _busy := false

@onready var _hint: Hint = $Hint

func _ready() -> void:
	_hint.visible = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		_player = body
		_hint.visible = not _busy

func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null
		_hint.visible = false

# SubViewport の中にあるため、プレイヤーと同じく Input をポーリングする（crystal_ball.gd と同じ）
func _physics_process(_delta: float) -> void:
	if _player == null or _busy or _player.in_stone:
		return
	if Input.is_action_just_pressed("move_up"):
		_spring()

func _spring() -> void:
	_busy = true
	# 演出中は C / R / Shift / ポーズなどを止める（会話中と同じフラグを借りる）
	CrystalBall.talking = true
	_hint.visible = false
	var player := _player
	player.velocity = Vector2.ZERO
	player.set_physics_process(false)
	var sprite: AnimatedSprite2D = player.animated_sprite_2d
	sprite.pause()

	# 背後＝魔導書と反対側。渦は部屋に足すので、部屋より後に描かれるプレイヤーの後ろに出る
	var side := signf(player.global_position.x - global_position.x)
	if side == 0.0:
		side = -1.0
	var vortex: ColorRect = VORTEX_SCENE.instantiate()
	get_parent().get_parent().add_child(vortex)
	var center := player.global_position + Vector2(VORTEX_OFFSET.x * side, VORTEX_OFFSET.y)
	vortex.global_position = center - vortex.size / 2.0
	vortex.open()
	await get_tree().create_timer(vortex.open_time + SUCK_DELAY).timeout

	# 吸い込み：渦の中心へ寄りながら回って縮む
	var start_pos := sprite.position
	var target := center - player.global_position
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(sprite, "position", target, SUCK_TIME)
	tw.tween_property(sprite, "rotation", SUCK_SPIN * -side, SUCK_TIME)
	tw.tween_property(sprite, "scale", Vector2.ZERO, SUCK_TIME)
	await tw.finished
	player.visible = false
	sprite.position = start_pos
	sprite.rotation = 0.0
	sprite.scale = Vector2.ONE
	sprite.play()
	await vortex.close()

	# 暗転・移動は main に任せる（物理処理の再開も main の遷移が行う）。
	# 部屋ごとこのノードは消えるので、プレイヤーの再表示は暗転明けに合わせてツリーのタイマーで行う
	CrystalBall.talking = false
	get_tree().create_timer(0.2).timeout.connect(player.show)
	# 行き先が壁の中なら「いしのなかにいる」にする。部屋に入るだけでは石の判定をしないので、
	# 暗転明け（main が物理処理を戻す前）に判定させる
	var main := get_tree().current_scene
	if main.has_method("update_stone"):
		get_tree().create_timer(0.2).timeout.connect(main.update_stone)
	reached.emit(target_room, target_entrance, false)

func _exit_tree() -> void:
	if _busy:
		CrystalBall.talking = false
