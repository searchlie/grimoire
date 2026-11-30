extends Node2D
var store := Store.new()
## ブランチが 1 本のときは amethyst。分岐すると元の側が ruby、新しい側が sapphire になり、
## マージすると残った側が amethyst に戻る
const AMETHYST := "amethyst"
var current_branch := AMETHYST
var _flash_tween: Tween
var _rewind_tween: Tween
var _branch_color_tween: Tween

## プレイヤーの紫を置き換える色相（ゴースト・コミットグラフの赤／青に合わせる）
## ブランチごとの服の色。hue は色相（ruby の 1.0 は 0.0 と同じ赤だが、1.0 にすると切り替え時に紫を経由する）、
## sat / val は元の紫に対する彩度・明度の倍率（暗くくすんだ赤は茶色に見えるので ruby は彩度を上げる）
const BRANCH_COLORS := {
	"amethyst": {"hue": 0.79, "sat": 1.0, "val": 1.0},  # 元のスプライトの紫そのまま
	"ruby": {"hue": 0.98, "sat": 1.5, "val": 0.95},
	"sapphire": {"hue": 0.61, "sat": 1.0, "val": 0.8},
}
const BRANCH_COLOR_SHADER := preload("res://player/branch_color.gdshader")
## 演出（リング・光の筋・残像）に使うブランチの色（Issue #22）
const FX_COLORS := {
	"amethyst": Color(0.75, 0.35, 1.0),
	"ruby": Color(1.0, 0.25, 0.3),
	"sapphire": Color(0.3, 0.5, 1.0),
}
const BRANCH_SOUND := preload("res://assets/sfx/branch.wav")
const SWITCH_SOUND := preload("res://assets/sfx/switch.wav")
const MERGE_SOUND := preload("res://assets/sfx/merge.wav")
## 捻じれた部屋の遷移の音（tools/gen_sfx.py で合成。長さは遷移演出に合わせてある）
const TWIST_SOUND := preload("res://assets/sfx/twist.wav")
const GLASS_SHATTER_SOUND := preload("res://assets/sfx/glass_shatter.wav")
const DELETE_BUZZ_SOUND := preload("res://assets/sfx/delete_buzz.wav")
## 部屋が bgm を指定しないときに流す曲
const DEFAULT_BGM := preload("res://assets/bgm/stage.ogg")
## 切替音の高さ（ruby 行きは低め、sapphire 行きは高め）
## criss-cross（最良の共通祖先が 2 つ以上）でマージできないときのエラー文
const CRISS_CROSS_ERROR_TEXT := "CRISS-CROSS: 2 merge bases"
## criss-cross のエラー文で赤（Spell.FAIL_COLOR）と交互に使う青
const CRISS_CROSS_BLUE := Color(0.35, 0.6, 1.0)
const SWITCH_PITCH := {"ruby": 0.84, "sapphire": 1.12}
var fx: BranchFx
## 時間魔法の詠唱（対応する git コマンドを頭上に出す）
const SpellScript := preload("res://ui/spell/spell.gd")
var spell: SpellScript
var branch_sound: AudioStreamPlayer
var switch_sound: AudioStreamPlayer
var merge_sound: AudioStreamPlayer
var twist_sound: AudioStreamPlayer
var glass_shatter_sound: AudioStreamPlayer
var delete_buzz_sound: AudioStreamPlayer
## BGM。main に置くので部屋を入れ替えても途切れない
var bgm_player: AudioStreamPlayer
## LCA の菱形とエネルギー線をマージ時にフェードさせる Tween
var _lca_fade_tween: Tween
@onready var white_rect := $CanvasLayer/ColorRect
@onready var player := $SubViewportContainer/SubViewport/Stage/Player
@onready var lca := $SubViewportContainer/SubViewport/Stage/LCA
@onready var lca_to_ruby := $SubViewportContainer/SubViewport/Stage/LcaToRuby
@onready var lca_to_sapphire := $SubViewportContainer/SubViewport/Stage/LcaToSapphire
@onready var shutter_sound := $ShutterSound
@onready var rewind_sound := $RewindSound
@onready var beep_sound := $BeepSound
## criss-cross のマージの失敗の「シャラララーン」（tools/gen_sfx.py で合成）。main.tscn を触らずにコードで足す
var criss_cross_sound: AudioStreamPlayer
@onready var animated_sprite := $SubViewportContainer/SubViewport/Stage/Player/AnimatedSprite2D
@onready var container = $SubViewportContainer
@onready var room_container := $SubViewportContainer/SubViewport/RoomContainer

## 最初に入る部屋と入口
@export_file("*.tscn") var start_room := "res://levels/rooms/a/a_01.tscn"
@export var start_entrance: StringName = &"start"
## セーブデータ（コミットグラフ）の保存先。タイトル画面の「Continue」で読む
const SAVE_PATH := "user://save.json"
## コミットグラフを保存するファイル。空なら保存しない（テストや sandbox がプレイヤーのセーブを上書きしないように）。
## オープニングとタイトル画面が、木に入れる前に SAVE_PATH を入れる
var save_path := ""
## true なら start_room ではなく save_path のセーブから再開する（木に入れる前に決める）
var resume := false
## 全部屋の状態の作業ツリー（仕様 項目12・14）。キーは "<部屋名>/<ノード名の snake_case>"（例 "a_02/breakable_floor_2"）。
## 今いる部屋のノードの状態は退室時・コミット時にここへ書き込む。未コミットの変更も残る。
## コミット履歴（store）はワールドで 1 つ。部屋ごとには持たない
var world_state := {}
## 入ったことのある部屋の記録のキーの末尾。"a_10/visited" = true を作業ツリーに置き、コミットに入れる（部屋の状態と同じ "<部屋名>/…" の形）。
## 値は true だけで消さないので、マージで矛盾しない。過去のコミットへ戻ると記録も戻る。台詞の分岐に使う（a_05 で a_10 を通ったか）
const VISITED_SUFFIX := "/visited"
## チェックアウト直後にプレイヤーの物理を止めるフレーム数。戻した床・シャッターの当たり判定は
## 物理が 1〜2 歩進むまで反映されず、その間に古い壁へ押し出されてしまうため（3 面のシャッターで発生）
const CHECKOUT_HOLD_FRAMES := 3
## 今いる部屋
var room: Room
## 出口に触れてから、部屋を入れ替えて物理が落ち着くまでの間 true。
## 入れ替えた直後の物理フレームでは、プレイヤーの当たり判定がまだ前の部屋の位置に残っていて、
## 新しい部屋の同じ座標にある出口に触れたことになり、2 つ先の部屋へ連鎖してしまうため
var _changing_room := false

## 「同じ座標」とみなす許容誤差（px）。LCA との差がこれ以内なら LCA の値として記録する（Issue #20）
const POS_TOLERANCE := 8.0
const Merge = preload("res://addons/pmap/merge.gd")

