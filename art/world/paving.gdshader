shader_type canvas_item;
render_mode unshaded;
const vec2 extent = vec2(13200.0,8624.0);
float hash2(vec2 p){
    vec3 q=fract(p.xyx*vec3(0.1031,0.1030,0.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float value(vec2 p){
    vec2 i=floor(p),f=fract(p);
    f=f*f*(3.0-2.0*f);
    return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+vec2(1)),f.x),f.y);
}
vec2 mirrored(vec2 uv){
    return 1.-abs(mod(uv,2.)-1.);
}
void fragment(){
    vec2 p=UV*(extent+vec2(400.))-vec2(200.);
    vec2 uv=p/1220.;
    float large=value(p/365.);
    float small=value(p/81.);
    float wear=value(p/13.);
    vec2 a=uv+0.012*vec2(small,large);
    vec3 stone=texture(TEXTURE,mirrored(a)).rgb;
    vec3 soil=texture(TEXTURE,mirrored(a.yx*0.72+0.43)).rgb;
    vec2 lane=abs(mod(p/2.2-vec2(120.,676.)+vec2(480.,365.),vec2(960.,730.))-vec2(480.,365.));
    float d=min(lane.x,lane.y);
    float curb=1.-smoothstep(1.,4.,abs(d-74.));
    float road=1.-smoothstep(55.,89.,d+(wear-.5)*11.+(small-.5)*22.);
    vec3 ground=mix(soil,stone,0.24+0.56*large);
    float grey=dot(ground,vec3(.30,.59,.11));
    vec3 verge=mix(ground,vec3(.44,.57,.42)*grey*1.5,.22+.52*small);
    vec3 path=mix(stone,vec3(.80,.75,.65)*grey*1.55,.39);
    vec3 col=mix(verge,path,road);
    col*=.86+.31*large+.09*wear;
    col+=vec3(.075,.066,.046)*curb*smoothstep(.18,.74,wear);
    col*=mix(vec3(1.04,.98,.91),vec3(.82,.97,1.12),p.x/extent.x);
    vec2 b=min(p,extent-p);
    col*=.38+.62*smoothstep(-20.,100.,min(b.x,b.y));
    COLOR=vec4(col,1.);
}