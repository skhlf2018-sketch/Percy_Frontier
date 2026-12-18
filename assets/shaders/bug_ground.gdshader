shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// 8지역 「에#$이21^티*&!」의 땅: 땅이 TILE m 네모 판으로 깨져 있다. 깜빡이거나 움직이지 않는다.
//  - 판 종류는 판마다 한 칸인 tile_map(R: 1 텅 빈 판, 0.5 회색 판, 0 그 밖 — 마을·오류의 방은 정점 색)에서 읽는다.
//    그래서 텅 빈 판의 경계가 판 가장자리에 딱 맞는다(예전에는 정점 색이 2m 격자 한 칸만큼 번졌다).
//  - 회색 판: 그림이 덜 입혀진 편집기 바닥처럼 1m 격자가 희미하게 보이고, 판마다 격자가 조금씩 어긋나 있다(어긋난 네모).
//    드물게 그림이 한쪽으로 늘어난 판(줄무늬)이 섞인다.
//  - 텅 빈 판: 거의 검은 바탕에 푸르스름한 1m 격자(그림이 없는 땅). 밤에는 격자선이 은은하게 빛나 길이 보인다.
//  - 판 사이 틈은 좁고 또렷하다(한쪽은 짙은 틈, 반대쪽은 얇은 밝은 모서리).
// 색은 sRGB로 받아 선형으로 바꿔 쓴다(CLAUDE.md 규칙).

uniform float tile = 8.0;
uniform float seam = 0.11;
uniform sampler2D tile_map : filter_nearest, repeat_disable;
uniform float map_tiles = 80.0;
uniform vec3 grey_col : source_color = vec3(0.54, 0.55, 0.58);
uniform vec3 void_col : source_color = vec3(0.03, 0.03, 0.045);
uniform vec3 void_line : source_color = vec3(0.22, 0.3, 0.46);
// 0 낮 .. 1 밤(BugWorld가 넣는다)
uniform float night = 0.0;
// 글리치 세기(0 끔 .. 1, BugGlitch가 설정·화질에 맞춰 넣는다)
uniform float glitch = 1.0;

