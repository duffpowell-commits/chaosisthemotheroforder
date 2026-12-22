shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled, fog_disabled;
// Direction B: the title poster in 3D. One light. Cream paper, black ink, red for the movement and its goal, slate for the regime.
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform bool has_tex = false;
uniform bool is_ground = false;
uniform int team = 0; // 0 world, 1 movement, 2 regime
uniform float lines = 1.0;
uniform float fill = 0.0;
uniform bool map = false; uniform int state = 0;
uniform bool flat_id = false; uniform float idv = 0.0; // the pass that only says which district a pixel belongs to
uniform bool close = false; // faces fill the frame: keep features, hatch by light
const vec3 INK=vec3(0.0065,0.0055,0.0065); const vec3 PAPER=vec3(0.84,0.745,0.56); const vec3 RED=vec3(0.60,0.030,0.016); const vec3 SLATE=vec3(0.16,0.25,0.35);
varying vec3 wp; varying vec3 wn; varying vec3 pcol; varying float pat; varying float bias; varying float glowv; varying float aov;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; wn=normalize(MODEL_NORMAL_MATRIX*NORMAL); }
void fragment(){
	vec3 n=normalize(wn); float ao=1.0; float edge=0.0; glowv=0.0; vec3 b; pcol=PAPER; float w; bias=0.0;
	if(has_tex){ b=texture(tex,UV).rgb; w=texture(brush,UV*5.0).g; } else { b=COLOR.rgb; glowv=step(0.01,COLOR.a); ao=UV.x; edge=UV.y; w=texture(brush,(abs(n.y)>0.6?wp.xz:vec2(wp.x+wp.z,wp.y))*0.5).g; }
	float lum=has_tex?sqrt(dot(b,vec3(0.3,0.59,0.11))):dot(b,vec3(0.3,0.59,0.11));
	float c1; if(has_tex) c1=wp.y*46.0*lines+(wp.x+wp.z)*17.0*lines; else if(is_ground) c1=(wp.x*0.5+wp.z)*7.0; else c1=abs(n.y)>0.6?(wp.x-wp.z)*10.0:(wp.y*12.0+(wp.x+wp.z)*2.5);
	c1+=(w-0.5)*0.9; float f=fwidth(c1); float tri=abs(fract(c1)-0.5)*2.0; pat=mix(tri,0.5,smoothstep(0.45,0.95,f));
	if(has_tex){
		bool red=b.r>b.g*2.6 && b.r>b.b*2.0 && b.r>0.10 && lum<0.55;
		if(team==2){ pcol=mix(SLATE*0.55,SLATE*1.0,smoothstep(0.25,0.6,lum)); bias=0.22; }
		else if(red){ pcol=RED; bias=0.35; }
		else if(close){ bool skin=(b.r>b.g*1.22 && lum>0.30)||lum>0.62; float lo=sqrt(dot(textureLod(tex,UV,5.0).rgb,vec3(0.3,0.59,0.11))); float ft=clamp((lum-lo)*7.0,-1.6,0.15); bias=skin?0.35+ft*1.5:ft+mix(-1.0,0.35,smoothstep(0.18,0.62,lum)); }
		else if(team==1){ bool skin=(b.r>b.g*1.28 && lum>0.36) || lum>0.80; bias=skin?0.5:mix(-1.35,-0.55,smoothstep(0.3,0.62,lum)); }
	} else if(is_ground){
		float t=max(1.0-smoothstep(0.95,1.08,abs(wp.x+3.0)),1.0-smoothstep(0.95,1.08,abs(wp.x-4.0)));
		bias=0.62-0.62*t*step(0.52,texture(brush,wp.xz*vec2(0.5,0.12)).r)-1.1*smoothstep(0.70,0.72,texture(brush,wp.xz*0.05).b);
	} else {
		bool goal=(wp.z<-6.6&&wp.z>-9.6&&wp.x>-1.0&&wp.x<1.6)&&b.r>b.g*1.5; if(goal){pcol=RED;bias=0.2;} else bias=mix(-0.5,0.28,smoothstep(0.15,0.62,lum));
		bias+=(w-0.5)*0.25; bias+=0.5*step(0.5,edge);
	}
	if(map){ if(state==3){ bias=0.9-1.5*step(wp.y,-0.10)*step(0.42,abs(fract(wp.z*1.6+0.15*sin(wp.x*2.0))-0.5)*2.0)-0.0; if(b.r<0.44&&wp.y>-0.05) bias=0.1; } else { float lm=dot(b,vec3(0.3,0.59,0.11)); bias=mix(-0.4,0.4,smoothstep(0.2,0.6,lm)); if(state==1){pcol=mix(PAPER,RED,step(lm,0.62)); bias=0.35;} if(state==2){pcol=SLATE*mix(0.75,1.15,step(0.45,lm)); bias=mix(-0.45,0.3,smoothstep(0.2,0.6,lm)); glowv=0.0;} } }
	if(flat_id) glowv=1.0;
	aov=ao; ALBEDO=vec3(1.0); ROUGHNESS=1.0; if(glowv>0.5) EMISSION=vec3(0.93,0.60,0.22);
	if(flat_id){ ALBEDO=vec3(0.0); EMISSION=vec3(idv); }
}
void light(){
	if(glowv<0.5){
		float nl=max(dot(NORMAL,LIGHT),0.0); float t=nl*mix(0.0,1.0,smoothstep(0.2,0.8,ATTENUATION));
		t=(is_ground?t*1.15:t)*mix(0.3,1.0,smoothstep(0.1,0.7,aov))*1.05+bias*0.75*mix(0.0,1.0,is_ground?smoothstep(0.2,0.8,ATTENUATION):1.0);
		float th=pat; float f=0.14; float k=smoothstep(th-f,th+f,t);
		DIFFUSE_LIGHT+=mix(INK,pcol,k);
	}
}
