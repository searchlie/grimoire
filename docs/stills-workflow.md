# スチル制作の手順

オープニング（[opening.md](opening.md)）とエンディング（[ending.md](ending.md)）のスチルを、ComfyUI でドット絵として作る手順。

## 現在の方針（2026-11-19 から）

画面いっぱいの 640×352 をやめ、**正方形のスチルを画面の左に置き、右にナレーションを出す**。

1. **1024×1024 で生成する。** LoRA が 1024×1024 で学習されていて、この大きさが一番きれいなドット絵になる。モデル・LoRA・サンプラーの設定は下の「環境」と同じ（サイズだけ変える）。
2. **PixelSnapper（`comfyui-spritefusion-pixel-snapper` の `PixelSnapper` ノード）を `pixel_size` = **6.5**、色数 **32** でかける。** 出来上がりは、ほとんどの絵で 172 ドット以上になる。
   - 7.0 では 155〜169 にしかならず、172 に足りない辺を端の色で埋めると帯が目立った。
   - 16 色では、スチル7のエヴェレッタの紫が紺に落ちた（24 色でも落ちた）。32 色で戻った。
   - 自動設定（`pixel_size` = 0）は絵によって検出がばらつく（106〜223）。7枚を同じ粒で並べられないので使わない。ただし **生成した絵の粒の細かさを測るのには使える**。自動設定で 172 よりずっと小さい数値（140 前後以下）になる絵は、元の粒が粗いので、6.5 で揃えると粗く見える。シードを振って、自動設定で 165 以上になる絵を選ぶ（スチル6は 77 が 144 で粗く、101 の 174 に替えた）。
3. **172×172 の枠の中央に置く。** はみ出す辺は中央を切り抜き、足りない辺は端の色で埋める。
4. **仕上げは Aseprite で行う**（AI は Aseprite MCP 経由）。この大きさなら、部分を指定すれば1ドット単位で直せる。
   - `still4.png` のような連番の名前のファイルを開くと、Aseprite が「連番を1つのアニメーションとして読み込むか」を聞いてくる。**Skip** を選んで1枚だけ開く。読み込んでしまった場合は、保存すると連番の全ファイルに書き戻されるので、保存せず `export` の png で1フレームだけ書き出す。

### 明るい室内の人物は、アニメ調になりやすい

スチル6（明るい教室で、2人の人物に寄った絵）は、どう書いてもアニメ調の平らな塗りになった。ぶつかりそうな言葉（`blurry`、肌の質感、`close to the camera`、雰囲気）を消す引き算も、夕方やろうそくの光にする足し算も、ドット絵らしさは戻らなかった。最後は、シードを振って PixelSnapper の結果が一番ましな絵を選んだ。

### 画面での置き方

- 172×172 の枠を **2倍（344×344）** にして画面の左に置く（上下の余白 4px）。右の残り幅にナレーションを出す。
- 拡大はニアレストネイバー（プロジェクトの既定）。
- 文字は DotGothic16 の 16px（README の「フォント」）。2倍の 32px では、1行8文字ほどになり、ナレーションが入らない。
- 本番：`ui/opening/opening.tscn`（[opening-screen.md](opening-screen.md)）。

### プロンプトの注意

- **「〜を出さない」「〜は見えない」と書かない。見えているものだけを書く。** 否定の文は効かず、むしろその語が絵に出やすい。スチル1で「腰から下は穴に消えて見えない」と書いたら、9枚とも全身が描かれた。「床の穴から上半身だけが出ている」のように、見える形で書く。
- ただし「床から上半身だけが出ている」も、書き方を3通り変えて9枚試したが、全身が描かれた（人物を全身で描こうとする力が強い）。体の一部が隠れる絵は、生成で出すより、マスクを使った描き直しか Aseprite で作る。
- 人物の肌の色は、近くに強い色の光（黄緑など）を書くと引っ張られる。スチル1ではデスカルテスの肌が緑になったので、肌の色を具体的に書く（`light olive skin`）。
- 160ドット前後の正方形では、顔は数ドットしかない。ウインクのような表情は読めないので、悪戯っぽさなどは体の動き（本を掲げる、手を振る）で書く。
- 「腰から上を大きく」のような寄りの指定は効かず、全身になりやすい。

