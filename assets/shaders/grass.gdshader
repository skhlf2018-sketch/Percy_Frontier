shader_type spatial;
// 풀잎 묶음: 양면으로 그리고, 끝으로 갈수록 밝아지며 바람에 흔들린다(정점 색 알파 = 흔들림 정도).
// 정점 색은 sRGB로 적은 땅색이라 선형으로 바꿔 쓴다(지형 셰이더와 같은 밝기).
// 법선은 위쪽을 바탕으로 잎이 바라보는 쪽을 조금 섞어(들판이 고르게 밝으면서도 잎마다 명암이 다르다),
// 밑동은 그늘져 어둡고, 끝은 볕에 바래 누렇다. 해를 등진 잎은 빛이 비쳐 보인다.
render_mode diffuse_burley, cull_disabled;

uniform float wind_strength = 0.22;
uniform float wind_speed = 1.6;
uniform vec2 wind_dir = vec2(1.0, 0.35);
uniform float blade_gain = 1.3;

varying vec3 blade_n;
varying float tip_dry;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = COLOR.a;
	float phase = TIME * wind_speed + wp.x * 0.23 + wp.z * 0.19;
	float gust = sin(phase) * 0.6 + sin(phase * 2.3 + 0.7) * 0.3 + sin(wp.x * 0.05 + TIME * 0.5) * 0.4;
	// 잎 끝은 잔떨림이 더해진다.
	float flutter = sin(TIME * 7.0 + wp.x * 3.1 + wp.z * 2.3) * 0.15 * w;
	vec2 d = normalize(wind_dir) * (gust + flutter) * wind_strength * w * w;
	VERTEX.x += d.x;
	VERTEX.z += d.y;
	VERTEX.y -= length(d) * 0.35;
	blade_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tip_dry = fract(sin(dot(floor(wp.xz * 3.0), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 side = blade_n * (FRONT_FACING ? 1.0 : -1.0);
	vec3 n = normalize(mix(up, side, 0.32));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float t = COLOR.a;
	// 밑동은 그 자리 땅색을 조금 어둡게, 끝은 밝게(풀밭이 땅과 따로 놀지 않게)
	vec3 base = srgb_to_linear(COLOR.rgb);
	base = mix(vec3(dot(base, vec3(0.2126, 0.7152, 0.0722))), base, 0.86) * blade_gain;
	// 묶음마다 조금씩 다른 초록(노랑 쪽·푸른 쪽), 밑동은 그늘져 짙고 끝은 밝다.
	float hue = fract(tip_dry * 7.31);
	base *= mix(vec3(0.92, 1.0, 1.08), vec3(1.1, 1.04, 0.78), hue) * (0.88 + 0.24 * fract(tip_dry * 3.7));
	vec3 col = base * mix(0.42, 1.18, smoothstep(0.0, 0.9, t));
	// 볕에 바랜 잎 끝(군데군데)
	col = mix(col, col * vec3(1.2, 1.05, 0.62), smoothstep(0.6, 1.0, t) * smoothstep(0.55, 0.95, tip_dry) * 0.6);
	ALBEDO = col;
	// 잎의 윗면은 조금 매끈해 비스듬한 햇빛에 은은히 반짝인다.
	ROUGHNESS = mix(0.85, 0.62, t);
	SPECULAR = 0.32;
	AO = mix(0.42, 1.0, smoothstep(0.0, 0.7, t));
	AO_LIGHT_AFFECT = 0.5;
	// 해를 등진 잎은 빛이 비쳐 노랗게 밝다.
	BACKLIGHT = base * vec3(0.55, 0.62, 0.3) * t;
}
