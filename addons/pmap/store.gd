## コミットグラフとブランチを管理する Store の GDScript 移植。
##
## Store はミュータブルなオブジェクトで、全コミットとブランチポインタを一元管理する。
## PMap は Store への参照を持ち、複数の PMap が同じ Store を共有することで
## ブランチ・マージ・GC が可能になる。
##
## Store が持つコミットは連番の整数 ID で識別される。
## ID の大小は作成順序と一致するため、可視化時のソートに使用できる。
##
## @example:
##     var store = Store.new()
##     var pm = PMap.new({"a": 1}, store)
##     store.create_branch("main", pm.commit_id)
##     print(store.list_branches())  # {"main": 0}

class_name Store
extends RefCounted

const PMapResult = preload("res://addons/pmap/result.gd")
const Hamt = preload("res://addons/pmap/hamt.gd")
const Commit = preload("res://addons/pmap/commit.gd")


## コミット ID（int）→ Commit の辞書。
var commits: Dictionary = {}

## 次に割り当てるコミット ID（int）。
var _next_id: int = 0

## ブランチ名（String）→ コミット ID（int）の辞書。
var branches: Dictionary = {}


## dict からコミットを作成し、コミット ID を返す。
## data を HAMT に変換してから登録する外部向け API。
##
## @param data: 登録する辞書データ（Dictionary）。
## @param parents: 親コミット ID のリスト（Array）。
## @param message: コミットメッセージ（String、省略可）。
## @return: 新しいコミットの ID（int）。
func add_commit(data: Dictionary, parents: Array, message: String = "") -> int:
	var root_size = Hamt.hamt_from_dict(data)
	return _add_commit_raw(root_size[0], root_size[1], parents, message)


## HAMT ノードを直接受け取ってコミットを登録する内部 API。
func _add_commit_raw(root: Variant, size: int, parents: Array, message: String = "") -> int:
	var commit_id = _next_id
	_next_id += 1
	var parents_int: Array[int] = []
	for p in parents:
		parents_int.append(int(p))
	commits[commit_id] = Commit.new(commit_id, root, size, parents_int, message)
	return commit_id


## コミットを取得する。
## GC によって削除済みの場合は失敗 Result を返す。
##
## @param commit_id: 取得するコミットの ID（int）。
## @return: 成功時は Commit を value に含む Result。失敗時は stale エラー。
func get_commit(commit_id: int) -> PMapResult:
	if not commits.has(commit_id):
		return PMapResult.new(false, null, "stale commit #" + str(commit_id))
	return PMapResult.new(true, commits[commit_id])


## 新しいブランチを作成し、指定コミットを指すように設定する。
##
## @param name: ブランチ名（String）。
## @param from_commit: 起点となるコミット ID（int）。
## @return: 成功時は ok=true、失敗時はエラーメッセージ付き Result。
## @example:
##     var res = store.create_branch("dev", pm.commit_id)
##     if not res.ok:
##         push_error(res.error)
func create_branch(name: String, from_commit: int) -> PMapResult:
	if branches.has(name):
		return PMapResult.new(false, null, "branch '" + name + "' already exists")
	var cres = get_commit(from_commit)
	if not cres.ok:
		return cres
	branches[name] = from_commit
	return PMapResult.new(true)


## 既存のブランチが指すコミットを更新する（ブランチを進める）。
##
## @param name: ブランチ名（String）。
## @param commit_id: 新しい先端のコミット ID（int）。
## @return: 成功時は ok=true、失敗時はエラーメッセージ付き Result。
func update_branch(name: String, commit_id: int) -> PMapResult:
	if not branches.has(name):
		return PMapResult.new(false, null, "branch '" + name + "' does not exist")
	var cres = get_commit(commit_id)
	if not cres.ok:
		return cres
	branches[name] = commit_id
	return PMapResult.new(true)


## ブランチを削除する。コミット自体は削除されない（GC で回収される）。
##
## @param name: 削除するブランチ名（String）。
## @return: 成功時は ok=true、失敗時はエラーメッセージ付き Result。
func delete_branch(name: String) -> PMapResult:
	if not branches.has(name):
		return PMapResult.new(false, null, "branch '" + name + "' does not exist")
	branches.erase(name)
	return PMapResult.new(true)


## ブランチの名前を変える。指すコミットはそのまま。
##
## @param old_name: 今のブランチ名（String）。
## @param new_name: 新しいブランチ名（String）。既に存在する名前は不可。
## @return: 成功時は ok=true、失敗時はエラーメッセージ付き Result。
func rename_branch(old_name: String, new_name: String) -> PMapResult:
	if not branches.has(old_name):
		return PMapResult.new(false, null, "branch '" + old_name + "' does not exist")
	if branches.has(new_name):
		return PMapResult.new(false, null, "branch '" + new_name + "' already exists")
	branches[new_name] = branches[old_name]
	branches.erase(old_name)
	return PMapResult.new(true)


## ブランチ名 → コミット ID の辞書のコピーを返す。
##
## @return: branches のシャローコピー（Dictionary）。
func list_branches() -> Dictionary:
	return branches.duplicate()


