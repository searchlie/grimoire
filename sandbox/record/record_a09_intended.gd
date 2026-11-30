extends Node
## 記事用の録画：a_09 の想定の解法（5 回マージ、壁の中に入らない）を最初から最後まで。
## 手順は test/integration/room_steps.gd の a09_to_left_room と a09_upper_right_then_goal と同じ。reset はグラフ操作の代わりに main.reset_to(id)。
## ① の分岐は広間（穴の右の縁）で行う。
## 見栄えのため、各マージの前後に間を入れてある。
## Movie Maker で撮る：
##   Godot --path . --write-movie out.avi --fixed-fps 60 --resolution 640x352 res://sandbox/record/record_a09_intended.tscn
## 切り抜き（docs/media/a09_intended.*。部屋全体を 2 倍に）：
##   ffmpeg -i out.avi -an -vf "scale=iw*2:ih*2:flags=neighbor" -c:v libx264 -pix_fmt yuv420p -crf 22 a09_intended.mp4
##   ffmpeg -i out.avi -vf "fps=20,split[a][b];[a]palettegen=stats_mode=diff:max_colors=64[p];[b][p]paletteuse=dither=none" a09_intended.gif

const A09 := "res://levels/rooms/a/a_09.tscn"
const SHAFT_X := 304.0
const PIT_EDGE_X := 225.0
const NOOK_X := 432.0
const EAST_X := 500.0
const GOAL_X := 560.0
const P_Y := 128.0
const R_Y := 64.0
const PIT_Y := 256.0
const L_X := 80.0
const Q_LEDGE_X := 133.5
const PAUSE := 40

var main: Node
var player: CharacterBody2D

func _ready() -> void:
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A09
	main.start_entrance = &"left"
	add_child(main)
	player = main.player
	await _frames(2)
	await _land()
	await _frames(30)
	# 0. 最後のマージの LCA
	await _walk(1, L_X)
	await _press(&"quick_save")
	var b := _head("amethyst")
	await _frames(PAUSE)
	# 1. 広間の穴の右の縁で分岐 → Q の底へ落ち、跳んで左の段の右端へ
	await _walk(1, SHAFT_X)
	await _land()
	await _walk(-1, PIT_EDGE_X + 20.0)
	await _nudge(-1, PIT_EDGE_X)
	await _press(&"switch_branch")
	await _walk_over_pit(-1, 136.0)
	await _press(&"quick_save")
	await _press(&"switch_branch")
	await _step_off(-1)
	await _press(&"quick_save")
	await _frames(PAUSE)
	await _press(&"merge_branch")  # マージ 1
	await _land()
	await _frames(PAUSE)
	await _jump_until(PIT_Y)
	Input.action_press("move_left")
	await _land()
	Input.action_release("move_left")
	Input.action_release("jump")
	await _walk(1, Q_LEDGE_X - 8.0)
	await _nudge(1, Q_LEDGE_X - 1.0)
	await _frames(20)
	# 2. 左下の小部屋 L へ
	await _press(&"switch_branch")
	await _step_off(1)
	await _press(&"quick_save")
	await _press(&"switch_branch")
	await _walk(-1, L_X)
	await _press(&"quick_save")
	await _frames(PAUSE)
	await _press(&"merge_branch")  # マージ 2
	await _land()
	var l := _head("amethyst")
	await _frames(PAUSE)
	# 3. b へ戻って右上 P へ
	await _reset(b)
	await _land()
	await _walk(1, SHAFT_X)
	await _land()
	await _walk(1, NOOK_X)
	await _press(&"switch_branch")
	await _jump_until(P_Y)
	await _press(&"quick_save")
	await _land()
	Input.action_release("jump")
	await _press(&"switch_branch")
	await _walk(1, EAST_X)
	await _press(&"quick_save")
	await _frames(PAUSE)
	await _press(&"merge_branch")  # マージ 3
	await _land()
	await _frames(PAUSE)
	# 4. 右上の小部屋 R へ
	await _press(&"switch_branch")
	await _jump_until(R_Y)
	await _press(&"quick_save")
	await _land()
	Input.action_release("jump")
	await _press(&"switch_branch")
	await _walk(1, GOAL_X)
	await _press(&"quick_save")
	await _frames(PAUSE)
	await _press(&"merge_branch")  # マージ 4
	await _land()
	await _frames(PAUSE)
	# 5. G へ
	await _press(&"switch_branch")
	await _reset(l)
	await _frames(PAUSE)
	await _press(&"switch_branch")
	await _frames(PAUSE)
	await _press(&"merge_branch")  # マージ 5
	for i in 180:
		if main.room.scene_file_path != A09:
			break
		await _frames(1)
	print("record_a09_intended done room=%s" % main.room.scene_file_path)
	await _frames(30)
	get_tree().quit()

func _jump_until(y: float) -> void:
	Input.action_press("jump")
	for i in 60:
		if player.position.y <= y:
			break
		await _frames(1)

func _head(branch: String) -> int:
	return main.store.list_branches()[branch]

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

func _reset(cid: int) -> void:
	main.reset_to(cid)
	for i in 120:
		if not main._transitioning:
			break
		await _frames(1)
	await _frames(5)

func _land() -> void:
	await _frames(2)
	for i in 240:
		if player.is_on_floor():
			return
		await _frames(1)

func _key(dir: float) -> String:
	return "move_right" if dir > 0 else "move_left"

func _past(x: float, dir: float) -> bool:
	return player.position.x * dir >= x * dir

func _walk(dir: float, x: float) -> void:
	Input.action_press(_key(dir))
	for i in 600:
		if _past(x, dir):
			break
		await _frames(1)
	Input.action_release(_key(dir))
	await _frames(2)

func _nudge(dir: float, x: float) -> void:
	for i in 120:
		if _past(x, dir):
			break
		Input.action_press(_key(dir))
		await _frames(1)
		Input.action_release(_key(dir))
		await _frames(3)
	await _frames(5)

func _step_off(dir: float) -> void:
	for i in 60:
		if not player.is_on_floor():
			break
		Input.action_press(_key(dir))
		await _frames(1)
		Input.action_release(_key(dir))
		await _frames(1)
	await _land()

func _walk_over_pit(dir: float, x: float) -> void:
	var takeoff := 194.0 if dir > 0 else 222.0
	Input.action_press(_key(dir))
	for i in 600:
		if _past(takeoff, dir):
			break
		await _frames(1)
	Input.action_press("jump")
	await _frames(10)
	Input.action_release("jump")
	for i in 600:
		if _past(x, dir) and player.is_on_floor():
			break
		await _frames(1)
	Input.action_release(_key(dir))
	await _land()
