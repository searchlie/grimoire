extends Node2D

var store := Store.new()
var current_branch := "main"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	first_commit("main")

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass

func move_marker(marker:String)->void:
	var marker_node := get_node(marker)
	marker_node.position = $Player.position
	marker_node.rotation = $Player/Sprite2D.rotation

func reset_marker(marker:String)->void:
	var marker_node := get_node(marker)
	marker_node.position.y = -100
	
func first_commit(branch:String) -> int:
	$Player.position = $Player.position.snapped(Vector2(20,20))
	var id :int = store.add_commit({
		"player_pos_x": $Player.position.x,
		"player_pos_y": $Player.position.y,
		"player_rot": $Player/Sprite2D.rotation
		}, [], "First commit")
	store.create_branch(branch, id)
	move_marker(branch)
	return id

func quick_save(branch:String)->int:
	$Player.position = $Player.position.snapped(Vector2(20,20))
	var id :int = store.add_commit({
			"player_pos_x": $Player.position.x,
			"player_pos_y": $Player.position.y,
			"player_rot": $Player/Sprite2D.rotation
		},
	 [store.list_branches()[branch]], "Quick Save")
	store.update_branch(branch, id)
	move_marker(branch)
	return id

func quick_load(branch:String) -> void:
	var pm :Variant= store.checkout(branch).value
	$Player.position.x = pm["player_pos_x"]
	$Player.position.y = pm["player_pos_y"]
	$Player/Sprite2D.rotation = pm["player_rot"]
	
func _input(event: InputEvent)->void:
	if event.is_action_pressed("quick_save"):
		quick_save(current_branch)
	elif event.is_action_pressed("quick_load"):
		quick_load(current_branch)
	elif event.is_action_pressed("switch_branch"):
		var another_branch :String= "develop" if current_branch == "main" else "main"
		if another_branch not in store.list_branches():
			var id:int = quick_save(current_branch)
			store.create_branch(another_branch, id)
			move_marker(another_branch)
			move_marker("LCA")
			$Message.appear($Player.position, "BRANCHED!", Color(0,0,1))
		else:
			quick_load(another_branch)
			$Message.appear($Player.position, "SWITCHED!", Color(0,1,0))
		current_branch = another_branch
		$Player/Sprite2D.modulate = Color(1,0,0) if current_branch == "main" else Color(0,0,1)
		
	elif event.is_action_pressed("merge_branch"):
		if len(store.list_branches())==1:
			$Message.appear($Player.position, "NO OTHER BRANCH!", Color(1,0,0))
			return
		var another_branch :String= "develop" if current_branch == "main" else "main"
		var current_commit :Variant= store.checkout(current_branch).value
		var another_commit :Variant= store.checkout(another_branch).value
		var res = current_commit.merge(another_commit)
		if res.ok:
			var pm:Variant = res.value
			$Player.position.x = pm["player_pos_x"]
			$Player.position.y = pm["player_pos_y"]
			$Player/Sprite2D.rotation = pm["player_rot"]
			store.update_branch(current_branch, pm.commit_id)
			move_marker(current_branch)
			reset_marker(another_branch)
			reset_marker("LCA")
			store.delete_branch(another_branch)
			$Message.appear($Player.position, "MERGED!", Color(0,1,0))
		else:
			$Message.appear($LCA.position, "CONFLICT!", Color(1,0,0))
