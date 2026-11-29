shader_type canvas_item;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float lightness = max(tex.r, max(tex.g, tex.b));
	float edge = smoothstep(0.025, 0.11, lightness);
	float foot = 1.0 - smoothstep(0.78, 1.0, UV.y);
	COLOR = vec4(tex.rgb, tex.a * edge * foot) * COLOR;
}