## 到達不能なコミットをマーク＆スイープ方式で削除する。
##
## 到達可能性の判定:
##     - 全ブランチが指すコミットと、その全祖先は「到達可能」とみなす。
##     - roots に追加 ID を指定することで、ブランチに登録していない
##       PMap のコミットを保護できる。
##
## GC 後に孤立した PMap のコミットへアクセスすると stale エラーになる。
##
## @param roots: GC ルートとして追加するコミット ID のリスト（Array、省略可）。
## @param dry_run: true の場合、削除を実行せず削除対象 ID のリストだけを返す。
## @return: 成功時は value に削除された（または dry_run 時は削除予定の）
##          コミット ID の Array を含む Result。
## @example:
##     var dead = store.gc([], true)   # 削除対象を確認
##     store.gc([pm.commit_id])        # pm を保護しつつ GC
func gc(roots: Array = [], dry_run: bool = false) -> PMapResult:
	var reachable: Dictionary = {}  # int -> true（set 代わり）
	var frontier: Array[int] = []
	for bid in branches.values():
		frontier.append(bid)
	for rid in roots:
		frontier.append(rid)
	while frontier.size() > 0:
		var cid = frontier.pop_back()
		if reachable.has(cid) or not commits.has(cid):
			continue
		reachable[cid] = true
		for pid in commits[cid].parents:
			frontier.append(pid)
	var dead: Array[int] = []
	for cid in commits:
		if not reachable.has(cid):
			dead.append(cid)
	if not dry_run:
		for cid in dead:
			commits.erase(cid)
	return PMapResult.new(true, dead)


## Store の全コミットとブランチを JSON ファイルに保存する。
##
## 注意: HAMT の構造共有情報はフラット dict に変換して保存される。
## ロード後は構造共有が復元されないが、データの正確性には影響しない。
##
## 型制約（JSON の制限）:
##     - キーは String のみ。
##     - 値は String / int / float / bool / null / Array / Dictionary のみ。
##
## @param path: 保存先のファイルパス（String）。
## @return: 成功時は ok=true、失敗時はエラーメッセージ付き Result。
func save(path: String) -> PMapResult:
	var payload = {
		"version": 1,
		"next_id": _next_id,
		"branches": branches.duplicate(),
		"commits": {}
	}
	for cid in commits:
		var commit = commits[cid]
		var data = {}
		for item in Hamt.hamt_iter(commit.root):
			data[item[0]] = item[1]
		payload["commits"][str(cid)] = {
			"parents": commit.parents.duplicate(),
			"message": commit.message,
			"data": data
		}
	var json_str = JSON.stringify(payload, "\t")
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return PMapResult.new(false, null, "failed to open file for writing: " + path)
	f.store_string(json_str)
	f.close()
	return PMapResult.new(true)


## JSON ファイルから Store を復元する。
##
## @param path: 読み込むファイルパス（String）。
## @return: 成功時は value に復元された Store を含む Result。
##          失敗時はエラーメッセージ付き Result。
static func load(path: String) -> PMapResult:
	if not FileAccess.file_exists(path):
		return PMapResult.new(false, null, "file not found: " + path)
	var json_str = FileAccess.get_file_as_string(path)
	var payload = JSON.parse_string(json_str)
	if payload == null:
		return PMapResult.new(false, null, "failed to parse JSON")
	if payload.get("version", 0) != 1:
		return PMapResult.new(false, null, "unsupported version: " + str(payload.get("version")))

	var store = new()
	store._next_id = int(payload["next_id"])
	for name in payload["branches"]:
		store.branches[name] = int(payload["branches"][name])
	for cid_str in payload["commits"]:
		var c = payload["commits"][cid_str]
		var root_size = Hamt.hamt_from_dict(c["data"])
		var cid = int(cid_str)
		var parents: Array[int] = []
		for p in c["parents"]:
			parents.append(int(p))
		store.commits[cid] = Commit.new(
			cid,
			root_size[0],
			root_size[1],
			parents,
			c.get("message", "")
		)
	return PMapResult.new(true, store)


## ブランチ先端のコミットを参照する PMap を返す。
##
## @param branch: チェックアウトするブランチ名（String）。
## @return: 成功時は value にブランチ先端の PMap を含む Result。
##          失敗時はエラーメッセージ付き Result。
func checkout(branch: String) -> PMapResult:
	if not branches.has(branch):
		return PMapResult.new(false, null, "branch '" + branch + "' does not exist")
	var PMapClass = load("res://addons/pmap/pmap.gd")
	var pm = PMapClass._from_commit(branches[branch], self)
	return PMapResult.new(true, pm)


## 任意のコミットを参照する PMap を返す（コミットグラフから過去に戻る用）。
##
## @param commit_id: チェックアウトするコミット ID（int）。
## @return: 成功時は value に PMap を含む Result。存在しない／GC 済みなら stale エラー。
func checkout_commit(commit_id: int) -> PMapResult:
	var cres = get_commit(commit_id)
	if not cres.ok:
		return cres
	var PMapClass = load("res://addons/pmap/pmap.gd")
	return PMapResult.new(true, PMapClass._from_commit(commit_id, self))
