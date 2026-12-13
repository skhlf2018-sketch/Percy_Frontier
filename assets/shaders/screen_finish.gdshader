shader_type canvas_item;
// 화면 마무리(ScreenFinish): 곱하기로 덮어 가장자리를 아주 조금 어둡게(비네트) 하고, 아주 약한 필름 그레인을 얹는다.
// 곱하기라 밝게는 못 하고 아주 조금 어둡게만 한다(그레인도 어두운 알갱이만).
render_mode blend_mul, unshaded;

uniform float vignette = 0.2;
uniform float grain = 0.02;

void fragment() {
	vec2 uv = SCREEN_UV - 0.5;
	// 화면 비율을 고려해 둥글게(가로가 긴 화면에서 위아래가 너무 어두워지지 않게)
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float d = length(uv * vec2(aspect, 1.0)) / length(vec2(0.5 * aspect, 0.5));
	float v = smoothstep(0.45, 1.05, d);
	float k = 1.0 - vignette * v * v;
	if (grain > 0.0) {
		vec2 p = floor(FRAGCOORD.xy) + vec2(fract(TIME * 7.13) * 413.0, fract(TIME * 3.71) * 271.0);
		float n = fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
		k *= 1.0 - grain * n;
	}
	COLOR = vec4(vec3(k), 1.0);
}
