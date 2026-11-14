extends Control

var graph_node_button : PackedScene = load("res://ui/graph/graph_node_button.tscn")
var branch_pointer : PackedScene = load("res://ui/graph/branch_pointer.tscn")

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$GraphEdit.get_node("@Control@2//_h_scroll").focus_mode = Control.FOCUS_NONE
	$GraphEdit.get_node("@Control@2//_v_scroll").focus_mode = Control.FOCUS_NONE
	pass

func refresh_graph() -> void:
	# pmap の Store はメインシーン (main.gd) が保持している
	var main := get_tree().current_scene
	var store: Store = main.store
	var current_branch: String = main.current_branch

	# 現在のノードを取得
	var current_node_names : Array = []
	for node:Node in get_tree().get_nodes_in_group("graph_node_button"):
		current_node_names.append(String(node.name))

	# グラフにノードを追加（ノード名 = コミットID）
	for cid:int in store.commits:
		var node_name := str(cid)
		if node_name not in current_node_names:
			var node := graph_node_button.instantiate()
			node.name = node_name
			node.title = "#%d %s" % [cid, store.commits[cid].message]
			node.position_offset = Vector2(200, 500)
			$GraphEdit.add_child(node)

	# グラフにエッジを追加（親 → 子）
	for cid:int in store.commits:
		for parent:int in store.commits[cid].parents:
			$GraphEdit.connect_node(str(parent), 0, str(cid), 0)

	# グラフの自動配列
	$GraphEdit.arrange_nodes()

	# ブランチ情報の取得（コミットID → ブランチ名の配列）
	var branches: Dictionary = store.list_branches()
	var commit2branches :Dictionary = {}
	for branch:String in branches:
		var head := str(branches[branch])
		if head not in commit2branches:
			commit2branches[head] = [branch]
		else:
			commit2branches[head] += [branch]

	# 現在のブランチの先頭にフォーカス
	if current_branch in branches:
		var head_node: GraphNode = $GraphEdit.get_node(str(branches[current_branch]))
		head_node.grab_focus.call_deferred()
		# ノードのサイズ確定後に、先頭ノードが画面中央に来るようスクロール
		_center_on.call_deferred(head_node)

	# ブランチの表示をリセット
	get_tree().call_group("branch_pointer", "queue_free")

	# ブランチポインタの表示
	for commit:String in commit2branches:
		var n_branches:int = commit2branches[commit].size()
		var delta:float = 80/(n_branches+1.0)
		var i:int = 0
		for branch:String in commit2branches[commit]:
				var node := branch_pointer.instantiate()
				node.name = branch
				node.offset.x += (i+1)*delta
				if branch == current_branch:
					node.color = Color(1.0, 0.0, 0.0, 1.0)
					node.start_blink()
				$GraphEdit.get_node(commit).add_child(node)
				i=i+1

## 指定ノードの中心が GraphEdit の表示領域の中央に来るようにスクロールする
func _center_on(node: GraphNode) -> void:
	var ge: GraphEdit = $GraphEdit
	var node_center := (node.position_offset + node.size / 2.0) * ge.zoom
	ge.scroll_offset = node_center - ge.size / 2.0

# Called every frame. 'delta' is the elapsed time since the previous frame.
#func _process(delta):
	#var focused_node = get_viewport().gui_get_focus_owner()
	#if focused_node != null:
		#print("現在フォーカス中: ", focused_node.name, " (パス: ", focused_node.get_path(), ")")
	#else:
		#print("フォーカス中のノードはありません")


func _on_button_pressed() -> void:
	var node := graph_node_button.instantiate()
	$GraphEdit.add_child(node)


func _on_graph_edit_connection_request(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	$GraphEdit.connect_node(from_node, from_port, to_node, to_port)
