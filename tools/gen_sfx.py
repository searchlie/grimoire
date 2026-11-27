"""ブランチ演出用の効果音を合成して assets/sfx/ に .wav で書き出す（Issue #22）。

標準ライブラリだけで動く。音を調整したいときは下の定数を変えて再実行する:
    python tools/gen_sfx.py
"""
import math
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "sfx"


def tone(freq_fn, dur, attack=0.005, release=None, vol=0.3, harmonics=(1.0, 0.0, 0.25)):
	"""freq_fn(t) で音程が変わる音。harmonics は 1・2・3 倍音の強さ（ベル寄りの柔らかい音色）"""
	n = int(RATE * dur)
	release = dur if release is None else release
	out = []
	phase = 0.0
	for i in range(n):
		t = i / RATE
		phase += 2 * math.pi * freq_fn(t) / RATE
		s = sum(h * math.sin(phase * (k + 1)) for k, h in enumerate(harmonics) if h)
		env = min(t / attack, 1.0) * max(0.0, 1.0 - (t / release)) ** 2
		out.append(s * env * vol)
	return out


def mix(*tracks, offsets=None):
	offsets = offsets or [0.0] * len(tracks)
	n = max(int(o * RATE) + len(tr) for tr, o in zip(tracks, offsets))
	buf = [0.0] * n
	for tr, o in zip(tracks, offsets):
		start = int(o * RATE)
		for i, v in enumerate(tr):
			buf[start + i] += v
	return buf


def glide(f0, f1, dur, curve=1.0):
	return lambda t: f0 + (f1 - f0) * min(t / dur, 1.0) ** curve


def write(name, samples):
	peak = max(abs(v) for v in samples) or 1.0
	scale = min(1.0, 0.9 / peak)
	with wave.open(str(OUT / name), "wb") as w:
		w.setnchannels(1)
		w.setsampwidth(2)
		w.setframerate(RATE)
		w.writeframes(b"".join(struct.pack("<h", int(v * scale * 32767)) for v in samples))
	print("wrote", OUT / name)


# 作成：1 つの音（A5）が上下 2 つ（E6 / E5）に割れて離れていく
def branch():
	d = 0.35
	up = tone(glide(880, 1319, 0.18, 0.6), d)
	down = tone(glide(880, 659, 0.18, 0.6), d)
	return mix(up, down)


# 切替：短い「ピッ・ポン」（ruby / sapphire の違いはゲーム側の pitch_scale で出す）
def switch():
	a = tone(lambda t: 784, 0.08, release=0.08, vol=0.25)
	b = tone(lambda t: 1175, 0.16, release=0.16, vol=0.25)
	return mix(a, b, offsets=[0.0, 0.05])


# マージ：上下 2 つの音が近づき、C5 と G5 の和音で止まって響く
def merge():
	d = 0.7
	hi = tone(glide(1047, 784, 0.2, 0.5), d, release=d)
	lo = tone(glide(392, 523, 0.2, 0.5), d, release=d)
	ring = tone(lambda t: 1047, d, attack=0.01, release=d, vol=0.12)
	return mix(hi, lo, ring, offsets=[0.0, 0.0, 0.2])


# 捻じれた部屋の遷移（渦巻き＋裏返し）。前半 0.45 秒は音程が上がりながら揺れが速くなる（巻き込まれる）、
# 後半は逆に下がりながら揺れが遅くなる（ほどける）
TWIST_HALF = 0.45


def twist():
	d = TWIST_HALF * 2
	n = int(RATE * d)
	buf = [0.0] * n

	# 渦の音：少しずらした 2 つの音。音程と揺れ（ビブラート）の速さが中央で最大になる
	for detune in (1.0, 1.007):
		phase = 0.0
		for i in range(n):
			t = i / RATE
			k = 1.0 - abs(t - TWIST_HALF) / TWIST_HALF  # 0 → 1（中央）→ 0
			k = max(k, 0.0)
			freq = (300 + 900 * k ** 1.5) * detune
			vib_rate = 4 + 18 * k
			freq *= 1.0 + 0.04 * math.sin(2 * math.pi * vib_rate * t)
			phase += 2 * math.pi * freq / RATE
			env = min(t / 0.05, 1.0) * (k ** 0.7 if t < TWIST_HALF else max(k, 0.0) ** 1.2)
			buf[i] += (math.sin(phase) + 0.3 * math.sin(phase * 2)) * env * 0.12

	return buf


