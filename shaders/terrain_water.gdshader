shader_type spatial;
render_mode cull_disabled;
uniform float field_time=0.0;
uniform vec3 water_color=vec3(.12,.25,.26);
void vertex(){VERTEX.y+=sin(VERTEX.x*1.8+field_time*.7)*.012+cos(VERTEX.z*2.2-field_time*.4)*.012;}
void fragment(){float ripples=sin(UV.x*85.0+field_time)*cos(UV.y*63.0-field_time*.7);ALBEDO=water_color+vec3(ripples*.018);ROUGHNESS=.25;METALLIC=.3;}
