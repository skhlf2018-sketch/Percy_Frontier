shader_type canvas_item;
// 8지역 「에#$이21^티*&!」의 화면 글리치 띠(BugGlitch가 가끔 아주 잠깐 띄운다): 화면 가로 띠 하나의 3D 그림을 옆으로 조금 밀고,
// 빨강·파랑을 몇 픽셀 어긋나게 읽는다(색 어긋남). 띠 밖은 그리지 않는다(띠 크기의 ColorRect에만 붙인다).
// 밝기는 바꾸지 않는다(그림을 옮겨 읽기만 한다). HUD는 이 층 위에 그려져 늘 또렷하다.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
// 화면 너비 비율로 옆으로 미는 양
uniform float shift = 0.01;
// 색 어긋남(화면 너비 비율)
uniform float split = 0.002;

void fragment() {
	vec2 uv = SCREEN_UV;
	uv.x = clamp(uv.x + shift, 0.0, 1.0);
	float r = textureLod(screen_tex, vec2(clamp(uv.x + split, 0.0, 1.0), uv.y), 0.0).r;
	vec2 gb = textureLod(screen_tex, uv, 0.0).gb;
	float b = textureLod(screen_tex, vec2(clamp(uv.x - split, 0.0, 1.0), uv.y), 0.0).b;
	COLOR = vec4(r, gb.x, b, 1.0);
}