### 例：スチル1（新方針）

1. 3プロンプト×3シードを11回まわし、構図を「床の方眼の魔法陣から黒い手袋の手が伸び、その上に開いた魔導書が浮かぶ」に決めた。デスカルテスは手だけで見せる。
2. 3枚の良いところを Aseprite で切り貼りした（構図と手：AB401、本：AC401、床の方眼：AD77）。つなぎ目のうち、床の方眼が欠けた所は、方眼の繰り返し間隔で周りから写して埋めた（ComfyUI のマスク描き直しでは、マス目の大きさが合わなかった）。
3. 切り貼りした絵を6倍にして下敷きにし、**強さ0.6**、シード12で描き直した。継ぎはぎが消えて1枚の絵になる。強さ0.3では元のままで、継ぎはぎの違和感が残る。**下敷きの描き直しは強さ0.6以上で振る。**
4. 0.6で描き直すとドットが細かくなり、PixelSnapper（`pixel_size` 6）で 176×187 になった。中央を 172×172 に切り抜いた（本の上端と床の先端が少し切れる）。

ファイル：`assets/stills/still1.png`（完成）、元は `assets/stills/src/`（`still1_final.aseprite`、切り貼りの `still1_comp.aseprite` ほか）。

### 例：エンディング1（土の中で眠るデスカルテス）

当初の絵は「壁の中にいるパジャマ姿の男」。壁に埋まった絵はどの方法でも出ず、「土の中で眠る（蝉の幼虫のイメージ）」に変えて決まった。

**試して採らなかった方法**

1. **t2i で「壁から上半身が出ている」「石の中に埋まっている」と書く。** 18枚試したが、壁のくぼみに立つ、石の台の上で寝る、などになった。体の一部が隠れる絵は出ない（スチル1と同じ）。
2. **人型の穴の壁を作り、穴に男をはめる。** 「人型の穴が空いた壁」を t2i で作ると、「人はいない」と書いても穴の中に人や石像が描かれた。そのうち、男が壁と同じ面にはまった1枚を使い、次の手順を試した。
   - Aseprite で男の輪郭をなぞって、壁に穴を開ける。
   - 穴の形だけの下敷き（Aseprite で大まかに色を置く）から、i2i で男を作る。
   - 壁の下に重ねる。
   - 結果: 重ねた直後は切り抜きを貼ったように見えた。全体を i2i にかけると継ぎ目は消えたが、石が体にかぶさる部分も消え、壁に貼りついた男に戻った。
3. **男の周りに黒い隙間を作ってから i2i。** 男の形の黒い人型を一回り大きくして（Aseprite の外側の縁取りを1pxずつ15回）、男の下に敷いた。
   - 結果: 強さ0.6〜0.86のどれでも、黒い隙間は太い輪郭線（ステッカーの縁）になった。
   - 「わずかな隙間」「穴」「石畳に空いた穴に落ちた男」とプロンプトを変えても、強さ0.8では絵がほぼ変わらなかった。

**i2i の下敷きで学んだこと**

- **下敷きの色は強く残る。** 男も壁も灰色の絵を下敷きにすると、パジャマや肌の色をプロンプトに書いても、強さ0.8で灰色のままだった。色を変えたいときは、下敷きにその色を大まかに置く。
- **下敷きの顔の向きは、体の向きに合わせる。** 横向きの体に正面の顔を描くと、そのまま正面の顔になる。
- **強さ0.9では、下敷きの輪郭から外れる**（体が画面いっぱいに大きくなった）。輪郭を保つなら0.8〜0.85まで。
- プロンプトで色を指定するときは、他の部分の色（「灰色の石」「灰色の光」など）とぶつからないか見直す。

