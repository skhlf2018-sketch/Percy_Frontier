shader_type spatial;
// 사막 지형(세디아, 기획서 §23.1 사실적 재질): 바람결 잔물결이 덮인 모래 언덕, 마른 갈라진 땅, 자갈 깔린 바닥,
// 층층이 쌓인 사암 벼랑(바위 탁자·가장자리 둔덕), 다져진 길이 높이(결 텍스처의 A)로 자연스럽게 섞인다.
// - 모래: 바람받이 면은 잔물결이 또렷하고, 바람 그늘의 미끄럼 면은 매끈하고 조금 짙다. 가까이서는 구운 잔물결 결,
//   중간 거리는 큰 물결 줄, 멀리서는 큰 얼룩과 능선 음영만 남는다. 햇빛을 받은 모래알이 반짝인다.
// - 사암 벼랑: 삼면 투영 결(층·절리·풍화 구멍)에 세계 높이를 따르는 층 색(크림·주황·붉은 갈색)과 위에서 흘러내린 검붉은 때.
// 정점 색은 모래 바탕색(sRGB로 적은 색이라 선형으로 바꿔 쓴다. source_color 값은 엔진이 이미 바꿔 준다), CUSTOM0은 지표 비율(r 길·돌바닥, b 자갈, a 고운 모래)이다.
// 결 텍스처(DesertTextures·TerrainTextures)는 RGB에 법선, A에 높이를 담는다.
render_mode diffuse_burley;

uniform sampler2D tex_ripples : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_cracked : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_sandstone : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_grain : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_dirt : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rock : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 crest_tint : source_color = vec3(1.04, 1.0, 0.94);
uniform vec3 lee_tint : source_color = vec3(0.94, 0.86, 0.78);
uniform vec3 crack_color : source_color = vec3(0.8, 0.69, 0.55);
uniform vec3 path_color : source_color = vec3(0.62, 0.52, 0.4);
uniform vec3 gravel_color : source_color = vec3(0.52, 0.4, 0.31);
uniform vec3 rock_cream : source_color = vec3(0.84, 0.69, 0.52);
uniform vec3 rock_orange : source_color = vec3(0.78, 0.54, 0.36);
uniform vec3 rock_red : source_color = vec3(0.66, 0.42, 0.3);
uniform vec3 varnish_color : source_color = vec3(0.3, 0.19, 0.14);
uniform float rock_start = 0.34;
uniform float rock_end = 0.5;
// 바람이 불어 가는 방향(언덕 능선과 같은 축, DesertLayout.height)
uniform vec2 wind = vec2(0.82, 0.57);
// 잔물결 텍스처 한 장이 덮는 길이(미터, 물결 14줄)
uniform float ripple_tile = 4.2;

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

