#ifndef WATER_CAUSTICS_INCLUDED
#define WATER_CAUSTICS_INCLUDED
// Project two animated families of light folds onto the reconstructed receiver.
float WaterCaustics(float3 receiver, float depth, float3 sun, float time)
{
    float3 ray = refract(-sun,float3(0,1,0),0.75);
    float2 p = (receiver.xz - ray.xz * depth / max(-ray.y,0.55)) * 5;
    float footprint = length(fwidth(p));
    float2 warp = sin(float2(dot(p,float2(0.47,0.31)),dot(p,float2(-0.26,0.57))) + time*0.57);
    float2 q = p + warp + 0.78*sin(p.yx*1.32 + time*float2(1,-0.74));
    float2 folds = sin(q + sin(q.yx*0.68-time*0.82));
    float edge = min(abs(folds.x),abs(folds.y));
    float focus = 0.48 + 0.52*saturate(0.5+0.5*dot(warp,float2(1,-1)));
    return focus * exp2(-29*edge*edge) * smoothstep(0.04,0.45,depth)
        * exp2(-0.46*depth) * saturate(sun.y*3) * (1-smoothstep(0.35,1.8,footprint));
}
#endif
