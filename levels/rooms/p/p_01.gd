extends Room
## マージの練習部屋。プレイヤーの操作（分岐・コミット・マージ）を見張り、
## 段階が進むたびに水晶玉の学院長が自分から次の一言を話す。水晶玉に話しかけると始まる。
## 前半：砂時計で分岐 → 燭台（真上）と本の山（左）でコミット → マージで植木鉢へ。
## 後半：砂時計で分岐 → 壺（左上）と本の山でコミット → マージがコンフリクトになる。
## 終わったあと話しかけると、もう一度練習するか尋ねられる（はい → practice_again）

## 小物の足元の位置（p_01.tscn の配置と同じ。右の入口から来るので、右から左へ進む）
const HOURGLASS := Vector2(560, 320)
const CANDLE := Vector2(560, 128)
const BOOKS := Vector2(336, 320)
const POT := Vector2(336, 128)
const JAR := Vector2(432, 192)
## 小物の前に「いる」とみなす距離（x）。y は床の高さが合っていればよい
const NEAR_X := 16.0
const NEAR_Y := 8.0

const Merge = preload("res://addons/pmap/merge.gd")

enum Step { IDLE, SPLIT, UP, SIDE, MERGE, SPLIT2, JAR, JAR_BOOKS, CONFLICT, FREE }

## 段階ごとに、↑で話しかけたときにくり返す説明
const REPEAT := {
	Step.IDLE: "p01_intro", Step.SPLIT: "p01_split", Step.UP: "p01_up", Step.SIDE: "p01_right", Step.MERGE: "p01_merge",
	Step.SPLIT2: "p01_split2", Step.JAR: "p01_jar", Step.JAR_BOOKS: "p01_jar_books", Step.CONFLICT: "p01_try", Step.FREE: "p01_free",
}

var _step := Step.IDLE
var _heads := {}
var _merge_pressed := false
## 詠唱の表示が終わってから話す台詞（空なら無し）
var _pending := ""

@onready var _ball: CrystalBall = $CrystalBall

func _ready() -> void:
	super()
	_ball.title = REPEAT[_step]
	# 台詞の「はい」から practice_again を呼べるようにする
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
		# 話しかけられるまでは見張らない。話しかけられたら（p01_intro）、分岐の段階へ
		_heads = branches.duplicate()
		if CrystalBall.talking and _ball._talking:
			_step = Step.SPLIT
			_ball.title = REPEAT[_step]
		return
	if CrystalBall.talking:
		return
	# マージ（Enter）を押した次のフレームでもブランチが 2 本なら、マージは失敗した
	if _merge_pressed:
		_merge_pressed = false
		if branches.size() == 2:
			_on_merge_failed()
			return
	# コンフリクトのエラー文が消えてから話す（吹き出しでエラー文が隠れないように）
	if _pending != "":
		var spell: Node = main.get("spell")
		if spell == null or not spell.is_showing():
			var t := _pending
			_pending = ""
			_say(t)
		return
	if Input.is_action_just_pressed("merge_branch") and branches.size() == 2:
		_merge_pressed = true
	if branches == _heads:
		return
	var was_split := _heads.size() == 2
	_heads = branches.duplicate()
	if branches.size() == 2 and not was_split:
		_on_split()
	elif branches.size() == 2:
		_on_commit()
	elif was_split:
		_on_merged()

func _on_split() -> void:
	if _step == Step.SPLIT or _step == Step.SPLIT2:
		if _near(_lca_pos(), HOURGLASS):
			_go(Step.UP if _step == Step.SPLIT else Step.JAR)
		else:
			_say(REPEAT[_step])

func _on_commit() -> void:
	var a: Variant = _head_pos("ruby")
	var b: Variant = _head_pos("sapphire")
	match _step:
		Step.UP:
			if _straight_above(a) or _straight_above(b):
				_go(Step.SIDE)
		Step.SIDE:
			if (_straight_above(a) and _near(b, BOOKS)) or (_straight_above(b) and _near(a, BOOKS)):
				_go(Step.MERGE)
		Step.JAR:
			# 指図は 1 回に 1 つ。まず片方が壺でコミットしたら、もう一人の分を言う
			if _near(a, JAR) or _near(b, JAR):
				_go(Step.JAR_BOOKS)
		Step.JAR_BOOKS:
			if (_near(a, JAR) and _near(b, BOOKS)) or (_near(b, JAR) and _near(a, BOOKS)):
				_go(Step.CONFLICT)

func _on_merged() -> void:
	if _step == Step.MERGE and _near(_player().position, POT):
		_go(Step.SPLIT2, "p01_done")
	elif _step in [Step.UP, Step.SIDE, Step.MERGE]:
		# 手順の途中で 1 本に戻った（マージ・削除）。分岐からやり直す
		_go(Step.SPLIT)
	elif _step in [Step.JAR, Step.JAR_BOOKS, Step.CONFLICT]:
		_go(Step.SPLIT2)

func _on_merge_failed() -> void:
	if _step == Step.CONFLICT:
		_step = Step.FREE
		_ball.title = REPEAT[_step]
		_pending = "p01_conflict"

## 終わったあとの「もう一度練習しますか？」で「はい」を選んだ（台詞の do から呼ばれる）
func practice_again() -> void:
	_step = Step.SPLIT
	_ball.title = REPEAT[_step]

## 段階を進め、その段階の説明（または title_）を話す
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

## 燭台の前で、しかも分岐点の真上（x がずれていない）か。x がずれていると左の移動と矛盾する
func _straight_above(pos: Variant) -> bool:
	var lca: Variant = _lca_pos()
	return _near(pos, CANDLE) and lca != null and absf(pos.x - lca.x) <= POS_TOLERANCE

## main.gd の POS_TOLERANCE と同じ（コミットの吸着の幅）
const POS_TOLERANCE := 8.0
