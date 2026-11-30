shader_type spatial;
render_mode unshaded;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float crests(vec2 at) {
	return sin(at.x * 2.1 + at.y * 4.5 + sin(at.x * 0.48 - at.y * 0.66) * 2.5);
}

void fragment() {
	float bank = min(UV.y, 1.0 - UV.y);
	vec2 flow = world_xz - vec2(TIME * 0.55, 0.0);
	float islands = texture(grain, vec2(flow.x * 0.082, flow.y * 0.19)).r;
	float glints = texture(grain, vec2(flow.x * 0.18, flow.y * 0.82 + islands * 0.13)).b;
	float wave = crests(flow) * 0.5 + crests(flow * 1.83 + vec2(9.1, -1.3)) * 0.26;
	float reflecting = smoothstep(0.44, 0.88, wave * 0.43 + islands * 0.68);
	float littoral = 1.0 - smoothstep(0.004, 0.21, bank);
	float silt = 1.0 - smoothstep(0.01, 0.115, bank + (islands - 0.5) * 0.065);
	vec3 depth = vec3(0.055, 0.255, 0.31);
	vec3 shallows = vec3(0.20, 0.53, 0.48);
	vec3 pigment = mix(depth, shallows, littoral * 0.88 + smoothstep(0.27, 0.76, islands) * 0.27);
	pigment = mix(pigment, vec3(0.62, 0.63, 0.44), silt * 0.52);
	pigment += vec3(0.19, 0.29, 0.26) * reflecting * smoothstep(0.22, 0.80, glints);
	float lap = abs(bank - 0.020 - wave * 0.009 - (islands - 0.5) * 0.027);
	float foam = (1.0 - smoothstep(0.004, 0.015, lap)) * smoothstep(0.46, 0.71, glints);
	ALBEDO = mix(pigment, vec3(0.80, 0.86, 0.64), foam * 0.59);
}
