extends GutTest
## 数マス幅の壊れる橋（breakable_bridge.tscn）の動作確認。
## x_02 の上の通路の 4 マスの穴（x 320〜448、床 y=96）に橋を架けて試す。

const RoomSteps = preload("res://test/integration/room_steps.gd")
const BRIDGE := preload("res://levels/objects/breakable_bridge.tscn")

var main: Node
var s: RoomSteps
var bridge: BreakableBridge

func before_each():
	s = await RoomSteps.start(self, RoomSteps.X02, &"start")
	main = s.main
	bridge = BRIDGE.instantiate()
	bridge.name = "BreakableBridge"
	bridge.position = Vector2(336, 112)
	main.room.add_child(bridge)
	await wait_physics_frames(2)

func after_each():
	RoomSteps.release_keys()

func test_bridge_collapses_when_stepped_on():
	await s.land()
	await s.walk(1, RoomSteps.X02_SHAFT_X)
	await s.nudge(-1, RoomSteps.X02_SHAFT_X + 0.5)
	await s.x02_climb(RoomSteps.X02_TOP_Y)
	assert_almost_eq(s.player.position.y, RoomSteps.X02_TOP_Y, 3.0, "上の通路に出た")
	await s.walk(1, 380)
	await s.land()
	assert_true(bridge.broken, "橋の中央を踏むと崩れる")
	assert_gt(s.player.position.y, 200.0, "橋ごと下へ落ちた")

func test_bridge_is_wide_and_restored_by_reset():
	assert_eq((bridge.get_node("CollisionShape2D").shape as RectangleShape2D).size.x, 128.0, "当たり判定は 4 マス")
	await s.land()
	await s.walk(1, RoomSteps.X02_SHAFT_X)
	await s.nudge(-1, RoomSteps.X02_SHAFT_X + 0.5)
	await s.x02_climb(RoomSteps.X02_TOP_Y)
	await s.press(&"quick_save")
	var cid: int = s.head("amethyst")
	await s.walk(1, 380)
	await s.land()
	assert_true(bridge.broken)
	await s.reset(cid)
	await s.frames(2)
	assert_false(bridge.broken, "reset で橋が戻る")
	assert_true(bridge.visible)

func test_bridge_edge_does_not_collapse():
	await s.land()
	await s.walk(1, RoomSteps.X02_SHAFT_X)
	await s.nudge(-1, RoomSteps.X02_SHAFT_X + 0.5)
	await s.x02_climb(RoomSteps.X02_TOP_Y)
	await s.walk(1, 340)
	await s.frames(20)
	assert_false(bridge.broken, "端の方を踏んでも崩れない")
	assert_almost_eq(s.player.position.y, RoomSteps.X02_TOP_Y, 3.0, "橋の上に立っている")
