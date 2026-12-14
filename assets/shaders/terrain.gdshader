shader_type spatial;
// 필드 지형(기획서 §23.1 사실적 재질): 풀밭·흙길·낙엽 바닥·자갈·진흙 결을 높이로 섞고, 가파른 곳은 바위를 삼면 투영으로 덮는다.
// 결 텍스처(TerrainTextures)는 RGB에 법선, A에 높이를 담는다. 정점 색은 풀밭의 바탕색(지역마다 다르다, sRGB로 적은 색이라
// 선형으로 바꿔 쓴다: 그대로 쓰면 풀밭이 허옇게 바래 보인다), CUSTOM0은 지표 종류 비율(r 흙길, g 젖은 진흙, b 낙엽 바닥, a 자갈·모래)이다.
render_mode diffuse_burley;

uniform sampler2D tex_grass : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_dirt : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rock : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_mud : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_litter : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_sand : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec3 rock_color : source_color = vec3(0.43, 0.41, 0.38);
uniform vec3 dirt_color : source_color = vec3(0.45, 0.36, 0.25);
uniform vec3 mud_color : source_color = vec3(0.21, 0.18, 0.13);
uniform vec3 litter_color : source_color = vec3(0.31, 0.24, 0.15);
uniform vec3 sand_color : source_color = vec3(0.55, 0.5, 0.41);
uniform float rock_start = 0.34;
uniform float rock_end = 0.52;
uniform float normal_strength = 1.1;
// 풀밭 바탕색의 밝기
uniform float grass_gain = 1.3;
// 화질 단계(0~3, RenderQuality가 넣는다)
global uniform float gfx_quality;

varying vec3 world_pos;
varying vec3 world_normal;
varying vec4 ground;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// 값 잡음과 그 기울기(xy = 기울기, z = 값). 먼 산의 큰 결(골짜기, 능선 주름)을 법선으로 낸다.
vec3 vnoise_d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	float v = a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y;
	vec2 g = du * (vec2(b - a, c - a) + (a - b - c + d) * u.yx);
	return vec3(g, v);
}

// 세 겹 잡음의 값과 기울기(세계 좌표 미터 단위의 기울기)
vec3 fbm_d(vec2 p, float freq) {
	vec3 sum = vec3(0.0);
	float amp = 0.5;
	float f = freq;
	for (int i = 0; i < 3; i++) {
		vec3 n = vnoise_d(p * f + float(i) * 17.3);
		sum += vec3(n.xy * f, n.z) * amp;
		f *= 2.07;
		amp *= 0.5;
	}
	return sum;
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// 자갈: 칸마다 둥근 돌 하나(칸 안에서 자리·크기·납작함이 다르다). density는 돌이 놓일 확률.
// 반환 x = 돌이 덮은 정도, yz = 돌 표면의 기울기(위쪽 투영 법선 xy), w = 돌마다 다른 밝기 난수
vec4 pebbles(vec2 p, float density) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float best = 9.0;
	vec2 best_r = vec2(0.0);
	float best_rad = 1.0;
	float best_id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 h = hash2(i + g);
			if (fract(h.x * 7.13 + h.y * 3.7) > density) {
				continue;
			}
			vec2 r = g + 0.15 + h * 0.7 - f;
			// 납작하고 비스듬히 놓인 돌
			float ang = h.y * 6.2831;
			vec2 rr = vec2(r.x * cos(ang) - r.y * sin(ang), r.x * sin(ang) + r.y * cos(ang)) * vec2(1.0, 1.0 + h.x * 0.7);
			float rad = 0.26 + 0.18 * h.x;
			float d = length(rr) / rad;
			if (d < best) {
				best = d;
				best_r = r / rad;
				best_rad = rad;
				best_id = h.y;
			}
		}
	}
	float cov = 1.0 - smoothstep(0.78, 1.0, best);
	vec2 slope = best_r * cov * 1.5;
	return vec4(cov, slope, best_id);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ground = CUSTOM0;
}

// 위에서 내려다본 투영. 두 크기로 섞어 반복 무늬를 감춘다. xyz = 결 법선(z가 위), w = 높이
vec4 top(sampler2D t, vec2 xz, float s) {
	vec4 a = texture(t, xz * s);
	vec4 b = texture(t, xz * s * 0.29 + vec2(0.37, 0.71));
	vec3 na = a.rgb * 2.0 - 1.0;
	vec3 nb = b.rgb * 2.0 - 1.0;
	return vec4(normalize(vec3(na.xy + nb.xy * 0.6, na.z)), a.a * 0.65 + b.a * 0.35);
}

