shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool road = false;
uniform bool fine_detail = true;
uniform vec4 region_tint : source_color = vec4(1.0);
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 large_grain = texture(grain, world_xz * 0.115).rgb;
	vec3 small_grain = large_grain;
	if (fine_detail) {
		small_grain = texture(grain, mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * world_xz * 0.34).rgb;
	}
	float dust = mix(large_grain.g, small_grain.g, 0.35);
	float meadow = mix(large_grain.r, small_grain.r, 0.41);
	float ground = mix(meadow, dust, COLOR.a);
	float waviness = 0.018 * sin(UV.y * 3.3 + 2.0 * dust);
	float road_edge = smoothstep(0.62, 0.99, abs(UV.x + waviness)) * 0.12;
	float tracks = (1.0 - smoothstep(0.07, 0.20, abs(abs(UV.x + waviness) - 0.43))) * (0.051 + dust * 0.092);
	float wear = (ground - 0.5) * 0.43 + (large_grain.b - 0.5) * 0.052;
	vec3 pigment = COLOR.rgb * (1.0 + wear - (road ? road_edge + tracks : 0.0));
	ALBEDO = (OUTPUT_IS_SRGB ? pigment : pow(pigment, vec3(2.2))) * region_tint.rgb;
	ROUGHNESS = 1.0;
}
