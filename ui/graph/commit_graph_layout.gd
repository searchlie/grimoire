## コミットグラフの配置計算（純粋関数）。仕様: docs/commit_graph.md「レイアウト」
##
## コミットID昇順に処理し、各コミットの配置は自分より古いコミットだけで決まる。
## そのためコミットを追加しても既存ノードの位置は変わらない。
class_name CommitGraphLayout
extends RefCounted


## commits（cid → Commit）から {cid: Vector2i(列, レーン)} を返す。
static func compute(commits: Dictionary) -> Dictionary:
	var ids: Array = commits.keys()
	ids.sort()
	var result := {}
	var lane_end: Array[int] = []  # レーンごとの最後のノードの列
	for col in ids.size():
		var parents: Array = commits[ids[col]].parents
		var parent_col := -1
		var parent_lane := 0
		if not parents.is_empty() and result.has(parents[0]):
			parent_col = result[parents[0]].x
			parent_lane = result[parents[0]].y
		var lane: int
		if parent_col >= 0 and lane_end[parent_lane] == parent_col:
			lane = parent_lane  # 第1親のレーンを引き継ぐ
		else:
			lane = _nearest_free_lane(lane_end, parent_lane, parent_col)
		if lane == lane_end.size():
			lane_end.append(col)
		else:
			lane_end[lane] = col
		result[ids[col]] = Vector2i(col, lane)
	return result


## 最後のノードが after_col より左にあるレーンのうち、target に最も近いもの。
## 同距離なら下を優先。なければ新しいレーン（= lane_end.size()）。
static func _nearest_free_lane(lane_end: Array[int], target: int, after_col: int) -> int:
	var best := lane_end.size()
	var best_dist := INF
	for lane in lane_end.size():
		if lane_end[lane] >= after_col:
			continue
		var dist := absf(lane - target) - (0.5 if lane > target else 0.0)
		if dist < best_dist:
			best_dist = dist
			best = lane
	return best
