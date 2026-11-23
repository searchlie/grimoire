shader_type canvas_item;
// criss-cross の失敗演出：斜めの縞が 2 方向から流れ込み、重なってチェック柄（ギンガム）になる。
// ruby の縞は右下がり、sapphire の縞は右上がり。重なった所は 2 色を混ぜた濃い色、
// 片方だけの所は細い縦線（織り目）、どちらもない所は地の色。

uniform vec4 ruby_color : source_color = vec4(1.0, 0.25, 0.3, 1.0);
uniform vec4 sapphire_color : source_color = vec4(0.3, 0.5, 1.0, 1.0);
uniform vec4 ground_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
// 縞の周期（px）
uniform float period = 48.0;
// 縞が流れ込んだ割合（0 → 1）。ruby は左上から、sapphire は左下から
uniform float reveal_ruby : hint_range(0.0, 1.0) = 1.0;
uniform float reveal_sapphire : hint_range(0.0, 1.0) = 1.0;
// 全体の不透明度
uniform float alpha : hint_range(0.0, 1.0) = 0.6;
// 矩形の大きさ（px）
uniform vec2 size = vec2(640.0, 352.0);

void fragment() {
	// ドット絵に合わせて 2px 単位に丸める
	vec2 p = floor(UV * size / 2.0) * 2.0;
	float u = p.x + p.y;           // 右下がりの縞の座標
	float v = p.x - p.y + size.y;  // 右上がりの縞の座標
	float span = size.x + size.y;
	bool r_band = fract(u / period) < 0.5 && u / span < reveal_ruby;
	bool s_band = fract(v / period) < 0.5 && v / span < reveal_sapphire;
	// 織り目：片色の所は 1 本おきに細線
	bool weave = mod(p.x, 4.0) < 2.0;
	vec3 c = ground_color.rgb;
	float a = 0.0;
	if (r_band && s_band) {
		c = mix(ruby_color.rgb, sapphire_color.rgb, 0.5) * 0.85;
		a = 1.0;
	} else if (r_band) {
		c = weave ? ruby_color.rgb : mix(ruby_color.rgb, ground_color.rgb, 0.5);
		a = 1.0;
	} else if (s_band) {
		c = weave ? sapphire_color.rgb : mix(sapphire_color.rgb, ground_color.rgb, 0.5);
		a = 1.0;
	} else if (reveal_ruby > 0.0 || reveal_sapphire > 0.0) {
		a = 0.5;
	}
	COLOR = vec4(c, a * alpha);
}
