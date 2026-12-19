shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 tinta:source_color;
uniform float metal=0.;
uniform float verniz=0.25;
void fragment(){
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<0.)n=-n;
	vec3 world=normalize(mat3(INV_VIEW_MATRIX)*n);
	float nd=dot(world,normalize(vec3(-.46,.79,.39)));
	float light=.50+.19*smoothstep(-.5,-.43,nd)+.24*smoothstep(.02,.10,nd)+.15*smoothstep(.65,.72,nd);
	float f=clamp(dot(n,VIEW),0.,1.);
	vec3 sky=reflect(-VIEW,n);
	float h=sky.y+.13*sky.x;
	vec3 c=tinta.rgb*light;
	vec3 chrome=mix(vec3(.11,.09,.19),vec3(.67,.64,.78),smoothstep(-.19,.43,h));
	chrome+=vec3(.43,.28,.17)*(1.-smoothstep(.0,.145,abs(h+.24)));
	chrome+=vec3(.38,.35,.24)*smoothstep(.5,.54,h);
	c=mix(c,chrome*tinta.rgb,metal);
	float band=1.-smoothstep(.035,.087,abs(h-.51));
	c+=verniz*(vec3(.56,.54,.64)*band+.42*pow(max(0.,dot(sky,normalize(vec3(-.52,.54,.51)))),18.));
	c+=vec3(.62,.42,.24)*smoothstep(.73,.95,1.-f)*(.29+verniz);
	c*=.68+.32*smoothstep(.01,.18,f);
	ALBEDO=c;
}
