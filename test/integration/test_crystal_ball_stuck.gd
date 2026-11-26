extends GutTest
## 水晶玉のセリフが、HEAD のコミットが詰んだ状態かどうかで切り替わる（#37）。
## a_01：HEAD の位置が足場より下（底に着く前の空中も含む）→ a01_stuck（ただし初回はあいさつ a01）。それ以外の 2 回目以降 → a01_again。
## a_02：HEAD で壊れる床が壊れている → a02_stuck。それ以外 → a02。

const RoomSteps = preload("res://test/integration/room_steps.gd")
const A02 := "res://levels/rooms/a/a_02.tscn"

var main: Node
var player: CharacterBody2D
var s: RoomSteps

func after_each():
	RoomSteps.release_keys()

func _ball() -> CrystalBall:
	return main.room.get_node("CrystalBall")

func test_a01_stuck_in_pit():
	s = await RoomSteps.start(self, RoomSteps.A01, &"start")
	main = s.main
	player = main.player
	await s.land()
	assert_eq(_ball()._pick_title(0), "a01", "初回はあいさつ")
	assert_eq(_ball()._pick_title(1), "a01_again", "HEAD が穴の外なら R の案内")
	# 穴の中へ降ろしてコミット
	player.position = Vector2(423, 290)
	await s.land()
	assert_gt(player.position.y, 272.0, "穴の底にいる")
	assert_eq(_ball()._pick_title(1), "a01_again", "コミット前は HEAD が穴の外のまま")
	await s.press(&"quick_save")
	assert_eq(_ball()._pick_title(1), "a01_stuck", "穴の中でコミットしたら P の案内")
	assert_eq(_ball()._pick_title(0), "a01", "初回のあいさつはそのまま")

## 足場より下で、底に着く前の空中でコミットしても詰み（R で戻っても落ちるだけ）
func test_a01_stuck_midair():
	s = await RoomSteps.start(self, RoomSteps.A01, &"start")
	main = s.main
	player = main.player
	await s.land()
	# 足場（立つと y≒161）から少し下の空中に置き、落ちている途中でコミット
	player.position = Vector2(300, 175)
	await s.press(&"quick_save")
	assert_false(player.is_on_floor(), "空中でコミットした")
	assert_eq(_ball()._pick_title(1), "a01_stuck", "空中でも足場より下なら P の案内")

## 足場の上に立った位置でコミットしたら詰みではない
func test_a01_not_stuck_on_ledge():
	s = await RoomSteps.start(self, RoomSteps.A01, &"start")
	main = s.main
	player = main.player
	await s.land()
	await s.press(&"quick_save")
	assert_eq(_ball()._pick_title(1), "a01_again", "足場の上なら R の案内")

func test_a02_stuck_with_broken_floor():
	s = await RoomSteps.start(self, A02, &"left")
	main = s.main
	player = main.player
	await s.land()
	assert_eq(_ball()._pick_title(0), "a02")
	await s.press(&"quick_save")
	assert_eq(_ball()._pick_title(0), "a02", "床が無傷のコミットなら今のセリフ")
	var plank: BreakableFloor = main.room.get_node("BreakableFloorSingle1")
	plank.broken = true
	assert_eq(_ball()._pick_title(0), "a02", "コミット前は HEAD の床は無傷")
	await s.press(&"quick_save")
	assert_eq(_ball()._pick_title(0), "a02_stuck", "床が壊れたままコミットしたら P の案内")
