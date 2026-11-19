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

## 「Start」で始めるシーン
@export_file("*.tscn") var game_scene := "res://main/main.tscn"
## 「Start」で最初に入る部屋と入口。main.tscn の start_room は確認のために書き換えられることがあるので、
## タイトルからはここで指定した部屋で始める
@export_file("*.tscn") var start_room := "res://levels/rooms/a/a_01.tscn"
@export var start_entrance: StringName = &"start"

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

@onready var _items: Array[Label] = [$Menu/Start, $Menu/Quit]
@onready var _everetta: TextureRect = $Everetta
@onready var _glow: Control = $LogoGlow
@onready var _fade: ColorRect = $Fade
var _index := 0
var _time := 0.0
var _everetta_base_y := 0.0
## 各点の明るさ（0〜1）。導入で順に 1 まで上げ、その後は明滅させる
var _dot_levels: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _intro: Tween
var _intro_done := false


func _ready() -> void:
	_everetta_base_y = _everetta.position.y
	_glow.draw.connect(_draw_glow)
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
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("jump"):
		_activate()
	else:
		return
	get_viewport().set_input_as_handled()


func _activate() -> void:
	match _items[_index].name:
		"Start":
			_start_game()
		"Quit":
			get_tree().quit()


## main を作り、最初の部屋を指定してから木に入れる（main は _ready で start_room に入るため、入れる前に決める）
func _start_game() -> void:
	var main: Node = load(game_scene).instantiate()
	main.start_room = start_room
	main.start_entrance = start_entrance
	var tree := get_tree()
	tree.root.add_child(main)
	tree.current_scene = main
	queue_free()


func _refresh() -> void:
	for i in _items.size():
		var item := _items[i]
		var selected := i == _index
		item.text = ("▶ " if selected else "  ") + String(item.name)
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