// 위에서 비춘 결(두 크기를 섞어 반복을 감춘다): xyz 법선(-1..1), w 높이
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
	float near = 1.0 - smoothstep(8.0, 34.0, dist);
	float detail_fade = 1.0 - smoothstep(30.0, 160.0, dist);
	float macro = vnoise(xz * 0.021) * 0.55 + vnoise(xz * 0.083 + 5.0) * 0.3 + vnoise(xz * 0.31) * 0.15;
	vec3 wn = normalize(world_normal);
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);
	vec2 wdir = normalize(wind);
	vec2 wperp = vec2(-wdir.y, wdir.x);
	// 바람 그늘(미끄럼 면): 바람이 불어 가는 쪽을 보는 비탈
	float lee = smoothstep(0.04, 0.22, dot(wn.xz, wdir)) * smoothstep(0.02, 0.12, slope);
	float road = clamp(ground.r, 0.0, 1.0);

	// --- 고운 모래 ---
	vec3 base = srgb_to_linear(COLOR.rgb);
	vec3 col = base * (0.88 + 0.22 * macro);
	// 능선 위쪽 바람받이는 햇볕에 바래 옅고, 미끄럼 면은 짙고 붉다.
	col *= mix(mix(vec3(1.0), crest_tint, smoothstep(0.0, 0.1, -dot(wn.xz, wdir)) * (1.0 - slope * 2.0)), lee_tint, lee * 0.7);
	// 모래알 결(자갈·알갱이 결 텍스처를 아주 작게)
	vec4 gr = texture(tex_grain, xz * 1.7);
	vec3 n_grain = gr.rgb * 2.0 - 1.0;
	// 잔물결: 바람에 수직으로 늘어선 줄. 큰 잡음으로 줄 방향을 조금씩 틀어 반복을 감춘다.
	vec2 ruv = vec2(dot(xz, wperp), dot(xz, wdir)) / ripple_tile;
	ruv.y += (vnoise(xz * 0.045) - 0.5) * 1.6 + (vnoise(xz * 0.17 + 9.0) - 0.5) * 0.35;
	vec4 rp = texture(tex_ripples, ruv);
	vec3 n_rip = rp.rgb * 2.0 - 1.0;
	// 잔물결 세기: 미끄럼 면·길·가파른 곳은 약하고, 바람받이 평지는 또렷하다(군데군데 바람이 지운 자리).
	float rip_amt = (1.0 - lee * 0.85) * (1.0 - road) * smoothstep(0.35, 0.05, slope) * smoothstep(0.2, 0.5, vnoise(xz * 0.06 + 3.0) + 0.25);
	vec2 d_rip = (wperp * n_rip.x + wdir * n_rip.y) * rip_amt * near * 0.8;
	// 중간 거리의 큰 물결 줄(파장 약 2m): 멀리서도 바람결이 읽힌다.
	float wave = dot(xz, wdir) * 3.0 + vnoise(xz * 0.3) * 2.4 + vnoise(xz * 0.05) * 5.0;
	float big = sin(wave);
	float big_amt = rip_amt * detail_fade * (0.25 + 0.5 * (1.0 - near));
	vec2 d_big = wdir * cos(wave) * big_amt * 0.32;
	col *= 1.0 + (rp.a - 0.5) * 0.16 * rip_amt * near + big * 0.035 * big_amt + (gr.a - 0.5) * 0.08 * near;
	vec2 d_sand = d_rip + d_big + n_grain.xy * 0.25 * near;
	float h = mix(0.55, rp.a, rip_amt * near) * 0.8 + gr.a * 0.2;
	float rough = 0.9;
	float spec = 0.32;

	// --- 마른 갈라진 땅: 언덕 사이 낮은 평지에 군데군데 ---
	float flat_low = smoothstep(0.08, 0.02, slope) * smoothstep(3.3, 2.5, world_pos.y);
	float crack_mask = flat_low * smoothstep(0.5, 0.72, vnoise(xz * 0.028 + 31.0) * 0.75 + vnoise(xz * 0.11) * 0.25) * (1.0 - road);
	vec2 d_crack = vec2(0.0);
	if (crack_mask > 0.001) {
		vec4 ck = texture(tex_cracked, xz / 3.2);
		// 모래가 금 사이를 메운다: 결 높이와 섞음 비율로 경계를 들쭉날쭉하게.
		float wc = smoothstep(0.0, 1.0, clamp(crack_mask * 1.6 + (ck.a - h) * 0.9 - 0.45, 0.0, 1.0));
		vec3 cc = crack_color * (0.62 + 0.55 * ck.a) * (0.92 + 0.16 * macro);
		col = mix(col, cc, wc);
		d_crack = (ck.rgb * 2.0 - 1.0).xy;
		d_sand = mix(d_sand, d_crack * 1.1 * detail_fade, wc);
		h = mix(h, ck.a, wc);
		rough = mix(rough, 0.96, wc);
		spec = mix(spec, 0.25, wc);
	}

	// --- 다져진 길·돌바닥 ---
	vec4 d = top(tex_dirt, xz, 0.45);
	float wr = smoothstep(0.0, 1.0, clamp(road * 1.35 + (d.w - h) * 0.55 - 0.2, 0.0, 1.0));
	col = mix(col, path_color * (0.7 + 0.5 * d.w) * (0.9 + 0.2 * macro), wr);
	d_sand = mix(d_sand, d.xy, wr);
	h = mix(h, d.w, wr);
	rough = mix(rough, 0.95, wr);

	// --- 자갈: 바위 둘레(배치의 비율)와 벼랑 밑 비탈의 부스러기, 바람에 모래가 쓸려 간 자갈 바닥 ---
	float scree = smoothstep(0.16, 0.32, slope) * smoothstep(rock_end, rock_start - 0.02, slope);
	float pavement = smoothstep(0.66, 0.82, vnoise(xz * 0.035 + 71.0)) * smoothstep(0.12, 0.03, slope) * (1.0 - flat_low);
	float gravel = clamp(ground.b * 1.2 + scree * 0.8 + pavement * 0.7, 0.0, 1.0) * (1.0 - road);
	if (gravel > 0.001) {
		vec4 g = top(tex_rock, xz, 1.3);
		vec4 pb = texture(tex_grain, xz * 0.55);
		float gh = g.w * 0.6 + pb.a * 0.4;
		float wg = smoothstep(0.0, 1.0, clamp(gravel * 1.25 + (gh - h) * 0.8 - 0.3, 0.0, 1.0));
		vec3 gc = gravel_color * (0.55 + 0.7 * gh) * (0.85 + 0.3 * vnoise(xz * 2.3));
		col = mix(col, gc, wg);
		d_sand = mix(d_sand, (g.xy + (pb.rgb * 2.0 - 1.0).xy) * 0.7, wg);
		h = mix(h, gh, wg);
		rough = mix(rough, 0.82, wg);
	}

	// 반짝이는 모래알(가까이서만): 거칠기를 낮춘 작은 점이 햇빛 쪽에서 반짝인다.
	float glint = step(0.996, hash(floor(xz * 55.0))) * (1.0 - smoothstep(4.0, 12.0, dist)) * (1.0 - road) * (1.0 - slope);
	rough = mix(rough, 0.12, glint);
	spec = mix(spec, 0.9, glint);

	// --- 사암 벼랑(삼면 투영, 층은 세계 높이를 따른다) ---
	// 바위 탁자 둘레(자갈 비율이 높은 곳)는 덜 가팔라도 바위가 드러난다.
	float rs0 = rock_start - 0.12 * ground.b;
	float rock_amt = smoothstep(rs0, rock_end - 0.1 * ground.b, slope + (macro - 0.5) * 0.12);
	vec3 final_n = normalize(wn + vec3(d_sand.x, 0.0, d_sand.y) * 0.9 * detail_fade);
	if (rock_amt > 0.001) {
		vec3 bw = pow(abs(wn), vec3(4.0));
		bw /= (bw.x + bw.y + bw.z);
		float rs = 1.0 / 3.6;
		vec4 rx = texture(tex_sandstone, vec2(world_pos.z, -world_pos.y) * rs);
		vec4 ry = texture(tex_sandstone, world_pos.xz * rs);
		vec4 rz = texture(tex_sandstone, vec2(world_pos.x, -world_pos.y) * rs);
		float rh = rx.a * bw.x + ry.a * bw.y + rz.a * bw.z;
		vec3 rnx = rx.rgb * 2.0 - 1.0;
		vec3 rny = ry.rgb * 2.0 - 1.0;
		vec3 rnz = rz.rgb * 2.0 - 1.0;
		vec3 rock_n = normalize(wn + (vec3(0.0, -rnx.y, rnx.x) * bw.x + vec3(rny.x, 0.0, rny.y) * bw.y
			+ vec3(rnz.x, -rnz.y, 0.0) * bw.z) * 1.2 * (0.4 + 0.6 * detail_fade));
		// 큰 층 색: 높이를 따라 크림·주황·붉은 갈색이 번갈아(층 경계는 잡음으로 물결친다)
		float sy = world_pos.y * 0.3 + (vnoise(xz * 0.04) - 0.5) * 0.9;
		float layer = floor(sy);
		float lt = hash(vec2(layer, 7.0));
		vec3 rc = mix(rock_orange, rock_cream, smoothstep(0.45, 0.8, lt));
		rc = mix(rc, rock_red, smoothstep(0.25, 0.0, lt));
		rc = mix(rc, srgb_to_linear(vec3(0.78, 0.6, 0.44)), 0.3 + 0.2 * vnoise(xz * 0.1 + world_pos.y * 0.2));
		rc *= 0.9 + 0.2 * smoothstep(0.0, 0.15, fract(sy)) * smoothstep(1.0, 0.85, fract(sy));
		// 위에서 흘러내린 검붉은 사막 때: 세로로 긴 얼룩
		vec2 sxz = vec2(dot(xz, vec2(0.7, 0.7)) + dot(xz, vec2(-0.7, 0.7)), 0.0);
		float streak = vnoise(vec2(sxz.x * 0.45, world_pos.y * 0.1)) * 0.7 + vnoise(vec2(sxz.x * 1.6, world_pos.y * 0.3)) * 0.3;
		float varnish = smoothstep(0.62, 0.9, streak) * 0.45 * smoothstep(0.3, 0.7, vnoise(xz * 0.03 + 13.0));
		rc = mix(rc, varnish_color, varnish);
		vec3 rock_c = rc * (0.55 + 0.6 * rh) * (0.9 + 0.2 * macro);
		// 턱(위를 보는 면)에는 모래가 쌓인다.
		float ledge = smoothstep(0.55, 0.85, wn.y + (rh - 0.5) * 0.4);
		rock_c = mix(rock_c, col, ledge);
		final_n = normalize(mix(final_n, rock_n, rock_amt));
		col = mix(col, rock_c, rock_amt);
		rough = mix(rough, 0.86, rock_amt);
		spec = mix(spec, 0.35, rock_amt);
		h = mix(h, rh, rock_amt);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = mix(0.72, 1.0, h);
	AO_LIGHT_AFFECT = 0.25;
	NORMAL = normalize((VIEW_MATRIX * vec4(final_n, 0.0)).xyz);
}
