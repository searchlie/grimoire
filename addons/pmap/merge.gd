## 3-way マージと LCA（最近共通祖先）探索の GDScript 移植。
##
## マージの基本アルゴリズム:
##     1. ours と theirs の LCA（Git の merge-base と同じ最良の共通祖先）を探す。
##        最良の共通祖先が 2 つ以上ある（criss-cross）場合はマージしない。
##     2. LCA が ours または theirs と一致する場合は fast-forward（新コミット不要）。
##     3. 3-way マージ: 各キーについて ancestor/ours/theirs の3値を比較し、
##        変更を自動解決するかコンフリクトとして報告する。
##
## 衝突の定義:
##     - ancestor から ours と theirs が両方とも異なる変更を加えたキー。
##     - 片方が削除、他方が変更した場合もコンフリクト扱い。
##
## 自動解決されるケース:
##     - 片方のみが変更 → 変更した側を採用。
##     - 両方が同じ値に変更 → その値を採用。
##     - 片方のみが削除 → 削除を採用（結果から除外）。

const PMapResult = preload("res://addons/pmap/result.gd")
const Hamt = preload("res://addons/pmap/hamt.gd")


## 削除されたキーを「値なし」として区別するためのセンチネル。
## null は正当な値として使われる可能性があるため、専用オブジェクトを用意する。
class _Deleted:
	extends RefCounted
static var _DELETED: _Deleted = _Deleted.new()


## 2つの値が等しいかどうかを判定する。センチネル値同士の比較にも対応。
##
## @param a: 比較対象の値（Variant）。
## @param b: 比較対象の値（Variant）。
## @return: 両方が同じセンチネルなら true、片方だけがセンチネルなら false、
##          それ以外は a == b の結果。
static func _value_equals(a: Variant, b: Variant) -> bool:
	if a is _Deleted and b is _Deleted:
		return true
	if a is _Deleted or b is _Deleted:
		return false
	return a == b


## find_lca の返り値：最良の共通祖先が 2 つ以上ある（criss-cross）
const CRISS_CROSS := -2
## three_way_merge が criss-cross で失敗したときの error
const CRISS_CROSS_ERROR := "criss-cross merge"


## id とその祖先すべての集合（id → true）
static func _ancestors(store, id: int) -> Dictionary:
	var out: Dictionary = {}
	var queue: Array[int] = [id]
	while queue.size() > 0:
		var cid: int = queue.pop_front()
		if out.has(cid):
			continue
		out[cid] = true
		var cres = store.get_commit(cid)
		if cres.ok:
			for pid in cres.value.parents:
				queue.append(pid)
	return out


## 2つのコミットの最良の共通祖先（Git の merge-base --all と同じ）を返す。
## 共通祖先のうち、ほかの共通祖先の祖先になっていないもの。手数や親の順には左右されない。
##
## @return: コミット ID の配列（昇順）。共通祖先がなければ空。
static func find_merge_bases(store, a: int, b: int) -> Array[int]:
	var anc_a := _ancestors(store, a)
	var anc_b := _ancestors(store, b)
	var common: Array[int] = []
	for cid in anc_a:
		if anc_b.has(cid):
			common.append(cid)
	# ほかの共通祖先の（真の）祖先を除く
	var dominated: Dictionary = {}
	for cid in common:
		if dominated.has(cid):
			continue
		for anc in _ancestors(store, cid):
			if anc != cid:
				dominated[anc] = true
	var bases: Array[int] = []
	for cid in common:
		if not dominated.has(cid):
			bases.append(cid)
	bases.sort()
	return bases


## 2つのコミット ID の最近共通祖先（LCA）を返す（Git の merge-base と同じ）。
##
## @param store: コミットグラフを保持する Store。
## @param a: 一方のコミット ID（int）。
## @param b: 他方のコミット ID（int）。
## @return: LCA のコミット ID（int）。共通祖先が存在しない場合は -1、
##          最良の共通祖先が 2 つ以上ある（criss-cross）場合は CRISS_CROSS。
static func find_lca(store, a: int, b: int) -> int:
	var bases := find_merge_bases(store, a, b)
	if bases.is_empty():
		return -1
	if bases.size() > 1:
		return CRISS_CROSS
	return bases[0]


