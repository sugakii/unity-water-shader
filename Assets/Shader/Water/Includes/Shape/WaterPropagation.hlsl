#ifndef WATER_PROPAGATION_INCLUDED
#define WATER_PROPAGATION_INCLUDED
Texture2D<float4> _WavePath;
SamplerState sampler_WavePath;

struct WavePath
{
    float3 distance;
    float3 dx;
    float3 dz;
};

WavePath ReadWavePath(float2 q, float span, float strength)
{
    WavePath p = (WavePath)0;
    if (strength <= 0 || span <= 0 || any(abs(q) >= span * 0.5)) return p;
    float2 uv = q / span + 0.5;
    float2 stepUV = float2(1.0 / 256.0, 0);
    float scale = 128.0 * strength / span;
    p.distance = strength * _WavePath.SampleLevel(sampler_WavePath,uv,0).rgb;
    p.dx = scale * (_WavePath.SampleLevel(sampler_WavePath,uv+stepUV,0).rgb
                  - _WavePath.SampleLevel(sampler_WavePath,uv-stepUV,0).rgb);
    p.dz = scale * (_WavePath.SampleLevel(sampler_WavePath,uv+stepUV.yx,0).rgb
                  - _WavePath.SampleLevel(sampler_WavePath,uv-stepUV.yx,0).rgb);
    return p;
}

// Retain the incident temporal frequency. The phase gradient changes both
// wavelength and local heading; avoid deforming outgoing and grazing waves.
float3 PathCorrection(WavePath p, float k, float towardBeach)
{
    float2 t = saturate(float2(2*k-1,k-1));
    float3 w = float3(1-t.x, t.x-t.y, t.y) * k * smoothstep(0.0, 0.65, towardBeach);
    return float3(dot(w,p.distance), dot(w,p.dx), dot(w,p.dz));
}
#endif
