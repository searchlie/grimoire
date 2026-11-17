# スチル制作の手順

オープニング（[opening.md](opening.md)）のスチルを、ComfyUI でドット絵として作る手順。スチル3（空間の城塞）の試作で決めた。

## 結論

1. **640×352（ゲーム画面と同じ）で直接生成する。**
2. **要の色を残して32色に減色する。** 格子揃え（PixelSnapper）は使わない。

縮小も格子揃えもしないので、生成した絵の形がそのまま残る。

## 環境

| 項目 | 値 |
|---|---|
| モデル | Z-Image Turbo（`z_image_turbo_bf16.safetensors`） |
| テキストエンコーダ | `qwen_3_4b.safetensors`（type `lumina2`） |
| VAE | `ae.safetensors` |
| LoRA | Pixel Art Style Lora（Z-Image Turbo 版、tarn59、Civitai モデル 1770073）<br>`models/loras/pixel_art_style_z_image_turbo.safetensors` |
| LoRA の強さ | **0.7** |
| サンプラー | Euler、`simple`、8ステップ、CFG 1 |
| サイズ | 640×352 |

ワークフローのひな形は [tools/stills/zimage_pixel_640x352.json](../tools/stills/zimage_pixel_640x352.json)（API 形式）。プロンプトとシードを書き換えて使う。

LoRA は Civitai でログインしないとダウンロードできない。配布ページの作例と同じ強さ1.0では、この環境（ComfyUI 0.45.0）だと効きすぎて絵が崩れた。0.7で作例とほぼ同じ絵になる。

## プロンプトの書き方

作例の書き方に合わせる。英語で、次の順に短い文を並べる。

```
Pixel art style.  Scene featuring <題材と細部>. The camera is <視点>. The mood is <雰囲気と色>. No characters are present; the focus is on <主題>.
```

- 先頭は `Pixel art style.`（LoRA の合図）。
- 石積みの建物などは `built of large chunky stone blocks` と書くと、細かい目地が出にくい。
- 歪みや複雑さは、具体的な形を並べると出る（塔が横や逆さに生える、ループして壁に戻る、階段が交差する、など）。
- 「入口が空を向く」のような指定は、今のところ出ていない。

- 細い塔のような形は、細部を増やす指定を足すと、横に広がったピラミッド形に戻りやすい。形は下敷きで決め、細部はプロンプトで足す。
- 左右対称になりやすく、主役は画面中央に置かれやすい（「中央からずらす」は効かない）。
- 背景はプロンプトで具体的に書かないと出ない。雲は独立した文で「空いっぱいの雲」と書くと出る。町並みは地平線に小さく並ぶだけで、存在感が出ない。

## 下敷き（img2img）

同じ建物を複数のスチルで描くとき、形をそろえるために使う。

1. 形の元になる絵から、その部分を切り出す。
2. 拡大して 640×352 のキャンバスに置き、周りは空の色を行ごとに横へ引き伸ばして埋める（雑でよい）。
3. 細部と背景を書いたプロンプトで、変化の強さ **0.6** で描き直す。0.5 では元の形に忠実すぎ、0.7 では離れる。

下敷きの平らな部分（地面など）は、0.6 ではほとんど描き込まれない。その部分だけマスクして、変化 **0.9** で描き直す（`SetLatentNoiseMask`）。守りたい部分（建物の根元など）はマスクから外し、マスクの境目はぼかす。守った範囲が周りと馴染まず、四角い跡に見えることがあるので、確認する。

### 例：スチル3

スチル7（採用版）の遠景の砦から砦を切り出して下敷きにし、次のプロンプトで変化0.6、シード55で描き直した。その後、画面下80ピクセル（砦の根元を除く）を変化0.9、シード3で描き直した。

```
Pixel art style.  Scene featuring a tall, narrow, crooked stone fortress standing alone on a rocky hill rising out of a dark forest at dusk, much taller than it is wide and strongly asymmetrical. It is a dense, jagged cluster of many thin spires of different heights, crowded together and leaning in different directions. Narrow stone bridges and walkways connect the spires at odd heights, small balconies and turrets jut out from their sides, some spires are broken or bent sharply, one spire grows sideways and another hangs upside down, crooked staircases crawl up the outer walls and end in midair, and dozens of small windows glow yellow-green at irregular spots. The whole fortress twists as if space itself were folded, and its entrance faces up at the sky. Broken stones and small ruined walls lie around its base. The sky is dramatic and full of clouds: huge billowing cloud banks pile up behind the fortress, layers of heavy clouds drift across the whole sky, their edges lit pink and violet by the last light of the setting sun, and the spires pierce through the lower clouds. A dark, dense forest of pointed pine trees and gnarled bare trees surrounds the foot of the hill and spreads across the land to the horizon, with layered rows of treetops fading into the distance. In the foreground, a winding dirt path with rocks, roots, tall dry grass and scattered broken stones leads from the bottom of the frame through the trees toward the fortress. The camera is from a low angle. The mood is lonely and eerie, with a deep blue-violet sky, glowing cloud edges and dark gray stone. No characters are present; the focus is on the crooked impossible fortress and the cloudy sky and dark forest around it.
```

