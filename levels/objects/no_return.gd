class_name NoReturn extends Area2D
## 戻れない入口。プレイヤーが触れると独り言を出し、少し引き返させる（a_01 の左の入口）。
## 部屋の状態を持たないので git 管理（versioned）には入れない。

@export_multiline var message := "空間の魔導書を取り戻すまでは帰れない⋯⋯！"
## 引き返す距離（px）。右向きに歩いて戻る
@export var walk_back := 32.0

const BALLOON_SCENE := "res://addons/dialogue_manager/example_balloon/small_example_balloon.tscn"
const BALLOON_FONT_SIZE := 16

var _busy := false
var _dialogue: DialogueResource

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if _busy or not body is CharacterBody2D:
		return
	_turn_back(body)

func _turn_back(player: CharacterBody2D) -> void:
	_busy = true
	# 演出中は C / R / Shift / ポーズなどを止める（水晶玉の会話中フラグを借りる。treasure_chest.gd と同じ）
	CrystalBall.talking = true
	player.velocity = Vector2.ZERO
	player.set_physics_process(false)
	player.animated_sprite_2d.play("idle")
	player.state = player.PLAYER_STATE.IDLE

	if _dialogue == null:
		_dialogue = DialogueManager.create_resource_from_text("~ start\n%s\n=> END" % message)
	var balloon_root := DialogueManager.show_dialogue_balloon_scene(BALLOON_SCENE, _dialogue, "start")
	var balloon: Control = balloon_root.get_node("Balloon")
	balloon.theme = balloon.theme.duplicate()
	balloon.theme.default_font_size = BALLOON_FONT_SIZE
	await DialogueManager.dialogue_ended

	# 右を向いて歩いて引き返す
	if is_instance_valid(player):
		player.scale.y = 1
		player.rotation = 0
		player.animated_sprite_2d.play("run")
		var start_x := player.position.x
		while is_instance_valid(player) and player.position.x < start_x + walk_back:
			player.velocity = Vector2(player.move_speed, 0)
			player.move_and_slide()
			await get_tree().physics_frame
			if is_instance_valid(player) and player.get_real_velocity().x <= 0.0:
				break
	# 閉じた Space がジャンプにならないよう、少し待ってから動けるようにする
	await get_tree().physics_frame
	CrystalBall.talking = false
	_busy = false
	if is_instance_valid(player):
		player.velocity = Vector2.ZERO
		player.state = player.PLAYER_STATE.IDLE
		player.animated_sprite_2d.play("idle")
		player.set_physics_process(true)

func _exit_tree() -> void:
	if _busy:
		CrystalBall.talking = false
