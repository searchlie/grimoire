extends Control
## タイトル画面。背景・エヴェレッタ・ロゴは2倍で表示する（どれも 1 ドット = 2px にそろえてある）。
## メニューは上下キーで選び、決定キーで実行する。
##
## 演出:
## 1. 黒からフェードイン
## 2. ロゴのコミットの点（ピリオド）が左から順に光り、最後にブランチの赤い点が光る。その後はゆっくり明滅し続ける
## 3. 背景に蛍のような緑の光の粒が舞う
## 4. エヴェレッタが 2px だけゆっくり上下する（宙に浮いている感じ）
## 演出の途中でキーを押すと、演出を飛ばしてすぐ操作できる。
##
## BGM は assets/bgm/title.ogg（Bgm ノードで自動再生。ループは .import の loop_offset でイントロの後へ戻る）。

## 「Start」で始めるシーン（オープニング）。最初の部屋は、オープニングの start_room で決める
@export_file("*.tscn") var opening_scene := "res://ui/opening/opening.tscn"
## 「Continue」で始めるシーン（セーブから再開する）
@export_file("*.tscn") var game_scene := "res://main/main.tscn"
## セーブの場所（main.gd の SAVE_PATH と同じ）
const SAVE_PATH := "user://save.json"
## 「Credits」で開くシーン
@export_file("*.tscn") var credits_scene := "res://ui/credits/credits.tscn"

const COLOR_SELECTED := Color("#fbe8b0")
const COLOR_NORMAL := Color(1, 1, 1, 0.6)
## ロゴのコミットの点の中心（画面座標）。ロゴ画像の白い芯の中心 (46,35) (87,35) (141,35) と
## 赤い点 (93,44) を、ロゴの位置 (12,12) と2倍の表示から換算したもの。ロゴを差し替えたら測り直す
const COMMIT_DOTS := [Vector2(105, 83), Vector2(187, 83), Vector2(295, 83)]
const BRANCH_DOT := Vector2(199, 101)
const DOT_BLUE := Color(0.55, 0.75, 1.0)
const DOT_RED := Color(1.0, 0.45, 0.5)
## 点が順に光る間隔（秒）
const DOT_STEP := 0.28
## エヴェレッタの上下の幅（px）と周期（秒）
const FLOAT_AMPLITUDE := 2.0
const FLOAT_PERIOD := 3.2

## セーブが無いときは Continue を隠し、選べる項目からも外す（_ready で決める）
@onready var _items: Array[Label] = [$Menu/Continue, $Menu/Start, $Menu/Credits, $Menu/Quit, $Menu/Language]
@onready var _everetta: TextureRect = $Everetta
@onready var _glow: Control = $LogoGlow
@onready var _fade: ColorRect = $Fade
## クレジットから戻ったときにカーソルを元の項目に置くため、シーンをまたいで覚えておく
static var _last_index := 0
var _index := _last_index
var _time := 0.0
var _everetta_base_y := 0.0
## 各点の明るさ（0〜1）。導入で順に 1 まで上げ、その後は明滅させる
var _dot_levels: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _intro: Tween
var _intro_done := false
## セーブがあるときに Start を選ぶと出す確認（null なら出していない）
var _confirm: Control
## 確認の選択肢（0 = はい、1 = いいえ）と、選んでいる番号
var _confirm_items: Array[Label] = []
var _confirm_index := 1


func _ready() -> void:
	_everetta_base_y = _everetta.position.y
	var can_continue := FileAccess.file_exists(SAVE_PATH)
	$Menu/Continue.visible = can_continue
	if not can_continue:
		_items.erase($Menu/Continue)
	_index = clampi(_index, 0, _items.size() - 1)
	_glow.draw.connect(_draw_glow)
	var lang: Label = $Menu/Language
	lang.draw.connect(_draw_lang_arrows.bind(lang))
	_add_fireflies()
	_refresh()
	_play_intro()


func _process(delta: float) -> void:
	_time += delta
	# 浮遊はドットの大きさ（2px）単位で動かす。半端な位置だと絵がにじむ
	var offset := sin(_time * TAU / FLOAT_PERIOD) * FLOAT_AMPLITUDE
	_everetta.position.y = _everetta_base_y + round(offset / 2.0) * 2.0
	_glow.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _confirm:
		# 「はい」で本編へ移るとこのノードは木から外れ、get_viewport() が null になる。先に入力を処理済みにする
		get_viewport().set_input_as_handled()
		_confirm_input(event)
		return
	if not _intro_done:
		if event.is_pressed() and not event.is_echo():
			_skip_intro()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		_index = posmod(_index - 1, _items.size())
		_refresh()
	elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		_index = posmod(_index + 1, _items.size())
		_refresh()
	elif _items[_index].name == &"Language" and (
			event.is_action_pressed("move_left") or event.is_action_pressed("ui_left")
			or event.is_action_pressed("move_right") or event.is_action_pressed("ui_right")):
		# 言語は2つなので、左右どちらでも切り替える
		Lang.toggle()
		_refresh()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("jump"):
		# Start でシーンを替えるとこのノードは木から外れ、get_viewport() が null になる。先に入力を処理済みにする
		get_viewport().set_input_as_handled()
		_activate()
		return
	else:
		return
	get_viewport().set_input_as_handled()


