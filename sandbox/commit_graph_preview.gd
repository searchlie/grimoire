## コミットグラフの見た目確認用。実行するとサンプル履歴を表示し、
## コマンドライン引数 --shot=<path> があれば画像を保存して終了する。
extends Control


func _ready() -> void:
	var store := Store.new()
	# 0 ─ 1 ─ 2 ─ 5 ─ 7(merge) ─ 9      ruby
	#      └─ 3 ─ 4 ─┘   └─ 8(orphan)
	#           └─ 6(orphan)
	for parents in [[], [0], [1], [1], [3], [2], [3], [5, 4], [7], [7]]:
		store.add_commit({}, parents, "Quick Save")
	store.create_branch("ruby", 9)
	store.create_branch("sapphire", 4)
	var graph := CommitGraph.new()
	graph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(graph)
	graph.refresh(store, "ruby")

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			await get_tree().create_timer(0.6).timeout
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot="))
			get_tree().quit()
