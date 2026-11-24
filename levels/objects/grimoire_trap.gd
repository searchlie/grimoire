class_name GrimoireTrap extends Area2D
## 魔法の罠つきの魔導書（a_11 デスカルテスの部屋）。近くで ↑（move_up）を押すと「魔導書を取り返しますか？」と聞く。
## 「はい」でエヴェレッタの背後に渦（effects/vortex.tscn）が開く。「いいえ」なら何も起きない。
## ・鏡の指輪なし：エヴェレッタが吸い込まれる → ベッドのデスカルテスの鼻提灯が割れて起き上がり、ひとこと言う
##   → 暗転して target_room の target_entrance へ飛ぶ
## ・鏡の指輪あり：罠が跳ね返り、パジャマ姿のデスカルテスがベッドから飛び出して渦に吸われる → 一拍おいてエンディング
## 行き先の指定と遷移は RoomExit と同じ。部屋の Exits の子に置くと、Room が reached を拾って main が遷移する。
## 見た目（魔導書のスプライト）は持たない。部屋に置いた魔導書の絵に重ねて置く。

signal reached(target_room: String, target_entrance: StringName, twisted: bool)
## 鏡の指輪で罠を跳ね返し、デスカルテスが渦に消えた
signal deathcartes_trapped

@export_file("*.tscn") var target_room: String
@export var target_entrance: StringName
## ベッドのデスカルテス（AnimatedSprite2D。アニメ sleep / pop / sit / empty）
@export var bed: AnimatedSprite2D

const VORTEX_SCENE := preload("res://effects/vortex.tscn")
const PAJAMA_TEXTURE := preload("res://assets/sprites/deathcartes_pajama.png")
const MIRROR_RING := "鏡の指輪"
const LINE_WITHOUT_RING := "デスカルテス: またネズミが罠にかかったか…"
## 調べたときの問い。「はい」を選ぶと answer_yes が true になる（Dialogue Manager の選択肢。self はこのノード）
const QUESTION := "~ start
魔導書を取り返しますか？
- はい
	set answer_yes = true
- いいえ
	エヴェレッタ: …やめておこう。
=> END"
const BALLOON_SCENE := "res://addons/dialogue_manager/example_balloon/small_example_balloon.tscn"
const BALLOON_FONT_SIZE := 16
## 渦の中心の、プレイヤーの足元からの位置。x は魔導書と反対側（背後）にずらす量
const VORTEX_OFFSET := Vector2(10, -16)
## 渦が開ききってから吸い込みを始めるまで（秒）
const SUCK_DELAY := 0.3
## 吸い込みの長さ（秒）と、その間の回転（ラジアン）
const SUCK_TIME := 0.7
const SUCK_SPIN := TAU * 2.0
## 鼻提灯が割れてから起き上がるまで、起き上がってからセリフまで（秒）
const POP_TIME := 0.4
const SIT_TIME := 0.4
## パジャマ姿：ベッド左上からの飛び出し位置（足元）、飛ぶ時間と山の高さ
const PAJAMA_START := Vector2(34, 20)
const LEAP_TIME := 0.5
const LEAP_HEIGHT := 24.0
## パジャマ姿（32x32、足元はマスの下から 2px 上）の足元から体の中央（画像の中央）まで
const PAJAMA_HALF_HEIGHT := 14.0
## パジャマ姿のコマ（0〜2 歩き、3 両手を上げる）：飛び出し中と吸い込み中
const PAJAMA_FRAME_LEAP := 1
const PAJAMA_FRAME_SUCK := 3

## デスカルテスが渦に消えてからエンディングに入るまで（秒）
const ENDING_DELAY := 1.2
const ENDING_SCENE := "res://ui/ending/ending.tscn"

## デスカルテスが渦に消えたか（部屋に入り直してもベッドは空のまま）。コミットには入れない
static var deathcartes_gone := false

var _player: CharacterBody2D
var _busy := false
## 問いで「はい」を選んだか
var answer_yes := false

@onready var _hint: Hint = $Hint

func _ready() -> void:
	_hint.visible = false
	# ベッドは自分の _ready で autoplay（sleep）するので、その後に切り替える
	if bed and deathcartes_gone:
		bed.play.call_deferred(&"empty")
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
	# 問い・演出中は C / R / Shift / ポーズなどを止める（会話中と同じフラグを借りる）
	CrystalBall.talking = true
	_hint.visible = false
	var player := _player
	player.velocity = Vector2.ZERO
	player.set_physics_process(false)

	answer_yes = false
	await _say_text(QUESTION)
	if not answer_yes:
		CrystalBall.talking = false
		_busy = false
		_hint.visible = _player != null
		if is_instance_valid(player):
			player.set_physics_process(true)
		return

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

	if TreasureChest.has_item(get_tree(), MIRROR_RING) and bed and not deathcartes_gone:
		await _reflect(player, vortex, center, side)
	else:
		await _suck_player(player, vortex, center, side)

