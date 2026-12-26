#ifndef WATER_SWASH_INCLUDED
#define WATER_SWASH_INCLUDED
Texture2D<float4> _Swash;
SamplerState sampler_Swash;
float _SwashValid;

float2 WashUV(float2 p) { return (p+float2(32,6))/float2(64,24); }

float WashElevation(float2 uv)
{
    float d = _ShelfDepth.SampleLevel(sampler_ShelfDepth,uv*float2(1,0.375)+float2(0,0.40625),0).r;
    return _Swash.SampleLevel(sampler_Swash,uv,0).r - d;
}

float ApplySwash(float2 p, float4 jacobian, inout WaveResult wave)
{
    if (_SwashValid < 0.5) return 0;
    float2 uv = WashUV(p);
    float2 margin = min(uv,1-uv)*float2(64,24);
    if (any(margin <= 0)) return 0;
    float d = _ShelfDepth.SampleLevel(sampler_ShelfDepth,p/64+0.5,0).r;
    float weight = smoothstep(0,3,min(margin.x,margin.y))*(1-smoothstep(0.32,0.78,d));
    if (weight <= 0) return 0;
    float2 dx = float2(1.0/256,0), dz = float2(0,1.0/96);
    float2 s = 2*float2(WashElevation(uv+dx)-WashElevation(uv-dx),
                       WashElevation(uv+dz)-WashElevation(uv-dz));
    float2 grid = float2(dot(jacobian.xz,s),dot(jacobian.yw,s));
    wave.height = lerp(wave.height,WashElevation(uv),weight);
    wave.dhdx = lerp(wave.dhdx,grid.x,weight);
    wave.dhdz = lerp(wave.dhdz,grid.y,weight);
    return weight;
}

float SwashWetness(float2 p)
{
    if (_SwashValid < 0.5) return 0;
    float2 uv = WashUV(p);
    float4 s = _Swash.SampleLevel(sampler_Swash, uv, 0);
    float depth = _ShelfDepth.SampleLevel(sampler_ShelfDepth, p / 64.0 + 0.5, 0).r;
    return smoothstep(-0.35, 0.08, depth) * smoothstep(0.42, 0.08, s.r)
        * saturate(s.a + 0.18 * smoothstep(0.02, 0.26, s.g));
}

float CoastDepthMask(float2 p)
{
    float d = _ShelfDepth.SampleLevel(sampler_ShelfDepth, p / 64.0 + 0.5, 0).r;
    return smoothstep(0.52, -0.08, d);
}
#endif
