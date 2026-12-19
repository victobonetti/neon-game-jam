shader_type canvas_item;
render_mode unshaded;
uniform float t=0.;
uniform float pace=0.;
uniform float tilt=0.;
uniform float amount=1.;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.546);}
float shower(vec2 uv,float size,float k){
	vec2 vel=vec2(-.155+tilt*.46+(uv.x-.5)*pace*1.5,1.+(uv.y-.4)*pace);
	vec2 pos=vec2(uv.x-uv.y*vel.x,uv.y-t*k);
	vec2 grid=pos*vec2(141.,8.)*size;
	vec2 cell=floor(grid);
	float seed=hash(cell);
	vec2 a=fract(grid)-.5;
	float drop=1.-smoothstep(.0,.15,abs(a.x+fract(seed*18.)*.58-.29));
	return drop*max(0.,1.-abs(a.y)*3.1)*step(.715,seed);
}
void fragment(){
	vec2 p=SCREEN_UV;
	float v=shower(p,1.,1.55)+.47*shower(p,1.76,1.2)+.39*shower(p,.64,1.94);
	COLOR=vec4(.84,.92,1.,clamp(v*.40*amount,0.,.62));
}
