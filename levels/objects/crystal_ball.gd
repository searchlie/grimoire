class_name CrystalBall extends Area2D
## 学院長と話せる水晶玉。近くで ↑（move_up）を押すと会話が始まる。任意のヒント用（issue #21）。
## 部屋の状態を持たないので git 管理（versioned）には入れない。

@export var dialogue: DialogueResource = preload("res://dialogues/crystal_ball.dialogue")
## 会話の開始タイトル（部屋ごとに必ず設定する）
@export var title: String = ""
## 2 回目以降に話しかけたときの開始タイトル（空なら毎回 title）。回数は部屋ごとにゲーム起動中だけ数える
@export var title_again: String = ""
## この品（TreasureChest の item_id）を持っていたら title_after_item で始める（空なら使わない）。持っているかは TreasureChest.has_item で見る
@export var after_item: String = ""
@export var title_after_item: String = ""
## HEAD のコミットが詰んだ状態なら title_stuck で始める（空なら使わない。#37）。
## 詰んだ状態 = HEAD のプレイヤー位置がこの部屋で y > stuck_below_y、または HEAD で壊れている BreakableFloor がある（stuck_if_floor_broken）。
## 話しかけられるのは下にいるときだけなので、今の状態ではなく HEAD を見る（R で戻る先が詰んでいるか）
@export var title_stuck: String = ""
@export var stuck_below_y: float = INF
@export var stuck_if_floor_broken := false

## 部屋（シーンのパス）ごとの、話しかけた回数
static var _talk_counts := {}

## 小さめの balloon をベースに、サイズと位置を調整して使う（main.gd の「かべのなかにいる」と同じ方式）
const BALLOON_SCENE := "res://addons/dialogue_manager/example_balloon/small_example_balloon.tscn"
const BALLOON_FONT_SIZE := 16
## 本文の折り返し幅（画面 px）
const BALLOON_TEXT_WIDTH := 320.0
## プレイヤーの見た目の高さ（32x32, 原点は足元。SubViewport 内 px）
const PLAYER_HEIGHT := 32.0
## プレイヤーと balloon の間の余白（画面 px）
const BALLOON_GAP := 4.0
## 本文の右に出す学院長の顔グラ（64x64、等倍）。元絵は右向きなので左右反転して本文の方を向かせる
const PORTRAIT := preload("res://assets/sprites/dean_portrait.png")
const PORTRAIT_BG := Color("#6e866e")
## 本文と顔グラの間隔（画面 px）
const PORTRAIT_GAP := 12

## どれかの水晶玉で会話中なら true。会話中は C / R / Shift / M / ポーズなどの操作を止める（main.gd・pause_menu.gd が参照）
static var talking := false

var _player: CharacterBody2D
var _talking := false
var _balloon: Node
## 台詞から読み書きできる追加の状態（練習部屋が自分を入れ、do で呼ばせる）
var extra_states: Array = []
## speak で、近くにいないプレイヤーに話しかけている
var _remote := false
## ポーズメニューの中で話している（speak_in_menu）。ゲームが止まっていても動き、吹き出しは画面の下に出す
var _in_menu := false
## メニューの中の吹き出しの、画面の下からの余白（画面 px。メニューの下のボタンの上に出す）
const MENU_BOTTOM_MARGIN := 48.0

@onready var _hint: Hint = $Hint

func _ready() -> void:
	$AnimatedSprite2D.play("idle")
	_hint.visible = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	DialogueManager.dialogue_ended.connect(_on_dialogue_ended)
	var main := get_tree().current_scene
	var menu: Control = main.get_node_or_null("CanvasLayer2/pauseMenu") if main else null
	if menu:
		menu.visibility_changed.connect(_on_menu_visibility_changed.bind(menu))

