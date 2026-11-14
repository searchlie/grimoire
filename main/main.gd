extends Node2D
var store := Store.new()
var current_branch := "ruby"
var _flash_tween: Tween
var _rewind_tween: Tween
@onready var white_rect := $CanvasLayer/ColorRect
@onready var player := $SubViewportContainer/SubViewport/Level/Player
@onready var lca := $SubViewportContainer/SubViewport/Level/LCA
@onready var clock := $SubViewportContainer/SubViewport/Level/Clock
@onready var to_ruby := $SubViewportContainer/SubViewport/Level/ToRuby
@onready var to_sapphire := $SubViewportContainer/SubViewport/Level/ToSapphire
@onready var message := $SubViewportContainer/SubViewport/Level/Message
@onready var shutter := $ShutterSound
@onready var rewind := $RewindSound
@onready var animated_sprite := $SubViewportContainer/SubViewport/Level/Player/AnimatedSprite2D
@onready var container = $SubViewportContainer

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	white_rect.modulate.a = 0.0
	var mat = container.material as ShaderMaterial
	mat.set_shader_parameter("intensity", 0)
	first_commit("ruby")

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass

func flash_effect()->void:
	# シャッター音を鳴らす
	shutter.play()
	
	# フラッシュ
	if _flash_tween:
		_flash_tween.kill()
	
	white_rect.modulate.a = 1.0  # 即座に白く
	# ポーズ中もフェードを止めない（直後にポーズすると白いまま固まるため）
	_flash_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_flash_tween.tween_property(white_rect, "modulate:a", 0.0, 0.2)  # 0.3秒でフェード

func rewind_effect()->void:
	var mat := container.material as ShaderMaterial
	if _rewind_tween:
		_rewind_tween.kill()
	_rewind_tween = create_tween()

	rewind.play()
	# 一瞬エフェクトを強くして戻す
	# フェーズ1：一瞬で強くする（intensity と raster_strength を同時に上げる）
	_rewind_tween.set_parallel(true)
	_rewind_tween.tween_method(func(v): mat.set_shader_parameter("intensity", v), 0.0, 1.0, 0.05)
	_rewind_tween.tween_method(func(v): mat.set_shader_parameter("raster_strength", v), 0.0, 0.05, 0.05)

	# フェーズ2：ゆっくり戻す（同時に）
	_rewind_tween.chain().set_parallel(true)
	_rewind_tween.tween_method(func(v): mat.set_shader_parameter("intensity", v), 1.0, 0.0, 0.3)
	_rewind_tween.tween_method(func(v): mat.set_shader_parameter("raster_strength", v), 0.05, 0.01, 0.3)


func refresh_marker(marker:String)->void:
# 1. 現在再生中のスプライトフレームから、現在のフレームのテクスチャを取得
	var current_scale = player.scale
	var current_rotation = player.rotation	
	var current_sprite_frames: SpriteFrames = animated_sprite.sprite_frames
	var current_animation: StringName = animated_sprite.animation
	var current_frame_index: int = animated_sprite.frame	
	var current_texture: Texture2D = current_sprite_frames.get_frame_texture(current_animation, current_frame_index)	

	var marker_node := $SubViewportContainer/SubViewport/Level.get_node(marker)
	marker_node.texture = current_texture
	marker_node.global_position = animated_sprite.global_position
#	marker_node.flip_h = animated_sprite.flip_h
#	marker_node.flip_v = animated_sprite.flip_v
	marker_node.scale = current_scale
	marker_node.rotation = current_rotation
	marker_node.modulate.a = 0.3
#	var marker_node := get_node(marker)
#	marker_node.position = player.position

func clear_marker(marker:String)->void:
	var marker_node := $SubViewportContainer/SubViewport/Level.get_node(marker)
	marker_node.modulate.a = 0 
#	marker_node.position.y = -100
	
func first_commit(branch:String) -> int:
	refresh_marker(branch)
	player.position = player.position.snapped(Vector2(10,10))
	var id :int = store.add_commit({
		"player_pos_x": player.position.x,
		"player_pos_y": player.position.y,
		}, [], "First commit")
	store.create_branch(branch, id)
	return id

func quick_save(branch:String)->int:
	flash_effect()
	refresh_marker(branch)	
	player.position = player.position.snapped(Vector2(10,10))
	var id :int = store.add_commit({
			"player_pos_x": player.position.x,
			"player_pos_y": player.position.y,
		},
	 [store.list_branches()[branch]], "Quick Save")
	store.update_branch(branch, id)
	return id

func quick_load(branch:String) -> void:
	rewind_effect()
	var pm :Variant= store.checkout(branch).value
	player.position.x = pm["player_pos_x"]
	player.position.y = pm["player_pos_y"]
	
## 現在のブランチの先頭を cid へ移し、その状態に戻る（コミットグラフから呼ばれる）
func reset_to(cid: int) -> void:
	var res := store.checkout_commit(cid)
	if not res.ok:
		push_error(res.error)
		return
	store.update_branch(current_branch, cid)
	rewind_effect()
	var pm: Variant = res.value
	player.position.x = pm["player_pos_x"]
	player.position.y = pm["player_pos_y"]
	refresh_marker(current_branch)

func _input(event: InputEvent)->void:
	if event.is_action_pressed("quick_save"):
		quick_save(current_branch)
	elif event.is_action_pressed("quick_load"):
		quick_load(current_branch)
	elif event.is_action_pressed("switch_branch"):
		var another_branch :String= "sapphire" if current_branch == "ruby" else "ruby"
		if another_branch not in store.list_branches():
			var id:int = quick_save(current_branch)
			store.create_branch(another_branch, id)
			refresh_marker(another_branch)
			refresh_marker("LCA")
			message.appear(player.position, "BRANCHED!", Color(0,0,1))
		else:
			quick_load(another_branch)
			message.appear(player.position, "SWITCHED!", Color(0,1,0))
		current_branch = another_branch
#		player/AnimationSprite2D.modulate = Color(1,0,0) if current_branch == "ruby" else Color(0,0,1)
		
	elif event.is_action_pressed("merge_branch"):
		if len(store.list_branches())<2:
			message.appear(player.position, "NO OTHER BRANCH!", Color(1,0,0))
			return
		var another_branch :String= "sapphire" if current_branch == "ruby" else "ruby"
		var current_commit :Variant= store.checkout(current_branch).value
		var another_commit :Variant= store.checkout(another_branch).value
		var res = current_commit.merge(another_commit)
		if res.ok:
			var pm:Variant = res.value
			player.position.x = pm["player_pos_x"]
			player.position.y = pm["player_pos_y"]
			store.update_branch(current_branch, pm.commit_id)
			refresh_marker(current_branch)
			clear_marker(another_branch)
			clear_marker("LCA")
			store.delete_branch(another_branch)
			message.appear(player.position, "MERGED!", Color(0,1,0))
		else:
			message.appear(lca.position, "CONFLICT!", Color(1,0,0))
			# 引数: (中心, 半径, 色, 塗りつぶし[省略時true], 線幅[省略時-1.0], アンチエイリアス)
			clock.position = lca.position
			to_ruby.position = lca.position
			to_ruby.look_at($SubViewportContainer/SubViewport/Level/ruby.position)
			to_sapphire.position = lca.position
			to_sapphire.look_at($SubViewportContainer/SubViewport/Level/sapphire.position)
