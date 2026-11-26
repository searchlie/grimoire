extends GutTest
## a_05（開かずの扉）の解法スクリプト。左上の入口から入り、左下の入口の位置に着けばクリア。
## 扉（KeyDoor）は使わず、マージを 1 回使う。
## 地形：上の廊下（床 y=128）が左端から右へ伸び、右寄り（x 480〜544）に穴があり、途中の段差（y=256）を経て下の廊下（床 y=320）へ落ちる。
##   下の廊下は扉（x=300）とその上の壁で左右に仕切られ、左側に左下の入口と水晶玉がある。
## 正解：上の廊下で穴の手前（下の廊下の扉より右になる x）まで歩いて分岐
##   → 一方は穴に落ちて下の廊下を分岐位置の真下まで戻りコミット（y だけ変える）
##   → 切替 → もう一方は上の廊下を左端（左上の入口）まで戻ってコミット（x だけ変える）
##   → マージで (左端の x, 下の廊下の y) = 左下へワープする。

## 手順は room_steps.gd の a05_to_lower_left()（a_04 から回る通しのテストと共通）。

const RoomSteps = preload("res://test/integration/room_steps.gd")

var main: Node
var s: RoomSteps

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = RoomSteps.A05
	main.start_entrance = &"left-up"
	add_child_autofree(main)
	s = RoomSteps.new(self, main)
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "move_up", "jump"]:
		Input.action_release(a)

## 正解手順
func test_merge_warps_to_lower_left():
	await s.a05_to_lower_left()
