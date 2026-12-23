shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled, fog_disabled;
// A district's poster: one light, its paper, its ink, one colour of its own, and the two the whole game shares (red, slate).
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform vec3 paper = vec3(0.9,0.85,0.7); uniform vec3 ink = vec3(0.07,0.06,0.07); uniform vec3 accent = vec3(0.8,0.5,0.1); uniform vec3 far = vec3(0.9,0.85,0.7);
uniform vec3 red = vec3(0.784,0.149,0.110); uniform vec3 slate = vec3(0.27,0.36,0.46); uniform vec3 glow = vec3(1.0,0.82,0.42);
uniform bool ground = false; uniform float haze = 40.0; uniform float lift = 0.0;
varying vec3 wp; varying vec3 wn; varying vec3 pc; varying float pat; varying float bias; varying float aov; varying float em; varying float dist;
uniform sampler2D tex : filter_linear_mipmap; uniform bool has_tex = false; uniform bool regime = false;
vec3 lin(vec3 c){ return mix(c/12.92, pow((c+0.055)/1.055, vec3(2.4)), step(0.04045,c)); }
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; wn=normalize(MODEL_NORMAL_MATRIX*NORMAL); dist=length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz); }
void fragment(){
	vec3 n=normalize(wn); vec3 b=COLOR.rgb; em=step(0.01,COLOR.a); aov=UV.x; float edge=UV.y;
	float w=texture(brush,(abs(n.y)>0.6?wp.xz:vec2(wp.x+wp.z,wp.y))*0.5).g;
	if(has_tex){ vec3 t=texture(tex,UV).rgb; float l=dot(t,vec3(0.3,0.59,0.11)); aov=1.0; em=0.0; bool rd=t.r>t.g*1.7&&t.r>t.b*1.5&&t.r>0.32; bool skin=t.r>t.g*1.12&&t.g>t.b&&l>0.5; if(regime){pc=slate*mix(0.8,1.3,step(0.32,l)); bias=0.1;} else if(rd){pc=red;bias=0.35;} else {pc=paper;bias=skin?0.5:mix(-1.0,0.15,smoothstep(0.15,0.6,l));} w=0.5; edge=0.0; }
	else {
	bool grey=abs(b.r-b.g)<0.05&&abs(b.g-b.b)<0.05;
	if(grey){ pc=paper; bias=mix(-0.75,0.42,smoothstep(0.15,0.85,b.r)); }
	else if(b.g>b.r&&b.g>b.b){ pc=accent*mix(0.72,1.0,step(0.8,b.g)); bias=0.5; }
	else if(b.r>b.b){ pc=red; bias=0.5; } else { pc=slate; bias=0.2; }
	bias+=0.45*step(0.5,edge)*(grey?1.0:0.4); }
	float c=has_tex?(wp.y*30.0+(wp.x+wp.z)*11.0):ground?(wp.x*0.35+wp.z)*3.4:(abs(n.y)>0.6?(wp.x-wp.z)*7.0:(wp.y*9.0+(wp.x+wp.z)*2.2));
	c+=(w-0.5)*1.1; float f=fwidth(c); float tri=abs(fract(c)-0.5)*2.0; pat=mix(tri,0.5,smoothstep(0.5,1.0,f));
	bias+=(w-0.5)*0.3+lift;
	ALBEDO=vec3(1.0); ROUGHNESS=1.0;
	if(em>0.5) EMISSION=lin(glow*mix(1.0,0.86,step(0.62,w)));
}
void light(){
	if(em<0.5){
		float t=max(dot(NORMAL,LIGHT),0.0)*smoothstep(0.2,0.8,ATTENUATION);
		t=t*mix(0.3,1.0,smoothstep(0.1,0.7,aov))*1.05+bias*0.75*(ground?smoothstep(0.2,0.8,ATTENUATION):1.0);
		float k=smoothstep(pat-0.14,pat+0.14,t);
		DIFFUSE_LIGHT+=mix(lin(mix(ink,pc,k)),lin(far),smoothstep(haze*0.35,haze,dist)*0.92);
	}
}
