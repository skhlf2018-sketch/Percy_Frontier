shader_type spatial;
// 나무·덤불(TreeKit): 나무껍질 관과 잎가지·솔잎 가지 카드를 한 재질로 그린다(2판: 부피 있는 수관).
// UV2.x = 종류(0 껍질, 1 잎가지, 2 솔잎 가지), UV2.y = 카드마다 다른 난수. 정점 색 RGB = 바탕색(sRGB, 선형으로 바꿔 쓴다),
// A = 나무 전체가 휘는 정도. CUSTOM0: x 가지 위상, y 가지 흔들림, z 구운 가림(1 - 차폐), w 잎 떨림(카드 밑 0 → 끝 1).
// 바람은 세 겹이다: 나무 전체가 천천히 휘고, 가지는 저마다 다른 위상으로 출렁이고, 잎 끝은 잘게 떤다.
// 잎 카드는 알파로 오려 내고(그림자도 오려진 모양), 정점 법선(뭉치마다 둥글게 굽힌 법선)을 앞뒷면 모두 그대로 쓴다.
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
// 화질 단계(0~3, RenderQuality가 넣는다)
global uniform float gfx_quality;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1.0, 0.0)), u.x), mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), u.x), u.y);
}

varying float kind;
varying float rnd;
varying float baked_ao;
varying float tree_rnd;
varying float height01;
varying vec3 obj_pos;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	tree_rnd = hash1(wp.xz * 0.37);
	float w = COLOR.a;
	vec2 wd = normalize(wind_dir);
	// 1) 나무 전체: 느린 큰 출렁임과 돌풍
	float phase = TIME * wind_speed + wp.x * 0.11 + wp.z * 0.09;
	float gust = sin(phase) * 0.55 + sin(phase * 2.7 + 1.3) * 0.22 + sin(phase * 0.37) * 0.35;
	vec2 d = wd * gust * wind_strength * w * w;
	// 2) 가지: 저마다 다른 위상으로 위아래·옆으로 출렁인다(가지 끝일수록 크다).
	float bphase = CUSTOM0.x * 6.2831 + tree_rnd * 3.0;
	float bflex = CUSTOM0.y;
	float bs = sin(TIME * wind_speed * 1.9 + bphase) * 0.6 + sin(TIME * wind_speed * 3.1 + bphase * 1.7) * 0.3;
	float gust_amt = 0.6 + 0.4 * (gust * 0.5 + 0.5);
	VERTEX.y += bs * 0.07 * bflex * gust_amt;
	d += vec2(-wd.y, wd.x) * bs * 0.05 * bflex * gust_amt;
	VERTEX.x += d.x;
	VERTEX.z += d.y;
	kind = UV2.x;
	rnd = UV2.y;
	baked_ao = 1.0 - CUSTOM0.z;
	height01 = clamp(VERTEX.y / 12.0, 0.0, 1.0);
	obj_pos = VERTEX;
	// 3) 잎의 잔떨림(카드 끝일수록 크다)
	if (kind > 0.5) {
		float f = sin(TIME * 6.3 + rnd * 40.0 + VERTEX.y * 2.0) * 0.6 + sin(TIME * 9.7 + rnd * 17.0) * 0.4;
		VERTEX += NORMAL * f * 0.035 * CUSTOM0.w * (0.4 + w);
	}
}

void fragment() {
	// 앞뒷면 모두 정점 법선(수관 법선·껍질 법선)을 그대로 쓴다.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	if (kind < 0.5) {
		vec4 b = texture(bark_tex, UV);
		// 굵은 결 한 겹(크게 비춘 같은 텍스처의 높이): 세로로 길게 갈라진 골
		float ridge = texture(bark_tex, UV * vec2(0.37, 0.11) + tree_rnd).a;
		float cav = smoothstep(0.75, 0.25, b.a) * 0.6 + smoothstep(0.45, 0.2, ridge) * 0.4;
		vec3 base = srgb_to_linear(COLOR.rgb) * bark_gain;
		base *= 0.72 + 0.55 * b.a + 0.2 * (ridge - 0.5);
		// 지의류(희끄무레한 얼룩)와 이끼: 줄기의 위를 보는 면·밑동·골에 먼저 낀다(잡음 하나로 함께 정한다).
		float wy = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		float blot = vnoise(obj_pos.xz * 3.0 + obj_pos.y * 1.7 + tree_rnd * 13.0);
		float lichen = smoothstep(0.66, 0.8, blot) * (1.0 - cav);
		base = mix(base, vec3(0.32, 0.34, 0.27) * bark_gain * 0.42, lichen * 0.5);
		float low = 1.0 - smoothstep(0.2, 1.6, obj_pos.y);
		float moss = clamp(smoothstep(0.15, 0.7, wy) * 0.6 + low * 0.55, 0.0, 1.0) * smoothstep(0.8, 0.3, b.a);
		moss *= 0.4 + 0.6 * (1.0 - blot);
		base = mix(base, vec3(0.08, 0.11, 0.04) * bark_gain, moss * 0.65);
		ALBEDO = base;
		NORMAL_MAP = b.rgb;
		NORMAL_MAP_DEPTH = 1.8;
		ROUGHNESS = mix(0.95, 0.8, moss);
		SPECULAR = 0.18;
		AO = mix(0.6, 1.0, b.a) * (1.0 - cav * 0.2) * mix(0.5, 1.0, baked_ao);
		AO_LIGHT_AFFECT = 0.3;
	} else {
		vec4 t = kind < 1.5 ? texture(leaf_tex, UV) : texture(needle_tex, UV);
		float dist = length(VERTEX);
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = mix(alpha_cut, alpha_cut_far, smoothstep(15.0, 110.0, dist));
		vec3 tint = srgb_to_linear(COLOR.rgb) * (0.86 + 0.28 * rnd);
		// 가지마다 조금 다른 잎 색(새순은 노랗게, 묵은 잎은 푸르게), 나무마다도 조금 다르다.
		tint *= mix(vec3(0.9, 1.0, 1.1), vec3(1.12, 1.06, 0.74), fract(rnd * 5.17));
		tint *= mix(vec3(0.94, 1.0, 1.04), vec3(1.06, 1.02, 0.9), tree_rnd);
		// 볕을 받는 바깥 잎은 밝고 누렇게, 수관 속 잎은 짙고 푸르게
		float ao = baked_ao;
		tint *= mix(vec3(0.8, 0.88, 0.9), vec3(1.08, 1.05, 0.92), smoothstep(0.35, 1.0, ao));
		vec3 col = t.rgb * tint * leaf_gain;
		ALBEDO = col;
		// 잎 앞면은 매끈해 햇빛을 받으면 반짝이고, 잎맥 결(질감 어두운 곳)은 거칠다.
		ROUGHNESS = mix(0.8, 0.5, clamp(dot(t.rgb, vec3(0.33)) * 2.0, 0.0, 1.0));
		SPECULAR = 0.38;
		// 잎은 빛을 통과시킨다(역광에서 노랗게 빛난다). 수관 속 잎은 겹쳐 덜 비친다.
		BACKLIGHT = col * vec3(0.85, 0.95, 0.45) * mix(0.35, 1.0, ao);
		// 수관 안쪽(구운 차폐)과 아래를 향한 면은 어둡다.
		float down = clamp(dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz) * 0.5 + 0.6, 0.0, 1.0);
		AO = clamp(mix(0.7, 1.0, down) * mix(0.55, 1.0, ao), 0.0, 1.0);
		AO_LIGHT_AFFECT = 0.25;
	}
}
