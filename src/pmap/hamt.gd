## Hash Array Mapped Trie（HAMT）の GDScript 移植。
## PMap の内部ストレージとして使用する永続的なハッシュ辞書。
## 変更操作は変更されたパス上のノードだけをコピーし（O(log N)）、
## 残りのサブツリーはコミット間で共有される（構造共有）。
##
## ノード種別:
##     _BitmapNode  — 内部ノード。bitmap の各ビットが「そのスロットに子が存在するか」を表す。
##     _LeafNode    — 葉ノード。1つの (key, value) を保持する。
##     _CollisionNode— ハッシュが完全一致する複数エントリを保持する。
##
## ハッシュ戦略:
##     hash(key) を MASK64 で 64 bit に正規化し、5 bits ずつ 13 レベルに分割して使う。
##     各レベルで 5 bits → 32 スロット中の 1 つを選択する。

const MASK64: int = 0x7FFFFFFFFFFFFFFF
const _BITS: int = 5
const _MASK: int = (1 << _BITS) - 1  # 0x1F


# ------------------------------------------------------------------
# ノード型
# ------------------------------------------------------------------

## HAMT の内部ノード。
## bitmap の各ビットが「そのスロットに子が存在するか」を表す。
## children はビットが立っているスロットのみを密に詰めた配列。
## children[i] に対応するスロット番号は popcount(bitmap & (bit-1)) で求める。
class _BitmapNode:
	extends RefCounted
	var bitmap: int
	var children: Array[Variant]
	func _init(p_bitmap: int, p_children: Array[Variant]):
		bitmap = p_bitmap
		children = p_children

## HAMT の葉ノード。1つの (key, value) を保持する。
## full_hash を保持しておくことで、ハッシュ衝突時に _CollisionNode や
## サブ _BitmapNode への展開を正しく行える。
class _LeafNode:
	extends RefCounted
	var full_hash: int
	var key: Variant
	var value: Variant
	func _init(p_full_hash: int, p_key: Variant, p_value: Variant):
		full_hash = p_full_hash
		key = p_key
		value = p_value

## ハッシュ値が完全一致する複数エントリを保持するノード。
## 64 bit ハッシュが完全一致する確率は極めて低いが、
## 理論的な正確性のために実装する。entries は [[key, value], ...] の配列。
class _CollisionNode:
	extends RefCounted
	var full_hash: int
	var entries: Array[Variant]
	func _init(p_full_hash: int, p_entries: Array[Variant]):
		full_hash = p_full_hash
		entries = p_entries


## 空の HAMT を表すシングルトン（_BitmapNode）。全操作の起点になる。
static var EMPTY: _BitmapNode = _BitmapNode.new(0, [])


# ------------------------------------------------------------------
# ユーティリティ
# ------------------------------------------------------------------

## key のハッシュ値を 64 bit 正の整数に正規化して返す。
static func _hash(key: Variant) -> int:
	var h = hash(key)
	if h < 0:
		h = -h
	return h & MASK64

## x の立っているビット数を返す。
static func _popcount(x: int) -> int:
	var c = 0
	while x != 0:
		x &= x - 1
		c += 1
	return c

## 現在のレベル（shift）における、full_hash が対応するビットマスクを返す。
static func _bit(full_hash: int, shift: int) -> int:
	return 1 << ((full_hash >> shift) & _MASK)

## bitmap 内で bit が何番目の子に対応するかを返す（密配置のインデックス計算）。
static func _child_index(bitmap: int, bit: int) -> int:
	return _popcount(bitmap & (bit - 1))


# ------------------------------------------------------------------
# 公開 API
# ------------------------------------------------------------------

## HAMT からキーに対応する値を返す。存在しない場合は null（KeyError 相当）。
##
## @param node: 検索を開始するノード（通常はルート）。
## @param full_hash: hash(key) & MASK64 で正規化済みのハッシュ値。
## @param key: 検索するキー。
## @param shift: 現在のレベルに対応するビットシフト量（再帰で増加）。
## @return: キーに対応する値。存在しない場合は null。
static func hamt_get(node: Variant, full_hash: int, key: Variant, shift: int = 0) -> Variant:
	if node is _LeafNode:
		if node.key == key:
			return node.value
		return null
	if node is _CollisionNode:
		for entry in node.entries:
			if entry[0] == key:
				return entry[1]
		return null
	# _BitmapNode
	var bit = _bit(full_hash, shift)
	if not (node.bitmap & bit):
		return null
	return hamt_get(node.children[_child_index(node.bitmap, bit)], full_hash, key, shift + _BITS)


