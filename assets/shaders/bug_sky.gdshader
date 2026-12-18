shader_type sky;
// 8지역 「에#$이21^티*&!」의 하늘: 필드 하늘(sky.gdshader)과 같고, 하늘 몇 칸이 "그려지지 않은" 채 비어 있다.
// 빈 칸은 거의 검은 바탕에 희미한 격자(텅 빈 땅과 같은 무늬)이고 가장자리가 계단처럼 각졌다. 움직이거나 깜빡이지 않는다.
// 값은 BugDayNight(DayNight)가 매 프레임 넣는다.

uniform vec3 top_color : source_color = vec3(0.28, 0.5, 0.85);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.82, 0.92);
uniform vec3 ground_color : source_color = vec3(0.3, 0.33, 0.3);
uniform vec3 glow_color : source_color = vec3(1.0, 0.55, 0.28);
uniform float glow_amount = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float sun_visible = 1.0;
uniform float moon_visible = 0.0;
uniform float star_amount = 0.0;
uniform float cloud_coverage = 0.42;
uniform vec3 cloud_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec2 cloud_offset = vec2(0.0);
uniform float darkness = 0.0;
// 글리치 세기(0 끔 .. 1, BugGlitch가 넣는다): 3초에 한 번 바뀌는 박자로 가끔 하늘의 가는 가로 띠 하나에서 구름이 옆으로 밀리고,
// 빈 칸 안 격자가 반 칸 어긋난다. 밝기가 비슷한 것끼리 옮겨 그려 번쩍이지 않는다.
uniform float glitch = 1.0;
// 그려지지 않은 하늘 칸의 비율(0..1)과 격자선 색, 밤의 정도(격자선이 은은히 빛난다)
uniform float hole_amount = 0.1;
uniform vec3 hole_line : source_color = vec3(0.22, 0.3, 0.46);
uniform float night = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += vnoise(p) * a;
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = dir.y;
	vec3 col;
	if (h >= 0.0) {
		// 하늘 꼭대기는 짙고 지평선으로 갈수록 빠르게 옅어진다(대기층이 두꺼워지는 만큼). 지평선 바로 위는 한 번 더 밝은 띠.
		col = mix(horizon_color, top_color, pow(h, 0.42));
		col += horizon_color * 0.12 * exp(-h * 18.0);
	} else {
		col = mix(horizon_color, ground_color, clamp(-h * 5.0, 0.0, 1.0));
	}
	// 해 뜰 녘·해 질 녘 지평선 노을
	float sun_side = max(dot(normalize(vec2(dir.x, dir.z) + 0.0001), normalize(vec2(sun_dir.x, sun_dir.z) + 0.0001)), 0.0);
	col += glow_color * glow_amount * pow(sun_side, 3.0) * exp(-abs(h) * 6.0);

	// 별(밤에만)
	if (star_amount > 0.0 && h > 0.0) {
		vec3 sp = dir * 220.0;
		vec3 cell = floor(sp);
		float rnd = hash3(cell);
		vec3 center = cell + 0.5 + (vec3(hash3(cell + 1.3), hash3(cell + 2.7), hash3(cell + 4.1)) - 0.5) * 0.6;
		float star = step(0.985, rnd) * smoothstep(0.38, 0.0, length(sp - center));
		float twinkle = 0.65 + 0.35 * sin(TIME * 1.7 + rnd * 60.0);
		col += vec3(0.88, 0.92, 1.0) * star * twinkle * star_amount * 1.6 * smoothstep(0.0, 0.2, h);
	}
	// 해: 가장자리가 조금 어두운 원반(주연 감광) + 둘레의 눈부신 빛무리 + 넓게 퍼진 대기 산란(미 산란, 지평선 가까이 짙다)
	float sd = dot(dir, sun_dir);
	float disc_t = smoothstep(0.9994, 0.99975, sd);
	float limb = sqrt(clamp((sd - 0.9994) / (1.0 - 0.9994), 0.0, 1.0));
	col += vec3(1.0, 0.92, 0.75) * disc_t * (5.5 + 4.0 * limb) * sun_visible;
	col += vec3(1.0, 0.8, 0.55) * pow(max(sd, 0.0), 180.0) * 0.7 * sun_visible;
	float mie = pow(max(sd, 0.0), 10.0) * 0.22 + pow(max(sd, 0.0), 60.0) * 0.35;
	col += mix(vec3(1.0, 0.9, 0.75), glow_color, glow_amount * 0.7) * mie * sun_visible * (0.55 + 0.45 * exp(-max(h, 0.0) * 4.0));
	// 달
	float md = dot(dir, moon_dir);
	float disc = smoothstep(0.99925, 0.9996, md);
	float crater = vnoise(dir.xy * 900.0) * 0.35;
	col = mix(col, vec3(0.86, 0.88, 0.95) * (1.1 - crater), disc * moon_visible);
	col += vec3(0.45, 0.55, 0.8) * pow(max(md, 0.0), 90.0) * 0.25 * moon_visible;

	// 구름: 비틀린 잡음으로 뭉게구름 덩이를 만들고, 해 쪽으로 한 번 더 비춰 그늘진 아랫면과 밝은 가장자리를 낸다.
	// 하늘빛을 구할 때(큐브맵)는 구름을 줄여 계산을 아낀다.
	if (h > 0.02) {
		vec2 uv = dir.xz / (h + 0.12) * 1.6 + cloud_offset;
		// 글리치: 가는 가로 띠 하나에서 구름이 옆으로 밀린다(띠는 박자마다 다른 높이, 세기 1에서 박자의 30%).
		float tear_tick = floor(TIME * 0.33);
		float tear_on = step(1.0 - 0.3 * glitch, hash(vec2(tear_tick, 7.0)));
		float tear_y = mix(0.18, 0.6, hash(vec2(tear_tick, 13.0)));
		uv.x += tear_on * step(abs(h - tear_y), 0.01 + 0.02 * hash(vec2(tear_tick, 3.0))) * 0.4;
		vec2 warp = vec2(fbm(uv * 0.6 + vec2(1.7, 9.2)), fbm(uv * 0.6 + vec2(8.3, 2.8))) - 0.5;
		vec2 cu = uv + warp * 0.9;
		float c = fbm(cu) * 0.75 + fbm(cu * 3.1 + 4.0) * 0.25;
		float cover = smoothstep(1.0 - cloud_coverage, 1.0 - cloud_coverage + 0.22, c);
		vec3 sun_flat = normalize(vec3(sun_dir.x, 0.0, sun_dir.z) + 0.0001);
		float toward = AT_CUBEMAP_PASS ? c : fbm(cu + sun_flat.xz * 0.12) * 0.75 + fbm((cu + sun_flat.xz * 0.12) * 3.1 + 4.0) * 0.25;
		float lit = clamp(0.62 + (c - toward) * 5.0, 0.0, 1.0);
		float thick = smoothstep(1.0 - cloud_coverage, 1.0 - cloud_coverage + 0.45, c);
		vec3 shadow_col = mix(cloud_color * vec3(0.62, 0.66, 0.74), horizon_color * 0.8, 0.25);
		vec3 ccol = mix(shadow_col, cloud_color * 1.06, lit * (1.0 - thick * 0.45));
		// 해 둘레 구름 가장자리가 은빛으로 빛난다.
		float edge = cover * (1.0 - thick);
		ccol += vec3(1.0, 0.9, 0.75) * pow(max(sd, 0.0), 12.0) * edge * 1.4 * sun_visible;
		// 해 쪽 구름은 빛이 비쳐 밝고(전방 산란), 해를 등진 구름 아랫면은 하늘빛을 받아 푸르스름하다.
		ccol *= 1.0 + 0.3 * pow(max(sd, 0.0), 4.0) * sun_visible;
		ccol = mix(ccol, ccol * vec3(0.86, 0.9, 1.04), thick * (1.0 - max(sd, 0.0)) * 0.5);
		// 지평선 쪽 구름은 대기에 묻혀 옅다.
		float fade = smoothstep(0.02, 0.22, h);
		col = mix(col, ccol, cover * fade * 0.9);
		// 높은 새털구름: 바람 방향으로 길게 늘어진 옅은 줄
		if (!AT_CUBEMAP_PASS) {
			vec2 hu = dir.xz / (h + 0.3) * vec2(0.7, 3.2) + cloud_offset * 0.4 + vec2(3.0, 1.0);
			float ci = smoothstep(0.55, 0.85, fbm(hu)) * smoothstep(0.1, 0.4, h) * (1.0 - cover);
			col = mix(col, cloud_color * 1.02, ci * 0.35);
		}
	}
	// 그려지지 않은 하늘 칸: 방위각·높이로 나눈 큰 칸 가운데 몇 개(지평선 위 6°~65°)가 텅 비어 있다.
	if (!AT_CUBEMAP_PASS && h > 0.16 && h < 0.85) {
		float az = atan(dir.x, dir.z) / 6.2831853 + 0.5;
		float el = asin(clamp(h, -1.0, 1.0)) / 1.5707963;
		vec2 cell_uv = vec2(az * 36.0, el * 9.0);
		vec2 c0 = floor(cell_uv);
		float pick = hash(c0 + vec2(17.0, 3.0));
		// 이웃 칸과 이어 붙어 계단 모양 덩어리가 되게, 잘게 나눈 칸에서도 한 번 더 고른다
		vec2 sub = floor(cell_uv * 3.0);
		float sub_pick = hash(sub + vec2(5.0, 11.0));
		float hole = step(1.0 - hole_amount, pick) * step(0.18, sub_pick);
		if (hole > 0.5) {
			// 글리치: 칸마다 2초 박자로 가끔(세기 1에서 25%) 격자가 반 칸 어긋난다.
			float slip = step(1.0 - 0.25 * glitch, hash(c0 + floor(TIME * 0.5) * 1.7)) * 0.5;
			vec2 g = abs(fract(cell_uv * 6.0 + vec2(slip, 0.0)) - 0.5);
			vec2 fw = max(fwidth(cell_uv * 6.0), vec2(1e-4));
			float line = max(1.0 - smoothstep(0.0, fw.x * 1.5, 0.5 - g.x), 1.0 - smoothstep(0.0, fw.y * 1.5, 0.5 - g.y));
			vec3 hc = vec3(0.012, 0.012, 0.02) + hole_line * line * (0.35 + 0.65 * night);
			col = mix(col, hc, 0.96);
		}
	}
	col *= (1.0 - darkness);
	COLOR = col;
}
