extends GutTest
## a_05（開かずの扉）の解法スクリプト。左上の入口から入り、左下の入口の位置に着けばクリア。
## 扉（KeyDoor）は使わず、マージを 1 回使う。
## 地形：上の廊下（床 y=128）が左端から右へ伸び、右寄り（x 480〜544）に穴があり、途中の段差（y=256）を経て下の廊下（床 y=320）へ落ちる。
##   下の廊下は扉（x=300）とその上の壁で左右に仕切られ、左側に左下の入口と水晶玉がある。
## 正解：上の廊下で穴の手前（下の廊下の扉より右になる x）まで歩いて分岐
##   → 一方は穴に落ちて下の廊下を分岐位置の真下まで戻りコミット（y だけ変える）
##   → 切替 → もう一方は上の廊下を左端（左上の入口）まで戻ってコミット（x だけ変える）
##   → マージで (左端の x, 下の廊下の y) = 左下へワープする。

const A05 := "res://levels/rooms/a/a_05.tscn"
## 分岐する x（上の廊下の穴の手前、かつ下の廊下では扉より右）
const BRANCH_X := 400.0
## 穴の向こうまで歩く x（穴は x 480〜544）
const HOLE_X := 512.0
## 穴の途中の段差（x 512〜、床 y=256）から下の廊下へ降りる x
const LEDGE_OFF_X := 460.0
## 左端のコミット位置
const LEFT_X := 40.0
## 上の廊下・下の廊下の床の高さ
const TOP_Y := 128.0
const BOTTOM_Y := 320.0

var main: Node
var player: CharacterBody2D

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A05
	main.start_entrance = &"left-up"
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
	for i in 600:
		if _past(x, dir):
			break
		await wait_physics_frames(1)
	Input.action_release(key)
	await wait_physics_frames(2)

## 正解手順
func test_merge_warps_to_lower_left():
	await _land()
	_trace("start")
	assert_almost_eq(player.position.y, TOP_Y, 2.0, "上の廊下にいる")

	# 上の廊下を穴の手前まで歩いて分岐（ruby が残り、sapphire で進む）
	await _walk(1, BRANCH_X)
	await _land()
	var branch_x := player.position.x
	_trace("branch point")
	await _press(&"switch_branch")
	assert_eq(main.current_branch, "sapphire")
	await wait_physics_frames(30)

	# sapphire：穴に落ちて下の廊下を分岐位置の真下まで戻り、コミット（y だけ変わる）
	await _walk(1, HOLE_X)
	await _land()
	_trace("ledge")
	await _walk(-1, LEDGE_OFF_X)  # 穴の途中の段差（床 y=256）から左へ降りる
	await _land()
	_trace("fell")
	assert_almost_eq(player.position.y, BOTTOM_Y, 2.0, "下の廊下に落ちた")
	await _walk(-1, branch_x)
	_trace("under branch point")
	assert_almost_eq(player.position.x, branch_x, main.POS_TOLERANCE, "分岐位置の真下にいる")
	await _press(&"quick_save")

	# ruby：上の廊下を左端まで戻ってコミット（x だけ変わる）
	await _press(&"switch_branch")
	await wait_physics_frames(30)
	_trace("switched")
	assert_eq(main.current_branch, "ruby")
	await _walk(-1, LEFT_X)
	_trace("left end")
	assert_almost_eq(player.position.y, TOP_Y, main.POS_TOLERANCE, "上の廊下にいる")
	await _press(&"quick_save")

	# マージで左下へワープ
	await _press(&"merge_branch")
	await wait_physics_frames(30)
	_trace("merged")
	assert_eq(main.current_branch, "amethyst", "マージできた")
	assert_false(main.player.in_stone, "石の中に入っていない")
	await _land()
	_trace("goal")
	assert_eq(main.room.scene_file_path, A05, "まだ a_05 にいる")
	assert_almost_eq(player.position.y, BOTTOM_Y, 2.0, "下の廊下の床にいる")
	assert_lt(player.position.x, 300.0, "扉より左（左下の区画）にいる")
