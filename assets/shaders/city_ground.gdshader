shader_type spatial;
// 4지역 포르스 시티의 땅: 아스팔트 찻길(차선·정지선·횡단보도), 보도 블록과 연석, 광장 포석, 공원 풀밭, 야적장의 다진 흙.
// 찻길은 바둑판(PITCH마다 남북·동서로 지난다)이라 차선 무늬는 세계 좌표로 바로 그린다(CityLayout과 같은 수).
// 결 텍스처(TerrainTextures)는 RGB에 법선, A에 높이를 담는다. 정점 색은 바탕색(sRGB로 적은 색이라 선형으로 바꿔 쓴다),
// CUSTOM0은 지표 종류 비율(r 아스팔트, g 보도·포석, b 풀밭, a 다진 흙)이다. 찻길의 낮은 곳에는 물웅덩이가 반짝인다.
render_mode diffuse_burley;

uniform sampler2D tex_grass : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_dirt : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rock : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_sand : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform float pitch = 96.0;
uniform float lines = 4.0;
uniform float road_half = 7.0;
uniform float avenue_half = 10.0;
uniform vec3 asphalt_color : source_color = vec3(0.11, 0.115, 0.12);
uniform vec3 paving_color : source_color = vec3(0.52, 0.52, 0.5);
uniform vec3 dirt_color : source_color = vec3(0.3, 0.26, 0.21);
uniform vec3 line_white : source_color = vec3(0.86, 0.86, 0.82);
uniform vec3 line_yellow : source_color = vec3(0.95, 0.72, 0.15);
// 물웅덩이(0..1, 밤과 비 뒤에 많다)
uniform float wetness = 0.5;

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
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ground = CUSTOM0;
}

vec4 top(sampler2D t, vec2 xz, float s) {
	vec4 a = texture(t, xz * s);
	vec4 b = texture(t, xz * s * 0.29 + vec2(0.37, 0.71));
	vec3 na = a.rgb * 2.0 - 1.0;
	vec3 nb = b.rgb * 2.0 - 1.0;
	return vec4(normalize(vec3(na.xy + nb.xy * 0.6, na.z)), a.a * 0.65 + b.a * 0.35);
}

// 가는 선(가운데가 d = 0, 폭 w)
float stripe(float d, float w) {
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + 0.03, abs(d));
}

