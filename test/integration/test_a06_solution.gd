extends GutTest
## a_06（4 面・マージ）の解法スクリプト。右の入口から入り、上の出口から部屋を出ればクリア
## （出口の接続先は将来変わるので判定しない）。
## 地形：上段に右のブロック（x 512〜608）と中央のブロック（x 320〜416）があり、上面は y=128。
##   その左右が穴（左 x 224〜320 / 右 x 416〜512）で、落ちると下の床（y=320）からは戻れない。
##   穴の途中に鍵が 1 つずつ浮いている（KeyB x=272 / KeyA x=462）ので、1 人では鍵を 1 つしか取れない。
##   下の床を左へ進むと鍵の扉 A（x=212）・B（x=140）があり、その先の縦穴を足場づたいに登ると上の出口。
## 正解：中央のブロックの上で分岐 → 右の穴へ落ちて KeyA を取り、分岐点の真下でコミット
##   → 切替 → 左の穴へ落ちて KeyB を取り、分岐点の真下でコミット（2 つのゴーストが重なる）
##   → マージで鍵が 2 つ → 扉 2 枚を開けて縦穴を登る。

const A06 := "res://levels/rooms/a/a_06.tscn"
## 中央のブロックの中心 x（分岐点。コミットもこの真下で行う）
const MID_X := 368.0

var main: Node
var player: CharacterBody2D

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A06
	main.start_entrance = &"right"
	add_child_autofree(main)
	player = main.player
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "move_up", "jump"]:
		Input.action_release(a)

func _trace(label: String) -> void:
	gut.p("%s pos=%s floor=%s room=%s branch=%s" % [label, player.position, player.is_on_floor(),
		main.room.scene_file_path.get_file(), main.current_branch])

## C・切替・マージなどの操作をキー入力と同じ経路（main._input）で送る
func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_physics_frames(1)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await wait_physics_frames(1)

## 床に着くまで待つ
func _land(frames := 180) -> void:
	await wait_physics_frames(2)
	for i in frames:
		if player.is_on_floor():
			return
		await wait_physics_frames(1)

func _past(x: float, dir: float) -> bool:
	return player.position.x * dir >= x * dir

## dir 方向へ歩き、x を越えたら止まる
func _walk(dir: float, x: float) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	Input.action_press(key)
	for i in 300:
		if _past(x, dir):
			break
		await wait_physics_frames(1)
	Input.action_release(key)
	await wait_physics_frames(2)

## dir 方向へ歩き、x を越えたらジャンプ。空中で stop_x を越えたら横移動をやめて着地を待つ
func _jump(dir: float, x: float, stop_x: float) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	Input.action_press(key)
	for i in 300:
		if _past(x, dir):
			break
		await wait_physics_frames(1)
	Input.action_press("jump")
	for i in 120:
		if _past(stop_x, dir):
			break
		await wait_physics_frames(1)
	Input.action_release(key)
	await _land()
	Input.action_release("jump")
	await wait_physics_frames(2)

## ブロックの端から dir 方向の穴へ歩いて落ち、key_x の真上で横移動をやめる（落ちる途中で鍵に触れる）
func _drop(dir: float, key_x: float) -> void:
	await _walk(dir, key_x)
	await _land()

func _key(n: String) -> Key:
	return main.room.get_node("Key" + n)

func _door(n: String) -> KeyDoor:
	return main.room.get_node("KeyDoor" + n)

## 右の入口から中央のブロックの上（分岐点）へ
func _go_to_branch_point() -> void:
	await _land()
	_trace("start")
	await _jump(-1, 509.0, 400.0)
	await _walk(-1, MID_X)
	_trace("branch point")
	assert_almost_eq(player.position.y, 128.0, 2.0, "中央のブロックの上にいる")

## 扉の前で ↑ を押して開ける
func _unlock(n: String) -> void:
	var door := _door(n)
	await _walk(-1, door.position.x + 4.0)
	Input.action_press("move_up")
	await wait_physics_frames(2)
	Input.action_release("move_up")
	await wait_physics_frames(30)
	_trace("door %s" % n)
	assert_true(door.opened, "扉%sが開いた" % n)

## 正解手順
func test_merge_two_keys():
	await _go_to_branch_point()
	await _press(&"switch_branch")  # 分岐（ruby が分岐点に残り、sapphire で進む）
	assert_eq(main.current_branch, "sapphire")

	# sapphire：右の穴で KeyA を取り、分岐点の真下でコミット
	await _drop(1, 462.0)
	_trace("sapphire landed")
	assert_eq(_key("A").state, Key.State.HELD, "KeyA を拾った")
	assert_eq(_key("B").state, Key.State.FLOOR, "KeyB は取れない")
	await _walk(-1, MID_X)
	await _press(&"quick_save")

	# ruby：分岐点へ戻り、左の穴で KeyB を取り、分岐点の真下でコミット
	await _press(&"switch_branch")
	await wait_physics_frames(30)
	_trace("switched")
	assert_eq(main.current_branch, "ruby")
	assert_eq(_key("A").state, Key.State.FLOOR, "ruby では KeyA はまだ床")
	await _drop(-1, 272.0)
	_trace("ruby landed")
	assert_eq(_key("B").state, Key.State.HELD, "KeyB を拾った")
	await _walk(1, MID_X)
	await _press(&"quick_save")

	# マージで鍵が 2 つになる
	await _press(&"merge_branch")
	await wait_physics_frames(30)
	_trace("merged")
	assert_eq(main.current_branch, "amethyst", "マージできた")
	assert_eq(Key.held_keys(get_tree()).size(), 2, "鍵を 2 つ持っている")
	assert_false(main.player.in_stone, "石の中に入っていない")

	# 扉 2 枚を開けて縦穴を登り、上の出口へ
	await _unlock("A")
	await _unlock("B")
	await _climb()
	assert_ne(main.room.scene_file_path, A06, "上の出口から部屋を出た")

## 左の縦穴を足場づたいに登って上の出口へ
func _climb() -> void:
	# 扉 B を抜けて縦穴の右端（x≈108）へ。足場は左右交互（左 x 32〜64 / 右 x 96〜128）
	await _walk(-1, 108.0)
	_trace("shaft")
	var tops := [256.0, 192.0, 128.0, 64.0]
	for i in tops.size():
		if i % 2 == 0:
			await _jump(-1, 108.0, 52.0)
		else:
			await _jump(1, 48.0, 108.0)
		_trace("step %d" % (i + 1))
		assert_almost_eq(player.position.y, tops[i], 2.0, "%d 段目の足場に乗った" % (i + 1))
	# 一番上の足場から真上の出口へ
	Input.action_press("move_left")
	Input.action_press("jump")
	for i in 120:
		if player.position.x <= 80.0:
			Input.action_release("move_left")
		if main.room.scene_file_path != A06:
			break
		await wait_physics_frames(1)
	Input.action_release("move_left")
	Input.action_release("jump")
	_trace("exit")
