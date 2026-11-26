extends GutTest
## a_08（閃光少女）の解法スクリプト。左上の入口から入り、右下の廊下に着けばクリア
## （右の出口の接続先へは出ない）。
## 地形：上の床（y=96）は縦穴（x 64〜128）で左右に分かれ、縦穴は部屋の下の出口まで抜けている。
##   縦穴の途中に足場はない（下の出口から隣の部屋 a_04 へ落ちていく）。
##   右下には高さ 1 マスの廊下（床 y=320, x 480〜）があるが、上の床とも縦穴ともつながっていない。
## 正解：縦穴を跳び越えて右の床の左端で分岐
##   → 一方は縦穴に飛び降り、落ちている途中で廊下と同じ高さを通るときにコミット（y だけ変える）。
##     そのまま下の出口から a_04 へ落ちていくが、コミットは a_08 の中に残る
##   → 切替（ruby は a_08 の分岐位置に戻る）→ もう一方は右の床を廊下の真上まで歩いてコミット（x だけ変える）
##   → マージで (廊下の真上の x, 廊下の y) = 右下の廊下へワープする。

## 手順そのものは room_steps.gd の a08_to_corridor()（a_04 から回る通しのテストと共通）。
## 座標の根拠：右の床の端は x=128 で、半幅 6.5px ぶん先の x=121.5 まで立っていられるので x=126 で分岐する。
## 左の床の端は x=64 で x=70.5 まで踏み切れる。1 フレームに約 4.67px 進むので x=65.5 を越えた次のフレームで跳ぶ。
## 縦穴は y=312 を越えた最初のフレームでコミットする（右下の廊下の床 y=320 から 8px 以内）。

const RoomSteps = preload("res://test/integration/room_steps.gd")

var main: Node
var s: RoomSteps

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = RoomSteps.A08
	main.start_entrance = &"left"
	add_child_autofree(main)
	s = RoomSteps.new(self, main)
	await wait_physics_frames(2)

func after_each():
	for a in ["move_left", "move_right", "move_up", "jump"]:
		Input.action_release(a)

## 正解手順
func test_merge_warps_to_lower_right():
	await s.a08_to_corridor()
