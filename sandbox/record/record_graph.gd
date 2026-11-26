extends Node
## 記事・itch 用の録画：a_01 の下の床で履歴を作り、ポーズメニューのコミットグラフを開く（Issue #30）。
## 分岐 → マージを 2 回、最後に過去へ reset して置き去りのコミットを作ってから、グラフを開いて矢印キーで移る。
## Movie Maker で撮る：
##   Godot --path . --write-movie out.avi --fixed-fps 60 --resolution 640x352 res://sandbox/record/record_graph.tscn
## 書き出し（docs/media/commit_graph.*）：PNG は「mark shot frame=」の 1 枚を 2 倍、GIF は切り抜かず 1 倍、MP4 は 2 倍。
##   ffmpeg -i out.avi -vf "select='eq(n\,914)',scale=iw*2:ih*2:flags=neighbor" -frames:v 1 commit_graph.png
##   V="trim=start_frame=790:end_frame=1178,setpts=PTS-STARTPTS"（GIF・MP4 の作り方は record_merge_warp.gd と同じ）

const A01 := "res://levels/rooms/a/a_01.tscn"

var main: Node
var player: CharacterBody2D

func _ready() -> void:
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A01
	main.start_entrance = &"start"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	get_tree().current_scene = main  # ポーズメニューは current_scene を main として使う（root の直下に置く必要がある）
	player = main.player
	await _frames(30)
	# 左の足場から下の床へ降りる
	await _walk(1.0, 200.0)
	await _land()
	await _frames(20)
	# 1 回目：sapphire は右へ、ruby は跳んだ頂点で
	await _split_and_merge(1.0)
	var after_first: int = main.store.list_branches()["amethyst"]
	# 2 回目：sapphire は左へ、ruby は跳んだ頂点で
	await _split_and_merge(-1.0)
	await _walk(1.0, 280.0)
	await _commit()
	# 過去へ reset（後ろのコミットが置き去りになる）して、別の道を進む
	main.reset_to(after_first)
	for i in 120:
		if not main._transitioning:
			break
		await _frames(1)
	await _frames(30)
	await _walk(-1.0, 200.0)
	await _commit()
	await _frames(30)
	# グラフを開いて、← で新しい順にコミットをたどる（置き去りのコミットも選べる）
	print("mark pause frame=%d" % Engine.get_frames_drawn())
	await _press(&"pause")
	await _frames(90)
	print("mark shot frame=%d" % Engine.get_frames_drawn())
	for k in [KEY_LEFT, KEY_LEFT, KEY_LEFT, KEY_LEFT, KEY_LEFT, KEY_LEFT]:
		await _key(k)
		await _frames(30)
	await _frames(60)
	print("mark end frame=%d" % Engine.get_frames_drawn())
	get_tree().quit()

## 分岐 → sapphire は dir 方向へ歩いてコミット → ruby は真上に跳んで頂点でコミット → マージ
func _split_and_merge(dir: float) -> void:
	var x := player.position.x
	await _press(&"switch_branch")
	await _frames(40)
	await _walk(dir, x + 40.0 * dir)
	await _commit()
	await _press(&"switch_branch")
	await _frames(30)
	Input.action_press("jump")
	await _frames(3)
	for i in 90:
		if player.velocity.y >= 0.0:
			break
		await _frames(1)
	await _press(&"quick_save")
	await _land()
	Input.action_release("jump")
	await _frames(20)
	await _press(&"merge_branch")
	await _frames(10)
	await _land()
	await _frames(30)

func _commit() -> void:
	await _press(&"quick_save")
	await _frames(25)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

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

func _key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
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