const IN_WALL_DIALOGUE := preload("res://dialogues/in_wall.dialogue")
## 小さめの balloon（フォント 8px 前後）をベースに、さらにサイズ・位置を調整して使う
const WALL_BALLOON_SCENE := "res://addons/dialogue_manager/example_balloon/small_example_balloon.tscn"
## balloon の本文（in_wall.dialogue と同じ文。幅の計算に使う）
const WALL_TEXT := "かべのなかにいる"
const WALL_BALLOON_FONT_SIZE := 16
## プレイヤーの見た目の高さ（32x32, 原点は足元）
const PLAYER_HEIGHT := 32.0
## 足元から見た目の中心へのずれ
const PLAYER_CENTER := Vector2(0, -PLAYER_HEIGHT / 2.0)
## プレイヤーと balloon の間の余白
const WALL_BALLOON_GAP := 4.0
## 石の中にいる間ずっと出すチュートリアル風のヒント（ウィンドウなし）
var _wall_hint: Label
## ヒントを重ねる最下段の床ブロック 1 列の高さ
const HINT_ROW_HEIGHT := 32.0
## 表示中の「かべのなかにいる」balloon（無ければ null）
var _wall_balloon: Node
## 部屋の番号と名前の表示
const RoomTitleScript := preload("res://ui/room_title.gd")
var _room_title: Control

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# static なのでシーンをまたいで残る。クリア後にタイトルから再開すると、ベッドが空・指輪が効かないままになるので戻す
	GrimoireTrap.deathcartes_gone = false
	criss_cross_sound = AudioStreamPlayer.new()
	criss_cross_sound.stream = preload("res://assets/sfx/criss_cross.wav")
	add_child(criss_cross_sound)
	_room_title = RoomTitleScript.new()
	$CanvasLayer2.add_child(_room_title)
	$CanvasLayer2.move_child(_room_title, 0)  # ポーズメニューより下
	white_rect.modulate.a = 0.0
	var mat = container.material as ShaderMaterial
	mat.set_shader_parameter("intensity", 0)
	_create_wall_hint()
	_create_transition_rect()
	fx =BranchFx.new()
	$SubViewportContainer/SubViewport/Stage.add_child(fx)
	spell = SpellScript.new()
	$SubViewportContainer/SubViewport/Stage.add_child(spell)
	branch_sound = _make_sound(BRANCH_SOUND)
	switch_sound = _make_sound(SWITCH_SOUND)
	merge_sound = _make_sound(MERGE_SOUND)
	twist_sound = _make_sound(TWIST_SOUND)
	glass_shatter_sound = _make_sound(GLASS_SHATTER_SOUND)
	delete_buzz_sound = _make_sound(DELETE_BUZZ_SOUND)
	bgm_player = _make_sound(null)
	# Web の既定（Sample 再生）だと、stream_paused を書くたびに曲が頭から鳴り直すことがある。BGM だけ Stream 再生にする
	bgm_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	var branch_mat := ShaderMaterial.new()
	branch_mat.shader = BRANCH_COLOR_SHADER
	animated_sprite.material = branch_mat
	if not (resume and _resume()):
		enter_room(start_room, start_entrance)

## セーブから再開する。作業ツリーとカレントブランチは保存しないので、
## ruby（無ければ amethyst）の先頭のコミットに reset したのと同じ状態で始める
func _resume() -> bool:
	var res := Store.load(save_path)
	if not res.ok:
		push_warning("セーブを読めないので最初から始める: " + str(res.error))
		return false
	var loaded: Store = res.value
	var branches := loaded.list_branches()
	var branch := "ruby" if branches.has("ruby") else AMETHYST
	if not branches.has(branch):
		push_warning("セーブに ruby も amethyst も無いので最初から始める")
		return false
	store = loaded
	current_branch = branch
	var pm: Variant = store.checkout(current_branch).value
	_load_room(Room.path_for_name(pm.get_value(PLAYER_ROOM)), false)
	_checkout(pm)
	_restore_markers()
	refresh_marker(current_branch)
	_refresh_lca_links()
	_apply_branch_color(false)
	return true

## コミットグラフをセーブに書き出す。store を変えた操作の後に呼ぶ（作業ツリーは保存しない）
func persist_store() -> void:
	if save_path.is_empty():
		return
	var res := store.save(save_path)
	if not res.ok:
		push_warning("セーブに失敗: " + str(res.error))

## 部屋に入る。履歴はワールドで 1 つなので、部屋を入れ替えて入口に立つだけ。入室時にはコミットしない（仕様 項目12）。
## 立ち位置は未コミットの変更になる。ゲーム開始時だけ最初のコミット（git init）を作る
func enter_room(path: String, entrance: StringName) -> void:
	_load_room(path, true)
	# path は uid のこともあるので、読み込んだ部屋のパスから名前を取る
	world_state[Room.name_for_path(room.scene_file_path) + VISITED_SUFFIX] = true
	player.position = room.entrance_position(entrance)
	player.velocity = Vector2.ZERO
	# 持っている鍵は入口に立ったプレイヤーの頭上へすぐ置く（前の部屋の位置から飛んでこないように）
	for k in Key.held_keys(get_tree()):
		k.snap_to_holder()
	var ring: HeldRing = player.get_node_or_null("HeldRing")
	if ring:
		ring.snap_to_holder()
	# 入口は石の中に置かない約束なので、前の部屋の「石の中」は持ち越さない
	player.in_wall = false
	_set_bgm_paused(false)
	_wall_hint.visible = false
	_close_wall_dialogue()
	# 詠唱は前の部屋での立ち位置に出ているので、部屋を移ったら消す
	if spell:
		spell.cancel()
	if store.commits.is_empty():
		first_commit(AMETHYST)
	_restore_markers()
	_refresh_lca_links()
	_apply_branch_color(false)

## 部屋のシーンを入れ替え、作業ツリーにある状態を戻す（プレイヤーは動かさない）。
## keep_current なら今の部屋の状態を作業ツリーに書き込んでから入れ替える
func _load_room(path: String, keep_current: bool) -> void:
	if room:
		if keep_current:
			_save_live_room_state()
		room_container.remove_child(room)
		room.queue_free()
	_changing_room = true
	room = (load(path) as PackedScene).instantiate()
	room_container.add_child(room)
	room.exit_reached.connect(_on_exit_reached)
	_play_bgm(room.bgm if room.bgm else DEFAULT_BGM)
	_apply_live_room_state()
	_room_title.announce(room.display_title())
	_unlock_room_change.call_deferred()

## 部屋を入れ替えてから物理フレームを 2 つ待って、出口を再び受け付ける
func _unlock_room_change() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	_changing_room = false

func _on_exit_reached(target_room: String, target_entrance: StringName, twisted: bool) -> void:
	if _changing_room:
		return
	_changing_room = true
	_room_transition(target_room, target_entrance, twisted)

## 部屋の遷移演出の長さ（秒）。通常は暗転、捻じれた遷移は渦巻き＋裏返し
const FADE_OUT_TIME := 0.15
const FADE_IN_TIME := 0.2
const TWIST_OUT_TIME := 0.45
const TWIST_IN_TIME := 0.45
## 渦巻きの最大のねじれ角（ラジアン、中心で）
const TWIST_MAX := 10.0
const ROOM_TRANSITION_SHADER := preload("res://effects/room_transition.gdshader")
## 遷移演出を描く画面全体の板（演出中だけ表示）
var _transition_rect: ColorRect
## 遷移演出の最中は true。プレイヤーを止め、コミットなどの操作も受けない
var _transitioning := false

func _create_transition_rect() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_transition_rect = ColorRect.new()
	_transition_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = ROOM_TRANSITION_SHADER
	mat.set_shader_parameter("tint", FX_COLORS[AMETHYST])
	_transition_rect.material = mat
	_transition_rect.visible = false
	layer.add_child(_transition_rect)

func _set_transition_param(value: float, param: String) -> void:
	(_transition_rect.material as ShaderMaterial).set_shader_parameter(param, value)

