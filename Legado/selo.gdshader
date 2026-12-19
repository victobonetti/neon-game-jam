shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D art:source_color,filter_linear_mipmap;
uniform bool sun=false;
void fragment(){
	vec2 u=UV;
	if(sun){
		vec2 p=vec2(u.x-.5,.865-u.y);
		float a=atan(p.y,p.x);
		if(p.y<0.||length(p)>.493||(length(p)>.214 && cos(a*24.)<.44)) discard;
	}else{
		vec3 c=texture(art,vec2(.886,.163)+vec2(.089,.17)*u).rgb;
		if(c.g<.33||c.r<.54||c.b>c.r*.70||length((u-.5)*vec2(.93,.72))>.50)discard;
	}
	ALBEDO=mix(vec3(1.,.83,.39),vec3(.95,.54,.105),u.y);
}
