class_name Key extends Area2D
## 床に置いてある鍵。光る（2 枚のアニメ）のは床にあるときと、所持中に開けられる KeyDoor の前にいるときだけ。
## プレイヤーが触れると拾い、プレイヤーの頭上に浮かんでついてくる。
## 拾った鍵は KeyDoor の前で ↑ を押すと使われ、扉へ飛んでいって消える。どの鍵でもどの KeyDoor でも開く。
## 状態（床 / 所持中 / 使用済み）はコミットに記録する（"versioned"）。戻すと床の元の位置に戻る。

enum State { FLOOR, HELD, USED }

## 拾ったときの「チャリン」（tools/gen_sfx.py で合成）
const PICKUP_SOUND := preload("res://assets/sfx/key_pickup.wav")
## 頭上での位置（プレイヤーの足元からの距離）
const HOLD_OFFSET := Vector2(0, -30)
## 複数持っているときの横の間隔（px）
const HOLD_SPACING := 10.0
## 追いかける速さ（大きいほどすぐ追いつく）
const FOLLOW_SPEED := 10.0
## ふわふわの揺れ幅（px）と 1 往復の秒数
const BOB_AMPLITUDE := 1.5
const BOB_PERIOD := 0.9

var state := State.FLOOR
## 別の部屋から持ち越した鍵の写しなら、拾った部屋での記録のキー（main が作る）。
## 写しは部屋の記録には入れず、main が状態を元の鍵の記録へ書き戻す（仕様 項目12・16）
var carried_from := ""
var _home: Vector2
var _near: CharacterBody2D
## 拾ったプレイヤー（ついていく相手）
var _holder: CharacterBody2D
var _t := 0.0
var _sound: AudioStreamPlayer
var _tween: Tween
## コミットから戻した直後に拾うのを待つ物理フレーム数。所持中の鍵はプレイヤーの頭上で当たり判定が
## 重なっているので、床へ戻した直後は「離れた」通知（body_exited）がまだ来ておらず、_near が残っている。
## 重なりが更新されるまで待ち、本当に重なっているときだけ拾う
const SETTLE_FRAMES := 2
var _settle := 0

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	if carried_from == "":
		add_to_group("versioned")
	add_to_group("keys")
	_home = global_position
	_sound = AudioStreamPlayer.new()
	_sound.stream = PICKUP_SOUND
	add_child(_sound)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_apply()

## 所持中の鍵（並び順は部屋に置いた順、持ち越した鍵はその後ろ）
static func held_keys(tree: SceneTree) -> Array[Key]:
	var out: Array[Key] = []
	for n in tree.get_nodes_in_group("keys"):
		if n is Key and n.state == State.HELD:
			out.append(n)
	return out

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		_near = body
		_apply()

func _on_body_exited(body: Node2D) -> void:
	if body == _near:
		_near = null
		_apply()

# 触れたら拾う。会話中は待ち、終わった時点でまだ重なっていれば拾う
# （コミットから戻して床に置き直したときに重なっていた場合も、_settle を待ってからここで拾う）
func _physics_process(_delta: float) -> void:
	if _settle > 0:
		_settle -= 1
		return
	if state != State.FLOOR or _near == null or CrystalBall.talking:
		return
	# 石の中では拾えない（仕様書 項目9・16）
	if _near.has_method("can_use_keys") and not _near.can_use_keys():
		return
	pick_up(_near)

func _process(delta: float) -> void:
	_update_glow()
	if state != State.HELD or _holder == null or _tween:
		return
	# 持ち主が石の中にいる間は揺れを止める（悲壮感を出すため。出たら続きから揺れる）
	if not _holder.get("in_wall"):
		_t += delta
	global_position = global_position.lerp(_hold_target(), 1.0 - exp(-FOLLOW_SPEED * delta))
	# ピクセルアートなので見た目は整数 px に丸める
	_sprite.global_position = (global_position + Vector2(0, -8)).round()

## 所持中に収まる位置（頭上、並び順で横にずらし、ふわふわ揺らす）
func _hold_target() -> Vector2:
	var keys := held_keys(get_tree())
	var i := keys.find(self)
	var x := (i - (keys.size() - 1) / 2.0) * HOLD_SPACING
	var bob := sin(_t * TAU / BOB_PERIOD) * BOB_AMPLITUDE
	return _holder.global_position + HOLD_OFFSET + Vector2(x, bob)

## 追いかけずに今すぐ頭上の定位置へ置く（部屋に入った直後など、飛んでくるように見せたくないとき）
func snap_to_holder() -> void:
	if state != State.HELD or _tween:
		return
	_holder = _find_player()
	if _holder == null:
		return
	global_position = _hold_target()
	_sprite.global_position = (global_position + Vector2(0, -8)).round()

