extends Room
## 分岐点の練習部屋。部屋そのものがコミットツリーの形をしている（地形は tools/build_practice_rooms.gd の図）。
## 左の A（砂時計）で上下に分かれ、上の B（燭台）・下の C（本の山）でまた分かれて、右端は通路 4 本。
## 段差は 3 マスあるので、分かれた先から歩いては戻れない。戻るにはポーズメニューを使う。
## 水晶玉に話しかけると始まり、段階が進むたびに学院長が次の一言を話す。
##   1. A でコミット → 上の道の B で分岐 → 二人で通路 1（植木鉢）と通路 2（壺）の奥でコミット。分岐点は B
##   2. ポーズメニューで片方を A のコミットへ戻す。分岐点が A へ移る
##   3. 戻したほうは下の道へ落ち、C でコミット。グラフも部屋と同じ形に分かれる
## 終わったあと話しかけると、もう一度練習するか尋ねられる（はい → practice_again）。出口は通路 4 の右端

## 小物の足元の位置（p_02.tscn の配置と同じ）
const A := Vector2(112, 96)
const B := Vector2(336, 96)
const C := Vector2(240, 256)
const END1 := Vector2(560, 96)
const END2 := Vector2(560, 192)
const NEAR_X := 16.0
const NEAR_Y := 8.0

const Merge = preload("res://addons/pmap/merge.gd")

enum Step { IDLE, COMMIT_A, SPLIT_B, ENDS, RESET, LOWER, FREE }

const REPEAT := {
	Step.IDLE: "p02_intro", Step.COMMIT_A: "p02_commit", Step.SPLIT_B: "p02_split", Step.ENDS: "p02_ends",
	Step.RESET: "p02_reset", Step.LOWER: "p02_lower", Step.FREE: "p02_free",
}

var _step := Step.IDLE
var _heads := {}

@onready var _ball: CrystalBall = $CrystalBall

func _ready() -> void:
	super()
	_ball.title = REPEAT[_step]
	_ball.extra_states = [self]

func _main() -> Node:
	return get_tree().current_scene

func _player() -> CharacterBody2D:
	return _main().get("player")

func _physics_process(_delta: float) -> void:
	var main := _main()
	if main == null or not main.has_method("head_commit"):
		return
	var branches: Dictionary = main.store.list_branches()
	if _step == Step.IDLE:
		_heads = branches.duplicate()
		if CrystalBall.talking and _ball._talking:
			_step = Step.COMMIT_A
			_ball.title = REPEAT[_step]
		return
	if CrystalBall.talking or branches == _heads:
		return
	var was_split := _heads.size() == 2
	_heads = branches.duplicate()
	if branches.size() == 1:
		_on_single(branches.values()[0], was_split)
	else:
		_on_split_change()

## ブランチが 1 本のときの変化（コミット・マージ・削除）
func _on_single(head: int, was_split: bool) -> void:
	var at_a := _near(_main().commit_local_position(head), A)
	if _step == Step.COMMIT_A and at_a:
		_go(Step.SPLIT_B)
	elif was_split and _step in [Step.SPLIT_B, Step.ENDS, Step.RESET, Step.LOWER]:
		# 途中で 1 本に戻った（マージ・削除）。A のコミットからやり直す
		_go(Step.COMMIT_A)

## ブランチが 2 本のときの変化（分岐・コミット・ポーズメニューでの reset）
func _on_split_change() -> void:
	var lca: Variant = _lca_pos()
	var a: Variant = _head_pos("ruby")
	var b: Variant = _head_pos("sapphire")
	match _step:
		Step.SPLIT_B:
			if _near(lca, B) and _has_a_before_b():
				_go(Step.ENDS)
			else:
				_say(REPEAT[_step])
		Step.ENDS:
			if _near(lca, B) and ((_near(a, END1) and _near(b, END2)) or (_near(b, END1) and _near(a, END2))):
				_go(Step.RESET)
		Step.RESET:
			if _near(lca, A):
				_go(Step.LOWER, "p02_moved")
		Step.LOWER:
			if _near(lca, A) and (_near(a, C) or _near(b, C)):
				_go(Step.FREE, "p02_done")

## B の分岐点の 1 つ前のコミットが A か（A でコミットしてから B へ来たか）
func _has_a_before_b() -> bool:
	var main := _main()
	var lca: int = Merge.find_lca(main.store, _heads["ruby"], _heads["sapphire"])
	var commit = main.store.commits.get(lca)
	if commit == null:
		return false
	for parent in commit.parents:
		if _near(main.commit_local_position(parent), A):
			return true
	return false

## 終わったあとの「もう一度練習しますか？」で「はい」を選んだ（台詞の do から呼ばれる）
func practice_again() -> void:
	_step = Step.COMMIT_A
	_ball.title = REPEAT[_step]

func _go(step: Step, title_ := "") -> void:
	_step = step
	_ball.title = REPEAT[step]
	_say(title_ if title_ != "" else REPEAT[step])

func _say(title_: String) -> void:
	var p := _player()
	if p != null:
		_ball.speak(title_, p)

func _head_pos(branch: String) -> Variant:
	if not _heads.has(branch):
		return null
	return _main().commit_local_position(_heads[branch])

func _lca_pos() -> Variant:
	if _heads.size() != 2:
		return null
	var main := _main()
	var lca: int = Merge.find_lca(main.store, _heads["ruby"], _heads["sapphire"])
	return main.commit_local_position(lca) if lca >= 0 else null

func _near(pos: Variant, target: Vector2) -> bool:
	return pos != null and absf(pos.x - target.x) <= NEAR_X and absf(pos.y - target.y) <= NEAR_Y
