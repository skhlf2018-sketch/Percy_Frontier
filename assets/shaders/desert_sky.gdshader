shader_type sky;
// 사막 하늘(세디아): 짙푸른 하늘 꼭대기에서 모래 먼지로 뿌연 지평선까지 세 단계로 물든다(파랑과 모래빛이 섞여 보랏빛이 되지 않게
// 가운데에 옅은 하늘빛을 둔다). 해 둘레는 먼지에 빛이 퍼져 크게 번지고, 구름은 높고 옅은 새털구름 몇 줄뿐이다.
// 해 질 녘에는 해 쪽 지평선이 붉게 타고 반대쪽에 분홍 띠(밤의 그림자 위)가 걸린다. 밤에는 별이 많고 은하수가 지나간다.
// 값은 DesertDayNight가 매 프레임 넣는다(필드 하늘 sky.gdshader와 이름이 같은 값은 같은 뜻이다).

uniform vec3 top_color : source_color = vec3(0.16, 0.38, 0.78);
uniform vec3 mid_color : source_color = vec3(0.5, 0.7, 0.9);
uniform vec3 horizon_color : source_color = vec3(0.92, 0.86, 0.74);
uniform vec3 ground_color : source_color = vec3(0.5, 0.42, 0.32);
uniform vec3 glow_color : source_color = vec3(1.0, 0.45, 0.18);
uniform vec3 belt_color : source_color = vec3(0.85, 0.55, 0.6);
uniform float glow_amount = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float sun_visible = 1.0;
uniform float moon_visible = 0.0;
uniform float star_amount = 0.0;
// 먼지: 지평선 띠의 두께와 해 둘레 번짐
uniform float dust = 0.6;
uniform vec3 dust_color : source_color = vec3(0.95, 0.82, 0.62);
uniform float cloud_coverage = 0.2;
uniform vec3 cloud_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec2 cloud_offset = vec2(0.0);
uniform float darkness = 0.0;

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
	float sd = dot(dir, sun_dir);
	float sun_side = max(dot(normalize(vec2(dir.x, dir.z) + 0.0001), normalize(vec2(sun_dir.x, sun_dir.z) + 0.0001)), 0.0);
	if (h >= 0.0) {
		// 지평선(먼지) → 옅은 하늘빛 → 짙은 꼭대기
		float t1 = smoothstep(0.0, 0.16 + dust * 0.1, h);
		float t2 = smoothstep(0.08, 0.75, h);
		col = mix(horizon_color, mid_color, t1);
		col = mix(col, top_color, pow(t2, 0.8));
	} else {
		col = mix(horizon_color, ground_color, clamp(-h * 6.0, 0.0, 1.0));
	}
	// 지평선 먼지 띠: 해 쪽이 더 밝다.
	float band = exp(-abs(h) * (14.0 - dust * 6.0));
	col = mix(col, dust_color * (0.85 + 0.35 * pow(sun_side, 2.0)) * (0.35 + 0.65 * sun_visible) + horizon_color * 0.2, band * dust * 0.55);
	// 해 질 녘: 해 쪽 지평선이 붉고, 반대쪽 낮은 하늘에 분홍 띠
	col += glow_color * glow_amount * pow(sun_side, 2.5) * exp(-abs(h) * 4.5) * 1.2;
	float anti = pow(max(-dot(normalize(vec2(dir.x, dir.z) + 0.0001), normalize(vec2(sun_dir.x, sun_dir.z) + 0.0001)), 0.0), 1.5);
	col = mix(col, belt_color, glow_amount * anti * smoothstep(0.0, 0.08, h) * smoothstep(0.35, 0.1, h) * 0.45);

	// 별과 은하수(밤에만)
	if (star_amount > 0.0 && h > 0.0) {
		vec3 sp = dir * 260.0;
		vec3 cell = floor(sp);
		float rnd = hash3(cell);
		vec3 center = cell + 0.5 + (vec3(hash3(cell + 1.3), hash3(cell + 2.7), hash3(cell + 4.1)) - 0.5) * 0.6;
		float star = step(0.978, rnd) * smoothstep(0.36, 0.0, length(sp - center));
		float bright = 0.5 + 1.5 * pow(hash3(cell + 7.7), 6.0);
		float twinkle = 0.65 + 0.35 * sin(TIME * 1.7 + rnd * 60.0);
		vec3 star_col = mix(vec3(1.0, 0.85, 0.7), vec3(0.8, 0.88, 1.0), hash3(cell + 3.3));
		col += star_col * star * twinkle * bright * star_amount * 1.6 * smoothstep(0.0, 0.15, h);
		// 은하수: 하늘을 비스듬히 가로지르는 옅은 띠와 그 안의 어두운 먼지 줄
		vec3 gal_n = normalize(vec3(0.35, 0.45, 0.82));
		float gd = dot(dir, gal_n);
		// 띠를 따라가는 좌표(띠의 극에서만 모이고, 그곳은 띠 밖이라 줄무늬가 생기지 않는다)
		vec3 gal_u = normalize(cross(gal_n, vec3(0.0, 1.0, 0.0)));
		vec3 gal_v = cross(gal_n, gal_u);
		vec2 gp = vec2(atan(dot(dir, gal_v), dot(dir, gal_u)) * 4.0, gd * 8.0);
		float milky = exp(-gd * gd * 22.0) * smoothstep(0.3, 0.8, fbm(gp * 1.5 + 3.0));
		milky *= 1.0 - 0.6 * smoothstep(0.5, 0.75, fbm(gp * 2.6 + 11.0)) * exp(-gd * gd * 60.0);
		col += vec3(0.55, 0.6, 0.75) * milky * star_amount * 0.07 * smoothstep(0.0, 0.3, h);
	}
	// 해: 원반, 가까운 테두리 빛, 먼지에 넓게 번진 빛
	col += vec3(1.0, 0.94, 0.8) * smoothstep(0.9994, 0.99972, sd) * 10.0 * sun_visible;
	col += vec3(1.0, 0.86, 0.6) * pow(max(sd, 0.0), 220.0) * 0.9 * sun_visible;
	col += dust_color * pow(max(sd, 0.0), 10.0) * (0.12 + 0.2 * dust) * sun_visible;
	// 달
	float md = dot(dir, moon_dir);
	float disc = smoothstep(0.99925, 0.9996, md);
	float crater = vnoise(dir.xy * 900.0) * 0.35;
	col = mix(col, vec3(0.9, 0.9, 0.95) * (1.15 - crater), disc * moon_visible);
	col += vec3(0.45, 0.55, 0.8) * pow(max(md, 0.0), 80.0) * 0.3 * moon_visible;

	// 구름: 높고 옅은 새털구름 줄(바람 방향으로 길다)과 드문 작은 구름 덩이
	if (h > 0.02) {
		vec2 hu = dir.xz / (h + 0.35) * vec2(0.9, 1.9) + cloud_offset * 0.5 + vec2(3.0, 1.0);
		float ci = smoothstep(0.55, 0.85, fbm(hu)) * smoothstep(0.05, 0.3, h) * smoothstep(0.85, 0.5, h);
		vec3 ci_col = cloud_color * (1.0 + 0.35 * pow(max(sd, 0.0), 6.0) * sun_visible);
		col = mix(col, ci_col, ci * 0.42);
		if (!AT_CUBEMAP_PASS) {
			vec2 uv = dir.xz / (h + 0.12) * 1.4 + cloud_offset;
			float c = fbm(uv + vec2(fbm(uv * 0.5 + 4.0), 0.0) * 0.6);
			float cover = smoothstep(1.0 - cloud_coverage, 1.0 - cloud_coverage + 0.2, c) * smoothstep(0.03, 0.2, h);
			vec3 cc = mix(cloud_color * vec3(0.78, 0.78, 0.82), cloud_color * 1.05, smoothstep(0.4, 0.8, c));
			col = mix(col, cc, cover * 0.7);
		}
	}
	col *= (1.0 - darkness);
	COLOR = col;
}
