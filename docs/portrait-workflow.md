# 顔グラ（portrait）制作の手順

水晶玉で開く balloon に出す、学院長の顔グラ（`assets/sprites/dean_portrait.png`）を作った手順。スチルから人物を切り出し、ComfyUI の i2i で顔グラ向けに描き直し、Aseprite で仕上げる。

## 仕様

- **64×64、等倍表示。** 48×48 は balloon に対して小さすぎた。
- **鼻が枠の中央（32,32）に来るようにする。**
- 背景は透明。balloon 側で濃い緑（`#2e4a3a`）の四角を敷く。
- 絵は右向きで作り、表示時に左右反転して本文の右に置く（`levels/objects/crystal_ball.gd` の `PORTRAIT` / `PORTRAIT_BG` / `PORTRAIT_GAP`）。

## 手順

1. **フル解像度の原画から切り抜く。** 172px のスチル（`assets/stills/still6.png`）ではなく、ComfyUI の出力にある 1024px の原画（`output/stills/still2v2_s6sB101_00001_.png`）を使う。
   - 鼻先を中心にした正方形で切り抜く（学院長は鼻先 (665,436) を中心に 520px 四方）。帽子が上まで入り、顔が小さくなりすぎない大きさにする。
   - 右向きになるよう左右反転し、512×512 にする。
2. **Aseprite で i2i の元画像を直す。** 頬杖の手を消して、あご・首・ローブの襟・垂れる髪を多角形で描き足す。背景（黒板、他の人物）はグレー（`#808088`）で塗る。
   - 塗りつぶし（fill）の許容幅を大きくすると、帽子の紺まで塗られる。背景は範囲を指定した多角形で塗る。
   - 雑な形でよい。i2i（強さ 0.7）が整える。
3. **i2i で描き直す。** ワークフロー：[tools/portraits/zimage_pixel_i2i_dean.json](../tools/portraits/zimage_pixel_i2i_dean.json)（Z-Image Turbo + Pixel Art Style LoRA 0.7、8 ステップ、euler / simple、cfg 1.0、**denoise 0.7**、シード 401）。元画像は ComfyUI の `input` に置き、`LoadImage` の `image` を差し替える。
   - プロンプトを9通り作り、シードは固定して比べる。
4. **64×64 に縮小する（LANCZOS）。** 512 の i2i 結果をそのまま縮める（切り抜きは 1. で済んでいる）。
5. **Aseprite で仕上げる。**
   - パレットを絵から 22 色ほど抽出し（`palette` op `extract`）、`recolor` op `snap` で全ピクセルを載せる。
   - 背景のグレーを、四隅からの fill（許容幅 0）で透明にする。PNG を開いたままのレイヤーは Background で透明にできないので、通常レイヤーに移してから行う。
   - 縮小で消えた部分（口など）を、元絵の位置を 64px の座標に直して描き足す。
6. `assets/sprites/dean_portrait.aseprite` に保存し、`dean_portrait.png` を書き出す。

## プロンプト（採用：学院長）

```
Pixel art style. Character portrait, head and shoulders of a beautiful young woman in her twenties, the youthful headmistress of a magic academy, smooth youthful skin, three-quarter view facing right, gentle closed-eye smile, calm and warm. Long eyelashes on peacefully closed eyes. Round glasses with thin bright silver rims that stand out against her skin. Simple natural face like a young scholar. Long straight silver-white hair, large dark navy wide-brimmed pointed witch hat, black high-collared robe. Plain flat solid gray background.
```

### プロンプトの注意

- **否定文を使わない。**「no makeup」「no wrinkles」のような書き方はせず、ほしい状態を肯定の形で書く（`smooth youthful skin`、`Simple natural face like a young scholar`）。
- 若く見せたいときは、年齢（`in her twenties`）と肌（`smooth youthful skin`）を書く。still6 のままだと年配に寄る。
- 閉じた目と眼鏡の縁が 64px で一体化しやすい。睫毛を長く（`Long eyelashes`）、縁を明るく細く（`thin bright silver rims that stand out against her skin`）書くと、縮めても別々に読める。
- 唇は、`natural pink lips` などと書くと色が乗る。化粧っぽさを抑えるなら、唇には触れずに顔全体を `natural` と書く。

## 第2版：Qwen AIO + Pixel Portrait LoRA（t2i、2026-11-23）

スチルを使わず、テキストだけで顔グラを作る方法。i2i 用の下ごしらえ（切り抜き、Aseprite での描き足し）が要らない。

- **ワークフロー：** [tools/portraits/qwen_aio_pixel_portrait_dean.json](../tools/portraits/qwen_aio_pixel_portrait_dean.json)（API 形式）
  - `Qwen-Rapid-AIO-NSFW-v23.safetensors`（チェックポイント）＋ [pixel_portrait_lora_v1](https://huggingface.co/svntax-dev/pixel_portrait_lora_v1-lora)（強さ 1.0）
  - ModelSamplingAuraFlow shift 3.1、512×512、4 ステップ、euler / simple、cfg 1.0
  - 512 の生出力と、nearest で 64×64 に縮めたものを両方保存する（LoRA は 512 で学習され、1/8 に縮めると粒が揃う）
- **採用：** シード 7 → [tools/portraits/dean_t2i_s7_512.png](../tools/portraits/dean_t2i_s7_512.png)。nearest で 64×64 に縮めた出力を Aseprite で開き、パレット抽出（22色）→ snap → 四隅と帽子の内側からの fill で背景を透明にして、`dean_portrait.aseprite` / `.png` を差し替えた。仕上げは手で修正する。
  - 鼻は (44,32) あたりで、仕様の「中央 (32,32)」からずれている。左へ寄せると帽子の先が欠けるので、手直しのときに決める。
- 速度：初回はモデル読み込みで数分かかる。

### プロンプト（採用）

LoRA が勧める「A portrait of [人物] with [特徴]」の形にし、要素は最低限にする。

```
A portrait of a young headmistress of a magic academy with long silver hair, round silver glasses, a navy pointed witch hat and a black high-collared robe. She is facing right with closed eyes and a calm smile.
```

### 試したこと

- **9通りのプロンプト比較（シード 42）：** 閉じ目は `closed eyes` と書いても出ないことが多い。今回の採用プロンプトのほか、背景指定を入れた案（`Plain gray background`）でも出た。`young` を外したり `neutral expression` にすると年配に寄る。背景は書かないと白やベージュになる。
- **主線を消す：** `Lineless pixel art, shapes defined only by color and shading.` で黒い主線は消えるが、主線ありの方が良かったので不採用。
- **髪型（耳を隠す、七三分け）：** `hair covering her ears` / `ears hidden` で耳は隠れる。`hanging over her ears` では隠れない。七三（`parted seventy-thirty` など）は効かず、帽子のつばで分け目も隠れる。結果が元のプロンプトより良くならなかったので、手で直す方針にした。
- **シード 1〜9 の比較：** シード 7 を採用。眼鏡が光って目が見えなくなるシードがある。

## うまくいかなかったこと

| 方法 | 結果 |
|---|---|
| 172px のスチルを切り抜いて i2i | 元の粒が粗く、i2i が元の構図（頬杖、黒板）に引っ張られた |
| 仕上げた絵を鼻中心で切り抜き直す | i2i 結果の端に絵がなく、帽子や髪が枠から欠けた。切り抜きは i2i の前に決める |
| 48×48 | balloon に対して小さすぎた |
