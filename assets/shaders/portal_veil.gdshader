shader_type spatial;
// 지역 포탈의 소용돌이 막(RegionPortal): 사각형 하나에 원을 그린다. 바깥 테는 밝게 빛나고, 안쪽은 소용돌이 팔이
// 가운데로 감겨 들어가며, 한가운데는 하얗게 일렁인다. 더해 그리기(빛)라 뒤의 풍경이 비쳐 보인다.
// ground가 1이면 땅에 눕힌 둥근 빛 웅덩이(포탈 발밑)로 그린다.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.72, 0.3);
uniform float intensity = 1.0;
uniform float ground = 0.0;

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
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float t = TIME;
	vec3 out_col;
	if (ground > 0.5) {
		// 발밑 빛 웅덩이: 가운데가 밝고 가장자리로 옅어지며, 잔물결 고리가 퍼진다.
		float glow = pow(1.0 - r, 2.0);
		float rings = 0.5 + 0.5 * sin(r * 18.0 - t * 2.5);
		out_col = color * (glow * 0.55 + glow * rings * 0.25);
	} else {
		float a = atan(p.y, p.x);
		// 소용돌이: 가운데로 갈수록 더 감기는 팔 셋과 그 위를 흐르는 잡음
		float swirl = a * 3.0 + r * 7.0 - t * 1.8;
		float arms = 0.5 + 0.5 * sin(swirl);
		float flow = vnoise(vec2(a * 2.5 + t * 0.6, r * 6.0 - t * 1.3)) * 0.6 + vnoise(vec2(a * 6.0 - t, r * 14.0 - t * 2.2)) * 0.4;
		float body = (0.2 + 0.55 * arms * flow) * smoothstep(1.0, 0.75, r);
		float rim = smoothstep(0.78, 0.97, r) * smoothstep(1.0, 0.965, r);
		float core = smoothstep(0.45, 0.0, r) * (0.75 + 0.25 * sin(t * 2.4));
		out_col = color * body + color * rim * 1.6 + mix(color, vec3(1.0), 0.6) * core * 0.6;
	}
	ALBEDO = out_col * intensity;
}
