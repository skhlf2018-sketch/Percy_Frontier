shader_type spatial;
// 홀로그램(4지역 포르스 시티의 「홀로그램 마을」: 집·간판·주민·나무): 반투명하게 빛나는 몸, 위로 흐르는 주사선,
// 가장자리가 더 밝은 윤곽(프레넬), 가끔 지지직 끊기는 깜빡임과 가로로 어긋나는 띠(글리치).
// 더하기 혼합이라 뒤가 비쳐 보인다. 같은 재질을 여러 물건이 나눠 써도 세계 좌표로 무늬를 그려 서로 어긋나 보인다.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float strength = 1.0;
// 주사선 촘촘함(1m에 몇 줄)
uniform float scan_density = 26.0;
// 가로 어긋남의 세기
uniform float glitch = 1.0;
// 바탕 밝기(속이 얼마나 차 보이는지)
uniform float fill = 0.12;

varying vec3 wpos;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// 글리치: 가끔 높이 띠 하나가 옆으로 어긋난다.
	float t = floor(TIME * 9.0);
	float band = floor(wpos.y * 2.5);
	float g = step(0.965, hash(band * 3.17 + t * 1.31)) * glitch;
	VERTEX.x += (hash(band + t) - 0.5) * 0.3 * g;
}

void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	float scan = 0.6 + 0.4 * sin(wpos.y * scan_density * 6.2832 * 0.25 - TIME * 5.0);
	float fine = 0.82 + 0.18 * sin(wpos.y * 180.0);
	// 깜빡임: 빠른 떨림과 가끔(몇 초에 한 번) 잠깐 꺼지는 것
	float flick = 0.88 + 0.12 * sin(TIME * 37.0 + wpos.x * 0.3);
	float drop = step(0.975, hash(floor(TIME * 6.0) + floor(wpos.x * 0.2) * 17.0));
	// 위로 흐르는 밝은 띠
	float sweep = smoothstep(0.92, 1.0, fract(wpos.y * 0.12 - TIME * 0.35));
	float a = (fill + fres * 0.9 + sweep * 0.35) * scan * fine * flick * (1.0 - drop * 0.75) * strength;
	ALBEDO = tint.rgb * (0.8 + fres * 0.8 + sweep);
	ALPHA = clamp(a, 0.0, 1.0);
}
