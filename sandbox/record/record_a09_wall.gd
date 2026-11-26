extends Node
## 記事用の録画：a_09 の別解（5 回マージして岩の中を経由する）を最初から最後まで（Issue #29・#30）。
## 手順は test/integration/test_a09_solution.gd の test_five_merges_via_wall と同じ。reset はグラフ操作の代わりに main.reset_to(id)。
## 見栄えのため、各マージの前後に間を入れてある。
## Movie Maker で撮る：
##   Godot --path . --write-movie out.avi --fixed-fps 60 --resolution 640x352 res://sandbox/record/record_a09_wall.tscn
## 切り抜き（docs/media/a09_alt_wall.*。部屋全体を 2 倍に）：
##   ffmpeg -i out.avi -an -vf "scale=iw*2:ih*2:flags=neighbor" -c:v libx264 -pix_fmt yuv420p -crf 22 a09_alt_wall.mp4
##   ffmpeg -i out.avi -vf "fps=20,split[a][b];[a]palettegen=stats_mode=diff:max_colors=64[p];[b][p]paletteuse=dither=none" a09_alt_wall.gif

const A09 := "res://levels/rooms/a/a_09.tscn"
const SHAFT_X := 304.0
const PIT_EDGE_X := 225.0
const Q_X := 144.0
const NOOK_X := 432.0
const EAST_X := 500.0
const GOAL_X := 560.0
const P_Y := 128.0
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
	await _walk(1, SHAFT_X)
	await _land()
	# 1. 左下 Q へ
	await _walk(-1, PIT_EDGE_X + 20.0)
	await _nudge(-1, PIT_EDGE_X)
	await _press(&"switch_branch")
	await _walk_over_pit(-1, Q_X)
	await _press(&"quick_save")
	var s1 := _head("sapphire")
	await _press(&"switch_branch")
	await _step_off(-1)
	await _press(&"quick_save")
	await _frames(PAUSE)
	await _press(&"merge_branch")  # マージ 1
	await _land()
	await _press(&"quick_save")
	var d := _head("amethyst")
	await _frames(PAUSE)
	# 2. 右上 P へ
	await _reset(s1)
	await _land()
	await _walk_over_pit(1, NOOK_X)
	await _press(&"switch_branch")
	Input.action_press("jump")
	for i in 60:
		if player.position.y <= P_Y:
			break
		await _frames(1)
	await _press(&"quick_save")
	var s_a := _head("sapphire")
	await _land()
	Input.action_release("jump")
	await _press(&"switch_branch")
	await _walk(1, EAST_X)
	var east_x := player.position.x
	await _press(&"quick_save")
	await _frames(PAUSE)
	await _press(&"merge_branch")  # マージ 2
	await _land()
	await _frames(PAUSE)
	# 3. P の子孫のまま広間へ
	await _press(&"switch_branch")
	var mp := _head("ruby")
	await _reset(s_a)
	await _land()
	await _walk(1, east_x)
	await _press(&"quick_save")
	await _frames(PAUSE)
	await _press(&"merge_branch")  # マージ 3
	await _land()
	await _frames(PAUSE)
	# 4. 岩の中へ
	await _press(&"switch_branch")
	await _reset(d)
	await _frames(PAUSE)
	await _press(&"merge_branch")  # マージ 4
	print("mark in_wall frame=%d wall=%s pos=%s" % [Engine.get_frames_drawn(), player.in_wall, player.position])
	await _frames(PAUSE * 2)
	var y := _head("amethyst")
	# 5. ゴールへ
	await _reset(mp)
	await _land()
	await _walk(1, GOAL_X)
	await _press(&"switch_branch")
	await _reset(y)
	await _frames(PAUSE)
	await _press(&"switch_branch")
	await _frames(PAUSE)
	await _press(&"merge_branch")  # マージ 5
	for i in 180:
		if main.room.scene_file_path != A09:
			break
		await _frames(1)
	print("record_a09_wall done room=%s" % main.room.scene_file_path)
	await _frames(30)
	get_tree().quit()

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
