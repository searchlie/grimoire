## Git-like 永続辞書型 PMap の GDScript 移植。
##
## PMap は dict と互換性のある読み取りインターフェースを提供する不変オブジェクト。
## 変更操作（set_value / remove / update / merge）は元のオブジェクトを変更せず、
## 常に新しい PMap（= 新コミット）を返す。各コミットは Store に登録され、
## 親コミット ID のリストによってコミットグラフ（DAG）を形成する。
##
## 内部的には HAMT（Hash Array Mapped Trie）で辞書データを保持するため、
## コミット間で変更されていないサブツリーが構造共有される（O(log N) のコピーコスト）。
##
## Store を省略してインスタンス化した場合は専用の Store が自動作成される。
## ブランチ操作や GC、複数 PMap 間の diff/merge には Store の共有が必要。
##
## @example:
##     var pm = PMap.new({"a": 1, "b": 2})
##     var pm2 = pm.set_value("c", 3)
##     print(pm2["c"])  # 3
##     print(pm.has("c"))  # false  # pm は変わらない

class_name PMap
extends RefCounted

const PMapResult = preload("res://addons/pmap/result.gd")
const Store = preload("res://addons/pmap/store.gd")
const Hamt = preload("res://addons/pmap/hamt.gd")
const Merge = preload("res://addons/pmap/merge.gd")
const Utils = preload("res://addons/pmap/utils.gd")


var _store: Store
var _commit_id: int


## PMap を初期化する。
## from_commit_id >= 0 の場合、既存コミットへの参照を作成する（内部用）。
func _init(data: Dictionary = {}, store = null, from_commit_id: int = -1):
	if store == null:
		store = Store.new()
	_store = store
	if from_commit_id >= 0:
		_commit_id = from_commit_id
	else:
		_commit_id = store.add_commit(data, [])


## 既存コミットから PMap を復元する内部コンストラクタ相当。
## 新コミットを作成せず、commit_id が指すコミットへの参照を持つ PMap を生成する。
static func _from_commit(commit_id: int, store: Store) -> PMap:
	return new({}, store, commit_id)


# ------------------------------------------------------------------
# Mapping 互換（読み取り）
# ------------------------------------------------------------------

## プロパティ名でキーアクセス（pm["key"]）した際に呼ばれる内部メソッド。
func _get(property: StringName) -> Variant:
	return get_value(property)


## キーに対応する値を返す。存在しない場合は default を返す。
##
## @param key: 取得するキー。
## @param default: キーが存在しない場合に返す値（省略時は null）。
## @return: キーに対応する値。存在しない場合は default。
func get_value(key: Variant, default: Variant = null) -> Variant:
	var cres = _store.get_commit(_commit_id)
	if not cres.ok:
		push_error("stale commit #" + str(_commit_id))
		return default
	if not Hamt.hamt_contains(cres.value.root, Hamt._hash(key), key):
		return default
	return Hamt.hamt_get(cres.value.root, Hamt._hash(key), key)


## キーが存在するかどうかを返す。
##
## @param key: 確認するキー。
## @return: キーが存在すれば true、そうでなければ false。
func has(key: Variant) -> bool:
	var cres = _store.get_commit(_commit_id)
	if not cres.ok:
		return false
	return Hamt.hamt_contains(cres.value.root, Hamt._hash(key), key)


## エントリ数を返す。
##
## @return: エントリ数（int）。
func size() -> int:
	var cres = _store.get_commit(_commit_id)
	if not cres.ok:
		return 0
	return cres.value.size


## すべてのキーを Array として返す。
##
## @return: キーのリスト（Array[Variant]）。
func keys() -> Array[Variant]:
	var cres = _store.get_commit(_commit_id)
	if not cres.ok:
		return []
	var result: Array[Variant] = []
	for item in Hamt.hamt_iter(cres.value.root):
		result.append(item[0])
	return result


## すべての値を Array として返す。
##
## @return: 値のリスト（Array[Variant]）。
func values() -> Array[Variant]:
	var cres = _store.get_commit(_commit_id)
	if not cres.ok:
		return []
	var result: Array[Variant] = []
	for item in Hamt.hamt_iter(cres.value.root):
		result.append(item[1])
	return result


## すべての [key, value] ペアを Array として返す。
##
## @return: [[key, value], ...] のリスト（Array[Variant]）。
func items() -> Array[Variant]:
	var cres = _store.get_commit(_commit_id)
	if not cres.ok:
		return []
	var result: Array[Variant] = []
	for item in Hamt.hamt_iter(cres.value.root):
		result.append(item.duplicate())
	return result


