extends GutTest
## 戻した位置が壁に浅く（POS_TOLERANCE 以内）埋まっていたら、いちばん近い空いた位置へ押し出す。
## 深く埋まっていれば、これまでどおり「かべのなかにいる」。
## 例：a_10 の上の通路の小さな穴（x 192〜224、底 y=160）。穴の中で立てるのは x 198.5〜217.5。
## 縁 (221,96) で分岐して穴の底へ降りると、コミットの x は縁の 221 にそろい、穴の底としては壁に 3.5px 埋まる。

const A10 := "res://levels/rooms/a/a_10.tscn"
## 穴の底（足元の y）
const PIT_Y := 160.0
## 穴の中で右の壁に触れる x
const PIT_RIGHT_X := 217.5

var main: Node
var player: CharacterBody2D

func before_each():
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A10
	main.start_entrance = &"right"
	add_child_autofree(main)
	player = main.player
	await wait_physics_frames(5)

## 今の部屋の位置 pos にいるコミットを作る（ほかの記録は今の先頭と同じ）
func _commit_at(pos: Vector2) -> int:
	var head: int = main.store.list_branches()[main.current_branch]
	var pm: Variant = main.store.checkout_commit(head).value
	var data: Dictionary = {}
	for k in pm.keys():
		data[k] = pm.get_value(k)
	data["player_pos_x"] = pos.x + main.room.world_offset.x
	data["player_pos_y"] = pos.y + main.room.world_offset.y
	return main.store.add_commit(data, [head], "test")

func test_shallow_overlap_is_pushed_out():
	main.reset_to(_commit_at(Vector2(PIT_RIGHT_X + 3.5, PIT_Y)))
	await wait_physics_frames(5)
	assert_false(player.in_stone, "3.5px の埋まりは石の中にしない")
	assert_almost_eq(player.position.x, PIT_RIGHT_X, 1.0, "穴の中へ押し出された")
	assert_almost_eq(player.position.y, PIT_Y, 2.0, "穴の底にいる")

func test_overlap_up_to_tolerance_is_pushed_out():
	main.reset_to(_commit_at(Vector2(PIT_RIGHT_X + main.POS_TOLERANCE, PIT_Y)))
	await wait_physics_frames(5)
	assert_false(player.in_stone, "POS_TOLERANCE ちょうどの埋まりも押し出す")
	assert_almost_eq(player.position.x, PIT_RIGHT_X, 1.0, "穴の中へ押し出された")

func test_deep_overlap_stays_in_stone():
	main.reset_to(_commit_at(Vector2(PIT_RIGHT_X + 20.0, PIT_Y)))
	await wait_physics_frames(5)
	assert_true(player.in_stone, "20px 埋まっていれば石の中")

func test_quick_load_pushes_out_too():
	var cid := _commit_at(Vector2(PIT_RIGHT_X + 3.5, PIT_Y))
	main.store.update_branch(main.current_branch, cid)
	main.quick_load(main.current_branch)
	await wait_physics_frames(5)
	assert_false(player.in_stone, "R でも押し出す")
	assert_almost_eq(player.position.x, PIT_RIGHT_X, 1.0, "穴の中へ押し出された")
