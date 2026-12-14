shader_type spatial;
// 땅을 덮는 키 작은 식물(MeshKit.ground_cover): 고사리 깃꼴 잎, 넓은 잎 풀, 들꽃.
// 잎 모양은 텍스처 없이 UV로 오려 낸다(UV.x 잎 폭 0~1, UV.y 잎 밑 0 → 끝 1). UV2.x = 모양(0 깃꼴, 1 넓은 잎, 2 꽃, 3 줄기).
// 정점 색 RGB = 바탕색(sRGB, 선형으로 바꿔 쓴다. 풀밭 배치가 구역 색을 곱한다), A = 흔들림.
render_mode diffuse_burley, cull_disabled, world_vertex_coords;

uniform float wind_strength = 0.12;
uniform float wind_speed = 1.6;
uniform vec2 wind_dir = vec2(1.0, 0.35);
uniform float gain = 1.25;
// 플레이어 자리(밟으면 눕는다)
uniform vec3 trample_pos = vec3(0.0, -1000.0, 0.0);
uniform float trample_radius = 0.9;
// 멀리서 스르르 줄어들어 사라지는 거리
uniform float fade_begin = 20.0;
uniform float fade_end = 30.0;

varying float shape;
varying float rnd;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	vec3 inst = MODEL_MATRIX[3].xyz;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float f = 1.0 - smoothstep(fade_begin, fade_end, distance(inst, cam));
	VERTEX = inst + (VERTEX - inst) * f;
	float w = COLOR.a;
	float phase = TIME * wind_speed + inst.x * 0.23 + inst.z * 0.19;
	float gust = sin(phase) * 0.6 + sin(phase * 2.3 + 0.7) * 0.3;
	VERTEX.xz += normalize(wind_dir) * gust * wind_strength * w;
	VERTEX.y += sin(TIME * 5.0 + inst.x * 3.0 + VERTEX.x * 4.0) * 0.012 * w;
	// 밟힌 자리: 바깥으로 눕고 낮아진다.
	vec2 dv = VERTEX.xz - trample_pos.xz;
	float dd = length(dv);
	float push = (1.0 - smoothstep(0.0, trample_radius, dd)) * step(abs(VERTEX.y - trample_pos.y), 1.6);
	VERTEX.xz += normalize(dv + vec2(0.001)) * push * 0.25 * w;
	VERTEX.y = mix(VERTEX.y, inst.y + 0.02, push * w * 0.7);
	shape = UV2.x;
	rnd = UV2.y;
}

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float v = UV.y;
	float a = 1.0;
	float vein = 0.0;
	if (shape < 0.5) {
		// 깃꼴 잎: 가운데 잎줄기 양쪽으로 작은 잎이 마주난다. 잎 전체는 끝으로 갈수록 좁다.
		float env = pow(sin(3.14159 * clamp(v * 0.92 + 0.06, 0.0, 1.0)), 0.6) * (1.0 - v * 0.35);
		float seg = fract(v * 13.0 + (UV.x > 0.5 ? 0.5 : 0.0));
		float leaflet = env * (1.0 - pow(abs(seg - 0.45) * 2.0, 1.6) * 0.85) * (1.0 - x * 0.15);
		a = step(x, leaflet) + step(x, 0.06);
		vein = 1.0 - smoothstep(0.0, 0.06, x);
	} else if (shape < 1.5) {
		// 넓은 잎: 끝이 둥근 타원, 가운데 잎맥
		float env = pow(sin(3.14159 * clamp(v, 0.0, 1.0)), 0.55) * (1.0 - 0.15 * v);
		a = step(x, env);
		vein = (1.0 - smoothstep(0.0, 0.07, x)) * 0.8;
	} else if (shape < 2.5) {
		// 꽃: 꽃잎 다섯~여섯 장과 노란 가운데
		vec2 c = UV - 0.5;
		float r = length(c) * 2.0;
		float ang = atan(c.y, c.x);
		float petals = 5.0 + step(0.5, rnd);
		float edge = 0.55 + 0.45 * abs(cos(ang * petals * 0.5));
		a = step(r, edge);
		vein = 1.0 - smoothstep(0.18, 0.26, r);
	}
	if (a < 0.5) {
		discard;
	}
	vec3 base = srgb_to_linear(COLOR.rgb) * gain;
	vec3 col = base;
	if (shape < 1.5) {
		// 잎: 밑은 짙고 끝은 밝다, 잎줄기는 조금 밝다.
		col *= mix(0.6, 1.1, smoothstep(0.0, 0.8, v)) * (1.0 + vein * 0.25);
		col *= 0.9 + 0.2 * fract(sin(dot(floor(UV * vec2(2.0, 13.0)), vec2(12.9, 78.2))) * 43758.5);
	} else if (shape < 2.5) {
		col = mix(col, vec3(0.85, 0.6, 0.08), vein);
	} else {
		col *= 0.8;
	}
	ALBEDO = col;
	ROUGHNESS = shape < 1.5 ? 0.7 : 0.8;
	SPECULAR = 0.3;
	BACKLIGHT = col * 0.45;
	AO = shape < 1.5 ? mix(0.55, 1.0, v) : 1.0;
	AO_LIGHT_AFFECT = 0.4;
}
