extends GutTest
## a_07（ワープ）の解法スクリプト。左下の入口から入り、右上の部屋の出口の手前までたどり着けばクリア
## （出口の接続先は未定なので判定しない）。
## 地形：左に縦穴（x 32〜128）があり、足場が左右交互に並ぶ（上面 y=320 x 64〜96 / 256 x 32〜64
##   / 192 x 96〜128 / 128 x 64〜96）。縦穴の下から右へ廊下（床 y=320）が伸び、右端に水晶玉（x=564）。
##   右上には床 y=128 の小部屋があるが、縦穴とも廊下ともつながっていない。
## 正解：開始位置で分岐 → 一方は縦穴を登って一番上の足場（開始位置の真上）でコミット（y だけ変える）
##   → 切替 → もう一方は廊下を右端（水晶玉の手前）まで歩いてコミット（x だけ変える）
##   → マージで (右端の x, 上の足場の y) = 右上の小部屋へワープする。

const A07 := "res://levels/rooms/a/a_07.tscn"
## 右端のコミット位置（水晶玉の手前）
const RIGHT_X := 540.0
## 上の足場・右上の小部屋の床の高さ
const TOP_Y := 128.0

var main: Node
var player: CharacterBody2D
var start: Vector2

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A07
	main.start_entrance = &"down"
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

## その場で真上に跳び、足元が top_y より上に出たら x へ寄せて足場に乗る
## （a_07 の足場は下から抜けられないので、足場の真下を避けて跳ぶ）
func _hop(top_y: float, x: float) -> void:
	Input.action_press("jump")
	var key := ""
	for i in 120:
		if key == "" and player.position.y < top_y - 2.0:
			key = "move_right" if x > player.position.x else "move_left"
			Input.action_press(key)
		if key != "" and _past(x, 1.0 if key == "move_right" else -1.0):
			break
		await wait_physics_frames(1)
	if key != "":
		Input.action_release(key)
	await _land()
	Input.action_release("jump")
	await wait_physics_frames(2)

## 縦穴の足場を登って一番上（開始位置の真上）へ
func _climb() -> void:
	# 開始の足場（x 64〜96）→ 左の足場（x 32〜64）→ 右の足場（x 96〜128）→ 上の足場（x 64〜96）
	var steps := [[256.0, 48.0], [192.0, 112.0], [TOP_Y, start.x]]
	for i in steps.size():
		await _hop(steps[i][0], steps[i][1])
		_trace("step %d" % (i + 1))
		assert_almost_eq(player.position.y, steps[i][0], 2.0, "%d 段目の足場に乗った" % (i + 1))

## 正解手順
func test_merge_warps_to_upper_right():
	await _land()
	start = player.position
	_trace("start")
	await _press(&"switch_branch")  # 分岐（ruby が開始位置に残り、sapphire で進む）
	assert_eq(main.current_branch, "sapphire")
	await wait_physics_frames(30)

	# sapphire：縦穴を登り、開始位置の真上でコミット（y だけ変わる）
	await _climb()
	assert_almost_eq(player.position.x, start.x, main.POS_TOLERANCE, "開始位置の真上にいる")
	await _press(&"quick_save")

	# ruby：開始位置から廊下を右端（水晶玉の手前）まで歩いてコミット（x だけ変わる）
	await _press(&"switch_branch")
	await wait_physics_frames(30)
	_trace("switched")
	assert_eq(main.current_branch, "ruby")
	await _hop(start.y - 32.0, 140.0)  # 開始の足場から廊下の床へ跳び移る（間は縦穴）
	await _walk(1, RIGHT_X)
	_trace("right end")
	assert_almost_eq(player.position.y, start.y, main.POS_TOLERANCE, "廊下の床にいる")
	await _press(&"quick_save")

	# マージで右上の小部屋へワープ
	await _press(&"merge_branch")
	await wait_physics_frames(30)
	_trace("merged")
	assert_eq(main.current_branch, "amethyst", "マージできた")
	assert_false(main.player.in_stone, "石の中に入っていない")
	await _land()
	assert_almost_eq(player.position.y, TOP_Y, 2.0, "右上の小部屋の床にいる")

	# 小部屋を右へ歩いて出口の手前へ（出口の判定はしない）
	await _walk(1, 600.0)
	_trace("goal")
	assert_eq(main.room.scene_file_path, A07, "まだ a_07 にいる")
	assert_almost_eq(player.position.y, TOP_Y, 2.0, "右上の小部屋の床を歩いた")
	assert_gt(player.position.x, 600.0, "出口の手前まで来た")