## ポーズメニューが開いた。続きの台詞が入っていれば、メニューの中で話す
func _on_menu_visibility_changed(menu: Control) -> void:
	if not menu.visible or _menu_title == "":
		return
	var title_ := _menu_title
	_menu_title = ""
	# メニューがグラフのノードにフォーカスを渡し終えてから話す（吹き出しがフォーカスを取れるように）
	await get_tree().process_frame
	await get_tree().process_frame
	var player: CharacterBody2D = get_tree().current_scene.get("player")
	if player != null and menu.visible:
		speak_in_menu(title_, player)

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		_player = body
		_hint.visible = not _talking

func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null
		_hint.visible = false

# SubViewport の中にあるため、_unhandled_input ではなくプレイヤーと同じく Input をポーリングする
func _physics_process(_delta: float) -> void:
	if _player == null or _talking:
		return
	if Input.is_action_just_pressed("move_up"):
		_start_talk()

## 近くにいなくても、学院長のほうから title_ の会話を始める（練習部屋の段階ごとの説明）
func speak(title_: String, player: CharacterBody2D) -> void:
	if _talking or talking:
		return
	_remote = _player == null
	_player = player
	_start_talk(title_)

## ポーズメニューを開いたときに話す続きのタイトル（空なら話さない）。台詞の do queue_menu("...") で入れる。
## 「ポーズメニューを開いて」と言ったら会話をいったん区切り、次の指図はメニューを開いてから出すため
var _menu_title := ""

## 台詞から呼ぶ：次にポーズメニューが開いたら、メニューの中で title_ を話す
func queue_menu(title_: String) -> void:
	_menu_title = title_

## ポーズメニューを開いているあいだに話す（練習部屋で、グラフを見ながら聞かせる説明）。
## ゲームは止まっているので、自分と吹き出しだけ止まらないようにする
func speak_in_menu(title_: String, player: CharacterBody2D) -> void:
	if _talking or talking:
		return
	_in_menu = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	speak(title_, player)

func _start_talk(forced_title := "") -> void:
	_talking = true
	talking = true
	_hint.visible = false
	# 会話中はプレイヤーを止める（会話送りの Space がジャンプにならないように）
	_player.stop()
	_player.set_physics_process(false)
	# 台詞の if で使う状態（branched = 分岐中＝紫以外のブランチにいる、talks = この部屋で前に話しかけた回数）
	var branch = get_tree().current_scene.get("current_branch")
	var talks := _count_talk()
	var states := [{"branched": branch != null and branch != "amethyst", "talks": talks}, self] + extra_states
	_balloon = DialogueManager.show_dialogue_balloon_scene(BALLOON_SCENE, dialogue, forced_title if forced_title != "" else _pick_title(talks), states)
	if _in_menu:
		_balloon.process_mode = Node.PROCESS_MODE_ALWAYS
	var balloon: Control = _balloon.get_node("Balloon")
	balloon.theme = balloon.theme.duplicate()
	balloon.theme.default_font_size = BALLOON_FONT_SIZE
	var label: RichTextLabel = _balloon.get_node("%DialogueLabel")
	label.custom_minimum_size.x = BALLOON_TEXT_WIDTH
	var portrait := TextureRect.new()
	portrait.texture = PORTRAIT
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.stretch_mode = TextureRect.STRETCH_KEEP
	portrait.flip_h = true
	# 顔グラの背景（濃い緑）。本文の高さに対して縦中央に置く
	var frame := PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = PORTRAIT_BG
	frame.add_theme_stylebox_override("panel", bg)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_child(portrait)
	# 本文（VBoxContainer）のすぐ右、送りマーク（Control）の手前に入れる
	var text_box := label.get_parent()
	var row: HBoxContainer = text_box.get_parent()
	row.add_child(frame)
	row.move_child(frame, text_box.get_index() + 1)
	# 本文の最後の文字が顔グラに貼り付かないよう、間を空ける
	row.add_theme_constant_override("separation", PORTRAIT_GAP)
	var box: Control = balloon.get_node("MarginContainer")
	box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	# 配置が決まるまで隠す（既定位置＝画面下に一瞬出るのを防ぐ）
	box.modulate.a = 0.0

