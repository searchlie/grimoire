class_name pause_menu extends Control

const Merge = preload("res://addons/pmap/merge.gd")
const EnergyLine = preload("res://levels/objects/energy_line.gd")

@export var children : MarginContainer
@export var exitButton : Button
@export var resumeButton : Button
var ui_enabled : bool = false
## マージできるときに × → + へ流すエネルギー線（フォーカス側・もう一方の先頭側）。印の奥に置く（グラフよりも奥）
var _focus_link: Node2D
var _other_link: Node2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	self.process_mode = Node.PROCESS_MODE_ALWAYS
	$CommitGraph.commit_selected.connect(_on_commit_selected)
	$CommitGraph.gc_requested.connect(_on_gc_requested)
	$CommitGraph.delete_branch_requested.connect(_on_delete_branch_requested)
	$CommitGraph.commit_focused.connect(_on_commit_focused)
	$CommitGraph.commit_unfocused.connect(_clear_marks)
	_focus_link = _make_link()
	_other_link = _make_link()
	$CommitGraph.title_requested.connect(_on_title_requested)
	DialogueManager.dialogue_ended.connect(_on_dialogue_ended)
	disableUI()



# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _input(event):
	if CrystalBall.talking:
		# メニューの中で学院長が話しているあいだは、矢印キーでグラフのノードへフォーカスが移らないようにする
		# （フォーカスがグラフに移ると、台詞を送る Enter でコミットを選んでしまう）
		if ui_enabled and (event.is_action("ui_left") or event.is_action("ui_right") 				or event.is_action("ui_up") or event.is_action("ui_down")):
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		if ui_enabled:
			disableUI()
		else:
			enableUI()


func enableUI() -> void:
	ui_enabled = true
	get_tree().paused = true
	self.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_graph()
	# メニューの線と見分けにくいので、レベル側のエネルギー線は開いているあいだ隠す
	var main := get_tree().current_scene
	if "lca_to_ruby" in main:
		main.lca_to_ruby.visible = false
		main.lca_to_sapphire.visible = false

func disableUI() -> void:
	var was_open := ui_enabled
	ui_enabled = false
	get_tree().paused = false
	self.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# 隠したレベル側のエネルギー線を戻す（reset で状態が変わっても、ここで今の状態から出し直す）
	var main := get_tree().current_scene
	if was_open and main != null and main.has_method("_refresh_lca_links"):
		main._refresh_lca_links()


## メニューの中の会話が終わったら、グラフの操作に戻す（フォーカスを今のブランチの先頭へ）
func _on_dialogue_ended(_resource) -> void:
	if ui_enabled:
		# 話す前に選んでいたコミットを選び直す（話を聞いてすぐ Enter で移せるように）
		var keep: int = $CommitGraph._focused_cid
		_refresh_graph()
		$CommitGraph.focus_commit.call_deferred(keep)


func exitGame() -> void:
	get_tree().quit()


func _on_resume_pressed() -> void:
	disableUI()


func _on_exit_pressed() -> void:
	exitGame()


func _refresh_graph() -> void:
	# pmap の Store はメインシーン (main.gd) が保持している
	var main := get_tree().current_scene
	$CommitGraph.refresh(main.store, main.current_branch)


## グラフで戻る先が確定した: メニューを閉じてから巻き戻す
func _on_commit_selected(cid: int) -> void:
	disableUI()
	get_tree().current_scene.reset_to(cid)


## コミットに保存されたプレイヤー位置へ印を出す（別の部屋のコミットの印は出さない）。
## 分岐点（紫の ×）→ もう一方のブランチの先頭（その色の +）→ フォーカス（今のブランチの色の +、明滅）の順に重ねる。
## 分岐点は、グラフの先読みと同じ「フォーカス中のコミットと、もう一方の先頭の LCA」
func _on_commit_focused(cid: int) -> void:
	var main := get_tree().current_scene
	var store: Store = main.store
	var branches := store.list_branches()
	var current: String = main.current_branch
	var other: String = main._other_branch(current)
	var marks: Array[Dictionary] = []
	if branches.has(other):
		var lca_id := Merge.find_lca(store, cid, branches[other])
		_add_mark(marks, main, lca_id, CommitGraph.LCA_COLOR, PositionMarks.Shape.CROSS, false)
		_add_mark(marks, main, branches[other], _branch_color(other), PositionMarks.Shape.PLUS, false)
		_update_links(main, lca_id, cid, branches[other], current, other)
	else:
		_focus_link.visible = false
		_other_link.visible = false
	_add_mark(marks, main, cid, _branch_color(current), PositionMarks.Shape.PLUS, true)
	$PositionMarks.set_marks(marks)


