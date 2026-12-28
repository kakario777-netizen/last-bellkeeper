shader_type canvas_item;
render_mode blend_mul, unshaded;
// 등불·횃불·안개. 결과 색을 화면에 곱한다(1 = 그대로, 0 = 칠흑)
uniform sampler2D fog : filter_linear, repeat_disable; // r 지금 보임, g 가 봄
uniform vec2 vs;       // 화면 크기(점)
uniform vec2 off;      // 0,0 칸의 화면 위치
uniform vec2 hero;     // 칸 단위
uniform float rad = 6.0;
uniform float t;
uniform vec4 lamp[24]; // x, y, 반지름, 세기
uniform int nl = 0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 c = (UV * vs - off) / 16.0;
	vec2 px = floor(c * 24.0);
	c = (px + 0.5) / 24.0;                       // 그림 점 크기에 맞춘다
	vec2 f = texture(fog, c / 48.0).rg;
	float vis = smoothstep(0.12, 0.95, f.r), seen = smoothstep(0.12, 0.95, f.g);
	float mist = noise(c * 0.55 + vec2(t * 0.10, t * 0.04)) * 0.6 + noise(c * 1.4 - vec2(t * 0.07, 0.0)) * 0.4;
	float d = distance(c, hero);
	float l = pow(clamp(1.0 - d / rad, 0.0, 1.0), 1.15);
	vec3 col = vec3(0.115, 0.122, 0.200) * (0.55 + mist * 0.9) * max(vis, seen * 0.85);
	col += vis * l * vec3(1.02, 0.84, 0.62);
	for (int i = 0; i < nl; i++) {
		float q = clamp(1.0 - distance(c, lamp[i].xy) / lamp[i].z, 0.0, 1.0);
		col += max(vis, seen * 0.30) * q * q * lamp[i].w * vec3(1.0, 0.60, 0.28);
	}
	float b = mod(px.x, 2.0) * 0.5 + mod(px.y, 2.0) * 0.25 + mod(px.x + px.y, 2.0) * 0.125; // 도트 느낌의 계단
	col = floor(col * 18.0 + b) / 18.0;
	col /= max(1.0, max(col.r, max(col.g, col.b))); // 밝은 곳도 불빛 색을 잃지 않게
	COLOR = vec4(col, 1.0);
}