varying vec3 world_pos;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// 선 하나의 굵기(m)를 화면 크기에 맞춰 부드럽게 그린다(멀리서 자글거리지 않게, 너무 멀면 옅어진다).
float grid_line(vec2 p, float width) {
	vec2 g = abs(fract(p - 0.5) - 0.5);
	vec2 fw = max(fwidth(p), vec2(1e-4));
	vec2 l = 1.0 - smoothstep(vec2(width) * 0.5, vec2(width) * 0.5 + fw * 1.2, g);
	float fade = 1.0 - smoothstep(0.15, 0.45, max(fw.x, fw.y));
	return max(l.x, l.y) * fade;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 cell = floor(world_pos.xz / tile);
	vec2 f = fract(world_pos.xz / tile);
	float h = hash1(cell);
	float cls = texture(tile_map, (cell + map_tiles * 0.5 + 0.5) / map_tiles).r;
	bool is_void = cls > 0.75;
	bool is_grey = cls > 0.25 && !is_void;
	vec3 base = srgb_to_linear(COLOR.rgb);
	if (is_void) {
		base = srgb_to_linear(void_col);
	} else if (is_grey) {
		base = srgb_to_linear(grey_col);
	}
	vec3 col = base;
	vec3 glow = vec3(0.0);
	float rough = 0.85;
	if (is_void) {
		// 텅 빈 판: 1m 격자(판마다 같은 자리), 판 둘레는 조금 더 굵게
		// 글리치: 같은 박자로 드물게(세기 1에서 15%) 격자의 가로 띠 하나가 옆으로 반 칸 밀린다.
		float vtick = floor(TIME * 0.4 + h * 7.0);
		float vrow = floor(hash1(cell + vtick * 0.29) * 8.0);
		float vband = step(abs(floor(f.y * 8.0) - vrow), 0.5) * step(1.0 - 0.15 * glitch, hash1(cell + vtick * 0.53));
		float g1 = grid_line(world_pos.xz + vec2(vband * 0.5, 0.0), 0.035);
		float g8 = grid_line(world_pos.xz / tile, 0.012);
		vec3 lc = srgb_to_linear(void_line);
		col = mix(col, lc, clamp(g1 * 0.55 + g8 * 0.8, 0.0, 1.0));
		glow = lc * (g1 * 0.35 + g8 * 0.6) * (0.15 + night * 0.85);
		rough = 0.55;
	} else if (is_grey) {
		// 그림이 빠진 판(사장님 결정): 보라·검정 1m 체크무늬. 판마다 무늬가 조금씩 어긋나 있다.
		vec2 shift = floor((vec2(hash1(cell + 3.1), hash1(cell + 7.7)) - 0.5) * 4.0) * 0.25;
		vec2 p = world_pos.xz + shift;
		// 글리치: 판마다 2.5초에 한 번 바뀌는 박자로, 그 박자의 22%(세기 1)만 판의 가로 띠 하나가 옆으로 반 칸 밀려 그려진다.
		// 판마다 박자가 어긋나 있어 화면 전체가 한꺼번에 바뀌지 않는다(번쩍이지 않는다 — 무늬 자리만 옮긴다).
		float tick = floor(TIME * 0.4 + h * 7.0);
		float band_row = floor(hash1(cell + tick * 0.13) * 8.0);
		float in_band = step(abs(floor(f.y * 8.0) - band_row), 0.5) * step(1.0 - 0.22 * glitch, hash1(cell + tick * 0.71));
		p.x += in_band * 0.5;
		vec2 q = floor(p);
		float ck = mod(q.x + q.y, 2.0);
		// 멀리서 칸이 화소보다 작아지면 자글거리지 않게 두 색의 가운데로 미리 섞는다(비탈·언덕은 더 일찍).
		vec2 fwq = fwidth(p);
		float far = smoothstep(0.2, 0.6, max(fwq.x, fwq.y));
		// 눈이 아프지 않게 보라는 채도와 밝기를 한 단계 눅이고, 검정은 아주 조금 띄운다(대비를 줄인다).
		vec3 purple = srgb_to_linear(vec3(0.43, 0.11, 0.6));
		vec3 black = srgb_to_linear(vec3(0.11, 0.06, 0.15));
		col = mix(mix(black, purple, ck), mix(black, purple, 0.5), far) * mix(0.85, 1.05, h);
		// 밤에도 길이 보이게 보라 칸이 아주 옅게 빛난다(밤에 혼자 밝게 튀지 않을 만큼만).
		glow = purple * ck * (1.0 - far) * (0.03 + 0.1 * night);
		rough = 0.7;
		// 드물게 그림이 한쪽으로 늘어난 판(줄무늬)
		if (h > 0.93) {
			float axis = step(0.5, hash1(cell + 1.9));
			float band = floor(mix(f.x, f.y, axis) * 12.0);
			col = mix(black, purple, hash1(cell + band * 0.37 + 5.0));
		}
	}
	if (is_void || is_grey) {
		// 판 사이 틈: 좁고 또렷한 짙은 틈 + 반대쪽 가장자리의 얇은 밝은 모서리
		float edge_m = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)) * tile;
		float fw = max(fwidth(edge_m), 1e-4);
		float gap = 1.0 - smoothstep(seam * 0.5, seam * 0.5 + fw, edge_m);
		float lip = (1.0 - smoothstep(seam * 0.5 + 0.04, seam * 0.5 + 0.04 + fw, min(f.x, f.y) * tile)) * (1.0 - gap);
		col = mix(col, col * 0.18, gap);
		col += vec3(0.05) * lip * (is_void ? 0.4 : 1.0);
		glow += srgb_to_linear(void_line) * lip * 0.3 * night;
	}
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
