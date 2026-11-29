shader_type canvas_item;
uniform float scan_strength = 0.0;
uniform float scan_y = 0.0;
varying vec4 item_tint;
void vertex() { item_tint = COLOR; }
void fragment() {
 vec4 tex = texture(TEXTURE, UV);
 float black = max(tex.r,max(tex.g,tex.b));
 float alpha = smoothstep(0.02,0.13,black) * (1.0-smoothstep(0.75,1.0,UV.y));
 vec3 color = tex.rgb;
 float band = exp(-pow((UV.y-scan_y)*30.0,2.0));
 color = mix(color, vec3(0.12,0.8,0.78)*(0.5+black),scan_strength*0.65);
 color += vec3(0.0,0.7,0.65)*band*scan_strength;
 COLOR = vec4(color,tex.a*alpha)*item_tint;
}