## HAMT にキーと値をセットした新しいルートノードを返す（元のノードは変更しない）。
## 変更パス上のノードだけを新規作成し、他のサブツリーは共有するため O(log N) のコピーで済む。
##
## @param node: 操作を開始するノード（通常はルート）。
## @param full_hash: hash(key) & MASK64 で正規化済みのハッシュ値。
## @param key: セットするキー。
## @param value: セットする値。
## @param shift: 現在のレベルに対応するビットシフト量（再帰で増加）。
## @return: [新ルートノード, is_new_key]。is_new_key が true なら新規追加、false なら上書き。
static func hamt_set(node: Variant, full_hash: int, key: Variant, value: Variant, shift: int = 0) -> Array[Variant]:
	if node is _LeafNode:
		if node.key == key:
			return [_LeafNode.new(full_hash, key, value), false]
		if node.full_hash == full_hash:
			# 64 bit ハッシュが完全一致：CollisionNode に昇格
			return [_CollisionNode.new(full_hash, [[node.key, node.value], [key, value]]), true]
		# ハッシュが異なる：空 BitmapNode に展開
		var sub = hamt_set(EMPTY, node.full_hash, node.key, node.value, shift)
		sub = hamt_set(sub[0], full_hash, key, value, shift)
		return [sub[0], true]

	if node is _CollisionNode:
		for i in range(node.entries.size()):
			if node.entries[i][0] == key:
				var new_entries = node.entries.duplicate()
				new_entries[i] = [key, value]
				return [_CollisionNode.new(node.full_hash, new_entries), false]
		var new_entries = node.entries.duplicate()
		new_entries.append([key, value])
		return [_CollisionNode.new(node.full_hash, new_entries), true]

	# _BitmapNode
	var bit = _bit(full_hash, shift)
	var idx = _child_index(node.bitmap, bit)
	if not (node.bitmap & bit):
		# 新規 LeafNode 挿入
		var new_children = node.children.duplicate()
		new_children.insert(idx, _LeafNode.new(full_hash, key, value))
		return [_BitmapNode.new(node.bitmap | bit, new_children), true]

	# 既存の子ノードを再帰的に更新
	var child_res = hamt_set(node.children[idx], full_hash, key, value, shift + _BITS)
	var new_children = node.children.duplicate()
	new_children[idx] = child_res[0]
	return [_BitmapNode.new(node.bitmap, new_children), child_res[1]]


## HAMT からキーを削除した新しいルートノードを返す（元のノードは変更しない）。
## 削除後に子が 1 つだけの BitmapNode が残る場合は、その子を引き上げてノード数を圧縮する。
##
## @param node: 操作を開始するノード（通常はルート）。
## @param full_hash: hash(key) & MASK64 で正規化済みのハッシュ値。
## @param key: 削除するキー。
## @param shift: 現在のレベルに対応するビットシフト量（再帰で増加）。
## @return: [新ルートノード, was_found]。was_found が false なら key は存在しなかった。
static func hamt_remove(node: Variant, full_hash: int, key: Variant, shift: int = 0) -> Array[Variant]:
	if node is _LeafNode:
		if node.key == key:
			return [EMPTY, true]
		return [node, false]

	if node is _CollisionNode:
		var new_entries: Array[Variant] = []
		for entry in node.entries:
			if entry[0] != key:
				new_entries.append(entry)
		if new_entries.size() == node.entries.size():
			return [node, false]
		if new_entries.size() == 1:
			return [_LeafNode.new(node.full_hash, new_entries[0][0], new_entries[0][1]), true]
		return [_CollisionNode.new(node.full_hash, new_entries), true]

	# _BitmapNode
	var bit = _bit(full_hash, shift)
	if not (node.bitmap & bit):
		return [node, false]
	var idx = _child_index(node.bitmap, bit)
	var child_res = hamt_remove(node.children[idx], full_hash, key, shift + _BITS)
	if not child_res[1]:
		return [node, false]
	var new_child = child_res[0]
	if new_child is _BitmapNode and new_child == EMPTY:
		# 子が空になった → このスロットを削除
		var new_bitmap = node.bitmap & ~bit
		if new_bitmap == 0:
			return [EMPTY, true]
		var new_children = node.children.duplicate()
		new_children.remove_at(idx)
		# 残り 1 子が LeafNode か CollisionNode なら BitmapNode を省いて引き上げる
		if new_children.size() == 1 and not (new_children[0] is _BitmapNode):
			return [new_children[0], true]
		return [_BitmapNode.new(new_bitmap, new_children), true]
	var new_children = node.children.duplicate()
	new_children[idx] = new_child
	return [_BitmapNode.new(node.bitmap, new_children), true]


## キーが存在するかどうかを返す（値が null であっても true）。
##
## @param node: 検索を開始するノード。
## @param full_hash: 正規化済みのハッシュ値。
## @param key: 検索するキー。
## @param shift: 現在のレベルのビットシフト量。
## @return: キーが存在すれば true、そうでなければ false。
static func hamt_contains(node: Variant, full_hash: int, key: Variant, shift: int = 0) -> bool:
	if node is _LeafNode:
		return node.key == key
	if node is _CollisionNode:
		for entry in node.entries:
			if entry[0] == key:
				return true
		return false
	var bit = _bit(full_hash, shift)
	if not (node.bitmap & bit):
		return false
	return hamt_contains(node.children[_child_index(node.bitmap, bit)], full_hash, key, shift + _BITS)


## HAMT の全エントリを [[key, value], ...] の Array として返す。
## 挿入順は保証されない（ハッシュ値によるツリー構造に依存）。
##
## @param node: 走査を開始するノード。
## @return: [[key, value], ...] の配列。
static func hamt_iter(node: Variant) -> Array[Variant]:
	var result: Array[Variant] = []
	if node is _LeafNode:
		result.append([node.key, node.value])
	elif node is _CollisionNode:
		for entry in node.entries:
			result.append(entry.duplicate())
	else:
		# _BitmapNode
		for child in node.children:
			result.append_array(hamt_iter(child))
	return result


## 通常の Dictionary から HAMT を構築する。
##
## @param d: 変換元の辞書。
## @return: [ルートノード, エントリ数]。
static func hamt_from_dict(d: Dictionary) -> Array[Variant]:
	var root: Variant = EMPTY
	for key in d:
		var r = hamt_set(root, _hash(key), key, d[key])
		root = r[0]
	return [root, d.size()]