func _activate() -> void:
	_last_index = _index
	match _items[_index].name:
		"Continue":
			_continue_game()
		"Start":
			if FileAccess.file_exists(SAVE_PATH):
				_open_confirm()
			else:
				_start_game()
		"Credits":
			# クレジットも DotGothic16 で出すので、本編と同じく文字キャッシュを捨ててから移る
			_reset_game_font_cache()
			get_tree().change_scene_to_file(credits_scene)
		"Language":
			Lang.toggle()
			_refresh()
		"Quit":
			get_tree().quit()


## オープニングへ移る。オープニングが終わると、オープニングが main を作って最初の部屋から始める
func _start_game() -> void:
	_reset_game_font_cache()
	get_tree().change_scene_to_file(opening_scene)


## セーブから再開する。オープニングは飛ばし、main をセーブのコミットから始める
func _continue_game() -> void:
	_reset_game_font_cache()
	var main: Node = load(game_scene).instantiate()
	main.save_path = SAVE_PATH
	main.resume = true
	var tree := get_tree()
	tree.root.add_child(main)
	tree.current_scene = main
	queue_free()


## 「セーブを消して最初から始めるか」の確認を出す。初期の選択は「いいえ」（誤って消さないように）。
## 文は日本語も出すので DotGothic16（既定のフォント）で書く。本編へ移る前に文字キャッシュを捨てるので、ここで使っても構わない
func _open_confirm() -> void:
	_confirm = ColorRect.new()
	(_confirm as ColorRect).color = Color(0, 0, 0, 0.6)
	_confirm.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_confirm)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1b0d30")
	style.border_color = COLOR_SELECTED
	style.set_border_width_all(2)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	_confirm.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var msg := Label.new()
	msg.text = tr("セーブデータを消して、最初から始めますか？")
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(msg)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 48)
	box.add_child(row)
	_confirm_items = []
	for t in ["はい", "いいえ"]:
		var l := Label.new()
		l.text = tr(t)
		row.add_child(l)
		_confirm_items.append(l)
	_confirm_index = 1
	_refresh_confirm()
	# 大きさが決まってから画面の中央に置く
	panel.reset_size()
	panel.position = ((Vector2(640, 352) - panel.get_combined_minimum_size()) / 2.0).round()


func _refresh_confirm() -> void:
	for i in _confirm_items.size():
		var selected := i == _confirm_index
		_confirm_items[i].add_theme_color_override("font_color", COLOR_SELECTED if selected else COLOR_NORMAL)
		_confirm_items[i].text = ("▶ " if selected else "　") + tr(["はい", "いいえ"][i])


func _confirm_input(event: InputEvent) -> void:
	if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left") 			or event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		_confirm_index = 1 - _confirm_index
		_refresh_confirm()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("jump"):
		var yes := _confirm_index == 0
		_close_confirm()
		if yes:
			DirAccess.remove_absolute(SAVE_PATH)
			_start_game()
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		_close_confirm()


func _close_confirm() -> void:
	_confirm.queue_free()
	_confirm = null
	_confirm_items = []


## 本編のフォント（DotGothic16）の 16px の文字キャッシュを捨てる。
## タイトル画面を出すと、このキャッシュにタイトルの英字（Righteous で表示している文字）が混ざって登録され、
## その後に足した文字がキャッシュ画像の中で重なって描き込まれる。すると部屋名などの文字の外に
## 隣の文字の断片が出る。タイトルで DotGothic が使われる原因は突き止められていない（Godot 側の不具合の疑い）。
## 捨てた時点で表示中の文字は描き直されずに消えることがあるので、DotGothic の文字がまだ画面にない今捨てる
func _reset_game_font_cache() -> void:
	var font := ThemeDB.fallback_font as FontFile
	if font:
		font.remove_size_cache(0, Vector2i(16, 0))


func _refresh() -> void:
	for i in _items.size():
		var item := _items[i]
		var selected := i == _index
		item.text = String(item.name)
		if item.name == &"Language":
			# Righteous に日本語の字は無いので、言語は英字の略（JP / EN）で出す。
			# 左右の矢印は _draw_lang_arrows で描く（Righteous に < > の字が無く、Web 版では豆腐になる）
			item.text = "JP" if Lang.is_ja() else "EN"
			item.queue_redraw()
		item.add_theme_color_override("font_color", COLOR_SELECTED if selected else COLOR_NORMAL)