## 隠す → 部屋を入れ替える → 見せる。
## twisted なら、渦を巻きながら画面が縦の線まで潰れ（裏返り）、逆回りにほどけながら開く
func _room_transition(path: String, entrance: StringName, twisted: bool) -> void:
	_transitioning = true
	player.set_physics_process(false)
	_transition_rect.visible = true
	var out := create_tween().set_parallel()
	if twisted:
		twist_sound.play()
		out.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		out.tween_method(_set_transition_param.bind("twist"), 0.0, TWIST_MAX, TWIST_OUT_TIME)
		out.tween_method(_set_transition_param.bind("squash"), 1.0, 0.0, TWIST_OUT_TIME)
		out.tween_method(_set_transition_param.bind("tint_amount"), 0.0, 1.0, TWIST_OUT_TIME)
	else:
		out.tween_method(_set_transition_param.bind("darkness"), 0.0, 1.0, FADE_OUT_TIME)
	await out.finished
	enter_room(path, entrance)
	var back := create_tween().set_parallel()
	if twisted:
		back.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		back.tween_method(_set_transition_param.bind("twist"), -TWIST_MAX, 0.0, TWIST_IN_TIME)
		back.tween_method(_set_transition_param.bind("squash"), 0.0, 1.0, TWIST_IN_TIME)
		back.tween_method(_set_transition_param.bind("tint_amount"), 1.0, 0.0, TWIST_IN_TIME)
	else:
		back.tween_method(_set_transition_param.bind("darkness"), 1.0, 0.0, FADE_IN_TIME)
	await back.finished
	for p in [["twist", 0.0], ["squash", 1.0], ["tint_amount", 0.0], ["darkness", 0.0]]:
		_set_transition_param(p[1], p[0])
	_transition_rect.visible = false
	player.set_physics_process(true)
	_transitioning = false

## 部屋が変わったとき、ゴーストを置き直す。ゴーストはワールドに 1 体ずつなので、
## 先頭のコミットが今の部屋にあるブランチだけ出す（画像は立ちポーズの 1 枚目）
func _restore_markers() -> void:
	var tex: Texture2D = animated_sprite.sprite_frames.get_frame_texture("idle", 0)
	var stage := $SubViewportContainer/SubViewport/Stage
	for m in ["ruby", "sapphire", AMETHYST]:
		clear_marker(m)
	var branches := store.list_branches()
	for b in branches:
		if not _commit_in_room(branches[b]):
			continue
		var node: Sprite2D = stage.get_node(b)
		BranchFx.stop_pop(node)
		node.texture = tex
		node.global_position = _commit_position(branches[b]) + animated_sprite.position
		node.scale = Vector2.ONE
		node.rotation = 0.0
		node.modulate.a = 0.3

## 曲を流す。同じ曲が流れているときは何もしない（部屋を移っても頭から再生し直さない）。
## ループとループ位置は曲の .import で設定する（stage.ogg はイントロのあと loop_offset へ戻る）
func _play_bgm(stream: AudioStream) -> void:
	if bgm_player.stream == stream and bgm_player.playing:
		return
	bgm_player.stream = stream
	bgm_player.play()

## BGM の一時停止を切り替える。値が変わるときだけ書く（Web で同じ値を書くと頭から鳴り直すことがあるため）
func _set_bgm_paused(paused: bool) -> void:
	if bgm_player.stream_paused != paused:
		bgm_player.stream_paused = paused

