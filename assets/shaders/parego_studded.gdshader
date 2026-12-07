shader_type spatial;
// 5지역 파레고의 큰 블록 덩어리(가장자리의 블록 산, 블록성의 성벽·탑): 상자 몇 개로 만든 큰 덩어리에
// 블록을 쌓은 줄(옆면: 블록 높이마다 가로 홈, 줄마다 엇갈린 세로 이음)과 윗면의 돌기를 그려 넣는다.
// 덩어리는 돌기 격자(stud_pitch)에 맞춰 놓여 있어 세계 좌표로 그려도 칸이 맞는다. 정점 색은 sRGB라 선형으로 바꿔 쓴다.
// 멀리 있는 것이라 돌기는 모양 대신 법선과 그늘로만 그린다.
render_mode diffuse_burley;

uniform float stud_pitch = 0.8;
uniform float stud_radius = 0.3;
uniform float brick_height = 0.96;
uniform float brick_len = 4.0;

varying vec3 world_pos;
varying vec3 world_normal;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = srgb_to_linear(COLOR.rgb);
	vec3 wn = normalize(world_normal);
	float dist = length(VERTEX);
	float top = smoothstep(0.7, 0.95, wn.y);
	vec3 col = base;
	vec3 n = wn;
	// --- 윗면: 돌기 ---
	vec2 f = fract(world_pos.xz / stud_pitch) - 0.5;
	float d = length(f);
	float aa = max(fwidth(d) * 1.2, 0.002);
	float near = 1.0 - smoothstep(40.0, 110.0, dist);
	float cap = 1.0 - smoothstep(stud_radius - 0.06 - aa, stud_radius - 0.06 + aa, d);
	float body = 1.0 - smoothstep(stud_radius - aa, stud_radius + aa, d);
	float rim = clamp(body - cap, 0.0, 1.0);
	float ao = (1.0 - smoothstep(stud_radius, stud_radius + 0.17, d)) * (1.0 - body);
	vec3 radial = vec3(f.x, 0.0, f.y) / max(d, 0.001);
	vec3 top_n = normalize(mix(vec3(0.0, 1.0, 0.0), normalize(radial * 0.9 + vec3(0.0, 0.45, 0.0)), rim * near));
	vec3 top_col = base * (1.0 - ao * 0.35 * near) * mix(0.95, 1.0, near);
	// --- 옆면: 블록을 쌓은 줄(가로 홈)과 줄마다 엇갈린 세로 이음 ---
	float row = floor(world_pos.y / brick_height);
	float ly = fract(world_pos.y / brick_height);
	float h_groove = 1.0 - smoothstep(0.0, 0.025 + fwidth(ly), min(ly, 1.0 - ly));
	float along = abs(wn.x) > abs(wn.z) ? world_pos.z : world_pos.x;
	float lx = fract(along / (stud_pitch * brick_len) + 0.5 * mod(row, 2.0));
	float v_groove = 1.0 - smoothstep(0.0, 0.006 + fwidth(lx), min(lx, 1.0 - lx));
	float shade = 0.94 + 0.1 * hash(vec2(row, floor(along / (stud_pitch * brick_len) + 0.5 * mod(row, 2.0))));
	vec3 side_col = base * shade * (1.0 - max(h_groove, v_groove) * 0.45 * near);
	col = mix(side_col, top_col, top);
	n = normalize(mix(wn, top_n, top));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 0.3;
	SPECULAR = 0.45;
	CLEARCOAT = 0.2;
	CLEARCOAT_ROUGHNESS = 0.18;
}