## 台詞から呼ぶ：部屋 room_name_（例 "a_10"）に入ったことがあるか
func visited(room_name_: String) -> bool:
	var main := get_tree().current_scene
	var rooms: Variant = main.get("visited_rooms") if main else null
	return rooms is Dictionary and rooms.has(Room.path_for_name(room_name_))

## この部屋で前に話しかけた回数を返し、1 増やす
func _count_talk() -> int:
	var key := owner.scene_file_path if owner else String(get_path())
	var count: int = _talk_counts.get(key, 0)
	_talk_counts[key] = count + 1
	return count

## 状況に合った開始タイトルを選ぶ（品を持っている > HEAD が詰んでいる > 2 回目以降 > 通常）。
## 2 回目以降のタイトルがある部屋（a_01）では、初回のあいさつを優先する
func _pick_title(count: int) -> String:
	if after_item != "" and title_after_item != "" and TreasureChest.has_item(get_tree(), after_item):
		return title_after_item
	if title_stuck != "" and (count > 0 or title_again == "") and _head_is_stuck():
		return title_stuck
	if count > 0 and title_again != "":
		return title_again
	return title

## HEAD のコミットが、R で戻っても抜け出せない状態か
func _head_is_stuck() -> bool:
	# テストでは current_scene が null なので、祖先から main を探す
	var main: Node = get_parent()
	while main and not main.has_method("head_commit"):
		main = main.get_parent()
	if main == null:
		return false
	var cid: int = main.head_commit()
	if cid < 0:
		return false
	if stuck_below_y < INF:
		var pos: Variant = main.commit_local_position(cid)
		if pos != null and pos.y > stuck_below_y:
			return true
	if stuck_if_floor_broken and owner:
		for node in owner.find_children("*", "", true, false):
			if node is BreakableFloor and main.head_node_state(node) == true:
				return true
	return false

## 会話中は毎フレーム、balloon をプレイヤーと重ならない位置（上、入らなければ下）に置く。
## 行ごとに本文の高さが変わるので、そのたびに置き直す
func _process(_delta: float) -> void:
	if not is_instance_valid(_balloon):
		return
	var box: Control = _balloon.get_node("Balloon/MarginContainer")
	box.size = Vector2.ZERO
	var box_size := box.get_combined_minimum_size()
	box.size = box_size
	var screen := get_viewport_rect().size
	var container := get_viewport().get_parent() as SubViewportContainer
	var shrink := 1.0
	var p := _player.get_global_transform_with_canvas().origin
	if container:
		shrink = container.stretch_shrink
		screen = container.get_viewport_rect().size
		p = container.get_global_transform_with_canvas() * (p * shrink)
	var h := PLAYER_HEIGHT * shrink
	var x := clampf(p.x - box_size.x / 2.0, 0.0, screen.x - box_size.x)
	var y := p.y - h - BALLOON_GAP - box_size.y
	if y < 0.0:
		y = p.y + BALLOON_GAP
	if _in_menu:
		# メニューの中では、グラフ（上）を隠さないよう画面の下の中央に出す
		var full := get_tree().root.get_visible_rect().size
		x = (full.x - box_size.x) / 2.0
		y = full.y - MENU_BOTTOM_MARGIN * shrink - box_size.y
	box.position = Vector2(x, y)
	box.modulate.a = 1.0

func _on_dialogue_ended(resource: DialogueResource) -> void:
	if not _talking or resource != dialogue:
		return
	# 会話を閉じた Space がそのままジャンプにならないよう、1 物理フレーム待ってから動けるようにする
	await get_tree().physics_frame
	await get_tree().physics_frame
	_talking = false
	talking = false
	if _in_menu:
		_in_menu = false
		process_mode = Node.PROCESS_MODE_INHERIT
	if is_instance_valid(_player):
		_player.set_physics_process(true)
		_hint.visible = true
	# 遠くから話しかけたなら、近くにいないことに戻す
	if _remote:
		_remote = false
		if is_instance_valid(_player) and not overlaps_body(_player):
			_player = null
			_hint.visible = false

func _exit_tree() -> void:
	# 会話中に部屋ごと消えても、操作が止まったままにならないようにする
	if _talking:
		talking = false
