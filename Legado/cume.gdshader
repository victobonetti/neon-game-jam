shader_type sky;
uniform sampler2D ridge:source_color,filter_linear_mipmap;
void sky(){
	vec3 dir=normalize(EYEDIR);
	float u=atan(dir.x,-dir.z)/6.2831853;
	float t=abs(fract(3.*u+0.48)*2.-1.);
	float v=clamp((0.21-dir.y)*0.88,0.,0.226);
	float mountain=0.36+t*0.397;
	vec3 c=textureLod(ridge,vec2(mountain,v),0.).rgb;
	float sun=distance(dir,normalize(vec3(.40,.149,-1.)));
	c+=vec3(.48,.095,.012)*exp(-sun*8.);
	c=mix(c,vec3(1.,.32,.053),.79*(1.-smoothstep(.075,.078,sun))*smoothstep(.07,.115,dir.y));
	c=mix(c,mix(vec3(0.51,0.32,0.53),vec3(0.105,0.14,0.29),smoothstep(0.19,0.80,dir.y)),smoothstep(0.124,0.216,dir.y));
	c=mix(c,vec3(0.49,0.374,0.54),smoothstep(-0.015,0.09,-dir.y));
	COLOR=c;
}
