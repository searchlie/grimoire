extends Node
## 記事・itch 用の録画：a_01 の下の床で、左右に分かれてマージし、コンフリクトで詠唱が割れる（Issue #30）。
## 分岐 → sapphire は右へ歩いてコミット → ruby は左へ歩いてコミット → マージ。
## 同じ x 軸を逆向きに動かしたのでコンフリクトになり、詠唱が `git merge` で止まって割れ落ちる。
## Movie Maker で撮る（出力の「mark split frame=」の少し前から切り出す）：
##   Godot --path . --write-movie out.avi --fixed-fps 60 --resolution 640x352 res://sandbox/record/record_conflict.tscn
## 切り抜きと変換は record_merge_warp.gd の頭のコマンドと同じ。範囲は
##   V="trim=start_frame=187:end_frame=583,setpts=PTS-STARTPTS,crop=336:120:66:232"

const A01 := "res://levels/rooms/a/a_01.tscn"
const SPLIT_X := 260.0
const RIGHT_X := 310.0
const LEFT_X := 210.0

var main: Node
var player: CharacterBody2D

func _ready() -> void:
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A01
	main.start_entrance = &"start"
	add_child(main)
	player = main.player
	main._room_title.visible = false  # 切り抜く範囲に部屋名が掛からないよう消す
	await _frames(30)
	# 左の足場から下の床へ降り、分岐する位置へ
	await _walk(1.0, SPLIT_X + 20.0)
	await _land()
	await _walk(-1.0, SPLIT_X)
	await _frames(40)
	print("mark split frame=%d" % Engine.get_frames_drawn())
	# 分岐（分岐した直後は sapphire を操作する）
	await _press(&"switch_branch")
	await _spell_revealed()
	await _frames(15)
	# sapphire：右へ歩いてコミット
	await _walk(1.0, RIGHT_X)
	await _frames(15)
	await _press(&"quick_save")
	await _frames(40)
	# ruby：切り替えた瞬間から左へ歩いてコミット
	Input.action_press("move_left")
	await _press(&"switch_branch")
	await _walk(-1.0, LEFT_X)
	await _frames(15)
	await _press(&"quick_save")
	await _frames(50)
	# マージ → コンフリクト
	await _press(&"merge_branch")
	await _frames(150)
	print("mark end frame=%d" % Engine.get_frames_drawn())
	print("record_conflict done branch=%s pos=%s" % [main.current_branch, player.position])
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await _frames(2)

func _walk(dir: float, x: float) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	Input.action_press(key)
	for i in 600:
		if player.position.x * dir >= x * dir:
			break
		await _frames(1)
	Input.action_release(key)
	await _frames(2)

func _land() -> void:
	await _frames(2)
	for i in 240:
		if player.is_on_floor():
			return
		await _frames(1)

## 詠唱の文字が全部本当の文字に変わるまで待つ
func _spell_revealed() -> void:
	for i in 180:
		if main.spell.text == main.spell._command:
			return
		await _frames(1)
