## コミットメッセージの組み立てと表示（純粋関数）。
## 保存するのは「種類＋変化の原文」をタブでつないだ文字列（例 "save\tレバーを倒した\t右へ"）。
## 変化は日本語の原文のまま保存し、表示するときに tr する（言語を切り替えても古いコミットが訳される）。
## 部屋の移動は "room:A08" の形で保存し、表示時に「A08 へ」にする。
## 種類が save / split でないもの（マージの "Merge branch ..." など）は、そのまま表示する
class_name CommitMessage

const SEP := "\t"
const KINDS := ["save", "split"]
const ROOM_PREFIX := "room:"
## これより小さい移動（px）は書かない（1 マス未満）
const MOVE_MIN := 32.0
## 縦横の小さいほうが大きいほうのこの割合以上なら斜めと書く
const DIAGONAL_RATIO := 0.4

static func encode(kind: String, changes: Array) -> String:
	var parts: Array[String] = [kind]
	for c in changes:
		if String(c) != "":
			parts.append(String(c))
	return SEP.join(parts)

static func format(message: String) -> String:
	var parts := message.split(SEP)
	if not parts[0] in KINDS:
		return message
	if parts.size() == 1:
		return parts[0]
	var shown: Array[String] = []
	for i in range(1, parts.size()):
		var p := parts[i]
		shown.append(TranslationServer.translate("%s へ") % p.substr(ROOM_PREFIX.length())
			if p.begins_with(ROOM_PREFIX) else TranslationServer.translate(p))
	return "%s: %s" % [parts[0], TranslationServer.translate("・").join(shown)]

static func room_change(room_id: String) -> String:
	return ROOM_PREFIX + room_id

## 同じ部屋の中の移動を 8 方向の原文に。小さい移動は ""。y は下向きが正
static func direction(delta: Vector2) -> String:
	var ax := absf(delta.x)
	var ay := absf(delta.y)
	if maxf(ax, ay) < MOVE_MIN:
		return ""
	var h := "" if ax < DIAGONAL_RATIO * ay else ("右" if delta.x > 0 else "左")
	var v := "" if ay < DIAGONAL_RATIO * ax else ("下" if delta.y > 0 else "上")
	return h + v + "へ"
