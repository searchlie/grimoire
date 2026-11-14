## コミットの色分類（純粋関数）。仕様: docs/commit_graph.md「見た目」
class_name CommitGraphClassify
extends RefCounted

const RUBY := "ruby"
const SAPPHIRE := "sapphire"
const BOTH := "both"
const ORPHAN := "orphan"


## commits（cid → Commit）と branches（名前 → cid）から {cid: 分類} を返す。
static func classify(commits: Dictionary, branches: Dictionary) -> Dictionary:
	var in_ruby := _ancestors(commits, branches.get(RUBY, -1))
	var in_sapphire := _ancestors(commits, branches.get(SAPPHIRE, -1))
	var result := {}
	for cid in commits:
		if in_ruby.has(cid) and in_sapphire.has(cid):
			result[cid] = BOTH
		elif in_ruby.has(cid):
			result[cid] = RUBY
		elif in_sapphire.has(cid):
			result[cid] = SAPPHIRE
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