## PMap の内容を通常の Dictionary に変換して返す。
##
## @return: 内容をコピーした Dictionary。
func to_dict() -> Dictionary:
	var cres = _store.get_commit(_commit_id)
	if not cres.ok:
		return {}
	var result = {}
	for item in Hamt.hamt_iter(cres.value.root):
		result[item[0]] = item[1]
	return result


# ------------------------------------------------------------------
# コミット情報
# ------------------------------------------------------------------

## この PMap が参照するコミットの ID（int、連番整数）。
var commit_id: int:
	get:
		return _commit_id


## 親コミットの PMap リストを返す。
##
## 通常のコミットは長さ 1、マージコミットは長さ 2、初期コミットは空リスト。
##
## @return: 親コミットの PMap のリスト（Array[PMap]）。
func get_parents() -> Array[PMap]:
	var cres = _store.get_commit(_commit_id)
	if not cres.ok:
		return []
	var result: Array[PMap] = []
	for pid in cres.value.parents:
		result.append(_from_commit(pid, _store))
	return result


## このコミットから辿れる全祖先を新→旧順（BFS 順）で返す。
## コミットグラフが DAG であるためマージコミットを含む履歴も重複なく返す。
## 最初の要素は self 自身。
##
## @return: PMap のリスト（self を含む、BFS 訪問順）。
func log() -> Array[PMap]:
	var result: Array[PMap] = []
	var visited: Dictionary = {}
	var queue: Array[int] = [_commit_id]
	while queue.size() > 0:
		var cid = queue.pop_front()
		if visited.has(cid):
			continue
		visited[cid] = true
		result.append(_from_commit(cid, _store))
		var cres = _store.get_commit(cid)
		if cres.ok:
			for pid in cres.value.parents:
				queue.append(pid)
	return result


## self と other の差分を返す。
##
## @param other: 比較対象の PMap（同一 Store を共有している必要がある）。
## @return: 成功時は value に差分辞書を含む Result。
##          差分辞書の値は [self の値, other の値] の配列。
##          self に存在しないキーは null で表される。
##          失敗時は異なる Store 同士の比較エラー。
func diff(other: PMap) -> PMapResult:
	if _store != other._store:
		return PMapResult.new(false, null, "cannot diff PMaps from different stores")
	var a = to_dict()
	var b = other.to_dict()
	var result: Dictionary = {}
	var all_keys: Dictionary = {}
	for k in a:
		all_keys[k] = true
	for k in b:
		all_keys[k] = true
	for key in all_keys:
		var av = a.get(key, null)
		var bv = b.get(key, null)
		if av != bv:
			result[key] = [av, bv]
	return PMapResult.new(true, result)


# ------------------------------------------------------------------
# 変更操作（新 PMap を返す）
# ------------------------------------------------------------------

## key に value をセットした新しい PMap を返す。
## HAMT の部分更新によって O(log N) のコストで構造共有を維持する。
##
## @param key: セットするキー。
## @param value: セットする値。
## @param message: 新コミットのメッセージ（省略可）。
## @return: 成功時は value に新しい PMap を含む Result。
##          失敗時は stale エラー。
## @example:
##     var pm2 = pm.set_value("c", 3, "add c")
##     if pm2.ok:
##         print(pm2.value["c"])  # 3
func set_value(key: Variant, value: Variant, message: String = "") -> PMapResult:
	var cres = _store.get_commit(_commit_id)
	if not cres.ok:
		return PMapResult.new(false, null, "stale commit #" + str(_commit_id))
	var commit = cres.value
	var r = Hamt.hamt_set(commit.root, Hamt._hash(key), key, value)
	var new_id = _store._add_commit_raw(r[0], commit.size + (1 if r[1] else 0), [_commit_id], message)
	return PMapResult.new(true, _from_commit(new_id, _store))


## key を削除した新しい PMap を返す。
##
## @param key: 削除するキー。
## @param message: 新コミットのメッセージ（省略可）。
## @return: 成功時は value に key が除かれた新しい PMap を含む Result。
##          失敗時は key が存在しないエラーまたは stale エラー。
func remove(key: Variant, message: String = "") -> PMapResult:
	var cres = _store.get_commit(_commit_id)
	if not cres.ok:
		return PMapResult.new(false, null, "stale commit #" + str(_commit_id))
	var commit = cres.value
	var r = Hamt.hamt_remove(commit.root, Hamt._hash(key), key)
	if not r[1]:
		return PMapResult.new(false, null, "key not found: " + str(key))
	var new_id = _store._add_commit_raw(r[0], commit.size - 1, [_commit_id], message)
	return PMapResult.new(true, _from_commit(new_id, _store))


