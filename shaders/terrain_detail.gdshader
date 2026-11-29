shader_type spatial;
uniform sampler2D grain_texture : repeat_enable, filter_linear;
varying vec2 land_uv;
void vertex() { land_uv = VERTEX.xz * 0.8; }
void fragment() {
 ALBEDO = COLOR.rgb * texture(grain_texture, land_uv).rgb;
 ROUGHNESS = 0.98;
}