当初は砦を宙に浮かせていたが、浮くかどうかが生成のたびに変わり、スチル7の遠景とそろわないのでやめた。

### 例：スチル7

プロンプトだけで生成したシード101の絵を下敷きにして、髪が風になびく指定を足し、変化0.7、シード44で描き直した。「影が本人の一歩先に落ちる」演出は、生成では出なかったので諦めた。

人物は、設定画の特徴（大きな紫のとんがり帽子、腰までの金髪、紫のワンピース、白い靴下、茶色い鞄）をプロンプトに書くだけで、かなり似た。髪は光の当て方でピンク寄りに見えるが、許容した。

### 例：スチル1

プロンプトだけで生成し、シード404を採用した。下敷きは使っていない。

### 例：スチル2

プロンプトだけで生成したシード202を下敷きにして、変化0.55、シード11で描き直した。

- 仁王立ちになりやすいので、「壁にもたれる」ポーズを指定した。
- 魔法の表現は、光る四角（何が起きているかわからない）、光の粒（画面がごちゃつく）を試し、**数本の曲線の光の軌跡**に落ち着いた。「点や粒は描かない」と明記する。
- 腕が3本になったのは、プロンプトが手に3つ以上の役目を同時に求めていたため（壁にもたれる、指を口元に、もう片方の手で物を浮かせる）。**手と足には1つずつ役目を割り当て**、左右を明記すると直った。「exactly two arms」のような指定は効かない。
- 「指を口元に当てる」は、口に物をくわえた絵になりやすいので外した。

## 減色

[tools/stills/quantize_keep_colors.py](../tools/stills/quantize_keep_colors.py) を使う。

```
python tools/stills/quantize_keep_colors.py IN.png OUT.png --colors 32
```

- 標準の方式は k-means（オクトリー法の32色から始めて調整する）。面積の小さい色も残る。スチル3の黄緑の窓も、スチル7の髪・鞄・帽子の帯・窓も、32色のまま残った。
- 普通の減色（メディアンカット）は使わない。面積の大きい空や石に色の枠を取られ、画素の少ない色が落ちる。スチル3では窓の黄緑が灰色に、スチル7では64色にしても髪が灰色になった。
- それでも落ちる色があるときは、`--keep R,G,B` でその色の近くから明るさ別に3色（`--keep-shades`）を予約できる。予約した色は k-means で動かさない。近い色が複数あると、予約がもう一方の色の画素を拾うことがある（スチル7では、窓の色を指定したのに髪の色が予約された）。
- ディザはかけない。
- 減色後は、要の色（紫、金髪、黄緑など）が残っているかを4倍に拡大して確かめる。

ComfyUI 同梱の Python（`E:\ComfyUI_windows_portable\python_embeded\python.exe`）なら、numpy と Pillow が入っている。

## 試して採らなかった方法

| 方法 | 結果 |
|---|---|
| 大きく生成して縮小する | 縮小は避けたい。ドットの大きさも揃わない |
| 1024×1024 で生成する | 一番きれいなドット絵になるが、正方形なので画面に合わない |
| 1280×704、1600×880、1024×576、768×768 | 粗い輪郭と細かい模様が混ざり、ドットの大きさが不揃いになる |
| 1024×512 | 横長では一番きれい。ただし画面に載せるには縮小が要る |
| 2048×1024 | ドット絵風の細密イラストになり、ドット絵にならない |
| PixelSnapper（格子揃え） | 元の絵に1ドットより細かい描き込みがあると、そこが潰れてざらつく。格子を固定しても改善はわずか。外壁をなめらかにすると、今度は格子の自動検出が破綻する |
| メディアンカットで減色 | 輪郭はくっきりするが、窓の黄緑や髪の色が消える |
| 最大カバー法で減色 | 門の柱が黒く潰れ、空の色も変わる |

640×352 は、学習サイズより小さいので崩れると予想していたが、実際には崩れず、ゲーム画面に合う細かさで描けた。拡大すると輪郭がぼやけているが、減色で解消できる。

## 注意

- ComfyUI の MCP の起動・再起動ツールは、この環境では別の Python で起動して落ちる。ComfyUI は `ComfyUI.lnk`（`run_nvidia_gpu_fast_fp16_accumulation.bat`）で起動する。
- PC の再起動直後は、最初の生成でモデルの読み込みに数分かかる。

## 未決事項

- 人物が複数いるスチル（2、5、6）で、[characters.md](characters.md) の設定画に似せられるか。エヴェレッタ1人のスチル7は、プロンプトだけで足りた。
- スチル4、5、6。
