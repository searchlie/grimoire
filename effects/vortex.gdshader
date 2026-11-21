shader_type canvas_item;
// 魔法の罠の渦（オープニング2枚目のスチルの緑の渦）。ColorRect に掛けて使う。
// 楕円（ノードの縦横比なり）の中に、中心へ巻き込む渦巻きの帯。色は5段階のパレットに量子化し、ドット単位で描く。

// ドット解像度（横×縦のドット数）。ColorRect の size と同じにすると 1px = 1ドット
uniform vec2 dot_resolution = vec2(32.0, 32.0);
// 渦巻きの腕の本数と、外から中心へのねじれの強さ
uniform float arms = 6.0;
uniform float twist = 20.0;
// 回転の速さ（ラジアン/秒）。負で逆回転
uniform float speed = 3.0;
// 演出の進み具合。0 で何もなし、1 で全開。半径と明るさに効く
uniform float progress : hint_range(0.0, 1.0) = 1.0;
// 暗い → 明るい の5色（still2.png から採取）
uniform vec4 c0 : source_color = vec4(0.243, 0.373, 0.243, 1.0); // #3e5f3e
uniform vec4 c1 : source_color = vec4(0.569, 0.725, 0.294, 1.0); // #91b94b
uniform vec4 c2 : source_color = vec4(0.745, 0.878, 0.427, 1.0); // #bee06d
uniform vec4 c3 : source_color = vec4(0.886, 0.961, 0.549, 1.0); // #e2f58c
uniform vec4 c4 : source_color = vec4(0.953, 0.984, 0.741, 1.0); // #f3fbbd

void fragment() {
	// UV をドット格子に丸める。ノードの size と同じ値にすると 1px = 1ドット
	vec2 dots = max(dot_resolution, vec2(1.0));
	vec2 uv = (floor(UV * dots) + 0.5) / dots;

	// 中心 0、楕円の縁で r = 1
	vec2 p = (uv - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);

	float radius = progress;
	if (r > radius) {
		discard;
	}
	float rn = r / max(radius, 0.001);

	// 渦巻きの帯：角度＋中心ほど強いねじれ − 時間
	float band = sin(a * arms + (1.0 - rn) * twist - TIME * speed) * 0.5 + 0.5;
	// 中心ほど明るい + 帯の明暗
	float v = (1.0 - rn) * 0.75 + band * 0.45;
	v *= mix(0.6, 1.0, progress);
	// 縁の1段は必ず暗い色にして輪郭を出す
	if (rn > 0.9) {
		v = min(v, 0.2);
	}

	int step = int(clamp(floor(v * 5.0), 0.0, 4.0));
	vec4 col = c0;
	if (step == 1) col = c1;
	else if (step == 2) col = c2;
	else if (step == 3) col = c3;
	else if (step == 4) col = c4;
	COLOR = col;
}
