shader_type spatial;
// 4지역 포르스 시티의 고층 건물 벽: 층과 칸마다 창이 나 있다. 낮에는 어두운 유리가 하늘을 비추고, 밤에는 창마다 불이
// 켜지거나 꺼져 있다(건물·층·칸마다 다르다). 1층은 가게 진열창이라 늘 조금 밝다.
// UV는 면을 따라 잰 m 좌표(x = 벽을 따라, y = 땅에서의 높이), UV2.x는 건물마다 다른 씨앗(0..1), UV2.y는 모양
// (0 유리 커튼월 · 1 콘크리트 창 · 2 금속 판과 띠 창). 정점 색은 벽 바탕색(sRGB). 지붕(위를 보는 면)은 콘크리트다.
// night(0 낮 .. 1 밤)는 CityDecor가 시각에 맞춰 넣는다.
render_mode diffuse_burley;

uniform float night = 0.0;
uniform sampler2D tex_detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_normal;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = srgb_to_linear(COLOR.rgb);
	float seed = UV2.x;
	float style = UV2.y;
	vec2 f = UV;
	vec3 wn = normalize(world_normal);
	float dist = length(VERTEX);
	vec4 det = texture(tex_detail, f * 0.12 + seed * 7.0);
	if (wn.y > 0.6) {
		// 지붕: 콘크리트와 얼룩
		ALBEDO = base * 0.55 * (0.8 + 0.4 * det.a);
		ROUGHNESS = 0.9;
		SPECULAR = 0.3;
	} else {
		float floor_h = style > 1.5 ? 4.2 : 3.6;
		float bay = style < 0.5 ? 2.2 : (style < 1.5 ? 3.2 : 4.0);
		vec2 cellf = f / vec2(bay, floor_h);
		vec2 cell = floor(cellf);
		vec2 l = fract(cellf);
		float win;
		if (style < 0.5) {
			// 유리 커튼월: 가는 창살만 남는다.
			win = step(0.05, l.x) * step(l.x, 0.95) * step(0.07, l.y) * step(l.y, 0.93);
		} else if (style < 1.5) {
			win = step(0.18, l.x) * step(l.x, 0.82) * step(0.25, l.y) * step(l.y, 0.82);
		} else {
			win = step(0.04, l.x) * step(l.x, 0.96) * step(0.42, l.y) * step(l.y, 0.7);
		}
		bool shop = f.y < 4.6;
		if (shop) {
			win = step(0.06, fract(f.x / 5.0)) * step(fract(f.x / 5.0), 0.94) * step(0.4, f.y) * step(f.y, 3.9);
		}
		float h = hash(cell + vec2(seed * 91.7, seed * 13.3));
		float h2 = hash(cell * 1.7 + vec2(seed * 31.1, 5.3));
		// 밤에 켜진 창: 건물마다 켜진 비율이 다르다. 낮에도 몇 개는 켜져 있다.
		float lit_share = mix(0.04, 0.18 + 0.3 * fract(seed * 13.7), night);
		float lit = step(h, lit_share) * win;
		vec3 warm = vec3(1.0, 0.72, 0.42);
		vec3 cool = vec3(0.55, 0.8, 1.0);
		vec3 pink = vec3(1.0, 0.45, 0.85);
		vec3 lamp = h2 < 0.55 ? warm : (h2 < 0.85 ? cool : pink);
		// 유리: 짙은 청회색, 하늘을 비춘다. 창마다 블라인드 높이가 조금 다르다.
		vec3 glass = vec3(0.03, 0.045, 0.06) * (0.8 + 0.5 * h2);
		vec3 wall = base * (0.72 + 0.35 * det.a) * (0.9 + 0.2 * hash(vec2(floor(f.y / floor_h), seed)));
		// 벽 아래쪽 때
		wall *= mix(0.6, 1.0, smoothstep(0.0, 6.0, f.y));
		if (style > 1.5) {
			// 금속 판의 세로 이음
			float seam = 1.0 - smoothstep(0.0, 0.03, abs(fract(f.x / 1.0) - 0.5) - 0.47);
			wall *= 1.0 - seam * 0.3;
		}
		vec3 col = mix(wall, glass, win);
		ALBEDO = col;
		ROUGHNESS = mix(style > 1.5 ? 0.45 : 0.75, 0.06, win);
		METALLIC = mix(style > 1.5 ? 0.6 : 0.0, 0.3, win);
		SPECULAR = mix(0.4, 0.9, win);
		float shop_glow = shop ? (0.3 + 0.7 * night) * win : 0.0;
		// 켜진 창: 블라인드를 반쯤 내린 창, 안쪽이 어둑한 창이 섞여 고르지 않다.
		float blind = mix(1.0, smoothstep(0.35, 0.55, l.y), step(0.55, hash(cell * 2.3 + seed)));
		float on = lit * (0.22 + 0.8 * night) * (0.45 + 0.6 * h2) * blind;
		EMISSION = lamp * (on + shop_glow * (0.6 + 0.4 * h)) * (1.0 - smoothstep(600.0, 900.0, dist) * 0.3);
	}
}
