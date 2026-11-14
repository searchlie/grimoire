class_name Utils

## ネスト辞書とフラット辞書の相互変換ユーティリティ。
##
## PMap はフラットな辞書を内部表現として使う。ネストされた辞書を扱うには
## セパレータ付き複合キー（例: "b.b-2"）に変換してから PMap に渡す。
##
## キー制約:
##     - 全キーは String のみ（JSON 永続化との整合性）。
##     - キーにセパレータ文字を含めてはいけない（"a.b" は "a"→"b" と区別不能になる）。
##     - 値が Dictionary 以外（Array / int / String 等）の場合は再帰せず葉として保存する。

const PMapResult = preload("res://addons/pmap/result.gd")


## ネスト辞書をフラット辞書に変換する。
##
## 値が Dictionary であるエントリは再帰的に展開され、祖先キーをセパレータで連結した
## 複合キーに変換される。Dictionary 以外の値（Array / int / String / null 等）は
## そのまま葉として保存される。
##
## @param d: 変換元のネスト辞書（Dictionary）。
## @param sep: キーの連結に使うセパレータ（String、デフォルト: "."）。
## @return: 成功時は value にフラット化された Dictionary を含む Result。
##          失敗時はキーに sep が含まれる、またはキーが String でないエラー。
## @example:
##     var res = Utils.flatten({"a": {"x": 1}, "b": 2})
##     # res.value == {"a.x": 1, "b": 2}
static func flatten(d: Dictionary, sep: String = ".") -> PMapResult:
	var result: Dictionary = {}
	var err = _flatten_recursive(d, "", sep, result)
	if err != null:
		return PMapResult.new(false, null, err)
	return PMapResult.new(true, result)


static func _flatten_recursive(d: Dictionary, prefix: String, sep: String, result: Dictionary) -> Variant:
	for key in d:
		if not (key is String):
			return "key must be String, got " + str(typeof(key)) + ": " + str(key)
		if sep in key:
			return "key '" + str(key) + "' contains the separator '" + sep + "'. Use a different separator or remove it from the key."
		var full_key = prefix + sep + key if prefix != "" else key
		var value = d[key]
		if value is Dictionary:
			var err = _flatten_recursive(value, full_key, sep, result)
			if err != null:
				return err
		else:
			result[full_key] = value
	return null


## フラット辞書をネスト辞書に復元する。
##
## 各キーを sep で分割してパスとして解釈し、中間の Dictionary を自動的に生成する。
## 深さが異なるキー（例: "a" と "a.b"）が共存する場合はエラーを返す。
##
## @param d: 変換元のフラット辞書（Dictionary）。
## @param sep: キーを分割するセパレータ（String、デフォルト: "."）。
## @return: 成功時は value にネスト辞書を含む Result。
##          失敗時はキー衝突エラー。
## @example:
##     var res = Utils.unflatten({"a.x": 1, "a.y": 2, "b": 3})
##     # res.value == {"a": {"x": 1, "y": 2}, "b": 3}
static func unflatten(d: Dictionary, sep: String = ".") -> PMapResult:
	var result: Dictionary = {}
	for key in d:
		var parts = str(key).split(sep)
		var node = result
		for i in range(parts.size() - 1):
			var part = parts[i]
			if not node.has(part):
				node[part] = {}
			elif not (node[part] is Dictionary):
				return PMapResult.new(false, null, "key conflict: '" + part + "' is both a value and a namespace in key '" + str(key) + "'")
			node = node[part]
		var leaf = parts[-1]
		if node.has(leaf) and node[leaf] is Dictionary:
			return PMapResult.new(false, null, "key conflict: '" + leaf + "' is both a namespace and a value in key '" + str(key) + "'")
		node[leaf] = d[key]
	return PMapResult.new(true, result)