**採用した手順**

1. t2i（3プロンプト×3シード）で、「画面いっぱいの焦げ茶の土の断面、蝉の幼虫のように土の空洞で眠るパジャマの男」を作った。空や地上の語は書かない。
2. 根とミミズ・甲虫を足したプロンプトの、シード401（C401）を選んだ。
3. Aseprite で、空洞のうち男より上の部分を周りの土の色で塗りつぶし、空洞を体ぎりぎりまで狭めた（体の輪郭から約15px残す）。
4. その絵を下敷きにして i2i。強さ0.6/0.7/0.8×シード3つを比べたあと、強さ0.7でシードを9つ試し、**シード101** を採用した。塗った四角い跡は i2i で消えた。
5. PixelSnapper（32色）。元の粒が粗く（自動設定で151）、`pixel_size` 6.5 では 157×154、6.0 でも 164×157 で 172 に届かなかった。**5.9 で 200×205** になり、中央を 172×172 に切り抜いた（四隅の根と右下の甲虫が少し切れる）。

```
Pixel art style.  The whole picture is filled edge to edge with dark brown earth. Scene featuring a close cross-section view of soil with a thin middle-aged man with warm light olive skin, messy jet-black hair and a short jet-black beard, wearing white pajamas with light blue vertical stripes, curled up on his side, fast asleep with his eyes closed and a peaceful sleeping face, sleeping in the soil like a cicada nymph, packed into a tight hollow of earth that fits his body exactly, the packed soil pressing close around him with only a thin gap. Tangled roots hang from the top of the picture, a beetle crawls through the soil nearby. The camera faces the cut soil from the side. The mood is cozy and absurd.
```

ファイル: `assets/stills/ending1.png`（完成）。元は `assets/stills/src/ending1/`。
- `ending1_d70_s101_raw.png`: 採用した i2i の出力
- `soil_C401_fill.aseprite`: 空洞を塗った下敷き
- `ending1_comp.aseprite` ほか: 採らなかった壁の方法

### 例：エンディング2（ケーキを食べるエヴェレッタと学院長）

スチル6と同じく、人物は設定画の特徴をプロンプトに書くだけで似た。明るい室内はアニメ調になりやすいので、光は夕方・ろうそく・ランプにした。

1. 場面を9通り（シード401固定）試し、エヴェレッタに寄って、肩の後ろに学院長が立つ構図（無地の背景）を選んだ。
   - 学院長に白いひげが生えることがある（9枚中3枚）。
   - 学院長が2人になることがある。
2. 選んだ絵をもとに、改善点を1つずつ足した9通りを試した。
   - 「フォークで食べる」は効いた。
   - **拍手は、「palms apart in mid-clap」と書いても、9枚とも手を合わせた形になった。**
   - 「頬に少しクリーム」を足した版（シード401）を採用した。
3. PixelSnapper（`pixel_size` 6.5、32色）で 177×178 になり、中央を 172×172 に切り抜いた。

```
Pixel art style.  Scene featuring a close medium shot of a small young witch girl with an oversized purple pointed hat with a very wide brim, a bent tip and a gold buckle, long bright golden-yellow blonde hair down to her waist, clearly different from the old witch's white hair, and a purple dress with puffy long sleeves and a big collar, sitting at a table and eating a big round strawberry shortcake with white cream with a fork, eyes closed in bliss. Just behind her shoulder stands a tall, thin old witch with a dark navy wizard hat with an extremely wide brim and a bent tip, round silver glasses, long straight white hair down to her waist and a floor-length dark navy robe with silver trim, clapping her hands together with her palms apart in mid-clap, a proud, gentle smile. A tiny bit of white cream is on the girl's cheek. The camera is at eye level. The mood is sweet and funny, soft warm lamplight.
```

ファイル: `assets/stills/ending2.png`（完成）。元は `assets/stills/src/ending2/ending2_E401_raw.png`。

