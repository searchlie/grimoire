extends RefCounted

## コミットグラフの1ノード。
## 辞書データのスナップショットと親コミット ID のリストを保持する。
## データの実体は HAMT（Hash Array Mapped Trie）のルートノードとして保持する。
## コミット間で変更されていないサブツリーは root ノードを通じて共有されるため、
## 1 キーだけ変更しても O(log N) のメモリしか追加消費しない。

## このコミットの ID（int）。Store 内でユニークな連番。作成順 = ID の大小順。
var id: int

## このコミットの辞書データを表す HAMT ルートノード（Variant）。
var root: Variant

## エントリ数（int）。len() を O(1) にするために別途保持する。
var size: int

## 親コミット ID（Array[int]）のリスト。
## 通常コミット → 長さ 1、マージコミット → 長さ 2、初期コミット → 空リスト。
var parents: Array[int]

## コミットメッセージ（String）。省略時は空文字。
var message: String

func _init(p_id: int, p_root: Variant, p_size: int, p_parents: Array[int], p_message: String = ""):
	id = p_id
	root = p_root
	size = p_size
	parents = p_parents
	message = p_message
