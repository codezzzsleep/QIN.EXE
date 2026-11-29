shader_type canvas_item;
render_mode unshaded;
uniform float scene_time = 0.0;
uniform float movement = 1.0;
uniform vec2 body_center = vec2(0.75,0.61);
uniform vec2 body_radius = vec2(0.15,0.19);
void fragment() {
 vec2 uv=UV;
 vec2 distance=(uv-body_center)/body_radius;
 float chest=exp(-dot(distance,distance)*2.0);
 // A subpixel breathing motion, confined to cloth; no fabricated lip animation.
 uv.y+=sin(scene_time*1.25)*0.0015*chest*movement;
 float warmth=1.0+sin(scene_time*1.65)*0.008*movement;
 COLOR=texture(TEXTURE,uv)*COLOR;
 COLOR.rgb*=vec3(warmth,1.0,1.0/warmth);
}
