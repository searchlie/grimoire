extends Room
## マージの練習部屋。プレイヤーの操作（分岐・コミット・マージ）を見張り、
## 段階が進むたびに水晶玉の学院長が自分から次の一言を話す。水晶玉に話しかけると始まる。
## 指図は 1 回に 1 つ（二人それぞれへの指図は、1 人目がコミットしてから 2 人目の分を言う）。
## 位置のマージは軸ごとに比べる：片方だけが動いたか、二人が同じだけ（POS_TOLERANCE 以内）動いたなら成功、
## 二人が違うだけ動いたら矛盾。それを 3 段階で見せる。
##   1. 同じ向き・同じ幅：砂時計で分岐 → 二人とも本の山でコミット → マージは成功（本の山に出る）
##   2. 同じ向き・違う幅：砂時計で分岐 → 壺（床、左へ少し）と本の山（左へ大きく）でコミット → マージは矛盾
##   3. 違う向き：Shift で壺のほうへ移り、燭台（砂時計の真上）でコミットし直す → マージで植木鉢へ（上＋左）
## 締めの説明は長いので 2 つに分ける。マージした直後に前半、次に話しかけたときに後半を話し、
## 続けてもう一度練習するか尋ねる（はい → practice_again）

## 小物の足元の位置（p_01.tscn の配置と同じ。右の入口から来て水晶玉に話しかけたあと、左へ進む）。
## 小物はどれも一方通行の足場の上。下の段（y=256）は左から本の山・壺・砂時計を 4 マスおきに、
## 上の段（y=128）は本の山・砂時計の真上に植木鉢・燭台。足場は 3 段 × 3 列（列は 4 マスおき）
const HOURGLASS := Vector2(368, 256)
const CANDLE := Vector2(368, 128)
const BOOKS := Vector2(112, 256)
const POT := Vector2(112, 128)
const JAR := Vector2(240, 256)
## 小物の前に「いる」とみなす距離（x）。y は床の高さが合っていればよい
const NEAR_X := 16.0
const NEAR_Y := 8.0
## main.gd の POS_TOLERANCE と同じ（これ以内の差は同じ位置とみなされる）
const POS_TOLERANCE := 8.0

const Merge = preload("res://addons/pmap/merge.gd")

enum Step { IDLE, SPLIT, SAME1, SAME2, SAME_MERGE, SPLIT2, JAR, JAR_BOOKS, CONFLICT, SWITCH, CANDLE, MERGE3, DONE, FREE }

## 段階ごとに、↑で話しかけたときにくり返す説明
const REPEAT := {
	Step.IDLE: "p01_intro", Step.SPLIT: "p01_split", Step.SAME1: "p01_same1", Step.SAME2: "p01_same2",
	Step.SAME_MERGE: "p01_same_merge", Step.SPLIT2: "p01_split2", Step.JAR: "p01_jar", Step.JAR_BOOKS: "p01_jar_books",
	Step.CONFLICT: "p01_try", Step.SWITCH: "p01_switch", Step.CANDLE: "p01_candle", Step.MERGE3: "p01_merge3", Step.DONE: "p01_free",
	Step.FREE: "p01_free",
}
## 段階 1 の途中（1 本に戻ったら砂時計の分岐からやり直す）
const STAGE1 := [Step.SAME1, Step.SAME2, Step.SAME_MERGE]
## 段階 2・3 の途中
const STAGE23 := [Step.JAR, Step.JAR_BOOKS, Step.CONFLICT, Step.SWITCH, Step.CANDLE, Step.MERGE3]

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
	# Shift でブランチを移ってもコミットは増えないので、今いるブランチの先頭が壺の前かで見る
	if _step == Step.SWITCH and _near(_head_pos(main.current_branch), JAR):
		_go(Step.CANDLE)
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
			_go(Step.SAME1 if _step == Step.SPLIT else Step.JAR)
		else:
			_say(REPEAT[_step])

func _on_commit() -> void:
	var a: Variant = _head_pos("ruby")
	var b: Variant = _head_pos("sapphire")
	match _step:
		Step.SAME1:
			if _near(a, BOOKS) or _near(b, BOOKS):
				_go(Step.SAME2)
		Step.SAME2:
			if _near(a, BOOKS) and _near(b, BOOKS):
				# 二人の x が POS_TOLERANCE を超えてずれていると、同じ動きとみなされず矛盾になる
				if absf(a.x - b.x) <= POS_TOLERANCE:
					_go(Step.SAME_MERGE)
				else:
					_say("p01_same_off")
		Step.JAR:
			if _near(a, JAR) or _near(b, JAR):
				_go(Step.JAR_BOOKS)
		Step.JAR_BOOKS:
			if (_near(a, JAR) and _near(b, BOOKS)) or (_near(b, JAR) and _near(a, BOOKS)):
				_go(Step.CONFLICT)
		Step.CANDLE:
			if (_straight_above(a) and _near(b, BOOKS)) or (_straight_above(b) and _near(a, BOOKS)):
				_go(Step.MERGE3)

func _on_merged() -> void:
	var pos := _player().position
	if _step == Step.SAME_MERGE and _near(pos, BOOKS):
		_go(Step.SPLIT2, "p01_same_done")
	elif _step == Step.MERGE3 and _near(pos, POT):
		_go(Step.DONE, "p01_done")
	elif _step in STAGE1:
		# 手順の途中で 1 本に戻った（マージ・削除）。分岐からやり直す
		_go(Step.SPLIT)
	elif _step in STAGE23:
		_go(Step.SPLIT2)

func _on_merge_failed() -> void:
	if _step == Step.CONFLICT:
		_step = Step.SWITCH
		_ball.title = REPEAT[_step]
		_pending = "p01_conflict"

## 締めの説明（p01_done）を聞き終えた（台詞の do から呼ばれる）。次からは「もう一度？」だけを尋ねる
func done_heard() -> void:
	_step = Step.FREE
	_ball.title = REPEAT[_step]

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
