#ifndef WATER_SHOALING_INCLUDED
#define WATER_SHOALING_INCLUDED

#include "WaterOrbit.hlsl"

Texture2D<float4> _ShelfDepth;
SamplerState sampler_ShelfDepth;

// Local crest shaping for the submerged shelf. A single height map lookup
// supplies still-water depth and its physical XZ gradient to all three passes.
float2 ShapeShelfWave(float2 q, WaterOrbit orbit, float variance, float strength, float span,
    float surfStrength, inout WaveResult wave, inout CrestMotion motion)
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
    float depthRate = dot(bed.yz, orbit.velocity);
    float3 depthD = float3(dot(orbit.jacobian.xz, bed.yz), dot(orbit.jacobian.yw, bed.yz), depthRate);
    float3 incidentD = float3(wave.dhdx, wave.dhdz, motion.velocity.y);
    float3 peakD = incidentD * dh + depthD * dd;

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
    float3 resultD = dh*incidentD + dd*depthD;
    if (surfStrength > 0 && ratio > 0.26 && d > 0.12)
    {
        // Differentiate the pre-limit height/depth ratio, including bed motion.
        float3 ratioD = (peakD - ratio * depthD) / d;
        float t = saturate((ratio - 0.26) / 0.20);
        float wetT = saturate((d - 0.12) / 0.38);
        float ramp = t*t*(3-2*t);
        float fade = wetT*wetT*(3-2*wetT);
        float mask = surfStrength * shoal * ramp * fade;
        float3 maskD = surfStrength * (depthD * ramp * (ds * fade +
            shoal * 6*wetT*(1-wetT)/0.38) + shoal * fade * 30*t*(1-t)*ratioD);

        // Lift the advancing face and collapse behind the crest.
        float v = motion.incidentRise.x;
        float r = rsqrt(v*v + 0.36);
        float lean = v*r;
        resultD += 0.065 * (lean * maskD + mask * 0.36*r*r*r * motion.incidentRise.yzw);
        wave.height += 0.065 * mask * lean;
        motion.shoreward = -bed.yz / max(length(bed.yz), 1e-5);
        motion.surf = mask * smoothstep(0.02, 0.32, dot(motion.velocity.xz, motion.shoreward))
            * smoothstep(0.02, 0.22, motion.convexity) * smoothstep(0.03, 0.20, motion.compression)
            * smoothstep(-0.40, 0.0, v);
    }
    wave.dhdx = resultD.x;
    wave.dhdz = resultD.y;
    motion.velocity.y = resultD.z;
    return float2(shoal, breaker);
}

#endif
