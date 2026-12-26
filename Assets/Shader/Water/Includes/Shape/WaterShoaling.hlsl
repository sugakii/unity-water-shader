#ifndef WATER_SHOALING_INCLUDED
#define WATER_SHOALING_INCLUDED

#include "WaterOrbit.hlsl"

Texture2D<float4> _ShelfDepth;
SamplerState sampler_ShelfDepth;

// Local crest shaping for the submerged shelf. A single height map lookup
// supplies still-water depth and its physical XZ gradient to all three passes.
float2 ShapeShelfWave(float2 q, WaterOrbit orbit, float variance, float strength, float span,
    inout WaveResult wave, inout float verticalVelocity)
{
    if (strength <= 0.0 || span <= 0.0) return 0;
    float2 uv = (q + orbit.displacement) / span + 0.5;
    float3 bed = _ShelfDepth.SampleLevel(sampler_ShelfDepth, uv, 0).rgb;
    float d = bed.x;
    if (d >= 3.5 || d <= 0.0 || any(abs(uv-0.5) >= 0.5)) return 0;
    float u = saturate((3.5 - d) / 2.2);
    float shoal = strength * u*u*(3.0 - 2.0*u);
    float ds = -strength * 6.0*u*(1.0-u) / 2.2;
    // Blend back to the incident surface at the dry boundary. A hard cutoff
    // at zero depth otherwise creates a narrow ridge on emergent beaches.
    float wet = saturate(d / 0.65);
    float weight = wet * wet * (3.0 - 2.0 * wet);
    ds = ds * weight + shoal * (6.0 / 0.65) * wet * (1.0 - wet);
    shoal *= weight;

    // The even term sharpens crests and broadens troughs. Remove its estimated
    // mean and bound its gain for unusually large spectrum amplitudes.
    float h = wave.height;
    float inv = rsqrt(h*h + 0.35*0.35);
    float even = h*h*inv - variance * rsqrt(3.0*variance + 0.35*0.35);
    float correction = 0.18*h + 0.35*even;
    float peak = h + shoal*correction;
    float dh = 1.0 + shoal * (0.18 + 0.35*h*inv*(2.0-h*h*inv*inv));
    float dd = ds * correction;

    // Softly dissipate excess crest height. The height/depth ratio is a
    // visual breaking proxy, not a shore solver or a separate wind gate.
    float ratio = peak / max(d, 0.001);
    float breaker = shoal * smoothstep(0.19, 0.36, ratio);
    float over = max(0.0, ratio - 0.30);
    float retain = 1.0 / (1.0 + over / 0.13);
    float loss = over * (1.0 - retain);
    float lossSlope = 1.0 - retain*retain;
    float gain = 1.0 - shoal*lossSlope;
    wave.height = peak - shoal*d*loss;
    dh *= gain;
    dd = gain*dd - ds*d*loss - shoal*(loss - ratio*lossSlope);

    // Depth is sampled at x(q,t). Convert its gradient to grid coordinates
    // before the common inverse-transpose normal transform.
    float2 depthSlope = float2(dot(orbit.jacobian.xz, bed.yz), dot(orbit.jacobian.yw, bed.yz));
    wave.dhdx = dh*wave.dhdx + dd*depthSlope.x;
    wave.dhdz = dh*wave.dhdz + dd*depthSlope.y;
    verticalVelocity = dh*verticalVelocity + dd*dot(bed.yz, orbit.velocity);
    return float2(shoal, breaker);
}

#endif