// 높이 섞기: 비율이 높고 결이 높은 곳부터 위에 드러난다.
float layer(float weight, float layer_h, float base_h, float bias) {
	return smoothstep(0.0, 1.0, clamp(weight * 1.35 + (layer_h - base_h) * 0.55 - bias, 0.0, 1.0));
}

void fragment() {
	vec2 xz = world_pos.xz;
	float dist = length(VERTEX);
	float detail_fade = 1.0 - smoothstep(35.0, 150.0, dist);
	float macro = vnoise(xz * 0.035) * 0.6 + vnoise(xz * 0.13) * 0.4;

	vec4 g = top(tex_grass, xz, 0.45);
	vec4 d = top(tex_dirt, xz, 0.5);
	vec4 m = top(tex_mud, xz, 0.28);
	vec4 l = top(tex_litter, xz, 0.55);
	vec4 s = top(tex_sand, xz, 0.9);

	// 풀밭: 지역 바탕색에 결의 명암과 마른 풀 끝
	vec3 base = srgb_to_linear(COLOR.rgb);
	// 들풀은 잔디처럼 새파랗지 않다: 채도를 조금 누른다.
	base = mix(vec3(dot(base, vec3(0.2126, 0.7152, 0.0722))), base, 0.86);
	// 풀밭은 잎 사이 그늘 때문에 생각보다 어둡다(밝은 융단처럼 뜨지 않게, 결의 낮은 곳일수록 더 어둡게).
	vec3 col = base * grass_gain * 0.8 * (0.58 + 0.62 * g.w) * (0.86 + 0.28 * macro);
	// 짙고 촉촉한 풀 덩이(수 미터)와 토끼풀 같은 잔 얼룩(수십 cm): 풀밭이 한 가지 초록 융단처럼 보이지 않게
	float lush = smoothstep(0.42, 0.78, vnoise(xz * 0.055 + vec2(3.1, 7.7)) * 0.65 + vnoise(xz * 0.21 + vec2(9.0, 1.0)) * 0.35);
	col = mix(col, col * vec3(0.7, 0.84, 0.6), lush * 0.5);
	col *= 0.9 + 0.2 * vnoise(xz * 0.9 + vec2(5.0, 2.0));
	// 볕에 마른 풀 얼룩: 넓게 누렇게 바랜 곳이 섞여야 잔디밭처럼 고르게 보이지 않는다.
	float dry = smoothstep(0.42, 0.8, vnoise(xz * 0.021 + vec2(17.3, 5.1)) * 0.7 + vnoise(xz * 0.09) * 0.3);
	col = mix(col, col * vec3(1.22, 1.02, 0.62), dry * 0.5);
	col = mix(col, col * vec3(1.1, 1.04, 0.78), smoothstep(0.55, 0.92, g.w) * 0.45);
	vec3 n = g.xyz;
	float h = g.w;
	float rough = 0.93;

	// 흙길 가장자리: 잡음으로 들쭉날쭉하게(풀이 길 안으로 파고들고 흙이 풀밭으로 번진다).
	float edge_n = vnoise(xz * 1.4) * 0.6 + vnoise(xz * 4.3 + vec2(2.0, 9.0)) * 0.4;
	float road = clamp(ground.r + (edge_n - 0.5) * 1.6 * ground.r * (1.0 - ground.r), 0.0, 1.0);
	float wr = layer(road, d.w, h, 0.2);
	vec3 dirt_c = dirt_color * (0.62 + 0.58 * d.w) * (0.9 + 0.2 * macro);
	// 밟혀 다져진 바퀴 자국(길 가운데 두 줄이 조금 짙다)과 길가의 젖어 짙은 흙
	dirt_c *= 1.0 - 0.1 * smoothstep(0.75, 0.95, road) * (0.5 + 0.5 * sin(dot(xz, vec2(0.9, 0.4)) * 2.2));
	dirt_c *= 1.0 - 0.22 * wr * (1.0 - wr) * 4.0;
	col = mix(col, dirt_c, wr);
	n = normalize(mix(n, d.xyz, wr));
	h = mix(h, d.w, wr);
	rough = mix(rough, 0.96, wr);

	float wl = layer(ground.b, l.w, h, 0.15);
	vec3 litter_c = litter_color * (0.52 + 0.72 * l.w);
	litter_c = mix(litter_c, litter_c * vec3(0.78, 1.12, 0.66), vnoise(xz * 0.8) * 0.55);
	col = mix(col, litter_c, wl);
	n = normalize(mix(n, l.xyz, wl));
	h = mix(h, l.w, wl);
	rough = mix(rough, 0.9, wl);

	float ws = layer(ground.a, s.w, h, 0.15);
	col = mix(col, sand_color * (0.72 + 0.4 * s.w), ws);
	n = normalize(mix(n, s.xyz, ws));
	h = mix(h, s.w, ws);
	rough = mix(rough, 0.85, ws);

	float wm = layer(ground.g, m.w, h, 0.2);
	col = mix(col, mud_color * (0.75 + 0.45 * m.w), wm);
	// 진흙의 낮은 곳에 고인 물: 짙고 매끈하다
	float puddle = smoothstep(0.42, 0.3, m.w) * wm * ground.g;
	col *= 1.0 - puddle * 0.35;
	n = normalize(mix(mix(n, m.xyz, wm), vec3(0.0, 0.0, 1.0), puddle));
	rough = mix(mix(rough, 0.38, wm), 0.06, puddle);
	h = mix(h, m.w, wm);

	// 바위: 가파른 곳을 삼면 투영으로 덮는다.
	vec3 wn = normalize(world_normal);
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);
	float rock_amt = smoothstep(rock_start, rock_end, slope + (macro - 0.5) * 0.12 + (h - 0.5) * 0.08);
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw /= (bw.x + bw.y + bw.z);
	vec4 rx = texture(tex_rock, world_pos.zy * 0.22);
	vec4 ry = texture(tex_rock, world_pos.xz * 0.22);
	vec4 rz = texture(tex_rock, world_pos.xy * 0.22);
	float rh = rx.a * bw.x + ry.a * bw.y + rz.a * bw.z;
	vec3 rnx = rx.rgb * 2.0 - 1.0;
	vec3 rny = ry.rgb * 2.0 - 1.0;
	vec3 rnz = rz.rgb * 2.0 - 1.0;
	vec3 rock_n = normalize(wn + (vec3(0.0, rnx.y, rnx.x) * bw.x + vec3(rny.x, 0.0, rny.y) * bw.y
		+ vec3(rnz.x, rnz.y, 0.0) * bw.z) * 1.2 * (0.4 + 0.6 * detail_fade));
	float strata = vnoise(vec2(xz.x * 0.2 + xz.y * 0.2, world_pos.y * 1.3));
	vec3 rock_c = rock_color * (0.55 + 0.6 * rh) * (0.85 + 0.3 * strata);

	// 지표 결 법선(위쪽 투영: 접선 +X, 종접선 +Z)을 세계 법선으로
	vec3 ground_n = normalize(wn + vec3(n.x, 0.0, n.y) * normal_strength * detail_fade);
	vec3 final_n = normalize(mix(ground_n, rock_n, rock_amt));
	col = mix(col, rock_c, rock_amt);
	rough = mix(rough, 0.82, rock_amt);

	// --- 먼 경치(결 텍스처가 흐려지는 거리): 산비탈의 큰 결과 식생 얼룩 ---
	float far_t = smoothstep(30.0, 140.0, dist);
	if (far_t > 0.001) {
		// 큰 주름: 수 미터~수십 미터 크기의 둔덕과 골을 법선으로만 낸다(가파를수록 깊다).
		vec3 big = fbm_d(xz, 0.07);
		float relief = (0.6 + 1.6 * slope) * far_t;
		final_n = normalize(final_n - vec3(big.x, 0.0, big.y) * relief * 2.2);
		// 빗물에 깎인 골: 세로로 길게 늘어난 줄무늬. 비탈이 바라보는 축에 따라 가로 좌표를 고른다
		// (법선으로 좌표를 돌리면 등고선 같은 소용돌이 무늬가 생긴다).
		float wz = abs(wn.z) / (abs(wn.x) + abs(wn.z) + 0.0001);
		float gy = world_pos.y * 0.05;
		float gully_x = vnoise(vec2(xz.y * 0.3, gy)) * 0.65 + vnoise(vec2(xz.y * 1.0, gy * 3.0 + 9.0)) * 0.35;
		float gully_z = vnoise(vec2(xz.x * 0.3, gy + 4.0)) * 0.65 + vnoise(vec2(xz.x * 1.0, gy * 3.0 + 2.0)) * 0.35;
		float gully = mix(gully_x, gully_z, smoothstep(0.3, 0.7, wz));
		float steep = smoothstep(0.12, 0.45, slope);
		col *= mix(1.0, 0.62 + 0.7 * gully, steep * far_t);
		// 바위 띠(지층)와 드러난 바위 면: 가파른 곳에 가로로 층이 진다.
		float strata_far = smoothstep(0.35, 0.75, vnoise(vec2(world_pos.y * 0.45, (xz.x + xz.y) * 0.02)));
		float outcrop = steep * smoothstep(0.45, 0.7, big.z + slope * 0.4) * far_t;
		col = mix(col, rock_color * (0.78 + 0.22 * strata_far) * (0.7 + 0.6 * gully), outcrop * 0.85);
		// 식생 얼룩: 완만한 비탈의 짙은 덤불·숲 덩이와 볕에 바랜 풀밭
		float clump = smoothstep(0.48, 0.7, fbm_d(xz + vec2(31.0, 7.0), 0.045).z + (1.0 - slope) * 0.12);
		float veg = clump * (1.0 - outcrop) * (1.0 - steep * 0.6) * far_t;
		col = mix(col, base * vec3(0.36, 0.46, 0.28) * (0.7 + 0.45 * gully), veg * 0.85);
		rough = mix(rough, 0.95, far_t * 0.5);
	}

	// 큰 굴곡 음영(가깝고 중간 거리): 수 미터 크기의 둔덕·골을 법선으로 아주 조금 낸다(평평한 판처럼 보이지 않게).
	if (gfx_quality >= 1.0) {
		vec3 mid_relief = vnoise_d(xz * 0.16 + vec2(11.0, 3.0));
		mid_relief.xy *= 0.16;
		float mid_t = (1.0 - far_t) * (1.0 - rock_amt * 0.6);
		final_n = normalize(final_n - vec3(mid_relief.x, 0.0, mid_relief.y) * 0.22 * mid_t);
		col *= mix(1.0, 0.9 + 0.2 * mid_relief.z, mid_t * 0.6);
	}
	// 가까운 곳(보통 이상): 자갈과 잔돌. 흙길 가장자리·자갈밭·바위 밑에 많고, 풀밭에도 드문드문 보인다.
	if (gfx_quality >= 1.0 && dist < 22.0) {
		float near_p = 1.0 - smoothstep(12.0, 22.0, dist);
		// 흙길은 가장자리와 바퀴 자국 사이(길 한가운데가 아닌 곳)에 자갈이 몰리고, 군데군데 덩이로만 깔린다.
		float patch = smoothstep(0.35, 0.75, vnoise(xz * 0.35 + vec2(4.0, 9.0)));
		float edge_band = wr * (1.0 - wr) * 4.0;
		float grav = clamp((edge_band * 0.35 + wr * 0.08 + ws * 0.25 + rock_amt * 0.12 + wl * 0.06) * patch, 0.0, 0.5);
		vec4 pb = grav > 0.03 ? pebbles(xz * 5.2, grav) : vec4(0.0);
		// 높음 이상: 큰 돌을 한 겹 더
		if (gfx_quality >= 2.0 && grav > 0.03) {
			vec4 pb2 = pebbles(xz * 2.4 + vec2(7.0, 3.0), grav * 0.3);
			if (pb2.x > pb.x) {
				pb = pb2;
			}
		}
		float pc = pb.x * near_p;
		// 돌은 바위색(희끗한 회색~누런 회색), 돌마다 밝기가 다르다.
		vec3 stone = mix(dirt_color * 1.25, rock_color * 1.05, 0.35 + fract(pb.w * 5.3) * 0.4) * (0.7 + 0.4 * pb.w);
		col = mix(col, stone, pc);
		final_n = normalize(mix(final_n, normalize(wn + vec3(-pb.y, 0.0, -pb.z) * 0.8), pc));
		rough = mix(rough, 0.66, pc);
		h = mix(h, 0.9, pc);
	}
	// 가까운 곳(높음 이상): 잔결을 한 겹 더 겹쳐 발밑 땅이 뭉개지지 않게
	if (gfx_quality >= 2.0 && dist < 14.0) {
		vec4 fine = texture(tex_dirt, xz * 2.3 + vec2(0.13, 0.57));
		float near_t = 1.0 - smoothstep(6.0, 14.0, dist);
		final_n = normalize(final_n + vec3(fine.x * 2.0 - 1.0, 0.0, fine.y * 2.0 - 1.0) * 0.35 * near_t * (1.0 - rock_amt));
		col *= mix(1.0, 0.85 + 0.3 * fine.a, near_t * 0.6);
	}
	// 촉촉한 풀 덩이는 조금 매끈하다(비스듬히 보면 은은하게 반짝인다).
	rough -= 0.08 * lush * (1.0 - wr) * (1.0 - rock_amt);

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
	AO = mix(mix(mix(0.6, 1.0, h), mix(0.55, 1.0, rh), rock_amt), 1.0, far_t);
	AO_LIGHT_AFFECT = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(final_n, 0.0)).xyz);
}