### 仕上げの手直し

PixelSnapper 後の細部（顔、手など）の手直しは、ユーザーが Aseprite で行う。

### 旧方針から変わること

- 640×352 用に書いたプロンプトは、そのまま使える。ただし構図は正方形になる。
- 下の「試して採らなかった方法」で PixelSnapper を不採用にしたのは、640×352 などの絵で細かい描き込みが潰れたため。1024×1024 では潰れが目立たなかった。

---

以下は旧方針（640×352 で直接生成し、減色だけで仕上げる）。プロンプトの書き方・下敷き・各スチルの詰め方は今も参考になる。

## 結論（旧方針）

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

### 例：スチル4

下敷きは使わず、プロンプトだけで生成した。シード401を採用した。

詰め方は、**3つのプロンプト × 3つのシード（401、12、77）の9枚を並べて比べ、選んだ1枚のプロンプトをもとに、次の9枚で別の点を直す**、を繰り返した。シードだけを変えても絵の方向は変わらないので、プロンプトを変える。減色は、採用する絵が決まってからにする。

**「プロンプト9通り」と指定されたときは、シードを401に固定して、9つの別々のプロンプトで9枚を作る。** 3プロンプト×3シードにするのは、プロンプトの数を指定されないとき（「9枚試して」など）だけ。

1. 構図を4通り試し、学院長の肩越しに2つの台座を見る構図に決めた。顔は見えなくてよい。
2. 鎖を強調するため、「何重にも巻いた鎖と大きな南京錠」と書いた。鎖は出たが、本が大きく、学院長が小さくなった。
3. 本を「小さく薄い本、台座の上面よりずっと小さい」と書き、学院長を「画面の右3分の1を上から下まで占める、帽子の先が画面の上で切れる」と書いた。これで大きさの釣り合いが取れた。見上げる構図にすると、かえって引きの絵になり、人物が小さくなった。

```
Pixel art style.  Scene featuring a secret vault deep beneath a magic academy. In the middle distance, two ornate stone altars stand side by side on a raised dais, small in the frame. The left altar is empty: a clean rectangular outline in the dust shows where a book once lay, and torn seal paper and snapped chains hang from its edges. On the right altar lies a small, slim old book with a little golden clock on its cover, much smaller than the altar top, tightly wrapped again and again by heavy iron chains crossing over it, with an iron padlock hanging at the front, a soft blue-white light leaking between the links. In the right foreground, very close to the camera, stands a tall, thin old witch with a dark navy wizard hat with an extremely wide brim and a bent tip, round silver glasses, long straight white hair down to her waist and a floor-length dark navy robe with silver trim, holding a tall silver staff with a ring-shaped tip in her right hand, seen from behind. She is large in the frame, filling the right third of the picture from the top edge to the bottom edge, her hat tip cut off by the top of the frame. Her left hand is raised to her chin as she stares at the empty altar. The camera is over her shoulder. The mood is quiet and ominous, lit only by the cold glow of the sealed book, with long shadows on gray stone.
```

### 例：スチル5

スチル4と同じ詰め方（3プロンプト×3シード）で、プロンプトだけで生成した。シード401を採用した。

1. 構図を3通り試し、床に魔法陣のある円形の広間を高い位置から見下ろす構図に決めた。
2. 台座をなくし（`There is no pedestal and no altar.`）、本を宙に浮かせた。
3. 倒れた魔女が円陣の周りに放射状に並び、対称すぎて不自然だった。「円形にも等間隔にも並ばない」と書くだけでは、シードによって放射状に戻る（シード77は、どのプロンプトでも円形に並んだ）。**1人ずつ違う状態**（壁へ這って逃げる、座り込んで頭を抱える、うつ伏せ、仰向けで大の字）を書くと、並びが崩れた。
4. 「吐く」「痙攣する」「目を回す」は、どう書いても絵にほとんど出なかった。

