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

## 手順は room_steps.gd の a06_to_exit()（a_04 から回る通しのテストと共通）。

const RoomSteps = preload("res://test/integration/room_steps.gd")

var main: Node
var s: RoomSteps

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = RoomSteps.A06
	main.start_entrance = &"right"
	add_child_autofree(main)
	s = RoomSteps.new(self, main)
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "move_up", "jump"]:
		Input.action_release(a)

## 正解手順
func test_merge_two_keys():
	await s.a06_to_exit()
