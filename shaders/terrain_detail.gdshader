shader_type spatial;
varying vec3 land_position;
void vertex() { land_position = VERTEX; }
void fragment() {
 vec2 cell = floor(land_position.xz * 46.0);
 float grain = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
 float strata = sin(land_position.y * 24.0 + land_position.x * 0.4) * 0.018;
 ALBEDO = pow(COLOR.rgb, vec3(2.2)) * (0.93 + grain * 0.14 + strata);
 ROUGHNESS = 0.98;
}