func _clear_marks() -> void:
	$PositionMarks.clear()
	_focus_link.visible = false
	_other_link.visible = false


func _make_link() -> Node2D:
	var line := Node2D.new()
	line.set_script(EnergyLine)
	line.visible = false
	add_child(line)
	move_child(line, $PositionMarks.get_index())
	return line


## プレイ中のエネルギー線と同じ条件・同じ形で、「フォーカス中のコミットに戻ってからマージしたら通る」ときに
## 分岐点（×）→ フォーカス（+）と、× → もう一方の先頭（+）に線を出す
func _update_links(main: Node, lca_id: int, focus_cid: int, other_cid: int,
		focus_branch: String, other_branch: String) -> void:
	var clean: bool = lca_id >= 0 and main.merge_is_clean(lca_id, focus_cid, other_cid)
	for pair in [[_focus_link, focus_cid, focus_branch], [_other_link, other_cid, other_branch]]:
		var line: Node2D = pair[0]
		var ends: Variant = main.lca_link_ends(lca_id, pair[1]) if clean else null
		if ends == null:
			line.visible = false
			continue
		# 印と同じく、足元から絵の中心へずらす
		var off: Vector2 = main.animated_sprite.position
		line.color = _link_color(main, pair[2])
		line.set_points(_level_to_local(main, ends[0] + off), _level_to_local(main, ends[1] + off))
		line.visible = true


## プレイ中の線と同じ色（main.tscn の LcaToRuby / LcaToSapphire）
func _link_color(main: Node, branch: String) -> Color:
	return main.lca_to_sapphire.color if branch == "sapphire" else main.lca_to_ruby.color


func _add_mark(marks: Array[Dictionary], main: Node, cid: int, color: Color,
		shape: PositionMarks.Shape, pulse: bool) -> void:
	if cid < 0:
		return
	var level_pos: Variant = main.commit_local_position(cid)
	if level_pos == null:
		return
	# プレイヤーの原点は足元なので、ゴーストと同じく絵の中心へずらす
	level_pos += main.animated_sprite.position
	marks.append({pos = _level_to_local(main, level_pos), color = color, shape = shape, pulse = pulse})


func _branch_color(branch: String) -> Color:
	return CommitGraph.branch_color(branch)


## Stage 内の座標 → このメニューのローカル座標。
## Stage → SubViewport の画面（カメラ込み）→ SubViewportContainer → 画面 → メニュー の順に変換する
func _level_to_local(main: Node, level_pos: Vector2) -> Vector2:
	var container: SubViewportContainer = main.get_node("SubViewportContainer")
	var level: Node2D = container.get_node("SubViewport/Stage")
	var in_viewport := level.get_global_transform_with_canvas() * level_pos
	var in_container := in_viewport * float(container.stretch_shrink)
	var on_screen := container.get_global_transform_with_canvas() * in_container
	return get_global_transform_with_canvas().affine_inverse() * on_screen


func _on_gc_requested() -> void:
	get_tree().current_scene.store.gc()
	get_tree().current_scene.persist_store()
	_refresh_graph()


## もう一方のブランチを消す：演出を見せるためメニューを閉じてから消す
func _on_delete_branch_requested() -> void:
	disableUI()
	get_tree().current_scene.delete_other_branch()


## タイトル画面に戻る。ポーズを解いてからシーンを切り替える
func _on_title_requested() -> void:
	disableUI()
	get_tree().change_scene_to_file("res://ui/title/title_screen.tscn")
