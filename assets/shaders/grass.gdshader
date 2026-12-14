shader_type spatial;
// 풀잎 묶음(2판): 양면으로 그리고, 끝으로 갈수록 밝아지며 바람에 흔들린다(정점 색 알파 = 흔들림 정도).
// 정점 색은 sRGB로 적은 땅색이라 선형으로 바꿔 쓴다(지형 셰이더와 같은 밝기).
// 법선은 위쪽을 바탕으로 잎이 휜 방향(마디마다 다르다)을 섞어(들판이 고르게 밝으면서도 잎마다 명암이 다르다),
// 밑동은 그늘져 어둡고, 끝은 볕에 바래 누렇다. 해를 등진 잎은 빛이 비쳐 보인다.
// 바람은 들판을 건너가는 물결(큰 돌풍 띠)과 잎 끝의 잔떨림. 플레이어가 지나가면 둘레 풀이 바깥으로 눕는다.
// 멀어지면(fade_begin~fade_end) 묶음이 스르르 줄어들어 땅 속으로 사라진다(풀밭 끝이 줄로 보이지 않게).
render_mode diffuse_burley, cull_disabled, world_vertex_coords;

uniform float wind_strength = 0.22;
uniform float wind_speed = 1.6;
uniform vec2 wind_dir = vec2(1.0, 0.35);
uniform float blade_gain = 1.3;
// 플레이어 자리(GrassField가 매 프레임 넣는다)
uniform vec3 trample_pos = vec3(0.0, -1000.0, 0.0);
uniform float trample_radius = 1.1;
uniform float fade_begin = 40.0;
uniform float fade_end = 56.0;

varying vec3 blade_n;
varying float tip_dry;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	vec3 inst = MODEL_MATRIX[3].xyz;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	// 멀리서 줄어들어 사라진다.
	float fade = 1.0 - smoothstep(fade_begin, fade_end, distance(inst.xz, cam.xz));
	VERTEX = inst + (VERTEX - inst) * vec3(mix(0.6, 1.0, fade), fade, mix(0.6, 1.0, fade));
	vec3 wp = VERTEX;
	float w = COLOR.a;
	vec2 wd = normalize(wind_dir);
	// 들판을 건너가는 바람 물결: 바람 방향으로 흘러가는 넓은 띠(풀밭이 물결처럼 눕는다)
	float along = dot(wp.xz, wd);
	float wave = sin(along * 0.18 - TIME * wind_speed * 1.3) * 0.5 + 0.5;
	wave = wave * wave * (0.6 + 0.4 * sin(dot(wp.xz, vec2(-wd.y, wd.x)) * 0.07 + TIME * 0.3));
	float phase = TIME * wind_speed + wp.x * 0.23 + wp.z * 0.19;
	float gust = sin(phase) * 0.35 + sin(phase * 2.3 + 0.7) * 0.2 + wave * 1.4;
	// 잎 끝은 잔떨림이 더해진다.
	float flutter = sin(TIME * 7.0 + wp.x * 3.1 + wp.z * 2.3) * 0.15 * w;
	vec2 d = wd * (gust + flutter) * wind_strength * w * w;
	// 밟힌 자리: 바깥으로 눕고 낮아진다(가운데일수록 많이).
	vec2 dv = inst.xz - trample_pos.xz;
	float dd = length(dv);
	float push = (1.0 - smoothstep(trample_radius * 0.3, trample_radius, dd)) * step(abs(inst.y - trample_pos.y), 1.8);
	d += normalize(dv + vec2(0.0013, 0.0007)) * push * 0.5 * w;
	VERTEX.xz += d;
	float h = VERTEX.y - inst.y;
	VERTEX.y = inst.y + h * (1.0 - push * 0.65 * w) - length(d) * 0.3 * w;
	blade_n = normalize(NORMAL);
	tip_dry = fract(sin(dot(floor(inst.xz * 3.0), vec2(12.9898, 78.233))) * 43758.5453);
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
	vec3 col = base * mix(0.45, 1.22, smoothstep(0.0, 0.85, t));
	// 볕에 바랜 잎 끝(군데군데)
	col = mix(col, col * vec3(1.2, 1.05, 0.62), smoothstep(0.6, 1.0, t) * smoothstep(0.55, 0.95, tip_dry) * 0.6);
	ALBEDO = col;
	// 잎의 윗면은 조금 매끈해 비스듬한 햇빛에 은은히 반짝인다.
	ROUGHNESS = mix(0.85, 0.58, t);
	SPECULAR = 0.34;
	AO = mix(0.4, 1.0, smoothstep(0.0, 0.7, t));
	AO_LIGHT_AFFECT = 0.55;
	// 해를 등진 잎은 빛이 비쳐 노랗게 밝다.
	BACKLIGHT = base * vec3(0.6, 0.68, 0.32) * t;
}
