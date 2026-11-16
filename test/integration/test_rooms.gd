extends GutTest
## 部屋ごとのリポジトリ（仕様 項目12）：退室しても履歴は消えず、再入室では今使った入口の側に立つ

const A01 := "res://levels/rooms/a/a_01.tscn"
const A02 := "res://levels/rooms/a/a_02.tscn"

var main: Node

func before_each():
	main = load("res://main/main.tscn").instantiate()
	add_child_autofree(main)
	await wait_physics_frames(2)

func _commit_count() -> int:
	return main.store.commits.size()

func test_starts_in_first_room_with_one_commit():
	assert_eq(main.room.scene_file_path, A01)
	assert_eq(main.store.list_branches().keys(), ["amethyst"])

func test_new_room_gets_its_own_history():
	var a01_store = main.store
	main.enter_room(A02, &"left")
	assert_eq(main.room.scene_file_path, A02)
	assert_ne(main.store, a01_store, "a_02 は a_01 と別のリポジトリ")
	assert_eq(main.current_branch, "amethyst")
	assert_eq(main.player.position, main.room.entrance_position(&"left"))

func test_history_survives_leaving_and_reentering():
	main.switch_branch()  # a_01 で分岐（ruby / sapphire）
	var heads: Dictionary = main.store.list_branches().duplicate()
	main.enter_room(A02, &"left")
	main.enter_room(A01, &"right")
	assert_eq(main.current_branch, "sapphire")
	assert_eq(main.store.list_branches(), heads)

func test_reentry_stands_at_used_entrance_uncommitted():
	main.quick_save(main.current_branch)
	var head_pos: Vector2 = main._commit_position(main.store.list_branches()["amethyst"])
	var commits := _commit_count()
	main.enter_room(A02, &"left")
	main.enter_room(A01, &"right")
	assert_eq(main.player.position, main.room.entrance_position(&"right"))
	assert_eq(_commit_count(), commits, "再入室でコミットは増えない")
	main.quick_load(main.current_branch)
	assert_eq(main.player.position, head_pos, "R で部屋の HEAD に戻る")

func test_walking_into_exit_changes_room():
	main.player.position = Vector2(600, -53)
	main.player.velocity = Vector2.ZERO
	await wait_physics_frames(2)
	main.player.position = Vector2(630, -53)
	await wait_physics_frames(4)
	assert_eq(main.room.scene_file_path, A02)
	# 着いたあとは重力で少し動くので、入口の近くにいればよい
	assert_almost_eq(main.player.position, main.room.entrance_position(&"left"), Vector2(4, 4))
