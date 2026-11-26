extends Node
## 記事・itch 用の録画：a_10 で、マージして鍵の小部屋へ斜めワープする（Issue #30）。
## 穴の底から跳んで頂点で分岐 → sapphire は穴の底でコミット（y だけ）→ ruby は切り替えた瞬間から右へ、
## 通路を鍵の小部屋の真上でコミット（x だけ）→ マージで鍵の小部屋へ。頂点（y≈90）と通路（y=96）の差は POS_TOLERANCE 以内。
## 解法（test/integration/room_steps.gd の a10_to_exit()）の崖の縁で分岐する手順を、見栄えのために変えてある。
## Movie Maker で撮る（出力の「mark split frame=」の少し前から切り出す）：
##   Godot --path . --write-movie out.avi --fixed-fps 60 --resolution 640x352 res://sandbox/record/record_merge_warp.tscn
## 切り抜き（docs/media/merge_warp.*。プレイヤーと詠唱が入る範囲を 2 倍に）：
##   V="trim=start_frame=106:end_frame=470,setpts=PTS-STARTPTS,crop=272:188:120:0"
##   ffmpeg -i out.avi -an -vf "$V,scale=iw*2:ih*2:flags=neighbor" -c:v libx264 -pix_fmt yuv420p -crf 16 merge_warp.mp4
##   ffmpeg -i out.avi -vf "$V,fps=30,scale=iw*2:ih*2:flags=neighbor,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=none" merge_warp.gif

const A10 := "res://levels/rooms/a/a_10.tscn"
const CORRIDOR_Y := 96.0
const PIT_EDGE_X := 224.0
const ABOVE_KEY_ROOM_X := 270.0

var main: Node
var player: CharacterBody2D

func _ready() -> void:
	main = load("res://main/main.tscn").instantiate()
	main.start_room = A10
	main.start_entrance = &"up"
	add_child(main)
	player = main.player
	main._room_title.visible = false  # 切り抜く範囲に部屋名が掛かるので消す
	await _frames(2)  # 入口から落ち始めるので、すぐ右へ寄せる
	# 落ちながら右へ寄り、上の通路に乗る
	Input.action_press("move_right")
	for i in 120:
		if player.is_on_floor() and i > 3:
			break
		await _frames(1)
	Input.action_release("move_right")
	# 小さな穴の底へ落ちる
	Input.action_press("move_right")
	for i in 300:
		if player.position.y > CORRIDOR_Y + 30.0 and player.is_on_floor():
			break
		await _frames(1)
	Input.action_release("move_right")
	await _frames(40)
	# 真上に跳び、頂点で分岐（頭が天井に当たる高さ ≒ 通路の高さ。差は POS_TOLERANCE 以内）
	print("mark split frame=%d" % Engine.get_frames_drawn())
	Input.action_press("jump")
	await _frames(3)
	for i in 90:
		if player.velocity.y >= 0.0:
			break
		await _frames(1)
	print("apex pos=%s" % player.position)
	await _press(&"switch_branch")  # 分岐した直後は sapphire を操作する
	await _land()
	Input.action_release("jump")
	await _spell_revealed()  # 詠唱が全部読めるようになるまで待つ
	await _frames(15)
	# sapphire：落ちた穴の底でそのままコミット（y だけ）
	await _press(&"quick_save")
	await _frames(40)
	# ruby：切り替えた瞬間から右を押し、頂点から右の通路へ入って鍵の小部屋の真上へ（x だけ）
	Input.action_press("move_right")
	await _press(&"switch_branch")
	await _walk(1.0, ABOVE_KEY_ROOM_X)
	print("ruby pos=%s floor=%s" % [player.position, player.is_on_floor()])
	await _frames(15)
	await _press(&"quick_save")
	await _frames(60)
	# マージ → 鍵の小部屋へ
	await _press(&"merge_branch")
	await _frames(10)
	await _land()
	await _frames(90)
	print("mark end frame=%d" % Engine.get_frames_drawn())
	print("record_merge_warp done branch=%s pos=%s" % [main.current_branch, player.position])
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await _frames(2)

func _walk(dir: float, x: float) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	Input.action_press(key)
	for i in 600:
		if player.position.x * dir >= x * dir:
			break
		await _frames(1)
	Input.action_release(key)
	await _frames(2)

## 穴の底から、右の壁に押し付けながら跳んで右の縁へ抜ける
func _cross_pit_right() -> void:
	Input.action_press("move_right")
	Input.action_press("jump")
	for i in 120:
		if player.is_on_floor() and player.position.y < CORRIDOR_Y + 2.0:
			break
		await _frames(1)
	Input.action_release("jump")
	Input.action_release("move_right")
	await _land()

func _nudge(dir: float, x: float) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	for i in 120:
		if player.position.x * dir >= x * dir:
			break
		Input.action_press(key)
		await _frames(1)
		Input.action_release(key)
		await _frames(3)
	await _frames(5)

func _step_off(dir: float) -> void:
	var key := "move_right" if dir > 0 else "move_left"
	for i in 60:
		if not player.is_on_floor():
			break
		Input.action_press(key)
		await _frames(1)
		Input.action_release(key)
		await _frames(1)
	await _land()

func _land() -> void:
	await _frames(2)
	for i in 240:
		if player.is_on_floor():
			return
		await _frames(1)

## 詠唱の文字が全部本当の文字に変わるまで待つ
func _spell_revealed() -> void:
	for i in 180:
		if main.spell.text == main.spell._command:
			return
		await _frames(1)
