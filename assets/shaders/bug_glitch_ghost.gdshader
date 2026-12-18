shader_type spatial;
// 8지역 「에#$이21^티*&!」의 물체 글리치(BugGlitch가 잠깐 붙였다 뗀다): 물체와 같은 모양의 겹 하나를 옆으로 조금 밀어,
// 정해진 높이 띠(세계 y) 안에서만 그린다. 그래서 물체의 가로 한 조각이 옆으로 어긋나 보인다.
//  - 0 어긋남: 물체 색(base_col)에 보라·청록 기운을 조금 섞고 가는 주사선을 얹는다(색 어긋남).
//  - 1 그림 빠짐: 그 띠만 보라·검정 체크무늬(그림이 없을 때 칠하는 무늬)로 바뀐다.
// 빛을 받지 않고 밝기를 더하지 않는다(섞기만 한다). 띠 안에서 깜빡이지 않는다 — 붙어 있는 동안 모양이 그대로다.
// 색은 sRGB로 받아 선형으로 바꿔 쓴다(CLAUDE.md 규칙).
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, world_vertex_coords;

// 세계 좌표로 옆으로 미는 양(m)
instance uniform vec3 glitch_shift = vec3(0.0);
// 그리는 높이 띠(세계 y: 아래, 위)
instance uniform vec2 glitch_band = vec2(-1000.0, 1000.0);
// 0 어긋남, 1 그림 빠짐
instance uniform float glitch_mode = 0.0;
// 물체 바탕색(sRGB)과 섞는 기운 색(sRGB)
instance uniform vec4 glitch_base : source_color = vec4(0.55, 0.55, 0.58, 1.0);
instance uniform vec4 glitch_tint : source_color = vec4(0.62, 0.2, 0.85, 1.0);
// 전체 진하기(설정의 글리치 세기)
instance uniform float glitch_alpha = 0.85;
// 주변 밝기(낮 1 .. 밤 0.2쯤): 빛을 받지 않는 겹이 밤에 혼자 밝게 튀지 않게 곱한다.
instance uniform float glitch_light = 1.0;

varying vec3 wpos;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	VERTEX += glitch_shift;
	// 원래 물체와 깊이가 겹쳐 지글거리지 않게 카메라 쪽으로 조금 당긴다.
	vec3 to_cam = CAMERA_POSITION_WORLD - VERTEX;
	VERTEX += normalize(to_cam) * min(0.12, length(to_cam) * 0.02);
	wpos = VERTEX;
}

void fragment() {
	if (wpos.y < glitch_band.x || wpos.y > glitch_band.y) {
		discard;
	}
	vec3 base = srgb_to_linear(glitch_base.rgb);
	vec3 tint = srgb_to_linear(glitch_tint.rgb);
	vec3 col;
	if (glitch_mode > 0.5) {
		vec3 q = floor(wpos * 2.5);
		float ck = mod(q.x + q.y + q.z, 2.0);
		col = mix(vec3(0.012, 0.004, 0.02), srgb_to_linear(vec3(0.5, 0.08, 0.68)), ck);
	} else {
		// 가는 주사선(화면 줄): 밝기를 줄이기만 한다.
		float scan = 0.82 + 0.18 * step(0.5, fract(FRAGCOORD.y * 0.5));
		col = mix(base, tint, 0.35) * scan;
	}
	ALBEDO = col * glitch_light;
	ALPHA = glitch_alpha;
}
