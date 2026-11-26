extends GutTest
## a_07（ワープ）の解法スクリプト。左下の入口から入り、右上の部屋の出口の手前までたどり着けばクリア
## （出口の接続先は未定なので判定しない）。
## 地形：左に縦穴（x 32〜128）があり、足場が左右交互に並ぶ（上面 y=320 x 64〜96 / 256 x 32〜64
##   / 192 x 96〜128 / 128 x 64〜96）。縦穴の下から右へ廊下（床 y=320）が伸び、右端に水晶玉（x=564）。
##   右上には床 y=128 の小部屋があるが、縦穴とも廊下ともつながっていない。
## 正解：開始位置で分岐 → 一方は縦穴を登って一番上の足場（開始位置の真上）でコミット（y だけ変える）
##   → 切替 → もう一方は廊下を右端（水晶玉の手前）まで歩いてコミット（x だけ変える）
##   → マージで (右端の x, 上の足場の y) = 右上の小部屋へワープする。

## 手順は room_steps.gd の a07_to_upper_room()（a_04 から回る通しのテストと共通）。

const RoomSteps = preload("res://test/integration/room_steps.gd")

var main: Node
var s: RoomSteps

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = RoomSteps.A07
	main.start_entrance = &"down"
	add_child_autofree(main)
	s = RoomSteps.new(self, main)
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "move_up", "jump"]:
		Input.action_release(a)

## 正解手順
func test_merge_warps_to_upper_right():
	await s.a07_to_upper_room()
	# 小部屋を右へ歩いて出口の手前へ（出口の判定はしない）
	await s.walk(1, 600.0)
	s.trace("goal")
	assert_eq(main.room.scene_file_path, RoomSteps.A07, "まだ a_07 にいる")
	assert_almost_eq(s.player.position.y, RoomSteps.A07_TOP_Y, 2.0, "右上の小部屋の床を歩いた")
	assert_gt(s.player.position.x, 600.0, "出口の手前まで来た")
