shader_type spatial;
// 타격 조각(홀로그램 정육면체 "피"): 맞은 자리에서 튀어나와 떨어지다가 스르르 사라지는 빨간 데이터 조각.
// 실제 피처럼 보이지 않게 반투명한 빛 상자로 그린다: 밝은 모서리 선, 흐르는 주사선, 가끔 지지직 끊기는 깜빡임.
// 반투명 섞기라 뒤가 비쳐 보이면서도 밝은 낮·흰 표적 위에서 빨강이 바래지 않고, 빛을 받지 않아 어두운 곳(밤·감옥)에서도 밝다.
// (더하기 혼합은 밝은 바탕 위에서 하얗게 묻혀 안 보였다.)
// 조각마다 MultiMesh 인스턴스 색(COLOR, sRGB)과 사용자 값(INSTANCE_CUSTOM: x 투명도, y 씨앗)을 받는다.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float strength = 1.0;
// 모서리 선 두께(한 변 1 기준, 0~0.5)
uniform float edge_width = 0.09;
// 1이면 8지역 방식: 그림이 빠진 보라·검정 체크무늬 정육면체(불투명에 가깝게)
uniform float checker = 0.0;

varying vec3 wpos;
varying vec3 lpos;
varying vec4 inst;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
	inst = INSTANCE_CUSTOM;
}

void fragment() {
	vec3 col = srgb_to_linear(COLOR.rgb);
	// 정육면체(한 변 1) 모서리까지 거리: 면 위에서는 한 축이 0이고, 남은 두 축 가운데 작은 값이 모서리까지 거리다.
	vec3 d = 0.5 - abs(lpos);
	float e = d.x + d.y + d.z - min(d.x, min(d.y, d.z)) - max(d.x, max(d.y, d.z));
	float edge = 1.0 - smoothstep(edge_width * 0.5, edge_width, e);
	// 세계 높이로 흐르는 주사선(조각이 떨어지면 줄이 지나간다)
	float scan = 0.55 + 0.45 * sin(wpos.y * 90.0 - TIME * 14.0);
	// 깜빡임: 조각마다 다른 떨림과 가끔 잠깐 꺼짐
	float seed = inst.y * 97.0;
	float flick = 0.85 + 0.15 * sin(TIME * 41.0 + seed);
	float drop = step(0.93, hash(floor(TIME * 14.0) + seed));
	float body = 0.38 + 0.17 * scan;
	float a = mix(body, 1.0, edge) * flick * (1.0 - drop * 0.6) * inst.x * strength;
	// 모서리는 분홍빛으로 밝게, 속은 진한 빨강
	ALBEDO = mix(col * (0.75 + 0.25 * scan), vec3(1.0, 0.55, 0.6), edge * 0.55) * 1.3;
	ALPHA = clamp(a, 0.0, 1.0);
	if (checker > 0.5) {
		// 면마다 2x2 체크무늬(보라·검정). 가끔 무늬가 한 칸 옆으로 어긋난다(느리게, 번쩍이지 않게).
		vec3 q = floor((lpos + 0.5) * 2.0 - 0.001);
		float slip = step(0.7, hash(floor(TIME * 1.5) + seed));
		float ck = mod(q.x + q.y + q.z + slip, 2.0);
		vec3 purple = srgb_to_linear(vec3(0.78, 0.12, 0.92));
		vec3 black = vec3(0.012, 0.0, 0.02);
		// 보라·검정 바닥 위에서도 묻히지 않게 모서리에 밝은 연보라 선을 두른다(깜빡이지 않는다).
		ALBEDO = mix(mix(black, purple, ck), srgb_to_linear(vec3(0.96, 0.7, 1.0)), edge * 0.85);
		ALPHA = clamp(inst.x * strength * 1.15, 0.0, 1.0);
	}
}