```
Pixel art style.  Scene featuring a round underground hall beneath a magic academy with a large magic circle carved into the floor, seen from a high angle looking down. There is no pedestal and no altar. In the center of the circle, an ancient book with a golden clock on its cover floats open in mid-air, high above the floor, its pages fluttering, blazing with a strong blue-white light; broken chains and a padlock lie on the floor beneath it. Young witches in pointed hats and dark academy robes are in disorder all over the floor, each in a different state: one crawls on her hands and knees away from the light toward the wall, one sits on the floor holding her dizzy head, one lies face down with her hat squashed beside her, one has fainted sprawled on her back with her arms flung wide. They are at random places and odd angles, some close together and some far apart. At the edge of the circle stands a tall, thin old witch with a dark navy wizard hat with an extremely wide brim and a bent tip, round silver glasses, long straight white hair down to her waist and a floor-length dark navy robe with silver trim, holding a tall silver staff with a ring-shaped tip in her right hand, looking down at them with a puzzled face, one hand raised to her cheek. The camera is high, looking down at the whole circle. The mood is eerie and confused, dark blue stone and a blinding blue-white light at the center.
```

### 例：スチル6

3プロンプト×3シードで詰め、最後に同じプロンプトでシードを9つ試した。シード89を採用した。人物が2人いても、設定画の特徴を書くだけでかなり似た。

1. 窓の外の歪んだ砦は、何度書いても普通のお城になったので諦めた。窓は小さくし、朝の太陽と町並みにした。
2. 成績簿を教卓に置くと、他の机にもノートが出て違和感があった。エヴェレッタの机だけに置き、**「他の机には何もない」と明記**すると、他の机に物が出なくなった。
3. 学院長の杖が宙に浮いて不自然だったので外した。**「杖を持たない」とも書かず、杖という語を一切使わない**ようにした。
4. エヴェレッタの髪が、シードによって学院長と同じ白っぽい色になった。「明るい金色の髪、老魔女の白い髪とはっきり違う色」と書くと、金髪で安定した。
5. 学院長を少女の方に向けるには、「机の横から身をかがめて、寝顔をのぞき込む」と動きで書くのが効いた。

減色では、ノートの赤い×が茶色にぼけたので、`--keep 235,79,70 --keep-radius 20` で赤を予約した。半径を広げると、机の木の色が予約された。

朝の明るい色にすると、絵柄がドット絵からアニメ調に寄る。夕方の版のほうがドット絵らしかった。

```
Pixel art style.  Scene featuring a classroom in an old magic academy after lessons, with rows of wooden desks, a blackboard covered in chalk magic circles, shelves of books and bright morning light. In the middle of the room sits a small young witch girl with an oversized purple pointed hat with a very wide brim, a bent tip and a gold buckle, long bright golden-yellow blonde hair down to her waist, and a purple dress with puffy long sleeves and a big collar. She is fast asleep, slumped forward over her desk with her head resting on her folded arms, her hat tilted crooked. Behind her stands a tall, thin old witch with a dark navy wizard hat with an extremely wide brim and a bent tip, round silver glasses, long straight white hair down to her waist and a floor-length dark navy robe with silver trim. Standing right beside the girl's desk and facing her, she bends forward at the waist to peer down at the sleeping girl's face from close up, both arms crossed behind her back, with a puzzled, curious face. Under her folded arms, on her own desk, lies an open notebook whose pages are covered with big red X marks. All the other desks in the room are completely bare and empty, with nothing on them. In the back wall, a small window, only a little wider than a person, shows a bright morning sky with a rising sun and the red tiled rooftops of a peaceful town. The camera is at eye level, a wide shot from the side. The mood is quiet and gently funny, soft bright morning sunlight and pale shadows.
```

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

- なし。スチル1〜7はすべて確定した。人物が複数いるスチル（2、5、6）も、[characters.md](characters.md) の設定画の特徴をプロンプトに書くだけで足りた。
