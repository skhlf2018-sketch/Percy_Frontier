shader_type spatial;
// 사막 지형(세디아): 고운 모래 결 위에 바람이 만든 잔물결, 다져진 길과 돌바닥, 자갈, 가파른 곳은 붉은 사암.
// 정점 색은 모래 바탕색(sRGB로 적은 색이라 선형으로 바꿔 쓴다), CUSTOM0은 지표 비율(r 길·돌바닥, b 자갈, a 고운 모래)이다.
// 결 텍스처(TerrainTextures)는 RGB에 법선, A에 높이를 담는다.
render_mode diffuse_burley;

uniform sampler2D tex_sand : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_dirt : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rock : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 rock_color : source_color = vec3(0.62, 0.42, 0.3);
uniform vec3 path_color : source_color = vec3(0.6, 0.5, 0.38);
uniform vec3 gravel_color : source_color = vec3(0.55, 0.44, 0.34);
uniform float rock_start = 0.42;
uniform float rock_end = 0.6;
uniform vec2 wind = vec2(0.82, 0.57);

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ground = CUSTOM0;
}

vec4 top(sampler2D t, vec2 xz, float s) {
	vec4 a = texture(t, xz * s);
	vec4 b = texture(t, xz * s * 0.31 + vec2(0.37, 0.71));
	vec3 na = a.rgb * 2.0 - 1.0;
	vec3 nb = b.rgb * 2.0 - 1.0;
	return vec4(normalize(vec3(na.xy + nb.xy * 0.6, na.z)), a.a * 0.65 + b.a * 0.35);
}

void fragment() {
	vec2 xz = world_pos.xz;
	float dist = length(VERTEX);
	float detail_fade = 1.0 - smoothstep(30.0, 140.0, dist);
	float macro = vnoise(xz * 0.03) * 0.6 + vnoise(xz * 0.11) * 0.4;

	// 고운 모래: 바탕색 + 결 + 큰 얼룩
	vec4 s = top(tex_sand, xz, 0.7);
	vec3 base = srgb_to_linear(COLOR.rgb);
	vec3 col = base * (0.82 + 0.3 * s.w) * (0.9 + 0.2 * macro);
	vec3 n = s.xyz;
	float h = s.w;
	float rough = 0.92;

	// 바람 잔물결: 바람 방향에 수직으로 늘어선 가는 물결(멀면 흐려진다)
	vec2 wdir = normalize(wind);
	float warp = vnoise(xz * 0.35) * 2.2;
	float wave = dot(xz, wdir) * 3.1 + warp;
	float rip = sin(wave);
	float rip_amt = 0.35 * detail_fade * ground.a;
	n = normalize(n + vec3(wdir.x, wdir.y, 0.0) * cos(wave) * rip_amt);
	col *= 1.0 + rip * 0.035 * detail_fade;

	// 다져진 길·돌바닥
	vec4 d = top(tex_dirt, xz, 0.45);
	float wr = smoothstep(0.0, 1.0, clamp(ground.r * 1.35 + (d.w - h) * 0.55 - 0.2, 0.0, 1.0));
	col = mix(col, srgb_to_linear(path_color) * (0.7 + 0.5 * d.w) * (0.9 + 0.2 * macro), wr);
	n = normalize(mix(n, d.xyz, wr));
	h = mix(h, d.w, wr);
	rough = mix(rough, 0.95, wr);

	// 자갈
	vec4 g = top(tex_rock, xz, 1.3);
	float wg = smoothstep(0.0, 1.0, clamp(ground.b * 1.2 + (g.w - h) * 0.7 - 0.25, 0.0, 1.0));
	col = mix(col, srgb_to_linear(gravel_color) * (0.6 + 0.6 * g.w), wg);
	n = normalize(mix(n, g.xyz, wg));
	rough = mix(rough, 0.9, wg);

	// 가파른 곳: 붉은 사암(삼면 투영, 가로 결)
	vec3 wn = normalize(world_normal);
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);
	float rock_amt = smoothstep(rock_start, rock_end, slope + (macro - 0.5) * 0.1);
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw /= (bw.x + bw.y + bw.z);
	vec4 rx = texture(tex_rock, world_pos.zy * 0.18);
	vec4 ry = texture(tex_rock, world_pos.xz * 0.18);
	vec4 rz = texture(tex_rock, world_pos.xy * 0.18);
	float rh = rx.a * bw.x + ry.a * bw.y + rz.a * bw.z;
	vec3 rnx = rx.rgb * 2.0 - 1.0;
	vec3 rny = ry.rgb * 2.0 - 1.0;
	vec3 rnz = rz.rgb * 2.0 - 1.0;
	vec3 rock_n = normalize(wn + (vec3(0.0, rnx.y, rnx.x) * bw.x + vec3(rny.x, 0.0, rny.y) * bw.y
		+ vec3(rnz.x, rnz.y, 0.0) * bw.z) * 1.1);
	float strata = 0.5 + 0.5 * sin(world_pos.y * 3.2 + vnoise(xz * 0.2) * 2.0);
	vec3 rock_c = srgb_to_linear(rock_color) * (0.6 + 0.5 * rh) * (0.82 + 0.3 * strata);

	vec3 ground_n = normalize(wn + vec3(n.x, 0.0, n.y) * 0.9 * detail_fade);
	vec3 final_n = normalize(mix(ground_n, rock_n, rock_amt));
	col = mix(col, rock_c, rock_amt);
	rough = mix(rough, 0.85, rock_amt);

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	AO = mix(mix(0.78, 1.0, h), mix(0.62, 1.0, rh), rock_amt);
	AO_LIGHT_AFFECT = 0.25;
	NORMAL = normalize((VIEW_MATRIX * vec4(final_n, 0.0)).xyz);
}
