extends GutTest
## x_03（渡る橋、壊す橋、試作）の解法スクリプト。レバーで扉を開け、右の出口から出ればクリア。
##
## 地形：スタートの床（y=224）の右に 4 マスの壊れる橋（x 256〜384）。中央（x 304〜336）を踏むと崩れるが、
##   端の方は踏んでも崩れないので、中央を跳び越えれば渡れる。向こう岸には扉（x=560）と右の出口。
##   橋の下は穴（底 y=320）で、レバー（x=320）がある。穴は左の通路から縦穴（x 96〜128、一方通行床で登る）を通って
##   スタートの床へ戻れる。縦穴の一番上の一方通行床が S。
##   橋を崩さないとレバーへ行けず、橋を崩すと向こう岸へ渡れない。
## 正解（座標は x, y）：
##   0. 縦穴の真上 S (112,224) でコミット。
##   1. S で分岐。片方は橋の中央を踏んで崩し、下でレバーを倒し、縦穴を登って S へ戻ってコミット（変化は橋とレバーだけ）。
##      もう片方は橋の中央を跳び越えて渡り、扉の前 (536,224) でコミット（変化は位置だけ）。
##      マージすると、レバーが倒れて扉の開いた世界で扉の前に立つ。橋は崩れているが、もう向こう岸にいる。
## 正解の手順は room_steps.gd の x03_to_door()。

const RoomSteps = preload("res://test/integration/room_steps.gd")

var main: Node
var s: RoomSteps

func before_each():
	s = await RoomSteps.start(self, RoomSteps.X03, &"start")
	main = s.main

func after_each():
	RoomSteps.release_keys()

func test_route_to_exit():
	await s.x03_to_door()
	Input.action_press("move_right")
	for i in 300:
		if main.room.scene_file_path != RoomSteps.X03:
			break
		await wait_physics_frames(1)
	Input.action_release("move_right")
	s.trace("goal")
	assert_ne(main.room.scene_file_path, RoomSteps.X03, "右下の出口から出た")
