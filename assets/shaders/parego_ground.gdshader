shader_type spatial;
// 5지역 파레고의 땅: 돌기 달린 바닥 판, 돌기 없는 타일 길·마을 마당, 파란 판 호수, 계단 언덕의 옆면(판을 쌓은 줄).
// 돌기는 세계 좌표의 격자(stud_pitch)에 서 있다(블록 장식도 같은 격자에 놓여 줄이 맞는다). 돌기 모양은 법선과 그늘로 그린다.
// 정점 색은 바닥 판 색(sRGB로 적은 색이라 선형으로 바꿔 쓴다), CUSTOM0은 지표 종류 비율(r 돌기 판, g 타일, b 파란 판)이다.
// 바닥 판은 32칸마다 이음매가 있고 판마다 빛깔이 아주 조금씩 다르다. 반들한 플라스틱이라 빛이 또렷하게 맺힌다.
render_mode diffuse_burley;

uniform float stud_pitch = 0.8;
// 돌기 반지름(간격 대비)
uniform float stud_radius = 0.3;
uniform float step_height = 0.64;
uniform float plate_studs = 32.0;
uniform float plate_height = 0.32;
uniform float stud_height = 0.17;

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
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ground = CUSTOM0;
}

void fragment() {
	vec2 xz = world_pos.xz;
	float dist = length(VERTEX);
	vec3 base = srgb_to_linear(COLOR.rgb);
	float total = max(ground.r + ground.g + ground.b, 0.001);
	vec3 w = ground.rgb / total;
	vec3 wn = normalize(world_normal);
	// 계단 언덕의 옆면(기운 면)과 판 윗면: 삼각형 면의 법선으로 가른다(층 가장자리가 또렷하다).
	vec3 fn = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
	fn *= sign(fn.y + 1e-5);
	float flat_top = smoothstep(0.97, 0.995, fn.y);
	float macro = 0.96 + 0.08 * vnoise(xz * 0.03);

	// --- 바닥 판: 32칸마다 이음매, 판마다 아주 조금 다른 빛 ---
	float plate_size = stud_pitch * plate_studs;
	vec2 pid = floor(xz / plate_size);
	vec2 pm = (fract(xz / plate_size) - 0.5) * plate_size;
	float edge_d = plate_size * 0.5 - max(abs(pm.x), abs(pm.y));
	float seam = 1.0 - smoothstep(0.0, 0.03 + fwidth(edge_d), edge_d);
	vec3 plate_col = base * (0.95 + 0.08 * hash(pid + 7.3)) * macro;

	// --- 돌기: 솟은 원기둥처럼 보이게 눈의 방향으로 윗면을 비켜 그린다(시차). 윗면(평평), 보이는 옆면(바깥을 보는 법선),
	//     밑동 둘레의 옅은 그늘. 눈에서 이 자리를 지나는 시선이 돌기 높이에 닿는 곳(top_xz)이 돌기 원 안이면 윗면이 보인다.
	float near = 1.0 - smoothstep(26.0, 70.0, dist);
	float sw = w.r * flat_top;
	float R = stud_radius * stud_pitch;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world_pos);
	// 비스듬히 볼수록 윗면이 멀리 비켜나지만, 이웃 칸을 넘지 않게 한 칸의 반 아래로 줄인다.
	vec2 off = to_eye.xz * (stud_height / max(to_eye.y, 0.05));
	off *= min(1.0, 0.34 / max(length(off), 1e-4));
	vec2 top_xz = xz + off;
	vec2 c_top = (floor(top_xz / stud_pitch) + 0.5) * stud_pitch;
	vec2 c_base = (floor(xz / stud_pitch) + 0.5) * stud_pitch;
	float d_top = length(top_xz - c_top);
	float aa = max(fwidth(d_top) * 1.2, 0.004);
	float cap = 1.0 - smoothstep(R - aa, R + aa, d_top);
	// 옆면: 땅에서 윗면 높이까지 오르는 시선이 돌기 기둥을 지나는지(두 칸의 가운데에서 시선 선분까지 거리)
	vec2 seg = top_xz - xz;
	float sl = max(dot(seg, seg), 1e-6);
	vec2 q0 = xz + seg * clamp(dot(c_base - xz, seg) / sl, 0.0, 1.0);
	vec2 q1 = xz + seg * clamp(dot(c_top - xz, seg) / sl, 0.0, 1.0);
	float d0 = length(q0 - c_base);
	float d1 = length(q1 - c_top);
	vec2 side_dir = d0 < d1 ? (q0 - c_base) : (q1 - c_top);
	float wall = (1.0 - smoothstep(R - aa, R + aa, min(d0, d1))) * (1.0 - cap);
	// 둘레의 그늘(돌기 밑동)
	float d_base = length(xz - c_base);
	float ao = (1.0 - smoothstep(R, R + 0.15, d_base)) * (1.0 - cap) * (1.0 - wall);
	vec3 radial = vec3(side_dir.x, 0.0, side_dir.y) / max(length(side_dir), 0.001);
	vec3 cap_n = normalize(vec3(0.0, 1.0, 0.0) + vec3(top_xz.x - c_top.x, 0.0, top_xz.y - c_top.y) / R * 0.35
		* smoothstep(R * 0.7, R, d_top));
	vec3 stud_n = normalize(mix(vec3(0.0, 1.0, 0.0), cap_n, cap));
	stud_n = normalize(mix(stud_n, normalize(radial + vec3(0.0, 0.15, 0.0)), wall));
	stud_n = normalize(mix(vec3(0.0, 1.0, 0.0), stud_n, sw * near));
	vec3 studded = plate_col * (1.0 - ao * 0.35 * near) * (1.0 - wall * 0.12 * near);
	// 멀리서는 돌기 무늬 대신 평균 밝기
	studded = mix(plate_col * 0.95, studded, near);
	studded *= 1.0 - seam * 0.35;

	// --- 타일(길·마을 마당): 2칸 네모 타일, 가는 줄눈, 모서리가 둥글다 ---
	vec2 tg = xz / (stud_pitch * 2.0);
	vec2 tf = fract(tg) - 0.5;
	float te = 0.5 - max(abs(tf.x), abs(tf.y));
	float joint = 1.0 - smoothstep(0.0, 0.012 + fwidth(te) * 1.5, te);
	float bevel = 1.0 - smoothstep(0.0, 0.05, te);
	vec3 tile_col = base * (0.95 + 0.07 * hash(floor(tg))) * macro * (1.0 - joint * 0.45);
	vec3 tile_n = normalize(vec3(0.0, 1.0, 0.0) + vec3(sign(tf.x) * step(abs(tf.y), abs(tf.x)), 0.0, sign(tf.y) * step(abs(tf.x), abs(tf.y))) * bevel * 0.45);

	// --- 파란 판 호수: 매끈한 반투명 플라스틱 물결 판(물결 무늬가 천천히 흐른다) ---
	float t = TIME * 0.35;
	float wv1 = vnoise(xz * 0.35 + vec2(t, t * 0.6));
	float wv2 = vnoise(xz * 0.8 - vec2(t * 0.7, -t * 0.4));
	vec3 water_n = normalize(vec3((wv1 - 0.5) * 0.22 + (wv2 - 0.5) * 0.12, 1.0, (wv2 - 0.5) * 0.22 - (wv1 - 0.5) * 0.12));
	float ridge = smoothstep(0.62, 0.7, vnoise(xz * 0.25 + vec2(t * 0.5, 0.0)));
	vec3 water_col = base * (0.78 + 0.18 * wv1) + vec3(0.06, 0.09, 0.12) * ridge;

	// --- 섞기 ---
	vec3 col = studded * w.r + tile_col * w.g + water_col * w.b;
	vec3 n = normalize(stud_n * w.r + tile_n * w.g + water_n * w.b);
	float rough = 0.34 * w.r + 0.42 * w.g + 0.06 * w.b;

	// --- 계단 옆면: 판을 쌓은 가로 줄(판 높이마다 홈) ---
	float side = 1.0 - flat_top;
	float lay = abs(fract(world_pos.y / plate_height) - 0.5);
	float groove = smoothstep(0.42, 0.5, lay);
	vec3 side_col = base * 0.82 * (1.0 - groove * 0.35);
	col = mix(col, side_col, side);
	rough = mix(rough, 0.36, side);

	// 기운 면은 그대로의 법선, 평평한 면은 돌기·타일·물결 법선
	vec3 gn = normalize(mix(n, fn, side));
	NORMAL = normalize((VIEW_MATRIX * vec4(gn, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.5, 0.65, w.b);
}
