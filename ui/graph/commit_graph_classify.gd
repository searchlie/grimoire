## コミットの色分類（純粋関数）。仕様: docs/commit_graph.md「見た目」
class_name CommitGraphClassify
extends RefCounted

const RUBY := "ruby"            ## ruby だけが指している先頭
const SAPPHIRE := "sapphire"    ## sapphire だけが指している先頭
const AMETHYST := "amethyst"    ## amethyst（ブランチが 1 本のときの名前）の先頭
const BOTH := "both"            ## 両方のブランチが指している先頭
const REACHABLE := "reachable"  ## 先頭ではないが、どちらかのブランチから到達できる
const ORPHAN := "orphan"        ## どのブランチからも到達できない（置き去り）


## commits（cid → Commit）と branches（名前 → cid）から {cid: 分類} を返す。
static func classify(commits: Dictionary, branches: Dictionary) -> Dictionary:
	var ruby_head: int = branches.get(RUBY, -1)
	var sapphire_head: int = branches.get(SAPPHIRE, -1)
	var amethyst_head: int = branches.get(AMETHYST, -1)
	var reachable := _ancestors(commits, [ruby_head, sapphire_head, amethyst_head])
	var result := {}
	for cid in commits:
		if cid == amethyst_head:
			result[cid] = AMETHYST
		elif cid == ruby_head and cid == sapphire_head:
			result[cid] = BOTH
		elif cid == ruby_head:
			result[cid] = RUBY
		elif cid == sapphire_head:
			result[cid] = SAPPHIRE
		elif reachable.has(cid):
			result[cid] = REACHABLE
		else:
			result[cid] = ORPHAN
	return result


## heads 自身とその全祖先の集合（Dictionary をセットとして使う）
static func _ancestors(commits: Dictionary, heads: Array) -> Dictionary:
	var seen := {}
	var stack: Array = heads.duplicate()
	while not stack.is_empty():
		var cid: int = stack.pop_back()
		if seen.has(cid) or not commits.has(cid):
			continue
		seen[cid] = true
		stack.append_array(commits[cid].parents)
	return seen
