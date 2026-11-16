# タイトル案

オープニング（[opening.md](opening.md)）とゲームシステム（git風のブランチ／マージ）を踏まえて検討した結果をまとめる。

## 結論

| 用途 | 名前 |
|---|---|
| Game Off 提出時 | **G.I.T. — Grimoire of Interwoven Timelines** |
| Steam など後の公開時 | **Everetta and the Grimoire of Interwoven Timelines**（略称 G.I.T.） |
| リポジトリ・内部名 | `grimoire` |

- G.I.T. は **ジー・アイ・ティー** と読む（Git =「ギット」と区別する）。
- 正式名のアクロニムは Grimoire / Interwoven / Timelines の頭文字。

## 検討の経緯

### 1. 最初の3案

| 案 | 評価 |
|---|---|
| Grimoire of Interwoven Time | 響きはきれいだが、単数の Time では「分岐した複数の時間」が伝わらない |
| Grimoire of Infinite Timelines | ブランチは実際には少数なので Infinite は実態と合わない。マージの要素も消える |
| **Grimoire of Interwoven Timelines** | Timelines が分岐、Interwoven が合流を表す。赤と青のブランチをマージする絵と合う。「空間を貫くのは時間」という対の書の設定とも、縦糸と横糸として読める |

弱点は長さ。ロゴでは G・I・T を強調する。

### 2. そのほかの案

- **Grimoire of Intertwined Timelines**: Intertwined は「絡み合う」で、もつれのニュアンスが出る。意図して織るマージには Interwoven が合う。
- **Grimoire of Interleaved Time**: Interleave はページを差し込む意味で魔導書と相性が良いが、語感がやや技術寄り。
- **Everetta and the Grimoire of Interwoven Timelines**: 主人公名を入れる形。ファンタジーらしさが出る。長いのが難点で、Game Off には向かない。正式名として採用。
- アクロニムを捨てた案（*Everetta's Branch* など）は、GIT の仕掛けが一目で伝わる強みを失うため見送り。

### 3. Gitformer

「git + platformer」でジャンルと仕掛けが一発で伝わり、短くて検索にも強い。ただしジャンル名だけなので世界観のファンタジーが出ず、ツール寄り（Git の学習ゲーム）に誤解される恐れがある。実在する Git のブランド名を前面に出す点も気になる。メインタイトルには採用せず、キャッチコピー（A git-like puzzle platformer）や開発中の呼び名として使う。

### 4. G.I.T.（ジー・アイ・ティー）

- 「ギット」と区別でき、英語圏での git =「間抜け」という連想も避けられる。
- 3文字を1文字ずつ見せる演出ができる（魔導書の背表紙、タイトル画面で頭文字だけ光らせる、オープニングの最後に表紙の3文字だけが光る）。
- 注意点:
  - 文字を見た人は「ギット」と読みがちなので、ピリオド付き表記とナレーションでの読み上げで補う。
  - "G.I.T." だけの検索はノイズが多い（胃腸など）。*Everetta* や展開名を併記して補う。

### 5. 提出時と公開時の使い分け

Game Off では G.I.T. 単体ではなく、展開名を併記する。審査員は短時間で多数の作品を見るため、アクロニムの仕掛けと世界観を最初の1行で伝えたい。

- 変えにくいもの: itch.io の URL スラッグ、リポジトリ名、タイトル画面のロゴ。最初から展開名つきで作っておけば作り直しが減る。
- ロゴは「G.I.T.」を大きく、展開名を小さく添える構成にすると、後の改題に移行しやすい。
- Steam のストアページは新規に作るため、正式名はその時点で決めればよい。
- タイトルを確定・変更するときは、itch.io のページ名、リポジトリの説明文、タイトル画面の3か所を同時に更新する。

## 参考: Game Off の過去の受賞作

勝っているのは、テーマの解釈がはっきりした完成度の高い小品。確認できた範囲では次のとおり（2014〜2017・2020・2023 年は未確認）。

| 年 | 総合1位 |
|---|---|
| 2018 | Singularity |
| 2019 | Sealed Bite |
| 2021 | do;MIN(0) |
| 2022 | Neon Square Resurgence |
| 2024 | Trail of Secrets |
| 2025 | Evaw（Godot 製プラットフォーマー） |

パズルプラットフォーマーに近い作品:

- **Trail of Secrets**（2024・総合1位）: パズルと驚きに満ちたプラットフォーマー。フィナーレが12種類ある。
- **Transcube**（2013・入賞）: ブロックに変身する2Dパズルプラットフォーマー。
- Evaw（2025・1位）は物理を曲げるプラットフォーマーで、パズルとは書かれていない。

2026 年の参加作に、昼夜切り替えのパズルプラットフォーマー *Double Shift*（<https://github.com/FishRaposo/double-shift>）がある。コミット／ブランチ／マージをセーブ機構にする仕組みは、過去の入賞作に同じものが見当たらない。

出典: [GitHub Game Off Archives](https://github.blog/tag/github-game-off/)
