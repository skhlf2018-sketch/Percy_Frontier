shader_type spatial;
// 바위 덩이(RockKit.boulder): 쪼개진 면이 각진 바위에 바위 결 텍스처(RGB 법선, A 높이)를 물체 공간 삼면 투영으로 입힌다.
// 정점 색 RGB = 바위 바탕색(sRGB, 선형으로 바꿔 쓴다), A = 오목한 정도(틈·밑동).
// 윗면에는 이끼가 앉고(틈에서 먼저 번진다), 옆면에는 지의류 얼룩, 땅에 닿는 밑동은 흙때가 묻어 짙다.
render_mode diffuse_burley;

uniform sampler2D rock_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_scale = 0.55;
uniform float normal_strength = 1.25;
uniform float gain = 1.15;
uniform vec3 moss_color : source_color = vec3(0.24, 0.31, 0.12);
uniform vec3 lichen_color : source_color = vec3(0.62, 0.62, 0.5);
uniform vec3 dirt_color : source_color = vec3(0.36, 0.3, 0.22);
// 화질 단계(0~3, RenderQuality가 넣는다)
global uniform float gfx_quality;

varying vec3 obj_pos;
varying vec3 obj_n;
varying vec3 world_n;
varying float inst_rnd;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash1(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash1(i), hash1(i + vec3(1, 0, 0)), u.x), mix(hash1(i + vec3(0, 1, 0)), hash1(i + vec3(1, 1, 0)), u.x), u.y);
	float b = mix(mix(hash1(i + vec3(0, 0, 1)), hash1(i + vec3(1, 0, 1)), u.x), mix(hash1(i + vec3(0, 1, 1)), hash1(i + vec3(1, 1, 1)), u.x), u.y);
	return mix(a, b, u.z);
}

void vertex() {
	obj_pos = VERTEX;
	obj_n = NORMAL;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	inst_rnd = hash1(floor(o * 3.0));
	// 바위 크기에 맞게 결이 커지지 않도록(배율이 큰 바위는 결도 같은 미터 크기로) 물체 좌표에 배율을 곱한다.
	float s = length(MODEL_MATRIX[0].xyz);
	obj_pos *= s;
}

void fragment() {
	float dist = length(VERTEX);
	float fade = 1.0 - smoothstep(25.0, 120.0, dist);
	vec3 n = normalize(obj_n);
	vec3 bw = pow(abs(n), vec3(4.0));
	bw /= bw.x + bw.y + bw.z;
	vec3 p = obj_pos * tex_scale + inst_rnd * 7.0;
	vec4 tx = texture(rock_tex, p.zy);
	vec4 ty = texture(rock_tex, p.xz);
	vec4 tz = texture(rock_tex, p.xy);
	float h = tx.a * bw.x + ty.a * bw.y + tz.a * bw.z;
	// 굵은 결 한 겹 더(큰 바위에서 같은 무늬가 되풀이되지 않게)
	vec4 big = texture(rock_tex, p.xz * 0.31 + p.y * 0.17 + vec2(0.3, 0.6));
	h = h * 0.7 + big.a * 0.3;
	vec3 nx = tx.rgb * 2.0 - 1.0;
	vec3 ny = ty.rgb * 2.0 - 1.0;
	vec3 nz = tz.rgb * 2.0 - 1.0;
	vec3 detail_n = vec3(0.0, nx.y, nx.x) * bw.x + vec3(ny.x, 0.0, ny.y) * bw.y + vec3(nz.x, nz.y, 0.0) * bw.z;
	vec3 on = normalize(n + detail_n * normal_strength * (0.35 + 0.65 * fade));
	vec3 wn = normalize(world_n);

	float cav = COLOR.a;
	vec3 base = srgb_to_linear(COLOR.rgb) * gain;
	// 결의 높낮이와 굵은 얼룩, 층진 띠
	float macro = vnoise(obj_pos * 0.9 + inst_rnd * 5.0);
	float band = smoothstep(0.35, 0.65, vnoise(vec3(obj_pos.y * 3.5, (obj_pos.x + obj_pos.z) * 0.4, inst_rnd * 9.0)));
	vec3 col = base * (0.5 + 0.62 * h) * (0.82 + 0.3 * macro) * mix(0.92, 1.06, band);
	// 쪼개진 지 얼마 안 된 면은 조금 밝고 따뜻하다(옆을 향한 넓은 면)
	col *= mix(1.0, 1.08, smoothstep(0.6, 0.9, 1.0 - abs(wn.y)) * (1.0 - cav));
	// 틈: 결의 낮은 곳과 오목한 곳이 어둡다.
	float crack = smoothstep(0.32, 0.12, h);
	col *= 1.0 - crack * 0.45;
	// 지의류: 옆면·윗면의 둥근 얼룩
	float lich_n = vnoise(obj_pos * 3.1 + vec3(inst_rnd * 11.0));
	float lichen = smoothstep(0.68, 0.76, lich_n) * smoothstep(-0.2, 0.4, wn.y) * (1.0 - crack);
	col = mix(col, lichen_color * gain * 0.55 * (0.8 + 0.4 * h), lichen * 0.6);
	// 이끼: 위를 보는 면, 틈에서 먼저 번진다.
	float moss_n = vnoise(obj_pos * 1.4 + vec3(3.0, inst_rnd * 7.0, 1.0)) * 0.7 + vnoise(obj_pos * 5.0) * 0.3;
	float moss = smoothstep(0.45, 0.85, wn.y + (moss_n - 0.5) * 0.9 + cav * 0.25 - h * 0.25);
	moss *= smoothstep(0.25, 0.55, moss_n + inst_rnd * 0.25);
	col = mix(col, moss_color * (0.6 + 0.6 * moss_n), moss * 0.9);
	// 땅에 닿는 밑동의 흙때
	float dirt = smoothstep(0.0, -0.3, obj_pos.y / max(length(MODEL_MATRIX[0].xyz), 0.01)) * 0.7;
	col = mix(col, dirt_color * (0.7 + 0.5 * h), clamp(dirt, 0.0, 1.0));
	// 이끼 낀 면은 결 법선이 무뎌진다.
	on = normalize(mix(on, n, moss * 0.6));

	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(on, 0.0))).xyz);
	ROUGHNESS = mix(mix(0.78, 0.9, crack), 0.96, moss);
	SPECULAR = 0.3;
	AO = clamp(mix(1.0, 0.6, cav * cav) * mix(0.65, 1.0, h), 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.35;
}