# 重いもの（3 面の柱）が落ちた音「ドシーン⋯⋯」。太鼓のように聞こえないよう、音程のある音は短い下支えだけにし、
# 主役は音程のない衝撃（こもったノイズ）にする。そのあと地響きと、石くずがパラパラ落ちる音
def thud():
	import random
	rnd = random.Random(3)
	d = 1.0
	n = int(RATE * d)
	buf = [0.0] * n

	# 衝撃：ノイズを 2 段のローパスでこもらせた「ドスッ」。最初の一瞬は明るく、すぐ暗くなる
	lp1 = lp2 = 0.0
	for i in range(int(0.4 * RATE)):
		t = i / RATE
		a = 0.03 + 0.25 * math.exp(-t / 0.015)
		lp1 += a * (rnd.uniform(-1, 1) - lp1)
		lp2 += a * (lp1 - lp2)
		buf[i] += lp2 * min(t / 0.002, 1.0) * math.exp(-t / 0.08) * 5.0

	# 下支え：ごく短い低音（音程がはっきりしないよう、すぐ消す）
	phase = 0.0
	for i in range(int(0.2 * RATE)):
		t = i / RATE
		phase += 2 * math.pi * (45 + 40 * math.exp(-t / 0.02)) / RATE
		buf[i] += math.sin(phase) * min(t / 0.003, 1.0) * math.exp(-t / 0.06) * 0.5

	# 地響き：ごく低いノイズがゆらぎながら消えていく
	lp1 = lp2 = 0.0
	for i in range(n):
		t = i / RATE
		lp1 += 0.02 * (rnd.uniform(-1, 1) - lp1)
		lp2 += 0.02 * (lp1 - lp2)
		wobble = 1.0 + 0.3 * math.sin(2 * math.pi * 7 * t)
		env = min(t / 0.02, 1.0) * math.exp(-t / 0.22)
		buf[i] += lp2 * env * wobble * 6.0

	# 石くず：衝撃のあとに小さな粒がまばらに落ちる（だんだん小さく・まばらに）
	for _ in range(14):
		t0 = 0.05 + rnd.expovariate(1 / 0.15)
		if t0 > d - 0.1:
			continue
		start = int(t0 * RATE)
		vol = 0.25 * math.exp(-t0 / 0.25) * rnd.uniform(0.5, 1.0)
		lp = 0.0
		for j in range(int(0.02 * RATE)):
			lp += 0.4 * (rnd.uniform(-1, 1) - lp)
			if start + j < n:
				buf[start + j] += lp * math.exp(-j / RATE / 0.004) * vol

	# 軽く歪ませて（tanh）音圧を上げる
	buf = [math.tanh(v * 1.8) for v in buf]
	# 余韻の終わりを 0 に寄せて、ぷつっと切れないようにする
	fade = int(0.2 * RATE)
	for i in range(fade):
		buf[n - fade + i] *= 1.0 - i / fade
	return buf


# 鍵を拾う「チャリン」：金属っぽい高い音を 2 つ、ほんの少しずらして重ねる（倍音は整数倍からずらして鈴寄りに）
def key_pickup():
	d = 0.35
	a = tone(lambda t: 1760, d, attack=0.002, release=d, vol=0.2, harmonics=(1.0, 0.0, 0.0))
	a2 = tone(lambda t: 1760 * 2.76, d * 0.6, attack=0.002, release=d * 0.6, vol=0.08, harmonics=(1.0, 0.0, 0.0))
	b = tone(lambda t: 2349, d, attack=0.002, release=d, vol=0.2, harmonics=(1.0, 0.0, 0.0))
	b2 = tone(lambda t: 2349 * 2.76, d * 0.6, attack=0.002, release=d * 0.6, vol=0.08, harmonics=(1.0, 0.0, 0.0))
	return mix(a, a2, b, b2, offsets=[0.0, 0.0, 0.07, 0.07])


