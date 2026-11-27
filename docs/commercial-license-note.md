# 商品化を見据えた権利まわりメモ — Game Off 2026 / grimoire

作成：2026-11-14（土）夜、phew の「Game Off の後に開発を続けて商品化してもいいの？」という質問を受けて Muse が準備。
リポジトリ版について：2026-11-15、Issue #9 の完了条件（素材ライセンスの台帳確認）がこのファイルを参照しているため `docs/` に掲載。変更があればマネージャー（Muse）が手元版と同期する。
目的：商品化するかどうかを今決めるためではなく、**公開（11/28〜29予定）までに取り返しのつかない選択をしないため**のガードレール。
決定：**2026-11-15、phew が「全権利留保でロックしていい」と承認。下記の1行は確定事項。**

## 現状（2026-11-15 確認済み）

- リポジトリ `searchlie/grimoire` は Private で、プロジェクト本体が push 済み。LICENSE ファイルはまだ無い。
- Game Off のルール上、商品化そのものは禁止されていない。公開 GitHub リポジトリは必須だが、オープンソース化は必須ではなく、ライセンスは作者が選べて権利は作者に残る（2026-11-14 の会話で公式ルールにもとづき回答済み）。
- 商品化を決定したわけではない。だから今やることは「決める」ことではなく「間違えて自分を縛らない」ことだけ。

## ロック済みの1行（2026-11-15 確定）

> **LICENSE は付けない（＝全権利留保）で公開する。商品化するかどうかは未定のまま。**

- LICENSE を付けない状態で公開しても、見られるだけで、他人に再利用の許可を与えたことにはならない。
- 逆に MIT のような許諾型ライセンスを付けて公開すると、その版のコードは誰でも再利用できる権利が残る。あとで LICENSE を消しても、その版に付いた権利は消えない。ここだけが取り返しのつかない点。
- あとで「やっぱりオープンソースでよい」と思ったら、その時点で LICENSE を足せばよい。遅らせる側は安全。

## README に貼れる一文（コピペ用）

```text
© 2026 searchlie. All rights reserved.
This repository is public as required for Game Off 2026 submission.
No license is granted to reuse, modify, or redistribute the code or assets in this repository.
```

※ README に入れるかどうかも phew の判断に任せる。入れなくても、LICENSE が無ければ権利留保の扱いは変わらない。

## 商品版を作る場合の運用（決まってからでよい）

- ジャム版のリポジトリは公開のまま残し、商品版は別の非公開リポジトリで育てる。
- ジャム版と商品版で素材の扱いが変わる可能性があるので、下の台帳を商品版の前に埋める。

## アセット台帳（商用ライセンス確認用）

