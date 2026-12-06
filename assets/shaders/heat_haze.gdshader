shader_type spatial;
// 열기 아지랑이(세디아의 한낮): 화면 전체를 덮는 사각형 하나. 멀리 있는(깊이) 지평선 근처만 화면을 위아래로 일렁이게 비틀어
// 뜨거운 공기가 피어오르는 것처럼 보이게 한다. 가까운 것(무기·적·발밑)은 건드리지 않는다.
// 다른 반투명 물체보다 먼저 그려지게 render_priority를 가장 낮게 둔다(HeatHaze).
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
// 0..1(한낮 1, 해가 낮거나 밤이면 0)
uniform float strength = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec2 ndc_xy = SCREEN_UV * 2.0 - 1.0;
	// 시선 방향(가까운 면 위의 점), 거리(하늘은 아주 멀다)
	vec4 near_p = INV_PROJECTION_MATRIX * vec4(ndc_xy, 1.0, 1.0);
	vec3 ray = normalize(near_p.xyz / near_p.w);
	float dist = 100000.0;
	if (depth > 0.0000001) {
		vec4 view = INV_PROJECTION_MATRIX * vec4(ndc_xy, depth, 1.0);
		dist = length(view.xyz / view.w);
	}
	vec3 wdir = (INV_VIEW_MATRIX * vec4(ray, 0.0)).xyz;
	// 멀고, 지평선 가까이 낮게 깔린 곳일수록 세다.
	float w = smoothstep(30.0, 110.0, dist) * smoothstep(0.16, 0.0, abs(wdir.y + 0.015)) * strength;
	if (w < 0.002) {
		discard;
	}
	float t = TIME;
	vec2 uv = SCREEN_UV;
	float wob = sin(uv.y * 210.0 - t * 7.0 + sin(uv.x * 37.0 + t * 1.3) * 2.5) * 0.6
		+ sin(uv.y * 97.0 - t * 4.1 + uv.x * 13.0) * 0.4;
	vec2 off = vec2(wob * 0.0007, (sin(uv.x * 60.0 + t * 3.0) * 0.5 + wob * 0.5) * 0.0012) * w;
	ALBEDO = texture(screen_tex, uv + off).rgb;
	ALPHA = clamp(w * 3.0, 0.0, 1.0);
}
