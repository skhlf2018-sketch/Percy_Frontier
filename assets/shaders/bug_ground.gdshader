shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// 8지역 「에#$이21^티*&!야」의 땅: 땅이 TILE m 네모 판으로 깨져 있다(판마다 밝기가 조금씩 다르고 판 사이에 짙은 틈).
// 바탕색은 정점 색(sRGB: 회색 판·텅 빈 검은 판·마을 풀빛·오류의 방 바닥)이고, 판의 밝기와 틈은 자리로 정해 경계가 또렷하다.
// 텅 빈 판(아주 어두운 색)에는 희미한 격자선이 비친다(그림이 없는 땅). 깜빡이거나 움직이지 않는다.

uniform float tile = 8.0;
uniform float seam = 0.06;

varying vec3 world_pos;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 cell = floor(world_pos.xz / tile);
	vec2 f = fract(world_pos.xz / tile);
	vec3 base = srgb_to_linear(COLOR.rgb);
	float h = hash1(cell);
	// 판마다 밝기가 다르다(회색 판은 0.8~1.15배)
	float shade = mix(0.8, 1.15, h);
	// 판 사이 틈
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float gap = 1.0 - smoothstep(seam * 0.5, seam, edge);
	vec3 col = base * shade;
	// 텅 빈 판: 희미한 격자선(1m 간격)
	float dark = 1.0 - smoothstep(0.02, 0.06, dot(base, vec3(0.333)));
	vec2 g = fract(world_pos.xz);
	float grid = 1.0 - smoothstep(0.0, 0.04, min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y)));
	col += vec3(0.05, 0.05, 0.07) * grid * dark;
	col = mix(col, col * 0.35, gap);
	ALBEDO = col;
	ROUGHNESS = mix(0.85, 0.6, dark);
	SPECULAR = 0.3;
}