| 素材 | 出どころ / URL | ライセンス | 商用可？ | 再配布可？ | 状態 |
|---|---|---|---|---|---|
| 32px タイル `terrain_32.png`（`tileset_32.tres`）・装飾 `decorations_32.png` | Pixel Frog「Kings and Pigs」 https://pixelfrog-assets.itch.io/kings-and-pigs （元のファイル名 `Terrain (32x32).png` / `Decorations (32x32).png`） | CC0 1.0 | ○ | ○ | 確認済み（2026-11-27）。作者表記は不要だがクレジットに載せる |
| フォント DotGothic16（`dot_gothic_16_regular.ttf`） | Fontworks（Google Fonts） | SIL OFL 1.1 | ○ | ○（ライセンス文を同梱） | 確認済み。`assets/fonts/OFL_dot_gothic_16.txt` を同梱 |
| フォント Righteous（`Righteous.ttf`） | Astigmatic（Google Fonts） | SIL OFL 1.1 | ○ | ○（ライセンス文を同梱） | 確認済み。`assets/fonts/OFL_righteous.txt` を同梱 |
| フォント alagard（`alagard.ttf`） | Hewett Tsoi https://www.dafont.com/alagard.font | 無料（作者メモ "Give credit if used. That's it."） | ○（制限の記載なし） | 記載なし | 確認済み。作者表記が条件 → クレジットに記載 |
| タイトルロゴの字形（`assets/title/title_logo.png`） | フォント Super Bubble（fsuarez913） https://www.dafont.com/super-bubble.font を元に Aseprite で描き起こし | 無料（作者メモ "Free for personal use & commercial use."） | ○ | `.ttf` は同梱しない | 確認済み（2026-11-27）。pngtree 由来の旧ロゴから差し替え。作り方は `assets/title/src/title_logo_notes.md` |
| Dialogue Manager（`addons/dialogue_manager/`） | Nathan Hoad | MIT（`addons/dialogue_manager/LICENSE` を同梱） | ○ | ○ | 確認済み |
| 効果音（`assets/sfx/*.wav` のうち下の 3 つ以外） | 自作（`tools/gen_sfx.py` で合成） | 自作 | ○ | ○ | 確認済み |
| 効果音 `shutter.wav`（コミット） | freesound「nikonf4」Heigh-hoo https://freesound.org/people/Heigh-hoo/sounds/16071/ （0.36 秒から 0.43 秒を切り出し、+7dB） | CC0 1.0 | ○ | ○ | 確認済み（2026-11-27）。出どころ不明の mp3 から差し替え |
| 効果音 `buzzer.wav`（コンフリクト） | freesound「acess denied buzz」Jacco18 https://freesound.org/people/Jacco18/sounds/419023/ （+17dB） | CC0 1.0 | ○ | ○ | 確認済み（2026-11-27）。出どころ不明の mp3 から差し替え |
| 効果音 `rewind.wav`（巻き戻し） | freesound「Rewind Short.wav」LuKaiX https://freesound.org/people/LuKaiX/sounds/700527/ （音程を変えずに 4 倍速） | CC0 1.0 | ○ | ○ | 確認済み（2026-11-27）。出どころ不明の mp3 から差し替え |
| 音楽（`assets/bgm/*.ogg`） | ACE-Step 1.5 で生成 | 自作（生成） | ○（自作分） | ○ | 生成モデルの規約は商品化の前に確認 |
| 自作スプライト・スチル（ComfyUI 生成分を含む） | 自作 | 自作 | ○（自作分） | ○ | 生成に使ったモデルの規約は商品化の前に確認 |

### 公開前に削除した素材（2026-11-27、Issue #9）

再配布の禁止・制限があるか、出どころが分からないため、ツリーと履歴の両方から削除した。

| 素材 | 理由 |
|---|---|
| D&K Essencials (Cave Tiles)（`caves_tile_v2.png`、Uma Alma & SOMETHING） | 改変後も再販売禁止。鍵の絵は自作に差し替え |
| Free Pixel Dungeon Tileset 32x32（`dungeon_tileset.png`、Kao と推定） | 改変後も再配布禁止。使っていた針の天井ごと削除 |
| Library of Books（`library_books_64.png`、Arijkx） | 素材のままの再配布禁止。未使用 |
| pngtree のアルファベット画像（`logo_alphabet_src.jpg`） | 規約を確認できない。ロゴは Super Bubble から作り直し |
| 効果音 mp3（`camera_shutter` / `beep` / `rewind` / `rewind_short`） | 出どころ不明 |
| `demo/` 時代の素材（`little_witch/*`、`red-riding-hood_1.png`、`enemy_crab.png`、`sea_turtle.png`、旧パスの png・ttf・mp3 など） | 出どころ不明・未使用 |

## 公開（11/28〜29）までのチェック

- [ ] LICENSE を付けていないことを公開直前に確認する
- [ ] 台帳の「使う素材」だけ商用・再配布の条件を確認する（使わない候補は確認不要）
- [ ] 履歴に秘密情報や再配布できない素材が混ざっていないことを確認する（仕様書の公開タイミングの注意と同じ）
