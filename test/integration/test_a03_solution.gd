extends GutTest
## a_03 の解法スクリプト。a_03 の左の入口から、a_04 の down-left（左下の区画）に着けばクリア。
## 地形：下の床（y=320）の中央にシャッターの柱（x 288〜352）。柱の下は 1 タイルの隙間で、
##   柱の出っ張り（左 x 256〜288 / 右 x 352〜384、上面 y=256）に立つとシャッターが下りて左右が仕切られる
##   （出っ張りも 32px 下がり、上面 y=288 になる）。
##   左右それぞれ、壊れる床を出っ張り → 外側 → 内側 → 外側 → 内側 とジグザグに登り、上の出口へ。
##   左：F0(144,224) → F1(272,160) → F2(144,128) → F6(272,64) → 出口 x=240
##   右：F3(496,224) → F4(368,160) → F5(496,128) → F7(368,64) → 出口 x=400 （数字は床の中心 x と上面 y）
## 上の出口は 2 つあり、最初に通った方は必ず a_04 の down-right（行き止まり）へ出る。
## 正解：シャッターの真下（開いている間）で分岐 → 片側を登って行き止まりへ → 切り替えて分岐点へ戻り
##   （シャッターも開いた状態に戻る）→ 反対側を登って down-left へ。
## 壊れる床は中心から 6px 以内に立つと壊れるので、中心を踏まないように端に着地・端から踏み切る。

const A03 := "res://levels/rooms/a/a_03.tscn"
const A04 := "res://levels/rooms/a/a_04.tscn"
## シャッターの柱の中心 x（左右の地形はこの x で左右対称）
const MID_X := 320.0
## 下がった出っ張りから外側の床へ跳ぶ踏み切り位置（右側の値）。出っ張りの端は 384 で、プレイヤーの半幅 6.5 を
## 足した 390.5 までは床の上に立っている。389 で跳べば届く（402 では落ちる）
const LEDGE_TAKEOFF := 389.0
## 外側の床から内側の床へ跳ぶ踏み切り位置（右側の値）。床の内側の端 480 を踏み外してから跳ぶ
const OUTER_TAKEOFF := 470.0

var main: Node
var player: CharacterBody2D

func before_each():
	# 行き止まりの決定は static なので、テストごとに消す
	RoomExit.dead_end_choice.clear()
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A03
	main.start_entrance = &"left"
	add_child_autofree(main)
	player = main.player
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "jump"]:
		Input.action_release(a)
	RoomExit.dead_end_choice.clear()

func _trace(label: String) -> void:
	gut.p("%s pos=%s floor=%s room=%s" % [label, player.position, player.is_on_floor(), main.room.scene_file_path.get_file()])

## C・R・切替などの操作をキー入力と同じ経路（main._input）で送る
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

## 部屋の遷移演出が終わるまで待つ（演出中は切替を受け付けない）
func _wait_transition(from_room: String) -> void:
	for i in 300:
		if main.room.scene_file_path != from_room:
			break
		await wait_physics_frames(1)
	for i in 120:
		if not main._transitioning:
			break
		await wait_physics_frames(1)
	await wait_physics_frames(2)

## 床の名前 → ノード
func _plank(i: int) -> BreakableFloor:
	return main.room.get_node("BreakableFloor%d" % i)

## 左の入口から、シャッターの真下まで歩く
func _go_under_shutter() -> void:
	await _land()
	await _walk(1, MID_X)
	_trace("under shutter")

## シャッターの真下から side 側（-1 左 / 1 右）を登り、上の出口から a_04 へ出る。
## x はすべて右側の値で書き、左側は MID_X で折り返す
func _climb(side: float) -> void:
	var m := func(x: float) -> float: return MID_X + side * (x - MID_X)
	var planks: Array = [0, 1, 2, 6] if side < 0 else [3, 4, 5, 7]
	# 柱の下から出て、外側から出っ張りへ跳び乗る（シャッターが下りる）
	await _walk(side, m.call(410.0))
	await _jump(-side, m.call(410.0), m.call(372.0))
	await wait_physics_frames(30)  # シャッターが下りきる（出っ張りも 32px 下がる）
	_trace("on ledge")
	assert_almost_eq(player.position.y, 288.0, 2.0, "出っ張りに乗った")
	# 出っ張り → 外側の床（中心 496）の内側の端へ
	await _jump(side, m.call(LEDGE_TAKEOFF), m.call(484.0))
	_trace("plank %d" % planks[0])
	assert_almost_eq(player.position.y, 224.0, 2.0, "床%dに着地" % planks[0])
	# 外側の床 → 内側の床（中心 368）の外側の端へ
	await _jump(-side, m.call(OUTER_TAKEOFF), m.call(380.0))
	_trace("plank %d" % planks[1])
	assert_almost_eq(player.position.y, 160.0, 2.0, "床%dに着地" % planks[1])
	# 内側の床 → 外側の床
	await _jump(side, m.call(380.0), m.call(484.0))
	_trace("plank %d" % planks[2])
	assert_almost_eq(player.position.y, 128.0, 2.0, "床%dに着地" % planks[2])
	# 外側の床 → 一番上の内側の床
	await _jump(-side, m.call(OUTER_TAKEOFF), m.call(380.0))
	_trace("plank %d" % planks[3])
	assert_almost_eq(player.position.y, 64.0, 2.0, "床%dに着地" % planks[3])
	for i in planks:
		assert_false(_plank(i).broken, "床%dは壊れていない" % i)
	# 真上に跳んで出口へ
	Input.action_press("jump")
	await _wait_transition(A03)
	Input.action_release("jump")
	_trace("arrived")

## a_04 のどの入口の近くにいるか（down-left / down-right）
func _assert_arrived(entrance: StringName, msg: String) -> void:
	assert_eq(main.room.scene_file_path, A04, msg + "：a_04 に着いた")
	var e: Vector2 = main.room.entrance_position(entrance)
	assert_almost_eq(player.position.x, e.x, 24.0, msg + "：%s の入口にいる" % entrance)

## 正解手順：真下で分岐 → 右を登って行き止まり → 切替 → 左を登って down-left
func test_right_first_then_left():
	await _go_under_shutter()
	await _press(&"switch_branch")  # 分岐（ruby が真下に残り、sapphire で進む）
	assert_eq(main.current_branch, "sapphire")
	await _climb(1)
	_assert_arrived(&"down-right", "先に通った右の出口は行き止まり")
	await _press(&"switch_branch")  # ruby（シャッターの真下）へ
	await wait_physics_frames(30)
	_trace("switched")
	assert_eq(main.room.scene_file_path, A03, "分岐点の部屋へ戻った")
	assert_false(main.room.get_node("Shutter").closed, "シャッターも開いた状態に戻る")
	await _climb(-1)
	_assert_arrived(&"down-left", "クリア")

## 逆順：先に左を通ると行き止まり → 切替 → 右を登れば down-left
func test_left_first_then_right():
	await _go_under_shutter()
	await _press(&"switch_branch")
	await _climb(-1)
	_assert_arrived(&"down-right", "先に通った左の出口は行き止まり")
	await _press(&"switch_branch")
	await wait_physics_frames(30)
	_trace("switched")
	assert_eq(main.room.scene_file_path, A03, "分岐点の部屋へ戻った")
	assert_false(main.room.get_node("Shutter").closed, "シャッターも開いた状態に戻る")
	await _climb(1)
	_assert_arrived(&"down-left", "クリア")
