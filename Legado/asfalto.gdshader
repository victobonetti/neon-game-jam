shader_type spatial;
render_mode unshaded,cull_disabled;
uniform bool duel=false;
uniform bool rain=true;
float rand2(vec2 p){
	vec3 u=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	u+=dot(u,u.yzx+33.33);
	return fract((u.x+u.y)*u.z);
}
float noise(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(rand2(i),rand2(i+vec2(1,0)),f.x),mix(rand2(i+vec2(0,1)),rand2(i+vec2(1,1)),f.x),f.y);
}
void fragment(){
	vec2 p=duel?(UV-0.5)*vec2(24.,229.):UV;
	float x=abs(p.x);
	float dist=length(VERTEX);
	float farv=smoothstep(3.,90.,dist);
	float wet=noise(p*vec2(3.3,0.48))*0.58+noise(p*vec2(13.,1.6))*0.25+noise(p*vec2(63.,24.))*0.17;
	float grain=rand2(floor(p*120.));
	vec3 base=mix(vec3(.11,.119,.174),vec3(.28,.265,.37),farv);
	base+=vec3(0.078,0.073,0.063)*(wet+(grain-0.4)*(1.-farv));
	float halfw=duel?12.:16.;
	float edge=halfw-.76;
	vec3 wetbase=mix(vec3(.076,.108,.165),vec3(.319,.399,.547),farv*.72);
	vec2 viewdir=normalize((INV_VIEW_MATRIX*vec4(normalize(VERTEX),0.)).xz);
	float across=abs(viewdir.y)/max(.08,abs(viewdir.x));
	float angle=across*(halfw+.6)+(wet-.5)*3.3;
	float projected=p.y+sign(viewdir.y)*(halfw-x)*across;
	float warble=sin(p.y*27.+p.x*7.)*(.04+.11*wet);
	float echo=pow(abs(cos((projected+(wet-.5)*1.6+warble)*.5488)),12.);
	float strip=pow(abs(cos(angle*.274+warble)),6.);
	float flare=exp(-abs(x-halfw*.79+(wet-.5)*2.4)*.63);
	vec3 shine=mix(vec3(1.,.41,.14),vec3(.19,.86,1.),step(.838,x/halfw));
	wetbase+=(wet-.45)*.145+grain*.032;
	wetbase+=shine*(.072+flare*.95+echo*.61+strip*.2)*(.17+wet*wet)*smoothstep(.12,.89,x/halfw);
	wetbase+=vec3(.94,.414,.16)*exp(-x*.74)*wet*(.25+.57*farv);
	if(rain)base=wetbase;
	float lines=step(abs(x-edge),.085);
	if(!duel)lines+=step(abs(x-6.2),.089)*step(mod(p.y,10.),4.);
	vec3 paint=vec3(.98,.862,.63);
	if(abs(x-.162)<.067){lines=1.;paint=duel?vec3(1.,.77,.41):vec3(.99,.56,.167);}
	if(x>edge+.5){lines=1.;paint=vec3(.39,.37,.41);}
	ALBEDO=mix(base,paint,clamp(lines,0.,1.)*(.67+.26*grain));
}
