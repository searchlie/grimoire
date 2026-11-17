extends GutTest
## シャッター（3 面）：下りた状態・開いた状態はコミットに記録され、R で戻る

const A03 := "res://levels/rooms/a/a_03.tscn"
## 柱の下の隙間（開いているときに通れる所）。下りるとシャッターの中になる
const UNDER_SHUTTER := Vector2(320, -53)

var main: Node
var shutter: Shutter

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A03
	main.start_entrance = &"left"
	add_child_autofree(main)
	await wait_physics_frames(2)
	main.player.set_physics_process(false)  # 物理で位置が動かないよう止める
	shutter = main.room.get_node("Shutter")

## 戻した直後は物理が古いシャッターの位置を見ているので、石の中と誤判定しない（不具合の再現）
## 開いているときに真下でコミット → 下りて石の中 → R で開いた状態へ戻り、石の中ではない
func test_quick_load_under_open_shutter_is_not_in_stone():
	main.player.position = UNDER_SHUTTER
	await wait_physics_frames(2)
	main.update_stone()
	assert_false(main.player.in_stone, "開いているときは真下にいても石の中ではない")
	main.try_commit()
	shutter.close()
	await wait_seconds(shutter.duration + 0.1)
	await wait_physics_frames(2)
	# シャッターが下りても石の中の判定はしない（実際のプレイと同じ）。物理の上では重なっている
	assert_true(main.is_player_in_stone(), "下りたシャッターと重なっている")
	main.quick_load(main.current_branch)
	assert_false(main._state().dialogue_open, "戻した直後に「いしのなかにいる」を出さない")
	await wait_physics_frames(2)
	assert_false(shutter.closed, "R で開いた状態に戻る")
	assert_false(main.player.in_stone, "開いたシャッターの下なので石の中ではない")
