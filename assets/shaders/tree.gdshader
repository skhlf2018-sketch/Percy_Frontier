shader_type spatial;
// 나무·덤불(TreeKit): 나무껍질 관과 잎가지·솔잎 가지 카드를 한 재질로 그린다.
// UV2.x = 종류(0 껍질, 1 잎가지, 2 솔잎 가지), UV2.y = 카드마다 다른 난수. 정점 색 RGB = 바탕색(sRGB, 선형으로 바꿔 쓴다), A = 흔들림.
// 잎 카드는 알파로 오려 내고(그림자도 오려진 모양), 수관 법선을 앞뒷면 모두 그대로 써 수관이 부드럽게 빛을 받는다.
render_mode diffuse_burley, cull_disabled;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D needle_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bark_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wind_strength = 0.16;
uniform float wind_speed = 1.1;
uniform vec2 wind_dir = vec2(1.0, 0.35);
uniform float alpha_cut = 0.5;
// 멀리서는 잎이 얇아 보이지 않도록 오려 내는 기준을 낮춘다.
uniform float alpha_cut_far = 0.22;
// 바탕색 밝기(껍질, 잎)
uniform float bark_gain = 1.7;
uniform float leaf_gain = 3.4;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

varying float kind;
varying float rnd;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float w = COLOR.a;
	float phase = TIME * wind_speed + wp.x * 0.11 + wp.z * 0.09;
	float gust = sin(phase) * 0.55 + sin(phase * 2.7 + 1.3) * 0.22 + sin(phase * 0.37) * 0.35;
	vec2 d = normalize(wind_dir) * gust * wind_strength * w * w;
	VERTEX.x += d.x;
	VERTEX.z += d.y;
	kind = UV2.x;
	rnd = UV2.y;
	// 잎의 잔떨림
	if (kind > 0.5) {
		float f = sin(TIME * 5.3 + rnd * 40.0 + VERTEX.y * 2.0) * 0.03 * w;
		VERTEX += NORMAL * f;
	}
}

void fragment() {
	// 앞뒷면 모두 정점 법선(수관 법선·껍질 법선)을 그대로 쓴다.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	if (kind < 0.5) {
		vec4 b = texture(bark_tex, UV);
		ALBEDO = srgb_to_linear(COLOR.rgb) * bark_gain * (0.5 + 0.7 * b.a);
		// 줄기의 위를 보는 면·밑동에 낀 이끼(껍질 골에 먼저 낀다)
		float wy = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		float moss = smoothstep(0.15, 0.7, wy) * smoothstep(0.75, 0.35, b.a) * 0.55;
		ALBEDO = mix(ALBEDO, vec3(0.06, 0.09, 0.03) * bark_gain, moss);
		NORMAL_MAP = b.rgb;
		NORMAL_MAP_DEPTH = 1.3;
		ROUGHNESS = 0.92;
		SPECULAR = 0.2;
		AO = mix(0.55, 1.0, b.a);
		AO_LIGHT_AFFECT = 0.4;
	} else {
		vec4 t = kind < 1.5 ? texture(leaf_tex, UV) : texture(needle_tex, UV);
		float dist = length(VERTEX);
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = mix(alpha_cut, alpha_cut_far, smoothstep(15.0, 110.0, dist));
		vec3 tint = srgb_to_linear(COLOR.rgb) * (0.86 + 0.28 * rnd);
		// 가지마다 조금 다른 잎 색(새순은 노랗게, 묵은 잎은 푸르게)
		tint *= mix(vec3(0.9, 1.0, 1.1), vec3(1.12, 1.06, 0.74), fract(rnd * 5.17));
		vec3 col = t.rgb * tint * leaf_gain;
		ALBEDO = col;
		// 잎 앞면은 매끈해 햇빛을 받으면 반짝이고, 잎맥 결(질감 어두운 곳)은 거칠다.
		ROUGHNESS = mix(0.78, 0.55, clamp(dot(t.rgb, vec3(0.33)) * 2.0, 0.0, 1.0));
		SPECULAR = 0.36;
		// 잎은 빛을 통과시킨다(역광에서 노랗게 빛난다).
		BACKLIGHT = col * vec3(0.7, 0.78, 0.45);
		// 수관 안쪽(아래를 향한 면)은 어둡게
		AO = mix(0.55, 1.0, clamp(dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz) * 0.5 + 0.6, 0.0, 1.0));
		AO_LIGHT_AFFECT = 0.5;
	}
}