## 3-way マージを実行し、マージ結果のコミット ID を含む Result を返す。
##
## fast-forward の場合は新コミットを作らず既存のコミット ID を返す。
## コンフリクトが発生した場合は失敗 Result を返すか、resolver で自動解決する。
##
## @param store: コミットグラフを保持する Store。
## @param ours_id: マージ先（base）のコミット ID（int）。
## @param theirs_id: マージ元のコミット ID（int）。
## @param resolver: コンフリクトを解決するコールバック（Callable）。
##     resolver(key, ancestor_value, our_value, their_value) -> resolved_value
##     の形式で呼ばれる。返り値が null の場合はそのキーが結果から除外される。
##     省略時はコンフリクト発生で失敗 Result を返す。
## @param message: マージコミットのメッセージ（String）。
##     省略時は "Merge #N into #M" を自動生成。
## @return: 成功時は value にマージ結果のコミット ID（int）を含む Result。
##          fast-forward 時は既存 ID が value に入る。
##          失敗時は details に conflicts 辞書が入る。
## @example:
##     var res = Merge.three_way_merge(store, id1, id2)
##     if not res.ok:
##         print("conflicts: ", res.details)
static func three_way_merge(store, ours_id: int, theirs_id: int, resolver: Callable = Callable(), message: String = "") -> PMapResult:
	if ours_id == theirs_id:
		return PMapResult.new(true, ours_id)

	var lca_id = find_lca(store, ours_id, theirs_id)
	if lca_id == CRISS_CROSS:
		return PMapResult.new(false, null, CRISS_CROSS_ERROR, {})

	# fast-forward
	if lca_id == ours_id:
		return PMapResult.new(true, theirs_id)
	if lca_id == theirs_id:
		return PMapResult.new(true, ours_id)

	# 各コミットのデータを dict に展開
	var ancestor_data: Dictionary = {}
	if lca_id >= 0:
		var cres = store.get_commit(lca_id)
		if cres.ok:
			for item in Hamt.hamt_iter(cres.value.root):
				ancestor_data[item[0]] = item[1]

	var ours_data: Dictionary = {}
	var cres_ours = store.get_commit(ours_id)
	if cres_ours.ok:
		for item in Hamt.hamt_iter(cres_ours.value.root):
			ours_data[item[0]] = item[1]

	var theirs_data: Dictionary = {}
	var cres_theirs = store.get_commit(theirs_id)
	if cres_theirs.ok:
		for item in Hamt.hamt_iter(cres_theirs.value.root):
			theirs_data[item[0]] = item[1]

	var all_keys: Dictionary = {}
	for k in ancestor_data:
		all_keys[k] = true
	for k in ours_data:
		all_keys[k] = true
	for k in theirs_data:
		all_keys[k] = true

	var result: Dictionary = {}
	var conflicts: Dictionary = {}

	for key in all_keys:
		var anc = ancestor_data.get(key, _DELETED)
		var our = ours_data.get(key, _DELETED)
		var their = theirs_data.get(key, _DELETED)

		var our_changed = not _value_equals(our, anc)
		var their_changed = not _value_equals(their, anc)

		if not our_changed and not their_changed:
			if not (our is _Deleted):
				result[key] = our
		elif our_changed and not their_changed:
			if not (our is _Deleted):
				result[key] = our
		elif not our_changed and their_changed:
			if not (their is _Deleted):
				result[key] = their
		else:
			if _value_equals(our, their):
				if not (our is _Deleted):
					result[key] = our
			else:
				conflicts[key] = [
					null if (anc is _Deleted) else anc,
					null if (our is _Deleted) else our,
					null if (their is _Deleted) else their
				]

	if conflicts.size() > 0:
		if resolver.is_null():
			return PMapResult.new(false, null, "merge conflict in keys: " + ", ".join(conflicts.keys()), conflicts)
		for key in conflicts:
			var info = conflicts[key]
			var resolved = resolver.call(key, info[0], info[1], info[2])
			if resolved != null:
				result[key] = resolved

	var auto_msg = "Merge #" + str(theirs_id) + " into #" + str(ours_id)
	var msg = message if message != "" else auto_msg
	var merged_id = store.add_commit(result, [ours_id, theirs_id], msg)
	return PMapResult.new(true, merged_id)
