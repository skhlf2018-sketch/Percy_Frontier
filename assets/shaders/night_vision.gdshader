shader_type spatial;
// 야간투시(밤의 써디 정글·포르스 시티): 화면 전체를 덮는 사각형 하나. 공명 장치가 어둠 속 빛을 증폭한 화면.
// - 어두운 곳일수록 크게 밝히고(밝은 곳은 거의 그대로), 초록빛을 입히되 본래 색을 조금 남겨 물건의 색 구분이 남는다.
// - 약한 알갱이(노이즈)와 테두리 어둡게. 깜빡임은 없다(눈이 아프지 않게).
// - 화면 복사본은 불투명한 것(땅·나무·몬스터·전리품 모양·하늘)만 담는다. 이 사각형이 반투명 물체 가운데 가장 먼저 그려지므로
//   그 뒤에 그려지는 빛기둥·이름표(Label3D)·불꽃·홀로그램은 본래 등급 색 그대로 보인다. HUD(2D)에는 닿지 않는다.
// 화면 복사본은 톤 매핑 전의 선형 HDR 값이다. 증폭도 선형으로 하고, 뒤에 톤 매핑이 부드럽게 눌러 준다.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
// 0..1 켜진 정도(켜고 끌 때 부드럽게 바뀐다)
uniform float amount = 0.0;
// 어두운 곳을 몇 배로 밝힐지
uniform float gain = 30.0;
// 증폭한 밝기가 다가가는 상한(선형). 이보다 밝은 네온·불빛·창은 거의 그대로 둔다(하얗게 타지 않게).
uniform float lift_white = 0.6;
// 하늘(깊이 없음)을 밝히는 정도(땅보다 덜 밝혀 하늘과 땅이 구분되게)
uniform float sky_gain = 0.35;
// 증폭한 빛의 색(sRGB로 적고 선형으로 바뀐다)
uniform vec3 tint : source_color = vec3(0.62, 1.0, 0.58);
// 0이면 본래 색, 1이면 초록 한 가지 색
uniform float tint_mix = 0.7;
uniform float grain = 0.045;
uniform float vignette = 0.42;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = texture(screen_tex, uv).rgb;
	float depth = texture(depth_tex, uv).r;
	float l = max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 0.0);
	float g = depth > 0.0000001 ? gain : 1.0 + (gain - 1.0) * sky_gain;
	// 어두운 곳은 거의 gain배, 밝아질수록 lift_white에 머문다. 본래 더 밝은 곳은 그대로(어두워지지는 않는다).
	float lifted = max(l, g * l / (1.0 + g * l / lift_white));
	vec3 keep = c * (lifted / max(l, 0.00001));
	vec3 nv = mix(keep, tint * lifted, tint_mix);
	// 아주 깜깜한 곳도 바닥 결이 보이게 아주 약한 초록 바탕빛
	nv += tint * 0.008;
	// 알갱이: 화면 좌표와 시간으로 고르게 흩어진 약한 노이즈(밝은 곳에서는 덜 보인다)
	vec2 px = floor(FRAGCOORD.xy * 0.5);
	float n = hash12(px + fract(TIME * 7.13) * 571.0) - 0.5;
	nv *= 1.0 + n * grain * 2.0 / (1.0 + lifted * 4.0);
	// 테두리 어둡게(고글 렌즈 느낌)
	vec2 d = (uv - 0.5) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	float v = 1.0 - vignette * smoothstep(0.42, 1.0, length(d));
	nv *= v;
	ALBEDO = mix(c, max(nv, vec3(0.0)), amount);
	ALPHA = 1.0;
}