## 複数のキーをまとめて更新した新しい PMap を返す。
## dict.update と同様に、既存キーは上書きされ、新規キーは追加される。
##
## @param other: 更新内容の辞書（Dictionary）。
## @param message: 新コミットのメッセージ（省略可）。
## @return: 成功時は value に other の内容が反映された新しい PMap を含む Result。
##          失敗時は stale エラー。
func update(other: Dictionary, message: String = "") -> PMapResult:
	var cres = _store.get_commit(_commit_id)
	if not cres.ok:
		return PMapResult.new(false, null, "stale commit #" + str(_commit_id))
	var commit = cres.value
	var root = commit.root
	var size = commit.size
	for k in other:
		var r = Hamt.hamt_set(root, Hamt._hash(k), k, other[k])
		root = r[0]
		if r[1]:
			size += 1
	var new_id = _store._add_commit_raw(root, size, [_commit_id], message)
	return PMapResult.new(true, _from_commit(new_id, _store))


# ------------------------------------------------------------------
# マージ
# ------------------------------------------------------------------

## self と other を共通祖先を基準に 3-way マージし、マージ結果の PMap を返す。
##
## 共通祖先（LCA）が見つからない場合は ancestor が空辞書として扱われる。
## 一方が他方の祖先である場合は fast-forward（新コミットを作らず既存 PMap を返す）。
##
## 衝突の解決:
##     - デフォルト（resolver=null）：衝突が1つでもあれば失敗 Result を返す。
##     - resolver 指定時：コンフリクトしたキーごとに resolver を呼び、返り値を採用。
##       resolver が null を返したキーは結果から除外される。
##
## 片方が削除し他方が変更したキーはコンフリクトとして扱われる。
##
## @param other: マージ元の PMap（同一 Store を共有している必要がある）。
## @param resolver: resolver(key, ancestor_value, our_value, their_value) -> resolved_value
##                 の形式のコンフリクト解決コールバック（省略可）。
## @param message: マージコミットのメッセージ（省略可）。
## @return: 成功時は value にマージ結果の PMap を含む Result。
##          fast-forward 時は self または other をそのまま返す。
##          失敗時は異なる Store エラーまたはコンフリクト情報付き Result。
## @example:
##     var merged = ours.merge(theirs, message="feature merge")
##     if not merged.ok:
##         print("conflicts: ", merged.details)
func merge(other: PMap, resolver: Callable = Callable(), message: String = "") -> PMapResult:
	if _store != other._store:
		return PMapResult.new(false, null, "cannot merge PMaps from different stores")
	var res = Merge.three_way_merge(_store, _commit_id, other._commit_id, resolver, message)
	if not res.ok:
		return res
	return PMapResult.new(true, _from_commit(res.value, _store))


# ------------------------------------------------------------------
# ネスト辞書との相互変換
# ------------------------------------------------------------------

## ネスト辞書を flatten してから PMap を作成する。
##
## 内部表現はフラットなまま（"a.b.c" のような複合キー）で管理する。
## ネストを復元するには to_nested を使う。
##
## @param data: 変換元のネスト辞書（Dictionary）。
## @param sep: フラット化に使うセパレータ（String、デフォルト: "."）。
##              辞書内のすべてのキーにこの文字が含まれないこと。
## @param store: コミットを登録する Store（省略時は専用 Store を自動作成）。
## @return: 成功時は value にフラット化されたデータを持つ新しい PMap を含む Result。
##          失敗時は flatten エラー。
## @example:
##     var pm = PMap.from_nested({"a": {"x": 1}, "b": 2})
##     print(pm["a.x"])  # 1
static func from_nested(data: Dictionary, sep: String = ".", store = null) -> PMapResult:
	var fres = Utils.flatten(data, sep)
	if not fres.ok:
		return fres
	return PMapResult.new(true, PMap.new(fres.value, store))


## フラットな PMap をネスト辞書に変換して返す。
##
## キーを sep で分割してパスとして解釈し、ネスト構造を再構築する。
## sep を含まないキーはトップレベルにそのまま残る。
##
## @param sep: キーを分割するセパレータ（String、デフォルト: "."）。
##              from_nested に渡したものと同じ値を使うこと。
## @return: 成功時は value にネスト辞書を含む Result。
##          失敗時は unflatten エラー。
## @example:
##     var pm = PMap.new({"a.x": 1, "a.y": 2, "b": 3})
##     var res = pm.to_nested()
##     # res.value == {"a": {"x": 1, "y": 2}, "b": 3}
func to_nested(sep: String = ".") -> PMapResult:
	return Utils.unflatten(to_dict(), sep)
