## コミットの色分類（純粋関数）。仕様: docs/commit_graph.md「見た目」
class_name CommitGraphClassify
extends RefCounted

const MAIN := "main"
const DEVELOP := "develop"
const BOTH := "both"
const ORPHAN := "orphan"


## commits（cid → Commit）と branches（名前 → cid）から {cid: 分類} を返す。
static func classify(commits: Dictionary, branches: Dictionary) -> Dictionary:
	var in_main := _ancestors(commits, branches.get(MAIN, -1))
	var in_develop := _ancestors(commits, branches.get(DEVELOP, -1))
	var result := {}
	for cid in commits:
		if in_main.has(cid) and in_develop.has(cid):
			result[cid] = BOTH
		elif in_main.has(cid):
			result[cid] = MAIN
		elif in_develop.has(cid):
			result[cid] = DEVELOP
		else:
			result[cid] = ORPHAN
	return result


## head 自身とその全祖先の集合（Dictionary をセットとして使う）
static func _ancestors(commits: Dictionary, head: int) -> Dictionary:
	var seen := {}
	var stack: Array = [head]
	while not stack.is_empty():
		var cid: int = stack.pop_back()
		if seen.has(cid) or not commits.has(cid):
			continue
		seen[cid] = true
		stack.append_array(commits[cid].parents)
	return seen
