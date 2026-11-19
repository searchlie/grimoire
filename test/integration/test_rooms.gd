extends GutTest
## 部屋とコミット履歴（仕様 項目12）：履歴はワールドで 1 つ。入室時にはコミットしない。
## 部屋ごとの world_offset により、部屋をまたぐマージはコンフリクトになる

const A01 := "res://levels/rooms/a/a_01.tscn"
const A02 := "res://levels/rooms/a/a_02.tscn"
const A03 := "res://levels/rooms/a/a_03.tscn"

var main: Node

func before_each():
	main = load("res://main/main.tscn").instantiate()
	# main.tscn の開始部屋は試作中に変わるので、テストは a_01 から始める
	main.start_room = "res://levels/rooms/a/a_01.tscn"
	main.start_entrance = &"start"
	add_child_autofree(main)
	await wait_physics_frames(2)
	main.player.set_physics_process(false)  # 物理で位置が動かないよう止める

func _commit_count() -> int:
	return main.store.commits.size()

func _head_room(branch: String) -> String:
	return main.store.checkout(branch).value.get_value("room")

func _ghost_alpha(branch: String) -> float:
	return main.get_node("SubViewportContainer/SubViewport/Stage/" + branch).modulate.a

## a_01 で分岐し、ruby は x だけ動かしてコミット、sapphire に戻る
func _branch_in_a01() -> void:
	main.switch_branch()  # ruby（元の側）／ sapphire（今の側）
	main.switch_branch()  # ruby へ
	main.player.position.x += 64
	main.quick_save("ruby")
	main.switch_branch()  # sapphire へ

func test_starts_in_first_room_with_one_commit():
	assert_eq(main.room.scene_file_path, A01)
	assert_eq(main.store.list_branches().keys(), ["amethyst"])
	assert_eq(_commit_count(), 1)
	assert_eq(_head_room("amethyst"), A01)

func test_entering_room_does_not_commit():
	var store = main.store
	main.enter_room(A02, &"left")
	assert_eq(main.room.scene_file_path, A02)
	assert_eq(main.store, store, "リポジトリはワールドで 1 つ")
	assert_eq(_commit_count(), 1, "入室時にはコミットしない")
	assert_eq(_head_room("amethyst"), A01)
	assert_eq(main.player.position, main.room.entrance_position(&"left"))

func test_commit_records_world_position():
	main.enter_room(A02, &"left")
	main.quick_save("amethyst")
	var pm: Variant = main.store.checkout("amethyst").value
	var w: Vector2 = main.room.entrance_position(&"left") + main.room.world_offset
	assert_eq(Vector2(pm["player_pos_x"], pm["player_pos_y"]), w)

func test_quick_load_after_entering_returns_to_previous_room():
	var head_pos: Vector2 = main._commit_position(main.store.list_branches()["amethyst"])
	main.enter_room(A02, &"left")
	main.quick_load(main.current_branch)
	assert_eq(main.room.scene_file_path, A01, "HEAD のある前の部屋へ戻る")
	assert_eq(main.player.position, head_pos)

func test_ghost_of_branch_in_other_room_is_hidden():
	_branch_in_a01()
	assert_gt(_ghost_alpha("ruby"), 0.0, "同じ部屋なら見える")
	main.enter_room(A02, &"left")
	assert_eq(_ghost_alpha("sapphire"), 0.0, "未コミットなら自分のゴーストも前の部屋にある")
	main.quick_save("sapphire")
	assert_eq(_head_room("sapphire"), A02)
	assert_eq(_head_room("ruby"), A01)
	assert_eq(_ghost_alpha("ruby"), 0.0, "別の部屋のゴーストは出さない")
	assert_gt(_ghost_alpha("sapphire"), 0.0)
	main.enter_room(A01, &"right")
	assert_gt(_ghost_alpha("ruby"), 0.0, "戻れば同じ 1 体が見える")

func test_switch_to_branch_in_other_room_moves_there():
	_branch_in_a01()
	var ruby_pos: Vector2 = main._commit_position(main.store.list_branches()["ruby"])
	main.enter_room(A02, &"left")
	main.switch_branch()
	assert_eq(main.current_branch, "ruby")
	assert_eq(main.room.scene_file_path, A01)
	assert_eq(main.player.position, ruby_pos)

func test_reset_to_first_commit_returns_to_first_room():
	main.enter_room(A02, &"left")
	main.reset_to(0)
	assert_eq(main.room.scene_file_path, A01)

