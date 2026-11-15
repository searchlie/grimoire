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
@onready var shutter_sound := $ShutterSound
@onready var rewind_sound := $RewindSound
@onready var beep_sound := $BeepSound
@onready var animated_sprite := $SubViewportContainer/SubViewport/Level/Player/AnimatedSprite2D
@onready var container = $SubViewportContainer

## 「同じ座標」とみなす許容誤差（px）。LCA との差がこれ以内なら LCA の値として記録する（Issue #20）
const POS_TOLERANCE := 8.0
const Merge = preload("res://addons/pmap/merge.gd")

const IN_STONE_DIALOGUE := preload("res://dialogues/in_stone.dialogue")
## 石の中にいる間ずっと出すチュートリアル風のヒント（ウィンドウなし）
var _stone_hint: Label
## 表示中の「いしのなかにいる」balloon（無ければ null）
var _stone_balloon: Node

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	white_rect.modulate.a = 0.0
	var mat = container.material as ShaderMaterial
	mat.set_shader_parameter("intensity", 0)
	_create_stone_hint()
	first_commit("ruby")

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass

func flash_effect()->void:
	# シャッター音を鳴らす
	shutter_sound.play()
	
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

	rewind_sound.play()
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
	var id :int = store.add_commit({
		"player_pos_x": player.position.x,
		"player_pos_y": player.position.y,
		}, [], "First commit")
	store.create_branch(branch, id)
	return id

func quick_save(branch:String)->int:
	flash_effect()
	refresh_marker(branch)
	var head: int = store.list_branches()[branch]
	var id :int = store.add_commit(_commit_pos(branch, head),
		[head], "Quick Save")
	store.update_branch(branch, id)
	return id

## コミットに記録する座標。もう一方のブランチとの LCA との差が POS_TOLERANCE 以内の軸は
## LCA の値に揃える（キャラ自体は動かさない）
func _commit_pos(branch: String, head: int) -> Dictionary:
	var pos := {"player_pos_x": player.position.x, "player_pos_y": player.position.y}
	var other := "sapphire" if branch == "ruby" else "ruby"
	var branches := store.list_branches()
	if other not in branches:
		return pos
	var lca_id: int = Merge.find_lca(store, head, branches[other])
	if lca_id < 0:
		return pos
	var lca_pm: Variant = store.checkout_commit(lca_id).value
	for key in pos:
		if absf(pos[key] - lca_pm[key]) <= POS_TOLERANCE:
			pos[key] = lca_pm[key]
	return pos

func quick_load(branch:String) -> void:
	rewind_effect()
	var pm :Variant= store.checkout(branch).value
	player.position.x = pm["player_pos_x"]
	player.position.y = pm["player_pos_y"]
	update_stone()
	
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
	update_stone()
	refresh_marker(current_branch)

func _input(event: InputEvent)->void:
	# リセット・切替は石の中でも効く（詰み回避の要）。プレイヤーの物理処理の外で受ける
	if event.is_action_pressed("quick_save"):
		try_commit()
	elif event.is_action_pressed("quick_load"):
		quick_load(current_branch)
	elif event.is_action_pressed("switch_branch"):
		switch_branch()
	elif event.is_action_pressed("merge_branch"):
		merge_branch()

## コミット。石の中では reset 先が石の中になって詰むので行わない
func try_commit() -> void:
	if player.in_stone:
		_show_stone_dialogue()
		return
	quick_save(current_branch)

func switch_branch() -> void:
	var another_branch :String= "sapphire" if current_branch == "ruby" else "ruby"
	if another_branch not in store.list_branches():
		if player.in_stone:
			# 新しいブランチを作るにはコミットが要るので、石の中ではできない
			_show_stone_dialogue()
			return
		var id:int = quick_save(current_branch)
		store.create_branch(another_branch, id)
		refresh_marker(another_branch)
		refresh_marker("LCA")
		message.appear(player.position, "BRANCHED!", Color(0,0,1))
	else:
		quick_load(another_branch)
		message.appear(player.position, "SWITCHED!", Color(0,1,0))
	current_branch = another_branch

func merge_branch() -> void:
	if player.in_stone:
		_show_stone_dialogue()
		return
	if len(store.list_branches())<2:
		message.appear(player.position, "NO OTHER BRANCH!", Color(1,0,0))
		return
	var another_branch :String= "sapphire" if current_branch == "ruby" else "ruby"
	var current_commit :Variant= store.checkout(current_branch).value
	var another_commit :Variant= store.checkout(another_branch).value
	var res = current_commit.merge(another_commit)
	if res.ok:
		var pm:Variant = res.value
		# 式どおりに移動する（押し出しも拒否もしない）
		player.position.x = pm["player_pos_x"]
		player.position.y = pm["player_pos_y"]
		store.update_branch(current_branch, pm.commit_id)
		refresh_marker(current_branch)
		clear_marker(another_branch)
		clear_marker("LCA")
		store.delete_branch(another_branch)
		update_stone()
		if not player.in_stone:
			message.appear(player.position, "MERGED!", Color(0,1,0))
	else:
		beep_sound.play()
		message.appear(lca.position, "CONFLICT!", Color(1,0,0))
		clock.position = lca.position
		to_ruby.position = lca.position
		to_ruby.look_at($SubViewportContainer/SubViewport/Level/ruby.position)
		to_sapphire.position = lca.position
		to_sapphire.look_at($SubViewportContainer/SubViewport/Level/sapphire.position)

# ---- いしのなかにいる ----

## プレイヤーの現在位置が衝突物と重なっているか（自分自身は除く）
func is_player_in_stone() -> bool:
	var shape_node: CollisionShape2D = player.get_node("CollisionShape2D")
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape_node.shape
	params.transform = shape_node.global_transform
	params.collision_mask = player.collision_mask
	params.exclude = [player.get_rid()]
	var space: PhysicsDirectSpaceState2D = player.get_world_2d().direct_space_state
	return not space.intersect_shape(params, 1).is_empty()

## 石の中かどうかを判定し直し、表示を切り替える
func update_stone() -> void:
	var was_in := bool(player.in_stone)
	player.in_stone = is_player_in_stone()
	if player.in_stone:
		player.velocity = Vector2.ZERO
		_stone_hint.visible = true
		if not was_in:
			_show_stone_dialogue()
	else:
		_stone_hint.visible = false
		_close_stone_dialogue()

func _show_stone_dialogue() -> void:
	if is_instance_valid(_stone_balloon):
		return
	_stone_balloon = DialogueManager.show_dialogue_balloon(IN_STONE_DIALOGUE, "in_stone")

func _close_stone_dialogue() -> void:
	if is_instance_valid(_stone_balloon):
		_stone_balloon.queue_free()
	_stone_balloon = null

func _create_stone_hint() -> void:
	_stone_hint = Label.new()
	_stone_hint.text = "Pキー：ポーズ → グラフで過去のコミットへ"
	_stone_hint.add_theme_font_size_override("font_size", 24)
	_stone_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_stone_hint.add_theme_constant_override("outline_size", 6)
	_stone_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_stone_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stone_hint.position.y = 24
	_stone_hint.visible = false
	$CanvasLayer.add_child(_stone_hint)

## テスト・デバッグ用の状態スナップショット
func _state() -> Dictionary:
	return {
		"in_stone": player.in_stone,
		"branch": current_branch,
		"player_pos": player.position,
		"dialogue_open": is_instance_valid(_stone_balloon),
	}
