extends Room
## 分岐点の練習部屋。ポーズメニューで片方のブランチを過去へ戻すと、分岐点（LCA）も過去へ移ることを体験する。
## 水晶玉に話しかけると始まり、段階が進むたびに学院長が次の一言を話す（作りは p_01 と同じ）。
##   1. 本の山（A）でコミット → 右の砂時計（C）で分岐。分岐点は C
##   2. ポーズメニューで片方を A へ戻す。分岐点が A へ移る
##   3. A の真上の燭台でコミットしてマージ。A から見て「上」と「右」が足され、植木鉢（C の真上）に出る
##      （分岐点が C のままなら、右への動きは数えられず燭台に出る）
## 終わったあと話しかけると、もう一度練習するか尋ねられる（はい → practice_again）

## 小物の足元の位置（p_02.tscn の配置と同じ）
const BOOKS := Vector2(144, 320)
const HOURGLASS := Vector2(336, 320)
const CANDLE := Vector2(144, 128)
const POT := Vector2(336, 128)
const NEAR_X := 16.0
const NEAR_Y := 8.0
## main.gd の POS_TOLERANCE と同じ（コミットの吸着の幅）
const POS_TOLERANCE := 8.0

const Merge = preload("res://addons/pmap/merge.gd")

enum Step { IDLE, COMMIT_A, SPLIT, RESET, UP, MERGE, FREE }

const REPEAT := {
	Step.IDLE: "p02_intro", Step.COMMIT_A: "p02_commit", Step.SPLIT: "p02_split", Step.RESET: "p02_reset",
	Step.UP: "p02_up", Step.MERGE: "p02_merge", Step.FREE: "p02_free",
}

var _step := Step.IDLE
var _heads := {}
## A（本の山）のコミット
var _a_cid := -1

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
	if was_split and _step == Step.MERGE and _near(_player().position, POT):
		_go(Step.FREE, "p02_done")
	elif _step == Step.COMMIT_A or was_split and _step in [Step.SPLIT, Step.RESET, Step.UP, Step.MERGE]:
		# 本の山でコミットしたら次へ。途中で 1 本に戻ったときも、本の山のコミットからやり直す
		if _near(_main().commit_local_position(head), BOOKS):
			_a_cid = head
			_go(Step.SPLIT)
		elif was_split:
			_go(Step.COMMIT_A)
	elif _step == Step.SPLIT and _near(_main().commit_local_position(head), BOOKS):
		_a_cid = head

## ブランチが 2 本のときの変化（分岐・コミット・ポーズメニューでの reset）
func _on_split_change() -> void:
	var lca: Variant = _lca_pos()
	match _step:
		Step.SPLIT:
			if _near(lca, HOURGLASS) and _a_cid >= 0:
				_go(Step.RESET)
			else:
				_say(REPEAT[_step])
		Step.RESET:
			if _near(lca, BOOKS):
				_go(Step.UP, "p02_moved")
		Step.UP:
			var a: Variant = _head_pos("ruby")
			var b: Variant = _head_pos("sapphire")
			if _near(lca, BOOKS) and ((_above_a(a) and _near(b, HOURGLASS)) or (_above_a(b) and _near(a, HOURGLASS))):
				_go(Step.MERGE)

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

## 燭台の前で、しかも本の山の真上（x がずれていない）か。x がずれていると右への動きと矛盾する
func _above_a(pos: Variant) -> bool:
	if not _near(pos, CANDLE) or _a_cid < 0:
		return false
	var a: Vector2 = _main().commit_local_position(_a_cid)
	return absf(pos.x - a.x) <= POS_TOLERANCE
