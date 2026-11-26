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

## 手順は room_steps.gd の a03_climb()（a_04 から回る通しのテストと共通）。

const RoomSteps = preload("res://test/integration/room_steps.gd")

var main: Node
var s: RoomSteps

func before_each():
	# 行き止まりの決定は static なので、テストごとに消す
	RoomExit.dead_end_choice.clear()
	main = load("res://main/main.tscn").instantiate()
	main.start_room = RoomSteps.A03
	main.start_entrance = &"left"
	add_child_autofree(main)
	s = RoomSteps.new(self, main)
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "jump"]:
		Input.action_release(a)
	RoomExit.dead_end_choice.clear()

## 左の入口から、シャッターの真下まで歩く
func _go_under_shutter() -> void:
	await s.land()
	await s.walk(1, RoomSteps.A03_MID_X)
	s.trace("under shutter")

## a_04 のどの入口の近くにいるか（down-left / down-right）
func _assert_arrived(entrance: StringName, msg: String) -> void:
	assert_eq(main.room.scene_file_path, RoomSteps.A04, msg + "：a_04 に着いた")
	var e: Vector2 = main.room.entrance_position(entrance)
	assert_almost_eq(s.player.position.x, e.x, 24.0, msg + "：%s の入口にいる" % entrance)

## 分岐点へ切り替えて戻る（シャッターも開いた状態に戻る）
func _switch_back() -> void:
	await s.press(&"switch_branch")
	await wait_physics_frames(30)
	s.trace("switched")
	assert_eq(main.room.scene_file_path, RoomSteps.A03, "分岐点の部屋へ戻った")
	assert_false(main.room.get_node("Shutter").closed, "シャッターも開いた状態に戻る")

## 正解手順：真下で分岐 → 右を登って行き止まり → 切替 → 左を登って down-left
func test_right_first_then_left():
	await _go_under_shutter()
	await s.press(&"switch_branch")  # 分岐（ruby が真下に残り、sapphire で進む）
	assert_eq(main.current_branch, "sapphire")
	await s.a03_climb(1)
	_assert_arrived(&"down-right", "先に通った右の出口は行き止まり")
	await _switch_back()
	await s.a03_climb(-1)
	_assert_arrived(&"down-left", "クリア")

## 逆順：先に左を通ると行き止まり → 切替 → 右を登れば down-left
func test_left_first_then_right():
	await _go_under_shutter()
	await s.press(&"switch_branch")
	await s.a03_climb(-1)
	_assert_arrived(&"down-right", "先に通った左の出口は行き止まり")
	await _switch_back()
	await s.a03_climb(1)
	_assert_arrived(&"down-left", "クリア")
