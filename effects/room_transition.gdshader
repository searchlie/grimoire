shader_type canvas_item;
// 部屋の遷移演出。画面全体を覆う ColorRect に掛け、その下に描かれた画面を加工する。
// 通常：darkness で暗転。捻じれた遷移：twist（渦巻き）と squash（左右に潰す＝裏返し）に魔法の色を乗せる

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
// 中心でのねじれ角（ラジアン）。外側ほど弱くなる
uniform float twist = 0.0;
// 横幅の倍率。1 → 0 で画面が縦の線まで潰れ、0 → 1 で開く（カードを裏返す動き）
uniform float squash = 1.0;
// 黒への暗転の量
uniform float darkness = 0.0;
// 魔法の色（紫）と、その乗り具合
uniform vec4 tint : source_color = vec4(0.75, 0.35, 1.0, 1.0);
uniform float tint_amount = 0.0;

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;  // 幅 / 高さ
	float s = max(squash, 0.001);
	vec2 p = SCREEN_UV - 0.5;
	p.x = p.x * aspect / s;
	// 渦巻き：中心ほど強くねじる
	float radius = 0.5 * aspect;
	float k = clamp(1.0 - length(p) / radius, 0.0, 1.0);
	float a = twist * k * k;
	p = vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
	p.x /= aspect;
	vec2 uv = p + 0.5;

	vec3 bg = tint.rgb * 0.12;  // 潰れた画面の外側（暗い紫）
	vec3 col = texture(screen_tex, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	// 画面が潰れた外側は背景
	float half_w = 0.5 * s;
	float dx = abs(SCREEN_UV.x - 0.5);
	if (dx > half_w) {
		col = bg;
	}
	// 魔法の色：全体を紫に寄せ、潰れた画面の縁を光らせる
	vec3 tinted = mix(col, col * tint.rgb * 1.4 + tint.rgb * 0.1, 0.6);
	col = mix(col, tinted, tint_amount);
	float edge = smoothstep(0.03, 0.0, abs(dx - half_w)) * step(squash, 0.999);
	col += tint.rgb * edge * tint_amount * 1.5;
	col = mix(col, vec3(0.0), darkness);
	COLOR = vec4(col, 1.0);
}
