shader_type spatial;
render_mode unshaded,cull_disabled;
uniform bool rust=false;
float branch(vec2 p, vec2 a, vec2 b){
	vec2 d=b-a;
	float t=clamp(dot(p-a,d)/dot(d,d),0.,1.);
	return length(p-a-d*t)-mix(.022,.007,t);
}
void fragment(){
	vec2 p=UV;
	float hem=.995-.195*abs(p.x-.5);
	if(p.y>hem)discard;
	vec3 c=rust?vec3(.84,.277,.103):vec3(.048,.263,.294);
	vec2 v=vec2(abs(p.x-.5),p.y);
	if(rust){
		float f=.466+.3*v.x-.2*sin(v.x*8.);
		float w=max(.0,.082-.239*v.x);
		if((abs(p.y-f)<w && v.x<.36) || length((p-vec2(.5,.486))*vec2(1.,.41))<.061 || (p.y>.55&&p.y<.69&&v.x<.12-(.69-p.y)*.47&&v.x>(p.y-.55)*.73))c=vec3(.095,.06,.09);
	}else{
		float m=branch(v,vec2(.0,.667),vec2(.22,.453));
		m=min(m,branch(v,vec2(.21,.464),vec2(.25,.226)));
		m=min(m,branch(v,vec2(.226,.416),vec2(.336,.307)));
		m=min(m,branch(v,vec2(.116,.551),vec2(.113,.382)));
		m=min(m,branch(v,vec2(.215,.487),vec2(.33,.451)));
		if(m<.0)c=vec3(.98,.83,.64);
	}
	if(p.y>hem-.033||v.x>.484||p.y<.021)c=vec3(.93,.59,.216);
	ALBEDO=c*(.89+.09*sin(p.x*27.+p.y*3.)+.045*cos(p.x*52.));
}
