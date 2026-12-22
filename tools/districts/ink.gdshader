shader_type spatial;
render_mode unshaded, cull_front;
uniform float w = 0.012; uniform vec3 col : source_color = vec3(0.09,0.085,0.09);
void vertex(){ vec4 c=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.0); vec3 nn=normalize((MODELVIEW_MATRIX*vec4(NORMAL,0.0)).xyz); vec4 v=MODELVIEW_MATRIX*vec4(VERTEX,1.0); v.xyz+=nn*w; POSITION=PROJECTION_MATRIX*v; }
void fragment(){ ALBEDO=col; }
