shader_type spatial;
// 강과 연못의 수면: 깊이에 따라 색이 짙어지고, 가장자리에 흰 거품, 잔물결 법선.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, depth_draw_always;

uniform vec3 shallow_color : source_color = vec3(0.32, 0.52, 0.5);
uniform vec3 deep_color : source_color = vec3(0.08, 0.2, 0.24);
uniform float depth_range = 1.4;
uniform float foam_range = 0.22;
uniform sampler2D depth_texture : hint_depth_texture, filter_linear;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
// 화질 단계(0~3, RenderQuality가 넣는다). 높음 이상에서 물 밑이 일렁여 보이는 굴절을 쓴다.
global uniform float gfx_quality;
// 야간투시 세기(NightVision이 넣는다). 물은 야간투시 화면 뒤에 그려지므로 켜져 있으면 물을 비치게 해 초록 화면이 보이게 한다.
global uniform float night_vision_amount;
// 늪(연못과 늪턱 구렁): 흐린 녹갈색 물과 물 위에 뜬 조류. xy = 중심(x, z), z = 반지름
uniform vec4 murk_a = vec4(-150.0, 172.0, 40.0, 0.0);
uniform vec4 murk_b = vec4(-196.0, 208.0, 34.0, 0.0);
uniform vec3 murk_shallow : source_color = vec3(0.3, 0.32, 0.2);
uniform vec3 murk_deep : source_color = vec3(0.1, 0.11, 0.06);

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

varying vec3 world_pos;

