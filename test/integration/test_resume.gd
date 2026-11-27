extends GutTest
## セーブ（コミットグラフ）から再開する。作業ツリーとカレントブランチは保存しないので、
## 再開すると ruby（無ければ amethyst）の先頭のコミットに reset した状態になる

const ROOM := "res://levels/rooms/a/a_02.tscn"
const SAVE := "user://test_resume_save.json"

func before_each() -> void:
	DirAccess.remove_absolute(SAVE)

func after_all() -> void:
	DirAccess.remove_absolute(SAVE)

## main を作って木に入れる（_ready はこの中で同期的に終わる）
func _make_main(resume: bool) -> Node:
	var m: Node = load("res://main/main.tscn").instantiate()
	m.start_room = ROOM
	m.start_entrance = &"left"
	m.save_path = SAVE
	m.resume = resume
	add_child_autofree(m)
	return m

func test_save_path_empty_does_not_write() -> void:
	var m: Node = load("res://main/main.tscn").instantiate()
	m.start_room = ROOM
	m.start_entrance = &"left"
	add_child_autofree(m)
	assert_false(FileAccess.file_exists(SAVE))

func test_first_commit_is_saved() -> void:
	_make_main(false)
	assert_true(FileAccess.file_exists(SAVE))

func test_resume_on_amethyst() -> void:
	var a: Node = _make_main(false)
	await wait_physics_frames(2)
	a.player.position = Vector2(200, 100)
	a.try_commit()
	var commits: int = a.store.commits.size()
	# コミットしていない移動は保存されない
	a.player.position = Vector2(400, 100)
	a.queue_free()
	await wait_physics_frames(1)

	var b: Node = _make_main(true)
	assert_eq(b.current_branch, "amethyst")
	assert_eq(b.store.commits.size(), commits)
	assert_eq(b.room.scene_file_path, ROOM)
	assert_almost_eq(b.player.position, Vector2(200, 100), Vector2(0.01, 0.01))

func test_resume_starts_on_ruby() -> void:
	var a: Node = _make_main(false)
	await wait_physics_frames(2)
	a.player.position = Vector2(200, 100)
	a.switch_branch()  # amethyst → ruby（ここに残る）と sapphire（こちらへ移る）
	await wait_physics_frames(2)
	assert_eq(a.current_branch, "sapphire")
	a.player.position = Vector2(400, 100)
	a.try_commit()
	a.queue_free()
	await wait_physics_frames(1)

	var b: Node = _make_main(true)
	assert_eq(b.current_branch, "ruby")
	assert_eq(b.store.list_branches().keys().size(), 2)
	assert_almost_eq(b.player.position, Vector2(200, 100), Vector2(0.01, 0.01))
	# sapphire の先頭は保存したコミット（400, 100）を指している
	var sapphire: Variant = b.store.checkout("sapphire").value
	assert_almost_eq(float(sapphire.get_value("player/x")) - b.room.world_offset.x, 400.0, 0.01)

## 形式のバージョンが違うセーブ（将来の形式など）は読まずに最初から始める
func test_unknown_version_falls_back_to_start() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string('{"version": 99}')
	f.close()
	var b: Node = _make_main(true)
	assert_eq(b.room.scene_file_path, ROOM)
	assert_eq(b.store.commits.size(), 1)
