extends GutTest

func before_each() -> void:
	TranslationServer.set_locale("ja")

func test_direction_small_move_is_omitted() -> void:
	assert_eq(CommitMessage.direction(Vector2(20, -10)), "")

func test_direction_straight() -> void:
	assert_eq(CommitMessage.direction(Vector2(100, 10)), "右へ")
	assert_eq(CommitMessage.direction(Vector2(0, -64)), "上へ")

func test_direction_diagonal() -> void:
	assert_eq(CommitMessage.direction(Vector2(-100, 80)), "左下へ")

func test_format_save_with_changes() -> void:
	var msg := CommitMessage.encode("save", ["レバーを倒した", "", "右へ"])
	assert_eq(CommitMessage.format(msg), "save: レバーを倒した・右へ")

func test_format_room_change() -> void:
	var msg := CommitMessage.encode("save", [CommitMessage.room_change("A08")])
	assert_eq(CommitMessage.format(msg), "save: A08 へ")

func test_format_kind_only() -> void:
	assert_eq(CommitMessage.format(CommitMessage.encode("split", [""])), "split")

func test_format_other_messages_unchanged() -> void:
	assert_eq(CommitMessage.format("Merge branch 'ruby' into sapphire"), "Merge branch 'ruby' into sapphire")
	assert_eq(CommitMessage.format("First commit"), "First commit")