void fragment() {
	vec2 xz = world_pos.xz;
	float dist = length(VERTEX);
	float fade = 1.0 - smoothstep(40.0, 170.0, dist);
	float macro = vnoise(xz * 0.04) * 0.6 + vnoise(xz * 0.17) * 0.4;
	vec4 asph = top(tex_sand, xz, 0.7);
	vec4 conc = top(tex_rock, xz, 0.35);
	vec4 grs = top(tex_grass, xz, 0.45);
	vec4 drt = top(tex_dirt, xz, 0.5);
	vec3 base = srgb_to_linear(COLOR.rgb);

	// --- 아스팔트: 짙은 회색, 덧씌운 자국(조각)과 기름 얼룩 ---
	vec3 asphalt = srgb_to_linear(asphalt_color) * (0.8 + 0.45 * asph.w) * (0.85 + 0.3 * macro);
	float repair = step(0.82, hash(floor(xz / vec2(4.0, 2.5)) + vec2(3.1, 7.7)));
	asphalt *= mix(1.0, 0.75, repair);
	asphalt *= 1.0 - smoothstep(0.6, 0.85, vnoise(xz * 0.3 + 11.0)) * 0.25;

	// --- 차선 ---
	float lx = clamp(round(xz.x / pitch), -lines, lines) * pitch;
	float lz = clamp(round(xz.y / pitch), -lines, lines) * pitch;
	float dx = xz.x - lx;
	float dz = xz.y - lz;
	float hx = abs(lx) < 1.0 ? avenue_half : road_half;
	float on_ns = step(abs(dx), hx);
	float on_ew = step(abs(dz), road_half);
	float mark_w = 0.0;
	float mark_y = 0.0;
	// 남북 찻길(교차로 밖)
	float ns = on_ns * (1.0 - on_ew);
	mark_y += ns * max(stripe(dx - 0.16, 0.1), stripe(dx + 0.16, 0.1));
	mark_w += ns * stripe(abs(dx) - hx * 0.5, 0.12) * step(0.45, fract(xz.y / 6.0));
	mark_w += ns * stripe(abs(dx) - (hx - 0.45), 0.14);
	// 동서 찻길(교차로 밖)
	float ew = on_ew * (1.0 - on_ns);
	mark_y += ew * max(stripe(dz - 0.16, 0.1), stripe(dz + 0.16, 0.1));
	mark_w += ew * stripe(abs(dz) - road_half * 0.5, 0.12) * step(0.45, fract(xz.x / 6.0));
	mark_w += ew * stripe(abs(dz) - (road_half - 0.45), 0.14);
	// 횡단보도와 정지선: 교차로 바로 바깥
	float cw_ns = ns * step(road_half + 0.6, abs(dz)) * step(abs(dz), road_half + 4.2) * step(0.5, fract(dx / 1.1))
		* step(abs(dx), hx - 0.7);
	float cw_ew = ew * step(hx + 0.6, abs(dx)) * step(abs(dx), hx + 4.2) * step(0.5, fract(dz / 1.1))
		* step(abs(dz), road_half - 0.7);
	float stop_ns = ns * stripe(abs(dz) - (road_half + 5.0), 0.4) * step(0.0, -dx * sign(dz));
	float stop_ew = ew * stripe(abs(dx) - (hx + 5.0), 0.4) * step(0.0, dz * sign(dx));
	mark_w = clamp(mark_w + cw_ns + cw_ew + stop_ns + stop_ew, 0.0, 1.0);
	mark_y = clamp(mark_y, 0.0, 1.0);
	// 닳은 페인트
	float worn = 0.65 + 0.35 * vnoise(xz * 2.3);
	vec3 road_col = mix(asphalt, srgb_to_linear(line_white) * 0.85, mark_w * worn * ground.r);
	road_col = mix(road_col, srgb_to_linear(line_yellow) * 0.8, mark_y * worn * ground.r);

	// --- 보도 블록·광장 포석: 1.5m 판과 줄눈, 판마다 다른 빛, 찻길 가의 밝은 연석 ---
	vec2 tile = xz / 1.5;
	vec2 tf = fract(tile);
	float joint = 1.0 - min(smoothstep(0.0, 0.04, min(tf.x, 1.0 - tf.x)), smoothstep(0.0, 0.04, min(tf.y, 1.0 - tf.y)));
	vec3 paving = srgb_to_linear(paving_color) * (0.82 + 0.3 * hash(floor(tile))) * (0.8 + 0.35 * conc.w) * (0.9 + 0.2 * macro);
	paving *= mix(1.0, 0.55, joint * fade);
	float curb_d = min(abs(abs(dx) - hx), abs(abs(dz) - road_half));
	paving = mix(paving, srgb_to_linear(vec3(0.68, 0.68, 0.66)), (1.0 - smoothstep(0.25, 0.45, curb_d)) * (1.0 - ground.r));
	paving = mix(paving, paving * base * 2.0, 0.15);

	// --- 풀밭·흙 ---
	vec3 grass = base * (0.62 + 0.55 * grs.w) * (0.86 + 0.26 * macro);
	vec3 dirt = srgb_to_linear(dirt_color) * (0.65 + 0.55 * drt.w) * (0.85 + 0.3 * macro);
	// 야적장의 녹물 얼룩
	dirt = mix(dirt, dirt * vec3(1.3, 0.8, 0.55), smoothstep(0.55, 0.85, vnoise(xz * 0.15 + 4.0)) * 0.6);

	float total = max(ground.r + ground.g + ground.b + ground.a, 0.001);
	vec4 w = ground / total;
	vec3 col = road_col * w.r + paving * w.g + grass * w.b + dirt * w.a;
	vec3 n = asph.xyz * w.r + conc.xyz * w.g + grs.xyz * w.b + drt.xyz * w.a;
	float rough = 0.82 * w.r + 0.74 * w.g + 0.95 * w.b + 0.92 * w.a;
	// 줄눈은 오목하다(법선을 살짝 기울인다)
	n.xy += vec2(tf.x < 0.5 ? -1.0 : 1.0, tf.y < 0.5 ? -1.0 : 1.0) * joint * 0.3 * w.g;

	// --- 물웅덩이: 찻길·보도의 낮은 곳. 네온이 비친다 ---
	float puddle = smoothstep(0.66, 0.74, vnoise(xz * 0.09 + 21.0) * 0.7 + vnoise(xz * 0.6) * 0.3) * (w.r + w.g * 0.6) * wetness;
	col *= 1.0 - puddle * 0.45;
	rough = mix(rough, 0.04, puddle);
	n = normalize(mix(n, vec3(0.0, 0.0, 1.0), puddle));

	vec3 wn = normalize(world_normal);
	vec3 gn = normalize(wn + vec3(n.x, 0.0, n.y) * 0.9 * fade);
	NORMAL = normalize((VIEW_MATRIX * vec4(gn, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.4, 0.7, puddle);
}
