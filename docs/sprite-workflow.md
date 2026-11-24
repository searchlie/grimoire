# キャラクタースプライトの作り方

デスカルテスのパジャマ姿（`assets/sprites/deathcartes_pajama.png`）と、ベッドで寝ている姿（`assets/sprites/deathcartes_bed.png`）を作った手順。ComfyUI で歩行シートを生成し、PixelSnapper で 1 コマ 32px に落とし、Aseprite で切り分けて仕上げる。

## 生成（ComfyUI）

- ワークフロー：[tools/sprites/pixelsheet_snapper.json](../tools/sprites/pixelsheet_snapper.json)（ComfyUI に保存した `pixelsheet` に、下の PixelSnapper をつないだもの。ComfyUI の画面に読み込んで使う）。
  - 本体 `flux-2-klein-base-4b-fp8.safetensors`、テキストエンコーダ `Qwen_3_4b-Q8_0.gguf`、VAE `flux2-vae.safetensors`
  - LoRA `pixel_4walk_small_flux2_klein_base_4b_v1.safetensors`（強さ 1.0）
  - 512×512、euler、20 ステップ（Flux2Scheduler）、CFG 5、ネガティブは空
- プロンプトは 4×4 のマス目で、各行が「歩き 3 コマ＋特別なポーズ 1 コマ」。

  ```
  A pixel art spritesheet of a man with a black beard wearing striped pajamas.
  The spritesheet is a 4 by 4 grid of four rows of frames - first row is 3 walking frames facing down and 1 frame both arms raised, second row is 3 walking frames facing left and 1 frame jumping left, third row is 3 walking frames facing right and 1 frame jumping right, fourth row is 3 walking frames back view facing up and 1 frame lying on floor.
  ```

- VAEDecode の後ろに **PixelSnapper**（`comfyui-spritefusion-pixel-snapper`）をつなぐ。自動設定（`pixel_size` 0、色数 16）でよい。
  - この LoRA は 512px の画像に約 4px 角のドットで描くので、出力は約 1/4、**1 コマ約 32×32px** になる。
  - 自動設定はシードごとにドットの大きさを推定するので、出力サイズが少しずれる（シード 2 は 129×129、シード 3 は 121×123）。4 で割り切れないときは `pixel_size` 4 に固定するとそろうはず（未確認）。
  - 採用したのはシード 2。

## 切り分け（Aseprite）

1. 32×32 の新しいスプライトを作り、必要なコマ数だけフレームを足す。
2. `reference` の `import` で、PixelSnapper の出力から使う範囲（例：上 2 段なら `region` 0,0,128,64）を `grid`（4 列×2 段）で読み込む。`fit` は `none`、不透明度 255 にする。
   - 読み込んだレイヤーはロックされているので、編集できるようにする。
   - 切る前に、キャラクターがマスの境目にかかっていないか確かめる（シード 2 は 32px ずつでちょうど収まった）。
3. 背景の白（`#fcfcfc`）を全フレームで透明に置き換える（`draw` の `replace`）。背景と少し違う白い点が残ることがある。
4. 向きごとにファイルを分ける（`pajama_man_front` / `pajama_man_side`）。正面向きの 4 コマを `deathcartes_pajama` にした。
5. `export` の `spritesheet`（横並び）で PNG を書き出す。

- キャラクター本体の高さは 32px のうち 24〜26px。**足元はマスの下から 2px 上**にあるので、床に置くときやコードで足元の位置を計算するときは 2px を考える（`grimoire_trap.gd` の `PAJAMA_HALF_HEIGHT` は 14）。
- 見た目の確認は `sandbox/deathcartes_lineup/deathcartes_lineup.tscn` に並べて、ほかのスプライトと比べる。

## 寝ている姿にする（deathcartes_bed）

横向きの歩き 2 コマ目を**右に 90 度回転**すると、頭が右、顔が上の仰向けになる。これをベッドに寝かせた。

- レイヤーは下から `bed` → `deathcartes` → `blanket` → `bubble`。人物を布団の下にするため `deathcartes` を `blanket` の下に置く。頭は枕より手前に描かれる。
- 寝ているフレーム（1〜7）は目を閉じた絵を 1 枚描き、リンクセルで共有する。起き上がるフレーム（8）は目を開けた絵。
- 閉じた目は、回転後の黒目（横 2px）を 1px の点にしてから 1px 右へずらし、下に 1px 足して縦 1×2 の黒い線にした。
- 人物を差し替えたら、布団の形（肩やすき間を隠す）と鼻提灯の位置（鼻先に合わせる）も直す。
- Aseprite MCP の注意：
  - `cel` の `delete` に `frames` を渡しても、今いるフレームしか消えない。1 フレームずつ消す。
  - `cel` の `link` は、今いるフレームのセルをリンク元にする。先に `frame` の `activate` でリンク元のフレームを選ぶ。
  - `frame` の `delete` の `count` は効かない。1 フレームずつ消す。

## ゲーム内の確認

- Open Godot MCP で `main/main.tscn` を起動し、`enter_room("res://levels/rooms/a/a_11.tscn", &"left")` で寝室に入る。
- ベッドは画面の中では小さいので、スクリーンショットをベッドの位置（左上 385,148 から 64×48）で切り出して拡大して見る。
- アニメーションは `Bed` ノードの `play(&"sit")` などで直接切り替えられる。罠の演出は `GrimoireTrap` の `_reflect` を呼ぶと、問いと指輪の確認を飛ばして見られる。