func _play_intro() -> void:
	_fade.color.a = 1.0
	_intro = create_tween()
	_intro.tween_property(_fade, "color:a", 0.0, 0.8)
	for i in 4:
		_intro.tween_method(_set_dot_level.bind(i), 0.0, 1.0, 0.18)
		_intro.tween_interval(DOT_STEP - 0.18)
	_intro.tween_callback(_finish_intro)


func _skip_intro() -> void:
	if _intro:
		_intro.kill()
	_fade.color.a = 0.0
	for i in 4:
		_dot_levels[i] = 1.0
	_finish_intro()


func _finish_intro() -> void:
	_intro_done = true


func _set_dot_level(level: float, i: int) -> void:
	_dot_levels[i] = level


## コミットの点の光。導入で順に灯り、灯ったあとはゆっくり明滅する（点ごとに少しずらす）
func _draw_glow() -> void:
	var positions: Array = COMMIT_DOTS + [BRANCH_DOT]
	for i in positions.size():
		var level := _dot_levels[i]
		if level <= 0.0:
			continue
		var pulse := 1.0
		if _intro_done:
			pulse = 0.65 + 0.35 * sin(_time * 2.0 + i * 1.3)
		var color: Color = DOT_RED if i == 3 else DOT_BLUE
		var p: Vector2 = positions[i]
		# 外側ほど薄い3段の円で光をにじませる
		for ring in [[16.0, 0.12], [11.0, 0.22], [7.0, 0.35]]:
			_glow.draw_circle(p, ring[0], Color(color, ring[1] * level * pulse))


## 蛍のような光の粒。2px の芯に十字の淡い光がついた点が、ゆっくり上へ漂いながら明滅する
func _add_fireflies() -> void:
	# 6px 四方：中央 2px が芯、上下左右に 2px ずつ淡い光（ドット絵の十字の光）
	var img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	img.fill_rect(Rect2i(2, 0, 2, 6), Color(1, 1, 1, 0.35))
	img.fill_rect(Rect2i(0, 2, 6, 2), Color(1, 1, 1, 0.35))
	img.fill_rect(Rect2i(2, 2, 2, 2), Color.WHITE)
	var particles := CPUParticles2D.new()
	particles.name = "Fireflies"
	particles.texture = ImageTexture.create_from_image(img)
	particles.amount = 32
	particles.lifetime = 7.0
	particles.preprocess = 7.0
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = Vector2(320, 176)
	particles.position = Vector2(320, 176)
	particles.direction = Vector2(0, -1)
	particles.spread = 60.0
	particles.gravity = Vector2.ZERO
	particles.initial_velocity_min = 3.0
	particles.initial_velocity_max = 10.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.6, 1.0, 0.6, 0.0))
	ramp.set_color(1, Color(0.6, 1.0, 0.6, 0.0))
	ramp.add_point(0.3, Color(0.8, 1.0, 0.7, 1.0))
	ramp.add_point(0.6, Color(0.6, 1.0, 0.6, 0.3))
	ramp.add_point(0.8, Color(0.8, 1.0, 0.7, 1.0))
	particles.color_ramp = ramp
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	particles.material = mat
	add_child(particles)
	# 背景の上、エヴェレッタの後ろに置く
	move_child(particles, _everetta.get_index())


## 言語の項目の左右に、切り替えられることを示す三角を描く。色は項目の文字と同じ、縁取りも文字と同じ色
func _draw_lang_arrows(label: Label) -> void:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var text_w := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var cx := label.size.x / 2.0
	var cy: float = round(label.size.y / 2.0)
	var color := label.get_theme_color("font_color")
	var outline := label.get_theme_color("font_outline_color")
	var gap := 8.0
	for side in [-1.0, 1.0]:
		var tip_x: float = round(cx + side * (text_w / 2.0 + gap + 4.0))
		var base_x: float = tip_x - side * 4.0
		# 先が外を向く三角（幅 4px、高さ 7px）。縁取りは 1px 大きい三角を先に描く
		var o := PackedVector2Array([Vector2(tip_x + side * 2.0, cy), Vector2(base_x - side * 1.0, cy - 5.0), Vector2(base_x - side * 1.0, cy + 5.0)])
		label.draw_colored_polygon(o, outline)
		var t := PackedVector2Array([Vector2(tip_x, cy), Vector2(base_x, cy - 3.5), Vector2(base_x, cy + 3.5)])
		label.draw_colored_polygon(t, color)