# 鍵を開ける「ガチャッ」：短いノイズのクリック 2 発（差し込む「カチ」→ 回る「ガチャ」）＋ごく短い金属の響き
def key_unlock():
	import random
	rnd = random.Random(5)
	d = 0.3
	n = int(RATE * d)
	buf = [0.0] * n

	def click(t0, dur, vol, bright):
		start = int(t0 * RATE)
		lp = 0.0
		for j in range(int(dur * RATE)):
			lp += bright * (rnd.uniform(-1, 1) - lp)
			if start + j < n:
				buf[start + j] += lp * math.exp(-j / RATE / (dur / 4)) * vol

	click(0.0, 0.03, 0.5, 0.6)
	click(0.09, 0.06, 0.9, 0.35)
	ring = tone(lambda t: 1320, 0.18, attack=0.002, release=0.18, vol=0.06, harmonics=(1.0, 0.0, 0.3))
	start = int(0.09 * RATE)
	for i, v in enumerate(ring):
		if start + i < n:
			buf[start + i] += v
	return buf


# ゴーストが砕ける「パリーン」：高い音域だけのノイズの破裂（割れる瞬間）＋ガラス片のチリチリ。
# 破片は音程を整数倍からずらした短い高音で、最初に密集し、だんだんまばらに・小さくなる
def glass_shatter():
	import random
	rnd = random.Random(11)
	d = 0.7
	n = int(RATE * d)
	buf = [0.0] * n

	# 割れる瞬間：ノイズから低域を引いて（1 次ハイパス）高い成分だけにした短い破裂
	lp = 0.0
	for i in range(int(0.12 * RATE)):
		t = i / RATE
		x = rnd.uniform(-1, 1)
		lp += 0.15 * (x - lp)
		buf[i] += (x - lp) * min(t / 0.001, 1.0) * math.exp(-t / 0.025) * 0.9

	# ガラス片：2〜7kHz の短い響き。倍音は 2.76 倍（鈴寄り）
	for k in range(40):
		t0 = rnd.expovariate(1 / 0.09) if k else 0.0
		if t0 > d - 0.15:
			continue
		f = rnd.uniform(2000, 7000)
		dec = rnd.uniform(0.02, 0.06)
		vol = 0.18 * math.exp(-t0 / 0.25) * rnd.uniform(0.4, 1.0)
		start = int(t0 * RATE)
		for j in range(int(dec * 5 * RATE)):
			t = j / RATE
			if start + j >= n:
				break
			env = min(t / 0.0005, 1.0) * math.exp(-t / dec)
			buf[start + j] += (math.sin(2 * math.pi * f * t) + 0.3 * math.sin(2 * math.pi * f * 2.76 * t)) * env * vol

	fade = int(0.15 * RATE)
	for i in range(fade):
		buf[n - fade + i] *= 1.0 - i / fade
	return buf


# 削除の溜め（Delete 長押し中にゴーストが震える）「ヴヴヴ⋯」。長さはゲーム側の DELETE_HOLD_TIME（1 秒）と揃える。
# 低いうなり（倍音の多いノコギリ波を tanh で歪ませ、小さいスピーカーでも聞こえるようにする）を
# 速い強弱の揺れで刻み、だんだん大きく・高く・揺れが速くなる
BUZZ_DUR = 1.0


def delete_buzz():
	d = BUZZ_DUR
	n = int(RATE * d)
	buf = [0.0] * n
	phase = 0.0
	for i in range(n):
		t = i / RATE
		k = t / d  # 0 → 1
		freq = 70 + 40 * k
		phase += freq / RATE
		saw = 2.0 * (phase % 1.0) - 1.0
		trem_rate = 14 + 16 * k
		trem = 0.55 + 0.45 * math.sin(2 * math.pi * trem_rate * t)
		env = min(t / 0.05, 1.0) * (0.35 + 0.65 * k ** 1.5)
		buf[i] = math.tanh(saw * 2.0) * trem * env * 0.5
	return buf


# criss-cross のマージの失敗「シャラララーン⋯」：ハープのグリッサンドのように上がるきらきらした音の連なり
# （ペンタトニックで 2 オクターブ半）→ 最後に長く伸びる和音（ベル寄りの倍音＋細かい揺れ）。
# 長さは画面のチェック柄（流れ込み 0.35 秒＋留め 0.8 秒＋消える 0.5 秒）と揃える
SPARKLE_STEP = 0.045
SPARKLE_NOTES = [523, 587, 659, 784, 880, 1047, 1175, 1319, 1568, 1760, 2093, 2349, 2637]
CHORD = [1047, 1319, 1568, 2093, 2637]
CHORD_DUR = 1.6