// 잔물결 높이의 기울기: 방향과 크기가 다른 물결 셋을 겹친다(유한 차분).
vec2 ripple_grad(vec2 p, float t) {
	vec2 g = vec2(0.0);
	float e = 0.05;
	vec2 dirs[3] = vec2[](vec2(1.0, 0.35), vec2(-0.45, 1.0), vec2(0.8, -0.7));
	float freqs[3] = float[](0.55, 1.3, 3.1);
	float amps[3] = float[](0.5, 0.3, 0.14);
	for (int i = 0; i < 3; i++) {
		vec2 q = p * freqs[i] + normalize(dirs[i]) * t * (0.4 + 0.25 * float(i));
		float h0 = vnoise(q);
		float hx = vnoise(q + vec2(e, 0.0));
		float hz = vnoise(q + vec2(0.0, e));
		g += vec2(hx - h0, hz - h0) / e * amps[i] * freqs[i];
	}
	return g;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float depth_raw = texture(depth_texture, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	vec4 view = INV_PROJECTION_MATRIX * ndc;
	view.xyz /= view.w;
	float water_depth = clamp(VERTEX.z - view.z, 0.0, 100.0);
	float t = clamp(water_depth / depth_range, 0.0, 1.0);
	vec2 flow = world_pos.xz * 0.6 + vec2(TIME * 0.35, TIME * 0.22);
	float ripple = vnoise(flow) * 0.6 + vnoise(flow * 2.7 - vec2(TIME * 0.5, 0.0)) * 0.4;
	float murk = max(smoothstep(murk_a.z + 8.0, murk_a.z - 6.0, distance(world_pos.xz, murk_a.xy)),
		smoothstep(murk_b.z + 6.0, murk_b.z - 6.0, distance(world_pos.xz, murk_b.xy)));
	vec3 col = mix(mix(shallow_color, deep_color, t), mix(murk_shallow, murk_deep, sqrt(t)), murk);
	float foam = smoothstep(foam_range, 0.0, water_depth) * (0.6 + 0.4 * ripple) * (1.0 - murk * 0.6);
	col = mix(col, vec3(0.85, 0.9, 0.9), foam * 0.7);
	// 늪에 뜬 조류(개구리밥): 잘게 끊긴 녹색 얼룩, 바람에 천천히 흐른다
	vec2 ap = world_pos.xz * 2.6 + vec2(TIME * 0.05, TIME * 0.03);
	// 물가(얕은 곳)와 군데군데에만 잘게 모인다.
	float patch = smoothstep(0.45, 0.75, vnoise(world_pos.xz * 0.3)) * (1.0 - smoothstep(0.25, 0.7, t) * 0.7);
	float algae = smoothstep(0.62, 0.72, vnoise(ap) * 0.55 + vnoise(ap * 3.7) * 0.45) * murk * patch;
	ALBEDO = mix(col, vec3(0.3, 0.4, 0.13), algae * 0.8);
	ALPHA = mix(mix(0.55, 0.92, t), mix(0.8, 0.97, t), murk);
	ALPHA = max(ALPHA, algae);
	ROUGHNESS = mix(0.04, 0.14, murk) + algae * 0.6;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	// 물결 법선: 가까울수록 또렷하고 멀면 잔잔하다(멀리서 반짝이 잡음이 일지 않게).
	float dist = length(VERTEX);
	vec2 g = ripple_grad(world_pos.xz, TIME) * mix(0.16, 0.05, smoothstep(5.0, 60.0, dist)) * (1.0 - algae);
	vec3 wn = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	// 비스듬히 볼수록 하늘이 비쳐(프레넬) 물빛이 옅어지고 불투명해진다.
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO *= 1.0 - fres * 0.5;
	ALPHA = mix(ALPHA, 1.0, fres * 0.7);
	// 굴절(높음 이상): 물결 기울기만큼 물 밑 화면을 비틀어 읽고, 깊이에 따라 물빛으로 흡수시킨 뒤 불투명하게 그린다.
	// 물 위에 있는 것(물보다 가까운 것)은 비틀지 않는다(가장자리 번짐 방지).
	if (gfx_quality >= 2.0) {
		vec2 off = g * 0.045 * (1.0 - smoothstep(4.0, 80.0, dist)) * clamp(water_depth * 2.0, 0.0, 1.0);
		vec2 ruv = SCREEN_UV + off;
		float rd = texture(depth_texture, ruv).r;
		vec4 rv = INV_PROJECTION_MATRIX * vec4(ruv * 2.0 - 1.0, rd, 1.0);
		rv.xyz /= rv.w;
		if (rv.z > VERTEX.z) {
			ruv = SCREEN_UV;
		}
		vec3 under = textureLod(screen_texture, ruv, 0.0).rgb;
		// 빛 흡수(비어-람베르트): 깊을수록 빨강부터 사라져 물빛이 된다. 늪은 흐려 빨리 막힌다.
		vec3 absorb = mix(vec3(0.9, 0.32, 0.22), vec3(1.6, 1.2, 0.9), murk);
		vec3 trans = exp(-absorb * water_depth * 1.3);
		// 물 밑 화면은 이미 빛을 받은 색이라 빛(EMISSION)으로 내보내고, 물 자체(흐린 물빛·거품·조류)만 빛을 받는다.
		float cover = clamp(foam * 0.7 + algae * 0.8, 0.0, 1.0);
		vec3 body = col * (1.0 - trans);
		vec3 cover_col = mix(vec3(0.85, 0.9, 0.9), vec3(0.3, 0.4, 0.13), step(foam * 0.7, algae * 0.8));
		ALBEDO = mix(body, cover_col, cover) * (1.0 - fres * 0.5);
		EMISSION = under * trans * (1.0 - cover) * (1.0 - fres * 0.6);
		ALPHA = 1.0;
	}
	// 야간투시: 물 밑 초록 화면이 비쳐 보이게 물을 옅게 하고, 물결 반짝임만 초록으로 남긴다.
	if (night_vision_amount > 0.001) {
		EMISSION *= 1.0 - night_vision_amount;
		ALPHA = mix(ALPHA, 0.3 + 0.25 * fres, night_vision_amount);
		EMISSION += vec3(0.12, 0.3, 0.1) * night_vision_amount * (0.15 + 0.35 * ripple + fres * 0.5);
	}
}