## 光るのは「何かできる」ときだけ：床にある（拾える）か、所持中で開けられる KeyDoor の前にいる（使える）
func _update_glow() -> void:
	var glow := state == State.FLOOR
	if state == State.HELD and not _tween:
		for door in get_tree().get_nodes_in_group("key_doors"):
			if door.is_waiting_for_key():
				glow = true
				break
	if glow and not _sprite.is_playing():
		_sprite.play()
	elif not glow and _sprite.is_playing():
		_sprite.stop()
		_sprite.frame = 0

func pick_up(player: CharacterBody2D) -> void:
	_holder = player
	state = State.HELD
	_t = 0.0
	_sound.play()
	_apply()

## KeyDoor から呼ばれる。target（扉の鍵穴）へ飛んでいって消え、着いたら on_arrived を呼ぶ。
## from_right（蝶番が右の扉）なら、鍵の先を左に向けて錠前の右から差し込む。そうでなければ左から
## 鍵が錠前に着いてから消えるまでの間（秒）
const USE_HOLD_TIME := 0.2
## 鍵穴に対する鍵の中心の位置。絵は鍵の先が右向きなので、from_right では左右反転して先を左に向け、
## 先が鍵穴に刺さるよう中心を右にずらす（from_right でなければ左右逆）
const INSERT_OFFSET := Vector2(6, 0)

func use(target: Vector2, on_arrived: Callable, from_right := false) -> void:
	state = State.USED
	_apply()
	_sprite.visible = true
	_sprite.flip_h = from_right
	var insert := Vector2(-INSERT_OFFSET.x, INSERT_OFFSET.y) if not from_right else INSERT_OFFSET
	_tween = create_tween()
	# スプライトはノードより上に描かれるので、絵そのものが target に重なるところまで飛ばす
	_tween.tween_property(self, "global_position", target + insert - _sprite.position, 0.25) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# 錠前に当たった姿を一瞬見せてから消す（着いた瞬間に消すと当たったように見えない）
	_tween.tween_interval(USE_HOLD_TIME)
	_tween.tween_callback(func():
		_tween = null
		_apply()
		on_arrived.call())

func _apply() -> void:
	# 使用済みでも、鍵穴へ飛んでいる途中（_tween あり）は見せる。
	# 飛行中にプレイヤーと重なる／離れると body_entered/exited から _apply が呼ばれるため
	_sprite.visible = state != State.USED or _tween != null
	_sprite.position = Vector2(0, -8)
	if _tween == null:
		_sprite.flip_h = false
	if state == State.FLOOR:
		global_position = _home

## コミットメッセージに書く、この物の変化（old → new）。書かない変化なら ""（原文。表示時に tr する）
## 使ったときは扉の側（鍵で扉を開けた）で書く
func describe_change(old: Variant, new: Variant) -> String:
	return "鍵を拾った" if is_taken(new) and (old == null or old == "FLOOR") else ""

## 部屋の記録は部屋から見た鍵の状態で書く："FLOOR"（床にある）/ "TAKEN"（持ち去られた）/ "USED"（扉に使われた）。
## 持っているかは別に "item/key_<部屋名>" に書く（main._save_item）
const STATE_TAKEN := "TAKEN"
const SAVE_NAMES := {State.FLOOR: "FLOOR", State.HELD: STATE_TAKEN, State.USED: "USED"}

## 記録の値が「持ち去られた」か（以前のセーブの "HELD" も含む）
static func is_taken(v: Variant) -> bool:
	return v is String and (v == STATE_TAKEN or v == "HELD")

func save_state() -> Variant:
	return SAVE_NAMES[state]

## 所持品の記録のキー。"a_05/key" → "item/key_a_05"
func item_key(state_key: String) -> String:
	return "item/%s_%s" % [state_key.get_slice("/", 1), state_key.get_slice("/", 0)]

func holds_item() -> bool:
	return state == State.HELD

## コミットから戻すときは演出なしで切り替える。所持中ならプレイヤーの頭上へすぐ移る
func load_state(v: Variant) -> void:
	if _tween:
		_tween.kill()
		_tween = null
	# 以前のセーブは数値や "HELD" で記録していたので、それも読めるようにしておく
	if is_taken(v):
		state = State.HELD
	else:
		state = State[v] if v is String else int(v) as State
	_settle = SETTLE_FRAMES
	if state == State.HELD:
		_holder = _find_player()
		if _holder:
			global_position = _holder.global_position + HOLD_OFFSET
	_apply()
	snap_to_holder()

func _find_player() -> CharacterBody2D:
	if _holder:
		return _holder
	for n in get_tree().get_nodes_in_group("player"):
		if n is CharacterBody2D:
			return n
	return null
