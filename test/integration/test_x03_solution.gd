extends GutTest
## x_03（落とし戸のレバー、試作）の解法スクリプト。右下の扉をレバーで開け、右下の出口から出ればクリア。
##
## 地形：スタートの床（y=224）の真上に 1 マス幅の縦穴（x 64〜96、一方通行床で登る）。上の通路（床 y=96）は右へ x=544 まで続き、
##   x 288〜320 に 1 マスの穴がある（跳び越えられる）。穴の真下、中段の床の x 256〜384 は 4 マスの壊れる橋。
##   橋の下は深さ 96px の穴（底 y=320）でレバー（x=288）があり、出られない。
##   右下の区画（底 y=320、x 416〜640）には扉（x=560）と出口があり、普通には行けない。
## 正解（座標は x, y）：
##   0. 縦穴を登り、上の通路の穴の手前 P (276,96) でコミット。
##   1. P で分岐。片方は穴から落ちて橋を壊し、橋の下でレバーを倒して P の真下 (276,320) でコミット（y と世界の状態）。
##      もう片方は穴を跳び越え、通路の右端 Q (528,96) でコミット（x だけ）。
##      マージ → (528,320) の右下の区画へ。レバーは倒れたままなので扉は開いている。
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
