shader_type canvas_item;
render_mode unshaded;
uniform float scene_time=0.0;
void fragment(){
 vec2 uv=UV;
 float body=exp(-pow((uv.y-.7)*4.0,2.0));
 uv.y+=sin(scene_time*1.25)*.0015*body;
 vec4 tex=texture(TEXTURE,uv);
 float edge=smoothstep(.015,.19,UV.x)*(1.0-smoothstep(.81,.985,UV.x));
 edge*=smoothstep(.0,.07,UV.y)*(1.0-smoothstep(.73,.99,UV.y));
 COLOR=vec4(tex.rgb,tex.a*edge)*COLOR;
}
