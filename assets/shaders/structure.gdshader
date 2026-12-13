shader_type spatial;
// 구조물(집, 목책, 다리, 탑, 잔해) 재질(기획서 §23.1 사실적 재질): 정점 색(sRGB로 적은 색이라 선형으로 바꿔 쓴다)에
// 결 텍스처(RGB 법선, A 높이)를 입힌다. 높이가 낮은 곳(줄눈, 나뭇결 골, 너와 아래)은 어둡고 거칠다.
// 세계 좌표 잡음으로 때·물얼룩을 넣고, 땅 가까운 아랫단은 흙이 튀어 어둡게, 위를 보는 면에는 이끼가 낀다.
render_mode diffuse_burley;

uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
// 색 얼룩(곱하는 색, detail과 같은 UV). 주지 않으면 흰색이라 바뀌지 않는다(돌 쌓기의 돌마다 다른 빛).
uniform sampler2D tone : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
// 텍스처 한 장이 덮는 길이(미터)
uniform float tile_m = 1.0;
uniform float normal_depth = 1.0;
// 높이(A)에 따른 명암 폭
uniform float height_shade = 0.45;
uniform float roughness_base = 0.85;
uniform float metallic_base = 0.0;
uniform float grime = 0.3;
uniform float moss = 0.0;
uniform vec3 moss_color : source_color = vec3(0.24, 0.29, 0.12);
uniform vec3 grime_color : source_color = vec3(0.3, 0.26, 0.2);
// 모래(사막의 구조물): 위를 보는 면의 홈과 땅 가까운 아랫단에 바람에 날린 모래가 쌓인다. 0이면 쓰지 않는다.
uniform float sand = 0.0;
uniform vec3 sand_color : source_color = vec3(0.86, 0.72, 0.52);
// 땅 높이(인스턴스마다 다르다). 매우 낮으면 흙 튐을 쓰지 않는다.
instance uniform float ground_y = -1000.0;

varying vec3 wpos;
varying vec3 wnrm;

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
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = UV / tile_m;
	vec4 t = texture(detail, uv);
	// 멀리서 반복 무늬가 드러나지 않게 큰 크기로 한 번 더 비춰 명암만 섞는다.
	float big = texture(detail, uv * 0.23 + vec2(0.37, 0.11)).a;
	float h = t.a;
	vec3 base = srgb_to_linear(COLOR.rgb);
	vec3 col = base * texture(tone, uv).rgb * mix(1.0 - height_shade, 1.0, h) * (0.92 + 0.16 * big);

	// 때와 물얼룩: 세로로 흘러내린 자국이 섞인 큰 얼룩
	vec2 gp = vec2(wpos.x + wpos.z, wpos.y * 0.35);
	float stain = vnoise(gp * 0.9) * 0.6 + vnoise(gp * 3.1 + 7.0) * 0.4;
	float streak = vnoise(vec2((wpos.x - wpos.z) * 6.0, wpos.y * 0.6));
	float g = clamp(smoothstep(0.45, 0.85, stain) * 0.7 + smoothstep(0.6, 0.95, streak) * 0.3, 0.0, 1.0) * grime;
	col = mix(col, col * grime_color * 1.6, g);
	// 땅 가까운 아랫단: 흙이 튀어 어둡다.
	float splash = (1.0 - smoothstep(0.0, 0.7 + 0.3 * stain, wpos.y - ground_y)) * step(-999.0, ground_y);
	col = mix(col, col * vec3(0.55, 0.48, 0.4), splash * 0.75);
	// 이끼: 위를 보는 면과 그늘진 홈에 낀다.
	float up = smoothstep(0.25, 0.85, wnrm.y);
	float m = moss * clamp(up * smoothstep(0.35, 0.7, vnoise(wpos.xz * 0.7) * 0.7 + (1.0 - h) * 0.5), 0.0, 1.0);
	col = mix(col, moss_color * (0.7 + 0.5 * h), m);
	// 모래: 위를 보는 면의 낮은 홈에 고이고, 아랫단은 바람에 날려 쌓인 모래에 묻힌다.
	float sd = 0.0;
	if (sand > 0.0) {
		float sup = smoothstep(0.45, 0.9, wnrm.y) * smoothstep(0.35, 0.75, vnoise(wpos.xz * 1.7) * 0.55 + (1.0 - h) * 0.65);
		float drift = (1.0 - smoothstep(0.0, 0.25 + 0.55 * stain, wpos.y - ground_y)) * step(-999.0, ground_y);
		sd = clamp(max(sup, drift) * sand, 0.0, 1.0);
		col = mix(col, sand_color * (0.85 + 0.25 * h), sd);
	}

	// 모서리 닳음: 면이 꺾이는 곳(법선이 화소 사이에서 크게 바뀌는 곳)은 닳아 밝고 매끈하다.
	float curv = length(fwidth(wnrm)) / max(length(fwidth(wpos)), 0.0005);
	float wear = smoothstep(1.5, 6.0, curv) * (1.0 - g) * (1.0 - m) * (1.0 - sd) * 0.45;
	col = mix(col, col * 1.35 + vec3(0.015), wear);

	ALBEDO = col;
	NORMAL_MAP = t.rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = clamp(roughness_base + (1.0 - h) * 0.1 + g * 0.05 - m * 0.05 + sd * 0.08 - wear * 0.2, 0.0, 1.0);
	METALLIC = metallic_base * (1.0 - g * 0.6);
	SPECULAR = 0.4;
	AO = mix(0.55, 1.0, h);
	AO_LIGHT_AFFECT = 0.25;
}