func test_merge_across_rooms_conflicts():
	_branch_in_a01()  # ruby は a_01 で x を変えた
	main.enter_room(A02, &"left")  # sapphire は a_02 へ（x・y とも変わる）
	main.quick_save("sapphire")
	main.merge_branch()
	assert_eq(main.store.list_branches().size(), 2, "コンフリクトでマージされない")
	assert_eq(main.room.scene_file_path, A02)

func test_merge_with_unmoved_branch_in_other_room_takes_its_position():
	main.switch_branch()  # ruby は分岐点のまま（動かない）
	main.enter_room(A02, &"left")  # sapphire は a_02 へ
	main.quick_save("sapphire")
	var sapphire_pos: Vector2 = main.player.position
	main.switch_branch()  # ruby へ（a_01 に戻る）
	assert_eq(main.room.scene_file_path, A01)
	main.merge_branch()
	assert_eq(main.store.list_branches().keys(), ["amethyst"])
	assert_eq(main.room.scene_file_path, A02, "相手の位置（a_02）へ移る")
	assert_eq(main.player.position, sapphire_pos)

func test_walking_into_exit_changes_room():
	main.player.set_physics_process(true)
	# 右上の入口（出口の手前の壁の上）から右へ歩いて出口に入る
	main.player.position = main.room.entrance_position(&"right")
	main.player.velocity = Vector2.ZERO
	await wait_physics_frames(2)
	Input.action_press("move_right")
	for i in 120:
		if main.room.scene_file_path == A02:
			break
		await wait_physics_frames(1)
	Input.action_release("move_right")
	assert_eq(main.room.scene_file_path, A02)
	# 着いたあとは重力で少し動くので、入口の近くにいればよい
	assert_almost_eq(main.player.position, main.room.entrance_position(&"left"), Vector2(4, 4))

## 出口の位置が行き先の部屋の別の出口と重なっていても、2 つ先の部屋へ連鎖して飛ばない
## （a_03 の左の出口と a_02 の左の出口はほぼ同じ座標）
func test_exit_does_not_chain_into_overlapping_exit_of_next_room():
	main.enter_room(A03, &"left")
	main.player.set_physics_process(true)
	await wait_physics_frames(2)
	main.player.position = Vector2(-9, 307)
	# 暗転の演出が終わるまで待つ（その間に 2 つ先の部屋へ連鎖していないこと）
	await wait_seconds(0.6)
	assert_eq(main.room.scene_file_path, A02)

## 部屋をまたぐマージを必ずコンフリクトにするため、world_offset は x・y とも十分離す
func test_room_offsets_are_far_apart():
	var paths: Array[String] = []
	_collect_rooms("res://levels/rooms", paths)
	assert_gt(paths.size(), 1)
	var offsets := {}
	for p in paths:
		var r: Room = load(p).instantiate()
		offsets[p] = r.world_offset
		r.free()
	for i in paths.size():
		for j in range(i + 1, paths.size()):
			var d: Vector2 = (offsets[paths[i]] - offsets[paths[j]]).abs()
			assert_true(d.x >= Room.ROOM_OFFSET_MIN_GAP and d.y >= Room.ROOM_OFFSET_MIN_GAP,
				"%s と %s の world_offset が近い: %s / %s" % [paths[i], paths[j], offsets[paths[i]], offsets[paths[j]]])

## world_offset はファイル名から決まる（既存のセーブと同じ値になる）
func test_room_offset_from_file_name():
	assert_eq(Room.offset_for_path("res://levels/rooms/a/a_01.tscn"), Vector2(0, 0))
	assert_eq(Room.offset_for_path("res://levels/rooms/a/a_02.tscn"), Vector2(10000, 10000))
	assert_eq(Room.offset_for_path("res://levels/rooms/a/a_06.tscn"), Vector2(50000, 50000))
	assert_eq(Room.offset_for_path("res://levels/rooms/b/b_01.tscn"), Vector2(1000000, 1000000))

func _collect_rooms(dir: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".tscn"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_collect_rooms(dir + "/" + d, out)

func test_default_bgm_keeps_playing_across_rooms():
	assert_eq(main.bgm_player.stream, main.DEFAULT_BGM, "部屋が bgm を指定しなければステージ曲")
	assert_true(main.bgm_player.playing)
	main.bgm_player.seek(10.0)
	main.enter_room(A02, &"left")
	assert_true(main.bgm_player.playing, "部屋を移っても止まらない")
	assert_gt(main.bgm_player.get_playback_position(), 5.0, "頭から再生し直さない")

func test_default_bgm_loops_after_intro():
	var s: AudioStreamOggVorbis = main.DEFAULT_BGM
	assert_true(s.loop, "ステージ曲はループする")
	assert_almost_eq(s.loop_offset, 4.643991, 0.001, "イントロのあとの小節頭へ戻る")