def criss_cross():
	tracks, offsets = [], []
	for i, f in enumerate(SPARKLE_NOTES):
		d = 0.5
		tracks.append(tone(lambda t, f=f: f, d, attack=0.002, release=d, vol=0.12, harmonics=(1.0, 0.0, 0.0)))
		offsets.append(i * SPARKLE_STEP)
		# 鈴寄りの倍音（2.76 倍）を少し
		tracks.append(tone(lambda t, f=f: f * 2.76, d * 0.4, attack=0.002, release=d * 0.4, vol=0.03, harmonics=(1.0, 0.0, 0.0)))
		offsets.append(i * SPARKLE_STEP)
	top = len(SPARKLE_NOTES) * SPARKLE_STEP
	for k, f in enumerate(CHORD):
		# 少しずつ音程をずらして重ね、ゆっくり揺れるきらめきにする
		for det in (-1.5, 1.5):
			tracks.append(tone(lambda t, f=f, det=det: f + det + 2.0 * math.sin(2 * math.pi * 5.5 * t),
				CHORD_DUR, attack=0.01, release=CHORD_DUR, vol=0.07, harmonics=(1.0, 0.0, 0.15)))
			offsets.append(top + k * 0.012)
	buf = mix(*tracks, offsets=offsets)
	fade = int(0.2 * RATE)
	n = len(buf)
	for i in range(fade):
		buf[n - fade + i] *= 1.0 - i / fade
	return buf

# コミット：カメラのシャッター（明るいノイズのカチッ 2 回、0.43 秒）
SHUTTER_CLICKS = (0.0, 0.18)
def shutter():
	import random
	rnd = random.Random(21)
	n = int(0.43 * RATE)
	buf = [0.0] * n
	for k, t0 in enumerate(SHUTTER_CLICKS):
		start = int(t0 * RATE)
		dur = 0.09 if k == 0 else 0.06
		m = int(dur * RATE)
		prev = 0.0
		for i in range(m):
			if start + i >= n:
				break
			t = i / RATE
			w = rnd.uniform(-1, 1)
			hp = w - prev  # 1 次差分で高域寄りのカシャッとしたノイズにする
			prev = w
			env = math.exp(-t / (dur * 0.25))
			# 機構の「コッ」という短い芯
			body = math.sin(2 * math.pi * 1800 * t) * math.exp(-t / 0.008)
			buf[start + i] += (0.5 * hp + 0.35 * body) * env * (1.0 if k == 0 else 0.7)
	return buf


# コンフリクト：ブザー（約 680Hz の矩形寄りの音、0.2 秒）
BUZZ_FREQ = 680
def buzzer():
	d = 0.2
	n = int(d * RATE)
	out = []
	for i in range(n):
		t = i / RATE
		s = sum(math.sin(2 * math.pi * BUZZ_FREQ * k * t) / k for k in (1, 3, 5, 7))
		env = min(t / 0.005, 1.0) * min((d - t) / 0.03, 1.0)
		out.append(math.tanh(1.5 * s) * env * 0.4)
	return out


# 巻き戻し：テープの早戻し（だんだん大きく明るくなるノイズ、0.35 秒。最後は短いフェード）
def rewind():
	import random
	rnd = random.Random(31)
	d = 0.35
	n = int(d * RATE)
	out = []
	lp = 0.0
	for i in range(n):
		t = i / RATE
		x = t / d
		# 低域通過の係数を上げていき、こもった音から明るい音へ
		a = 0.08 + 0.7 * x ** 1.5
		lp += a * (rnd.uniform(-1, 1) - lp)
		# 早戻しの「キュルキュル」：上がっていく音程を少し混ぜる
		ph = 2 * math.pi * (400 * t + 2600 * t * t)
		s = lp + 0.15 * math.sin(ph) * x
		env = min(t / 0.03, 1.0) * (0.2 + 0.8 * x) * min((d - t) / 0.04, 1.0)
		out.append(s * env)
	return out


if __name__ == "__main__":
	OUT.mkdir(parents=True, exist_ok=True)
	write("branch.wav", branch())
	write("switch.wav", switch())
	write("merge.wav", merge())
	write("twist.wav", twist())
	write("thud.wav", thud())
	write("key_pickup.wav", key_pickup())
	write("key_unlock.wav", key_unlock())
	write("glass_shatter.wav", glass_shatter())
	write("delete_buzz.wav", delete_buzz())
	write("criss_cross.wav", criss_cross())
	write("shutter.wav", shutter())
	write("buzzer.wav", buzzer())
	write("rewind.wav", rewind())
