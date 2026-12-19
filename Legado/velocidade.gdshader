shader_type canvas_item;
render_mode unshaded;
uniform sampler2D image:hint_screen_texture,filter_linear,repeat_disable;
uniform float speed=0.0;
uniform float turn=0.0;
uniform bool first=false;
void fragment(){
	vec2 uv=SCREEN_UV;
	vec2 ray=uv-vec2(.5+turn*.09,.39);
	float r=smoothstep(.14,.62,length(ray*vec2(1.25,1.)));
	float mask=first?1.:smoothstep(.08,.26,abs(uv.x-.53)+max(0.,.39-uv.y));
	vec2 vel=(ray*(.076+.062*speed)+vec2(turn*.032,0.))*r*mask*speed;
	vec3 c=texture(image,uv).rgb*2.;
	for(int i=1;i<=12;i++){c+=texture(image,uv-vel*(float(i)/12.)).rgb;}
	COLOR=vec4(c/14.,1.);
}