func _make_sound(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	return p

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	_update_delete_hold(delta)

## Delete 長押しでもう一方のブランチを消す。押している間、消えるゴーストが震える（offset だけ揺らす）
const DELETE_HOLD_TIME := 1.0
var _delete_hold := 0.0
var _delete_shaking: Sprite2D
var _delete_shaking_offset := Vector2.ZERO

func _update_delete_hold(delta: float) -> void:
	if not Input.is_action_pressed("delete_branch"):
		_cancel_delete_hold()
		return
	if _delete_hold < 0.0:
		return  # 消した後、キーを離すまでは再発動しない
	if CrystalBall.talking or _transitioning or store.list_branches().size() < 2:
		_cancel_delete_hold()
		return
	if _delete_hold == 0.0:
		delete_buzz_sound.play()  # 長さは DELETE_HOLD_TIME と揃えてある
	_delete_hold += delta
	var ghost: Sprite2D = $SubViewportContainer/SubViewport/Stage.get_node_or_null(_other_branch(current_branch))
	if ghost != _delete_shaking:
		_stop_delete_shake()
		_delete_shaking = ghost
		if ghost:
			_delete_shaking_offset = ghost.offset
	if ghost:
		var amp := 2.0 * _delete_hold / DELETE_HOLD_TIME
		ghost.offset = _delete_shaking_offset + Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
	if _delete_hold >= DELETE_HOLD_TIME:
		_stop_delete_shake()
		_delete_hold = -1.0
		delete_other_branch()

## 長押しをやめた・中断された：溜めも音も揺れも戻す
func _cancel_delete_hold() -> void:
	_delete_hold = 0.0
	delete_buzz_sound.stop()
	_stop_delete_shake()

func _stop_delete_shake() -> void:
	if is_instance_valid(_delete_shaking):
		_delete_shaking.offset = _delete_shaking_offset
	_delete_shaking = null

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

	var marker_node := $SubViewportContainer/SubViewport/Stage.get_node(marker)
	BranchFx.stop_pop(marker_node)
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
	var marker_node := $SubViewportContainer/SubViewport/Stage.get_node(marker)
	BranchFx.stop_pop(marker_node)
	marker_node.modulate.a = 0
#	marker_node.position.y = -100

## LCA の菱形と、LCA → 各ゴーストのエネルギー線を更新する。
## 線は LCA の座標だけを使い、真横（x だけ変えた）か真縦（y だけ変えた）のときだけ出す。
## 両軸とも変えたブランチ・何も変えていないブランチには線を出さない
func _refresh_lca_links() -> void:
	if _lca_fade_tween:
		_lca_fade_tween.kill()
		_lca_fade_tween = null
	for n in [lca, lca_to_ruby, lca_to_sapphire]:
		n.modulate.a = 1.0
	var branches := store.list_branches()
	if not (branches.has("ruby") and branches.has("sapphire")):
		lca.visible = false
		lca_to_ruby.visible = false
		lca_to_sapphire.visible = false
		return
	var lca_id: int = Merge.find_lca(store, branches["ruby"], branches["sapphire"])
	if lca_id < 0:
		lca.visible = false
		lca_to_ruby.visible = false
		lca_to_sapphire.visible = false
		return
	# 別の部屋にあるものは出さない
	if not _commit_in_room(lca_id):
		lca.visible = false
		lca_to_ruby.visible = false
		lca_to_sapphire.visible = false
		return
	var lca_pos := _commit_position(lca_id) + PLAYER_CENTER
	lca.position = lca_pos
	lca.visible = true
	# マージが失敗する（どれかのキーがコンフリクトする）ときは線を出さない（A06 の学院長の説明どおり）
	var conflict := not merge_is_clean(lca_id, branches["ruby"], branches["sapphire"])
	for pair in [[lca_to_ruby, "ruby"], [lca_to_sapphire, "sapphire"]]:
		var ends: Variant = null if conflict else lca_link_ends(lca_id, branches[pair[1]])
		if ends == null:
			pair[0].visible = false
		else:
			pair[0].set_points(ends[0] + PLAYER_CENTER, ends[1] + PLAYER_CENTER)
			pair[0].visible = true

## LCA の菱形とエネルギー線を 0.2 秒で消す（マージで 1 本に戻ったとき）
func _fade_lca_links() -> void:
	if _lca_fade_tween:
		_lca_fade_tween.kill()
	_lca_fade_tween = create_tween().set_parallel()
	for n in [lca, lca_to_ruby, lca_to_sapphire]:
		if n.visible:
			_lca_fade_tween.tween_property(n, "modulate:a", 0.0, 0.2)
	_lca_fade_tween.chain().tween_callback(func():
		for n in [lca, lca_to_ruby, lca_to_sapphire]:
			n.visible = false
			n.modulate.a = 1.0)

## コミットに記録されたプレイヤー位置を、今の部屋のローカル座標で返す
## （記録はワールド座標 = ローカル座標 + 部屋の world_offset）
func _commit_position(cid: int) -> Vector2:
	return _to_local(store.checkout_commit(cid).value)

## コミットの位置（ワールド座標）を今の部屋のローカル座標へ。
## Vector2 は単精度なので、world_offset が大きいと 1/256px 単位に丸められ、床に接して立った位置が
## 床にめり込んで「かべのなかにいる」になる。x・y を倍精度の float で引いてから Vector2 にする
func _to_local(pm: Variant) -> Vector2:
	return Vector2(float(pm["player/x"]) - room.world_offset.x,
		float(pm["player/y"]) - room.world_offset.y)

## コミットが今の部屋で作られたか
func _commit_in_room(cid: int) -> bool:
	return store.checkout_commit(cid).value.get_value(PLAYER_ROOM, "") == Room.name_for_path(room.scene_file_path)

## 現在のブランチの先頭（HEAD）のコミット ID。ブランチがまだ無ければ -1（水晶玉が参照する）
func head_commit() -> int:
	return store.list_branches().get(current_branch, -1)

## HEAD のコミットに記録された、今の部屋のノードの状態。記録が無ければ null（水晶玉が参照する）
func head_node_state(node: Node) -> Variant:
	var cid := head_commit()
	if cid < 0:
		return null
	return store.checkout_commit(cid).value.get_value(_state_key(node), null)

## コミットのプレイヤー位置（今の部屋のローカル座標）。別の部屋のコミットなら null（ポーズメニューが使う）
func commit_local_position(cid: int) -> Variant:
	if not _commit_in_room(cid):
		return null
	return _commit_position(cid)

## コミットに記録するプレイヤー位置（ワールド座標）と部屋
func _player_record() -> Dictionary:
	# 倍精度の float で足す（_to_local と同じ理由で Vector2 のまま足さない）
	return {PLAYER_X: float(player.position.x) + room.world_offset.x,
		PLAYER_Y: float(player.position.y) + room.world_offset.y,
		PLAYER_ROOM: Room.name_for_path(room.scene_file_path)}

## LCA → 先頭のエネルギー線の両端（コミットのプレイヤー位置、今の部屋のローカル座標）。線を出さないなら null。
## x だけ変えたなら真横、y だけなら真縦（LCA の座標だけを使う）、両軸とも変えたなら先頭へ斜めに結ぶ（ポーズメニューも使う）。
## LCA との差が POS_TOLERANCE 以内の軸は「動いていない」とみなす。保存時の吸着（_commit_pos）は
## その時点の LCA 基準なので、後からポーズメニューの reset で LCA が変わっても、ここで今の LCA 基準に揃える
func lca_link_ends(lca_id: int, head_id: int) -> Variant:
	if lca_id < 0 or head_id < 0 or not (_commit_in_room(lca_id) and _commit_in_room(head_id)):
		return null
	var lca_pos := _commit_position(lca_id)
	var head_pos := _commit_position(head_id)
	var dx := absf(head_pos.x - lca_pos.x) > POS_TOLERANCE
	var dy := absf(head_pos.y - lca_pos.y) > POS_TOLERANCE
	if not dx and not dy:  # 何も変えていない
		return null
	if dx and dy:  # 両軸とも変えた：先頭へ斜めに結ぶ
		return [lca_pos, head_pos]
	return [lca_pos, Vector2(head_pos.x, lca_pos.y) if dx else Vector2(lca_pos.x, head_pos.y)]

## コミット a と b のマージがコンフリクトしないか（LCA は lca_id）。コミットは作らない（ポーズメニューも使う）
func merge_is_clean(lca_id: int, a_id: int, b_id: int) -> bool:
	return _merge_conflicts(store.checkout_commit(lca_id).value if lca_id >= 0 else null,
		store.checkout_commit(a_id).value, store.checkout_commit(b_id).value).is_empty()

func first_commit(branch:String) -> int:
	refresh_marker(branch)
	var data := _player_record()
	data.merge(_room_state())
	var id :int = store.add_commit(data, [], "First commit")
	store.create_branch(branch, id)
	persist_store()
	return id

## kind はコミットメッセージの種類（"save" = C、"split" = Shift での分岐）
## flash: シャッター音とフラッシュを出すか（分岐では分岐の演出と重なるので出さない）
func quick_save(branch:String, kind := "save", flash := true)->int:
	if flash:
		flash_effect()
	refresh_marker(branch)
	var head: int = store.list_branches()[branch]
	var data := _commit_pos(branch, head)
	var id :int = store.add_commit(data, [head], CommitMessage.encode(kind, _describe_changes(head, data)))
	store.update_branch(branch, id)
	_refresh_lca_links()
	persist_store()
	return id

## 親コミットからの変化を、コミットメッセージに書く原文の列に（物の変化が先、移動が後）
func _describe_changes(parent_id: int, data: Dictionary) -> Array:
	var parent: Variant = store.checkout_commit(parent_id).value
	var nodes := {}
	for node in _versioned_nodes():
		if node is Key and node.carried_from != "":
			continue  # 持ち越した鍵の写しは、拾った部屋の記録（下）で見る
		nodes[_state_key(node)] = node
	for k in _carried_keys():
		nodes[k.carried_from] = k
	var out: Array = []
	for key in nodes:
		var node: Node = nodes[key]
		if node.has_method("describe_change"):
			var d: String = node.describe_change(parent.get_value(key, null), data.get(key))
			if d != "" and not d in out:
				out.append(d)
	if parent.get_value(PLAYER_ROOM, "") != data[PLAYER_ROOM]:
		out.append(CommitMessage.room_change(Room.id_for_path(data[PLAYER_ROOM])))
	else:
		out.append(CommitMessage.direction(Vector2(
			float(data[PLAYER_X]) - float(parent.get_value(PLAYER_X, 0.0)),
			float(data[PLAYER_Y]) - float(parent.get_value(PLAYER_Y, 0.0)))))
	return out

## コミットに記録する座標。もう一方のブランチとの LCA との差が POS_TOLERANCE 以内の軸は
## LCA の値に揃える（キャラ自体は動かさない）
func _commit_pos(branch: String, head: int) -> Dictionary:
	var pos := _player_record()
	var other := _other_branch(branch)
	var branches := store.list_branches()
	if other in branches:
		var lca_id: int = Merge.find_lca(store, head, branches[other])
		if lca_id >= 0:
			var lca_pm: Variant = store.checkout_commit(lca_id).value
			for key in POS_KEYS:
				if absf(pos[key] - lca_pm[key]) <= POS_TOLERANCE:
					pos[key] = lca_pm[key]
	pos.merge(_room_state())
	return pos

## コミットのキー（小文字の snake_case、階層は "/"）。プレイヤーは "player/…"、
## 部屋の中で git に記録するもの（グループ "versioned" のノード、仕様 項目14）は "<部屋名>/<ノード名>"
const PLAYER_X := "player/x"
const PLAYER_Y := "player/y"
const PLAYER_ROOM := "player/room"
const POS_KEYS := [PLAYER_X, PLAYER_Y]
const PLAYER_PREFIX := "player/"

func _versioned_nodes() -> Array[Node]:
	var out: Array[Node] = []
	for node in get_tree().get_nodes_in_group("versioned"):
		if room and room.is_ancestor_of(node):
			out.append(node)
	return out

## 部屋 room_name_（例 "a_10"）に入ったことがあるか（作業ツリーの記録）
func has_visited(room_name_: String) -> bool:
	return world_state.has(room_name_ + VISITED_SUFFIX)

func _state_key(node: Node) -> String:
	return _room_prefix() + String(node.name).to_snake_case()

## 今の部屋のノードのキーの頭（"a_02/"）
func _room_prefix() -> String:
	return Room.name_for_path(room.scene_file_path) + "/"

## コミットに記録する部屋の状態。全部屋ぶん（まだ訪れていない部屋は含まない）
func _room_state() -> Dictionary:
	_save_live_room_state()
	return world_state.duplicate()

## 今の部屋のノードの状態を作業ツリーへ書き込む
func _save_live_room_state() -> void:
	for node in _versioned_nodes():
		var key := _state_key(node)
		world_state[key] = node.save_state()
		_save_item(node, key)
	# 持ち越した鍵は、拾った部屋の記録へ書き戻す（使えば USED になる）
	for k in _carried_keys():
		world_state[k.carried_from] = k.save_state()
		_save_item(k, k.carried_from)

## 所持品の記録（"item/…"）。部屋の物の記録（正本）の写しで、持っている間だけキーを置く。
## 変数表で「何を持っているか」を読めるようにするためのもの（item_key / holds_item を持つノードだけ）

func _save_item(node: Node, state_key: String) -> void:
	if not node.has_method("item_key"):
		return
	var ik: String = node.item_key(state_key)
	if node.holds_item():
		world_state[ik] = true
	else:
		world_state.erase(ik)

## 作業ツリーにある状態を今の部屋のノードへ戻す。記録の無いノード（初めての部屋）は初期状態のまま
func _apply_live_room_state() -> void:
	for node in _versioned_nodes():
		var key := _state_key(node)
		if world_state.has(key):
			node.load_state(world_state[key])
	_sync_carried_keys()

const KEY_SCENE := preload("res://levels/objects/key.tscn")

## 今の部屋にいる、持ち越した鍵（別の部屋で拾った鍵の写し）
func _carried_keys() -> Array[Key]:
	var out: Array[Key] = []
	for n in get_tree().get_nodes_in_group("keys"):
		if n is Key and n.carried_from != "" and room and room.is_ancestor_of(n):
			out.append(n)
	return out

## 別の部屋で所持中（TAKEN）の鍵を、今の部屋に写しとして出してプレイヤーの頭上に置く（仕様 項目12・16）。
## 状態を "TAKEN" で記録するのは鍵だけ。記録は拾った部屋のキーのまま。作業ツリーが変わるたびに作り直す
func _sync_carried_keys() -> void:
	for k in _carried_keys():
		k.get_parent().remove_child(k)
		k.queue_free()
	if room == null:
		return
	var here := _room_prefix()
	var ids := world_state.keys()
	ids.sort()
	for id in ids:
		var sid := String(id)
		if sid.begins_with(here) or not Key.is_taken(world_state[id]):
			continue
		var k: Key = KEY_SCENE.instantiate()
		k.carried_from = sid
		room.add_child(k)
		k.load_state(Key.STATE_TAKEN)


## コミットの状態に戻す：全部屋の状態とプレイヤーの位置。別の部屋のコミットならその部屋へ移る
func _checkout(pm: Variant) -> void:
	world_state = {}
	for key in pm.keys():
		if not String(key).begins_with(PLAYER_PREFIX):
			world_state[key] = pm.get_value(key)
	var path: String = Room.path_for_name(pm.get_value(PLAYER_ROOM, Room.name_for_path(room.scene_file_path)))
	var moved := path != room.scene_file_path
	if moved:
		_load_room(path, false)
	else:
		_apply_live_room_state()
	player.position = _to_local(pm)
	player.velocity = Vector2.ZERO
	player.hold_physics_frames = CHECKOUT_HOLD_FRAMES
	if moved:
		_restore_markers()
		_refresh_lca_links()
	_update_wall_after_checkout()

func quick_load(branch:String) -> void:
	rewind_effect()
	_load_position(branch)

## branch の先頭の位置へプレイヤーを移す（演出なし）
func _load_position(branch: String) -> void:
	_checkout(store.checkout(branch).value)

## 現在のブランチの先頭を cid へ移し、その状態に戻る（コミットグラフから呼ばれる）
func reset_to(cid: int) -> void:
	var res := store.checkout_commit(cid)
	if not res.ok:
		push_error(res.error)
		return
	store.update_branch(current_branch, cid)
	persist_store()
	rewind_effect()
	_checkout(res.value)
	refresh_marker(current_branch)
	_refresh_lca_links()
	_cast("git reset --hard #%d" % cid)

func _input(event: InputEvent)->void:
	# 水晶玉で会話中は、会話送り以外の操作を受けない
	if CrystalBall.talking or _transitioning:
		return
	# リセット・切替は石の中でも効く（詰み回避の要）。プレイヤーの物理処理の外で受ける
	if event.is_action_pressed("quick_save"):
		try_commit()
	elif event.is_action_pressed("quick_load"):
		quick_load(current_branch)
		_cast("git reset --hard")
	elif event.is_action_pressed("switch_branch"):
		switch_branch()
	elif event.is_action_pressed("merge_branch"):
		merge_branch()

## コミット。石の中では reset 先が石の中になって詰むので行わない
func try_commit() -> void:
	if player.in_wall:
		_show_wall_dialogue()
		return
	quick_save(current_branch)
	_cast("git commit -am \"save\"")

## 時間魔法の詠唱。color を省くと今のブランチの色
func _cast(command: String, branch := "") -> void:
	spell.cast(command, player.position, FX_COLORS[branch if branch else current_branch])

## ruby ⇔ sapphire。amethyst（1 本だけ）には相手がいないので ""
func _other_branch(branch: String) -> String:
	match branch:
		"ruby": return "sapphire"
		"sapphire": return "ruby"
	return ""

## マーカー（ゴースト）の名前を変える：old のゴーストを消し、new のゴーストを同じ場所に出す
func _rename_marker(old_name: String, new_name: String) -> void:
	var level := $SubViewportContainer/SubViewport/Stage
	var old_node: Sprite2D = level.get_node(old_name)
	var new_node: Sprite2D = level.get_node(new_name)
	BranchFx.stop_pop(new_node)
	new_node.texture = old_node.texture
	new_node.global_position = old_node.global_position
	new_node.scale = old_node.scale
	new_node.rotation = old_node.rotation
	new_node.modulate.a = old_node.modulate.a
	clear_marker(old_name)

func switch_branch() -> void:
	if current_branch == AMETHYST:
		if player.in_wall:
			# 新しいブランチを作るにはコミットが要るので、石の中ではできない
			_show_wall_dialogue()
			return
		# 分岐：元の側（amethyst）が ruby になり、新しい sapphire へ移る
		var id:int = quick_save(AMETHYST, "split", false)
		store.rename_branch(AMETHYST, "ruby")
		_rename_marker(AMETHYST, "ruby")
		store.create_branch("sapphire", id)
		persist_store()
		refresh_marker("sapphire")
		_refresh_lca_links()
		# 紫が赤と青に割れ、赤はゴーストとして残る
		var ruby_ghost: Sprite2D = $SubViewportContainer/SubViewport/Stage.get_node("ruby")
		fx.split(ruby_ghost.texture, animated_sprite.global_position, ruby_ghost.scale, ruby_ghost.rotation,
			FX_COLORS["ruby"], FX_COLORS["sapphire"])
		fx.pop_in(ruby_ghost)
		branch_sound.play()
		current_branch = "sapphire"
		_cast("git commit -am \"split\"\ngit switch -c sapphire")
	else:
		var another_branch := _other_branch(current_branch)
		# 未コミットの移動は消える：今の位置の残像を自分のゴースト（＝先頭のコミット）へ引き戻す
		var level := $SubViewportContainer/SubViewport/Stage
		var own_ghost: Sprite2D = level.get_node(current_branch)
		var target_ghost: Sprite2D = level.get_node(another_branch)
		var from: Vector2 = animated_sprite.global_position
		# ゴーストは先頭のコミットがある部屋にしかいない。別の部屋なら引き戻し・光の筋は出さない
		var branches := store.list_branches()
		var own_here := _commit_in_room(branches[current_branch])
		var target_here := _commit_in_room(branches[another_branch])
		if own_here and from.distance_to(own_ghost.global_position) > POS_TOLERANCE:
			var tex: Texture2D = animated_sprite.sprite_frames.get_frame_texture(animated_sprite.animation, animated_sprite.frame)
			fx.snap_back(tex, from, own_ghost.global_position, own_ghost.scale, own_ghost.rotation, FX_COLORS[current_branch])
		# 意識が移る：今の自分の位置 → 移動先のゴーストへ光が走る（巻き戻しの演出は R 専用）
		var to: Vector2 = target_ghost.global_position
		var trail_from: Vector2 = own_ghost.global_position if own_here else from
		_load_position(another_branch)
		if target_here:
			fx.trail(trail_from, to, FX_COLORS[another_branch])
		switch_sound.pitch_scale = SWITCH_PITCH[another_branch]
		switch_sound.play()
		current_branch = another_branch
		_cast("git switch " + another_branch)
	_apply_branch_color(true)

## プレイヤーの服の色を現在のブランチの色にする。animate なら色相をなめらかに回す
## delay 秒待ってから色を変え始める（それまでは今の色のまま）
func _apply_branch_color(animate: bool, delay := 0.0) -> void:
	var mat := animated_sprite.material as ShaderMaterial
	var c: Dictionary = BRANCH_COLORS[current_branch]
	if _branch_color_tween:
		_branch_color_tween.kill()
	if not animate:
		mat.set_shader_parameter("target_hue", c.hue)
		mat.set_shader_parameter("sat_scale", c.sat)
		mat.set_shader_parameter("value_boost", c.val)
		return
	_branch_color_tween = create_tween().set_parallel()
	for key in [["target_hue", c.hue], ["sat_scale", c.sat], ["value_boost", c.val]]:
		var param: String = key[0]
		var from: float = mat.get_shader_parameter(param)
		_branch_color_tween.tween_method(func(v): mat.set_shader_parameter(param, v), from, key[1], 0.25).set_delay(delay)

## もう一方のブランチを消す（ポーズメニューから）。位置もコミットも変えず、残った側が amethyst に戻る。
## 消えたブランチのコミットはどこからも辿れなくなり、GC まではグラフに残る。
## 演出：消えるゴーストが砕け、その色の粒子がプレイヤーと残るゴーストへ飛び、届いたものから紫になる
## （消えるゴーストが別の部屋なら、その色の粒子がプレイヤーと残るゴーストの周りに湧いて吸い込まれる）
func delete_other_branch() -> void:
	var branches := store.list_branches()
	if branches.size() < 2:
		return
	var another_branch := _other_branch(current_branch)
	var level := $SubViewportContainer/SubViewport/Stage
	var doomed: Sprite2D = level.get_node(another_branch)
	var own_ghost: Sprite2D = level.get_node(current_branch)
	var doomed_here := _commit_in_room(branches[another_branch])
	var own_here := _commit_in_room(branches[current_branch])
	var doomed_texture := doomed.texture
	var doomed_from := doomed.global_position
	var doomed_scale := doomed.scale
	var doomed_rotation := doomed.rotation
	var old_ghost_color: Color = own_ghost.modulate

	clear_marker(another_branch)
	store.delete_branch(another_branch)
	store.rename_branch(current_branch, AMETHYST)
	persist_store()
	_rename_marker(current_branch, AMETHYST)
	current_branch = AMETHYST
	_fade_lca_links()
	_cast("git branch -D " + another_branch)

	var targets: Array[Node2D] = [animated_sprite]
	if own_here:
		targets.append(level.get_node(AMETHYST))
	var arrive: float
	if doomed_here:
		arrive = fx.shatter(doomed_texture, doomed_from, doomed_scale, doomed_rotation,
			FX_COLORS[another_branch], targets, FX_COLORS[AMETHYST])
	else:
		# 消えるゴーストが別の部屋にいる：砕ける姿は見えないので、
		# その色の粒子がプレイヤー（と残るゴースト）の周りに湧いて吸い込まれる
		arrive = fx.gather(targets, FX_COLORS[another_branch], FX_COLORS[AMETHYST])
	_apply_branch_color(true, arrive)
	if own_here:
		# 残るゴーストも、粒子が届くまでは元の色のまま
		var amethyst_ghost: Sprite2D = level.get_node(AMETHYST)
		# 透明度は他の処理（部屋の移動でゴーストを消すなど）が触るので、色だけを動かす
		var purple: Color = amethyst_ghost.modulate
		var set_rgb := func(c: Color) -> void:
			amethyst_ghost.modulate = Color(c, amethyst_ghost.modulate.a)
		set_rgb.call(old_ghost_color)
		amethyst_ghost.create_tween().tween_method(set_rgb, old_ghost_color, purple, 0.25).set_delay(arrive)
	# 音は震え（溜め）が終わって砕ける瞬間に鳴らす。
	# 消えるゴーストが別の部屋にいて砕ける姿が見えなくても、同じ時に鳴らす（消えたことを音で伝える）
	get_tree().create_timer(BranchFx.SHATTER_SHAKE).timeout.connect(glass_shatter_sound.play)

## 座標キーの衝突を許容内で解決してマージする：
## - 両側が互いに POS_TOLERANCE 以内なら同じ移動とみなし、現在のブランチの値を採る
## - 片側が今の LCA から POS_TOLERANCE 以内なら、その側は動いていないとみなし、もう一方の値を採る
##   （保存時の吸着は保存時点の LCA 基準なので、後から LCA が変わったときのため）
## まず resolver なしで試し、残った衝突がすべて解決できる座標のときだけ resolver 付きでやり直す
## （resolver の中では「解決できない」を返せず、失敗時に孤立コミットも作りたくないため）
func _merge_with_pos_tolerance(ours: Variant, theirs: Variant, message := "") -> Variant:
	var res = ours.merge(theirs, Callable(), message)
	if res.ok or not (res.details is Dictionary):
		return res
	for key in res.details:
		var info: Array = res.details[key]  # [ancestor, ours, theirs]
		if not key in POS_KEYS or _resolve_pos(info[0], info[1], info[2]) == null:
			return res
	return ours.merge(theirs, func(_k, anc, our, their): return _resolve_pos(anc, our, their), message)

## マージでコンフリクトになるキー（名前順）。空ならマージは成功する。
## three_way_merge の判定（両方が LCA から変わり、値が違う）と、_merge_with_pos_tolerance の
## 座標の解決（_resolve_pos）を同じ順でなぞる。コミットは作らない
func _merge_conflicts(anc: Variant, ours: Variant, theirs: Variant) -> Array[String]:
	var ad: Dictionary = anc.to_dict() if anc != null else {}
	var od: Dictionary = ours.to_dict()
	var td: Dictionary = theirs.to_dict()
	var keys := {}
	for d in [ad, od, td]:
		keys.merge(d)
	var out: Array[String] = []
	for key in keys:
		var a: Array = [ad[key]] if ad.has(key) else []
		var o: Array = [od[key]] if od.has(key) else []
		var t: Array = [td[key]] if td.has(key) else []
		if _same(o, a) or _same(t, a) or _same(o, t):
			continue
		if key in POS_KEYS and not (o.is_empty() or t.is_empty()) 				and _resolve_pos(null if a.is_empty() else a[0], o[0], t[0]) != null:
			continue
		out.append(String(key))
	out.sort()
	return out

## 値の比較（[] = キーが無い、[値] = ある）。型の違う値を == で比べるとエラーになるので Merge の比較を使う
static func _same(x: Array, y: Array) -> bool:
	if x.is_empty() or y.is_empty():
		return x.is_empty() and y.is_empty()
	return Merge._value_equals(x[0], y[0])

## 座標の衝突の解決値。解決できなければ null
func _resolve_pos(anc: Variant, our: Variant, their: Variant) -> Variant:
	if our == null or their == null:
		return null
	if absf(our - their) <= POS_TOLERANCE:
		return our
	if anc != null and absf(our - anc) <= POS_TOLERANCE:
		return their
	if anc != null and absf(their - anc) <= POS_TOLERANCE:
		return our
	return null

func merge_branch() -> void:
	if player.in_wall:
		_show_wall_dialogue()
		return
	if len(store.list_branches())<2:
		# 相手がいないので詠唱が崩れる。エラー文は本物（引数なしの git merge は
		# "fatal: No remote for the current branch." と出る）より、何が足りないかが伝わる形に簡略化した
		var t := spell.fizzle("git merge", "fatal: no branch to merge", player.position, FX_COLORS[current_branch])
		get_tree().create_timer(t).timeout.connect(beep_sound.play)
		return
	var another_branch := _other_branch(current_branch)
	var current_commit :Variant= store.checkout(current_branch).value
	var another_commit :Variant= store.checkout(another_branch).value
	var res = _merge_with_pos_tolerance(current_commit, another_commit,
		"Merge branch '%s' into %s" % [another_branch, current_branch])
	if res.ok:
		merge_sound.pitch_scale = 1.0
		var pm:Variant = res.value
		# 式どおりに移動する（押し出しも拒否もしない）
		_checkout(pm)
		store.update_branch(current_branch, pm.commit_id)
		refresh_marker(current_branch)
		var absorbed: Sprite2D = $SubViewportContainer/SubViewport/Stage.get_node(another_branch)
		var absorbed_texture := absorbed.texture
		var absorbed_from := absorbed.global_position
		var absorbed_scale := absorbed.scale
		var absorbed_rotation := absorbed.rotation
		clear_marker(another_branch)
		store.delete_branch(another_branch)
		# 1 本に戻ったので amethyst に改名する
		store.rename_branch(current_branch, AMETHYST)
		persist_store()
		_rename_marker(current_branch, AMETHYST)
		current_branch = AMETHYST
		_apply_branch_color(true)
		_fade_lca_links()
		_push_out_of_shallow_wall()
		update_wall()
		if not player.in_wall:
			_cast("git merge " + another_branch)
		# 取り込んだブランチのゴーストが吸い込まれて消え、紫に戻る（石の中ならリング・音・文字は出さない）
		var ring := Color(FX_COLORS[AMETHYST], 0.0 if player.in_wall else 1.0)
		fx.absorb(absorbed_texture, absorbed_from, animated_sprite.global_position, absorbed_scale, absorbed_rotation,
			FX_COLORS[another_branch], ring)
		if not player.in_wall:
			merge_sound.play()
	elif res.error == Merge.CRISS_CROSS_ERROR:
		_fail_criss_cross(another_branch)
	else:
		# 詠唱が崩れる瞬間にブザー。本物の git と同じく、食い違ったキーを 1 行ずつ並べる
		var lca_id: int = Merge.find_lca(store, store.list_branches()[current_branch], store.list_branches()[another_branch])
		var lines: Array[String] = []
		for key in _merge_conflicts(store.checkout_commit(lca_id).value if lca_id >= 0 else null,
				current_commit, another_commit):
			lines.append("CONFLICT (content): Merge conflict in " + key)
		if lines.is_empty():
			lines.append("CONFLICT (content): Merge conflict")
		var t := spell.fizzle("git merge " + another_branch, "
".join(lines),
			player.position, FX_COLORS[current_branch])
		get_tree().create_timer(t).timeout.connect(beep_sound.play)

## criss-cross のマージの失敗：詠唱が崩れる瞬間に「シャラララーン」と、画面全体のチェック柄・共通祖先の光の輪
func _fail_criss_cross(another_branch: String) -> void:
	# エラー文は赤と青を 1 文字ずつ交互に（2 本のブランチが交差する）
	var t := spell.fizzle("git merge " + another_branch, CRISS_CROSS_ERROR_TEXT,
		player.position, FX_COLORS[current_branch], [Spell.FAIL_COLOR, CRISS_CROSS_BLUE])
	get_tree().create_timer(t).timeout.connect(criss_cross_sound.play)
	get_tree().create_timer(t).timeout.connect(_show_criss_cross)

func _show_criss_cross() -> void:
	var branches := store.list_branches()
	if not (branches.has("ruby") and branches.has("sapphire")):
		return
	var bases: Array = []
	for cid in Merge.find_merge_bases(store, branches["ruby"], branches["sapphire"]):
		if _commit_in_room(cid):
			bases.append(_commit_position(cid) + PLAYER_CENTER)
	fx.criss_cross(bases, FX_COLORS["ruby"], FX_COLORS["sapphire"])

# ---- かべのなかにいる ----

## プレイヤーの現在位置が衝突物と重なっているか（自分自身は除く）
func is_player_in_wall() -> bool:
	return _in_wall_at(Vector2.ZERO)

## プレイヤーを offset だけずらした位置が衝突物と重なっているか（自分自身は除く）
func _in_wall_at(offset: Vector2) -> bool:
	var shape_node: CollisionShape2D = player.get_node("CollisionShape2D")
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape_node.shape
	params.transform = shape_node.global_transform.translated(offset)
	params.collision_mask = player.collision_mask
	params.exclude = [player.get_rid()]
	var space: PhysicsDirectSpaceState2D = player.get_world_2d().direct_space_state
	for hit in space.intersect_shape(params, 32):
		if _is_solid_hit(hit, shape_node):
			return true
	return false

## 重なった相手が「石」か。一方通行床（タイルの one_way・one_way_collision の図形）は
## move_and_slide で下から抜けられるので石とみなさない
func _is_solid_hit(hit: Dictionary, shape_node: CollisionShape2D) -> bool:
	var collider: Object = hit["collider"]
	if collider is TileMapLayer:
		return _overlaps_solid_tile(collider, shape_node)
	if collider is CollisionObject2D:
		var owner_id: int = collider.shape_find_owner(hit["shape"])
		return not collider.is_shape_owner_one_way_collision_enabled(owner_id)
	return true

## プレイヤーの図形が、タイルレイヤーの一方通行でない当たり判定と重なっているか。
## タイルは物理クアドラント単位でまとめられ、ヒットの shape 番号からセルを引けないので、
## プレイヤーの周りのセルを 1 つずつ図形で確かめる
func _overlaps_solid_tile(layer: TileMapLayer, shape_node: CollisionShape2D) -> bool:
	var xf := shape_node.global_transform
	var rect := xf * shape_node.shape.get_rect()
	var a := layer.local_to_map(layer.to_local(rect.position))
	var b := layer.local_to_map(layer.to_local(rect.end))
	for x in range(mini(a.x, b.x) - 1, maxi(a.x, b.x) + 2):
		for y in range(mini(a.y, b.y) - 1, maxi(a.y, b.y) + 2):
			var cell := Vector2i(x, y)
			var data := layer.get_cell_tile_data(cell)
			if data == null:
				continue
			var cell_xf := layer.global_transform * Transform2D(0.0, layer.map_to_local(cell))
			for pl in layer.tile_set.get_physics_layers_count():
				if (layer.tile_set.get_physics_layer_collision_layer(pl) & player.collision_mask) == 0:
					continue
				for i in data.get_collision_polygons_count(pl):
					if data.is_collision_polygon_one_way(pl, i):
						continue
					var poly := ConvexPolygonShape2D.new()
					poly.points = data.get_collision_polygon_points(pl, i)
					if shape_node.shape.collide(xf, poly, cell_xf):
						return true
	return false

## チェックアウト直後の「石の中」判定。戻した床・シャッターなどの当たり判定は、
## 物理が 1 フレーム進むまで問い合わせに反映されない（古い世界のまま見える）。
## 石の外と出たときだけすぐ反映し（R で石から出る操作の手応えを保つ）、
## 石の中と出たときは物理が 1 歩進んでから確かめ直す。
## physics_frame は物理が進む「前」に来るので、2 回待ってはじめて 1 歩進んだあとになる
func _update_wall_after_checkout() -> void:
	_push_out_of_shallow_wall()
	if not is_player_in_wall():
		update_wall()
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_instance_valid(player):
		_push_out_of_shallow_wall()
		update_wall()

## 押し出しで試すずらし方（整数 px、近い順）。壁にぴったり接した位置も重なりと判定されるので、
## POS_TOLERANCE に接触の余白 1px を足した範囲まで探す
var _push_offsets: Array[Vector2] = []

## 戻した位置（reset・R・切替・マージ）が壁に浅く埋まっていたら、いちばん近い空いた位置へずらす。
## コミットの吸着やマージの許容で、軸が POS_TOLERANCE だけずれて壁に入ることがあるため。
## 空いた位置がなければ動かさない（深く埋まっていれば「かべのなかにいる」）。
func _push_out_of_shallow_wall() -> void:
	if not is_player_in_wall():
		return
	if _push_offsets.is_empty():
		var reach := POS_TOLERANCE + 1.0
		var r := int(ceil(reach))
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var o := Vector2(dx, dy)
				if o != Vector2.ZERO and o.length() <= reach:
					_push_offsets.append(o)
		_push_offsets.sort_custom(func(a: Vector2, b: Vector2): return a.length() < b.length())
	for o in _push_offsets:
		if _in_wall_at(o):
			continue
		# 同じ向きで、空いている最小のずらし方まで詰める（壁ぎりぎりに置く）
		var lo := maxf(o.length() - 1.0, 0.0) / o.length()
		var hi := 1.0
		for i in 12:
			var mid := (lo + hi) / 2.0
			if _in_wall_at(o * mid):
				lo = mid
			else:
				hi = mid
		player.position += o * hi
		return

## 石の中にいる間は毎フレーム確かめ直す。重なっていた床・シャッターなどが消えたら、
## その場で石の外に戻す（判定が古い世界を見ていた場合の保険も兼ねる）
func _physics_process(_delta: float) -> void:
	if player.in_wall and not is_player_in_wall():
		update_wall()

## 石の中かどうかを判定し直し、表示を切り替える
func update_wall() -> void:
	var was_in := bool(player.in_wall)
	player.in_wall = is_player_in_wall()
	# 石の中では BGM を止めて悲壮感を出す。出たら止めた位置から再開する
	_set_bgm_paused(player.in_wall)
	if player.in_wall:
		player.velocity = Vector2.ZERO
		_wall_hint.visible = true
		if not was_in:
			_show_wall_dialogue()
	else:
		_wall_hint.visible = false
		_close_wall_dialogue()

func _show_wall_dialogue() -> void:
	if is_instance_valid(_wall_balloon):
		return
	_wall_balloon = DialogueManager.show_dialogue_balloon_scene(WALL_BALLOON_SCENE, IN_WALL_DIALOGUE, "in_wall")
	# 配置が決まるまでは隠しておく（既定位置＝画面下に空の balloon が一瞬出るのを防ぐ）
	# （visible は Dialogue Manager 側が開始時に戻すので、透明度で隠す）
	_wall_balloon.get_node("Balloon").modulate.a = 0.0
	_layout_wall_balloon.call_deferred(_wall_balloon)

## balloon を小さくし、プレイヤーと重ならない位置（プレイヤーの上、入らなければ下）に置く
func _layout_wall_balloon(balloon_root: Node) -> void:
	# balloon は DialogueManager 側で遅延開始されるので、本文が入るまで待つ
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(balloon_root):
		return
	var balloon: Control = balloon_root.get_node("Balloon")
	balloon.theme = balloon.theme.duplicate()
	balloon.theme.default_font_size = WALL_BALLOON_FONT_SIZE
	# 一行に収める：折り返しを止め、全文の幅を最初から確保する（タイプ中に箱が伸び縮みしないように）
	var label: RichTextLabel = balloon_root.get_node("%DialogueLabel")
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var font := balloon.get_theme_default_font()
	var text_w := font.get_string_size(tr(WALL_TEXT, "dialogue"), HORIZONTAL_ALIGNMENT_LEFT, -1, WALL_BALLOON_FONT_SIZE).x
	label.custom_minimum_size = Vector2(ceil(text_w) + 2, 0)
	var box: Control = balloon.get_node("MarginContainer")
	box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	box.size = Vector2.ZERO
	var box_size := box.get_combined_minimum_size()
	box.size = box_size
	var screen := get_viewport().get_visible_rect().size
	var p := _player_screen_position()
	var x := clampf(p.x - box_size.x / 2.0, 0.0, screen.x - box_size.x)
	var y := p.y - PLAYER_HEIGHT - WALL_BALLOON_GAP - box_size.y
	if y < 0.0:
		y = p.y + WALL_BALLOON_GAP
	box.position = Vector2(x, y)
	balloon.modulate.a = 1.0

## SubViewport 内のプレイヤー位置を画面座標に変換する
func _player_screen_position() -> Vector2:
	var in_viewport: Vector2 = player.get_global_transform_with_canvas().origin
	return container.get_global_transform_with_canvas() * (in_viewport * container.stretch_shrink)

func _close_wall_dialogue() -> void:
	if is_instance_valid(_wall_balloon):
		_wall_balloon.queue_free()
	_wall_balloon = null

func _create_wall_hint() -> void:
	_wall_hint = Label.new()
	# Label は text を翻訳キーとして自動で訳す（言語を切り替えると表示も変わる）。英語は i18n/en.po
	_wall_hint.text = "Pキー：ポーズ → グラフで過去のコミットへ"
	_wall_hint.add_theme_font_size_override("font_size", 16)
	_wall_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_wall_hint.add_theme_constant_override("outline_size", 4)
	# 最下段の床ブロック 1 列（画面下端から 32px）に重ねて表示する
	_wall_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_wall_hint.offset_top = -HINT_ROW_HEIGHT
	_wall_hint.offset_bottom = 0
	_wall_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wall_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wall_hint.visible = false
	$CanvasLayer.add_child(_wall_hint)

## テスト・デバッグ用の状態スナップショット
func _state() -> Dictionary:
	return {
		"room": room.scene_file_path,
		"in_wall": player.in_wall,
		"branch": current_branch,
		"player_pos": player.position,
		"dialogue_open": is_instance_valid(_wall_balloon),
	}
