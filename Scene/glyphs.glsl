#version 300 es
precision highp float;
in vec2 uv;
out vec4 image;
uniform vec2 grid;
uniform sampler2D scene, font;
uniform float brightness;
float rnd(vec2 p){
  vec3 a=fract(p.xyx*vec3(.1031,.1030,.0973));
  a+=dot(a,a.yzx+33.33);
  return fract((a.x+a.y)*a.z);
}
float gray(vec3 v){return dot(v,vec3(.26,.59,.15));}
// Each brightness level has a few variants. Keep their seed anchored to the
// grid, so smooth gradients move through the letters without random flashes.
int letter(float v,float k){
  if(v<.032)return 32;
  if(v<.065)return k<.38 ? 46:32;
  if(v<.103)return k<.19?39:46;
  if(v<.145)return k<.34?44:(k<.63?46:58);
  if(v<.192)return k<.35?59:(k<.74?45:58);
  if(v<.238)return k<.28?105:(k<.76?61:126);
  if(v<.29)return k<.29?120:(k<.55?43:116);
  if(v<.35)return k<.28?111:(k<.66?118:89);
  if(v<.42)return k<.31?85:(k<.55?88:90);
  if(v<.53)return k<.34?79:(k<.8?65:48);
  if(v<.65)return k<.2?38:(k<.7?56:87);
  if(v<.78)return k<.52?77:35;
  return k<.53?64:37;
}
void main(){
  vec2 tile=uv*grid;
  vec2 id=floor(tile);
  vec2 here=(id+.5)/grid;
  vec4 c=texture(scene,here);
  float k=rnd(id+381.);
  vec2 h=vec2(.425,.425)/grid;
  vec4 a=texture(scene,here-h),b=texture(scene,here+h);
  vec4 d=texture(scene,here+vec2(h.x,-h.y)),e=texture(scene,here+vec2(-h.x,h.y));
  vec4 top=max(max(a,b),max(d,e));
  c=mix(c,top,.39);
  float l=gray(c.rgb);
  int code=letter(l*(.92+.13*k),k);
  vec2 edge=vec2(gray((d+b-a-e).rgb),gray((e+b-a-d).rgb));
  if(length(edge)>.13 && l<.54){
    if(abs(edge.y)>abs(edge.x)*2.4)code=k>.57?61:45;
    else if(abs(edge.x)>abs(edge.y)*2.4)code=k>.54?124:33;
    else code=edge.x*edge.y>0.?47:92;
  }
  int ix=code-32;
  vec2 pos=vec2(float(ix%16),float(ix/16))+fract(tile);
  float ink=textureLod(font,pos/vec2(16.,6.),1.3).r;
  vec3 base=texture(scene,uv).rgb;
  vec3 dye=c.rgb*(1.16+.29*(1.-l))+.023*vec3(.51,.78,1.);
  vec3 color=vec3(.004,.009,.023)+base*(.267+.25*smoothstep(.35,.94,l))+dye*ink;
  // Let pale, dense characters roll smoothly into warm highlights.
  color=mix(color,vec3(1.)-.21*exp(-max(vec3(0.),color-.79)*4.8),step(vec3(.79),color));
  image=vec4(color*brightness,1.);
}