## 指輪なし：エヴェレッタが吸われ、デスカルテスが起きてひとこと → 暗転して target へ
func _suck_player(player: CharacterBody2D, vortex: ColorRect, center: Vector2, side: float) -> void:
	var sprite: AnimatedSprite2D = player.animated_sprite_2d
	sprite.pause()
	# 吸い込み：渦の中心へ寄りながら回って縮む
	var start_pos := sprite.position
	_play_twist_sound()
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(sprite, "position", center - player.global_position, SUCK_TIME)
	tw.tween_property(sprite, "rotation", SUCK_SPIN * -side, SUCK_TIME)
	tw.tween_property(sprite, "scale", Vector2.ZERO, SUCK_TIME)
	await tw.finished
	player.visible = false
	sprite.position = start_pos
	sprite.rotation = 0.0
	sprite.scale = Vector2.ONE
	sprite.play()
	await vortex.close()

	if bed and not deathcartes_gone:
		bed.play(&"pop")
		await get_tree().create_timer(POP_TIME).timeout
		bed.play(&"sit")
		await get_tree().create_timer(SIT_TIME).timeout
		await _say(LINE_WITHOUT_RING)

	# 暗転・移動は main に任せる（物理処理の再開も main の遷移が行う）。
	# 部屋ごとこのノードは消えるので、プレイヤーの再表示は暗転明けに合わせてツリーのタイマーで行う
	CrystalBall.talking = false
	get_tree().create_timer(0.2).timeout.connect(player.show)
	# 行き先が壁の中なら「かべのなかにいる」にする。部屋に入るだけでは石の判定をしないので、
	# 暗転明け（main が物理処理を戻す前）に判定させる
	var main := get_tree().current_scene
	if main.has_method("update_stone"):
		get_tree().create_timer(0.2).timeout.connect(main.update_stone)
	reached.emit(target_room, target_entrance, false)

## 指輪あり：指輪がキラリと光って罠が跳ね返り、デスカルテスがベッドから飛び出して渦に吸われる
func _reflect(player: CharacterBody2D, vortex: ColorRect, center: Vector2, side: float) -> void:
	var sparkle := TreasureChest.Sparkle.new()
	sparkle.position = Vector2(0, -16)
	sparkle.z_index = 2
	player.add_child(sparkle)
	await get_tree().create_timer(0.4).timeout
	sparkle.queue_free()

	bed.play(&"pop")
	await get_tree().create_timer(POP_TIME).timeout
	bed.play(&"empty")
	var pj := Sprite2D.new()
	pj.texture = PAJAMA_TEXTURE
	pj.hframes = 4
	pj.frame = PAJAMA_FRAME_LEAP
	pj.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# 原点は体の中央（回転・縮小の中心）。渦より後・プレイヤーより前のツリー順なので、渦の手前・エヴェレッタの後ろに描かれる
	vortex.get_parent().add_child(pj)
	var from := bed.global_position + PAJAMA_START + Vector2(0, -PAJAMA_HALF_HEIGHT)
	pj.global_position = from
	# 飛び出し：放物線で渦の中心へ
	var to := center
	var leap := create_tween()
	leap.tween_method(func(t: float):
		pj.global_position = from.lerp(to, t) + Vector2(0, -LEAP_HEIGHT * 4.0 * t * (1.0 - t)), 0.0, 1.0, LEAP_TIME)
	await leap.finished
	# 吸い込み：手足をばたつかせながら回って縮む
	pj.frame = PAJAMA_FRAME_SUCK
	_play_twist_sound()
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(pj, "global_position", center, SUCK_TIME)
	tw.tween_property(pj, "rotation", SUCK_SPIN * side, SUCK_TIME)
	tw.tween_property(pj, "scale", Vector2.ZERO, SUCK_TIME)
	await tw.finished
	pj.queue_free()
	await vortex.close()

	deathcartes_gone = true
	deathcartes_trapped.emit()
	# 一拍おいてエンディングへ。操作は止めたまま（CrystalBall.talking も戻さない）
	await get_tree().create_timer(ENDING_DELAY).timeout
	CrystalBall.talking = false
	get_tree().change_scene_to_file(ENDING_SCENE)

## 渦に吸い込まれる音（main の twist_sound を借りる）
func _play_twist_sound() -> void:
	var main := get_tree().current_scene
	if main and "twist_sound" in main and main.twist_sound:
		main.twist_sound.play()

## 画面下の吹き出しで 1 行しゃべらせ、閉じるまで待つ
func _say(line: String) -> void:
	await _say_text("~ start
%s
=> END" % line)

## Dialogue Manager の台本（~ start から）を吹き出しで出し、閉じるまで待つ。台本の中の self はこのノード
func _say_text(text: String) -> void:
	var res := DialogueManager.create_resource_from_text(text)
	var balloon_root := DialogueManager.show_dialogue_balloon_scene(BALLOON_SCENE, res, "start", [self])
	var balloon: Control = balloon_root.get_node("Balloon")
	balloon.theme = balloon.theme.duplicate()
	balloon.theme.default_font_size = BALLOON_FONT_SIZE
	await DialogueManager.dialogue_ended
	# 閉じた Space がジャンプにならないよう、少し待つ
	await get_tree().physics_frame
	await get_tree().physics_frame

func _exit_tree() -> void:
	if _busy:
		CrystalBall.talking = false
