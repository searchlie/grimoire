class_name pause_menu extends Control

const Merge = preload("res://addons/pmap/merge.gd")

@export var children : MarginContainer
@export var exitButton : Button
@export var resumeButton : Button
var ui_enabled : bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	self.process_mode = Node.PROCESS_MODE_ALWAYS
	$CommitGraph.commit_selected.connect(_on_commit_selected)
	$CommitGraph.gc_requested.connect(_on_gc_requested)
	$CommitGraph.delete_branch_requested.connect(_on_delete_branch_requested)
	$CommitGraph.commit_focused.connect(_on_commit_focused)
	$CommitGraph.commit_unfocused.connect(func(): $PositionMarks.clear())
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

func disableUI() -> void:
	ui_enabled = false
	get_tree().paused = false
	self.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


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
	ui_enabled = false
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
		_add_mark(marks, main, Merge.find_lca(store, cid, branches[other]),
			CommitGraph.LCA_COLOR, PositionMarks.Shape.CROSS, false)
		_add_mark(marks, main, branches[other], _branch_color(other), PositionMarks.Shape.PLUS, false)
	_add_mark(marks, main, cid, _branch_color(current), PositionMarks.Shape.PLUS, true)
	$PositionMarks.set_marks(marks)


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
	match branch:
		"ruby": return CommitGraph.RUBY_COLOR
		"sapphire": return CommitGraph.SAPPHIRE_COLOR
	return CommitGraph.AMETHYST_COLOR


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
