shader_type spatial;
// 폭포 물줄기(3지역 베르데온 밀림 「천둥 폭포」): 위에서 아래로 흘러내리는 흰 물살 결이 겹쳐 흐르고, 양 끝은 흩어지며,
// 아래로 갈수록 물보라처럼 하얗게 부서진다. UV.x = 폭(0..1), UV.y = 위(0) → 아래(1).
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley;

uniform vec3 water_color : source_color = vec3(0.55, 0.72, 0.7);
uniform vec3 foam_color : source_color = vec3(0.95, 0.97, 0.96);
uniform float speed = 1.4;
uniform float length_m = 13.0;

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

void fragment() {
	float t = TIME * speed;
	float y = UV.y * length_m;
	// 떨어질수록 빨라진다(물살 결이 길게 늘어난다).
	float fall = y * 0.25 + y * y * 0.012;
	float n1 = vnoise(vec2(UV.x * 16.0, fall - t * 2.2));
	float n2 = vnoise(vec2(UV.x * 38.0 + 7.0, fall * 1.8 - t * 3.3));
	float n3 = vnoise(vec2(UV.x * 6.0 + 3.0, fall * 0.6 - t * 1.4));
	float streak = n1 * 0.5 + n2 * 0.3 + n3 * 0.2;
	float edge = smoothstep(0.0, 0.1 + 0.06 * n3, UV.x) * smoothstep(1.0, 0.9 - 0.06 * n3, UV.x);
	float foam = smoothstep(0.55, 1.0, UV.y);
	vec3 col = mix(water_color * 0.55, foam_color, clamp(streak * 0.85 + foam * 0.5 - 0.15, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = edge * clamp(0.45 + streak * 0.55 + foam * 0.35, 0.0, 1.0);
	ROUGHNESS = 0.25;
	SPECULAR = 0.45;
	EMISSION = foam_color * 0.05 * streak;
}
