#ifndef WATER_CREST_SHAPE_INCLUDED
#define WATER_CREST_SHAPE_INCLUDED

#include "WaterShapeConfig.hlsl"
#include "WaterShapeTypes.hlsl"

// C = sum(k h). Short waves crossing a swell localize the lean along a crest.
// The height correction changes sign as the crest passes, dropping the back
// below the original profile. Lengths here are in open-sea grid units.
void ShapeBreakingCrest(float2 riseGradient, float3 compressionDerivative,
    inout WaveResult wave, inout CrestMotion motion)
{
    float t = saturate((wave.height + 0.32 * motion.compression - 0.32) / 0.35);
    if (t <= 0.0) return;
    float a = 0.078 * t*t*(3.0 - 2.0*t);
    float da = (0.078 / 0.35) * 6.0*t*(1.0-t);
    float rise = motion.velocity.y;
    float inv = rsqrt(rise*rise + 0.25);
    float phase = rise * inv;
    // Differentiate h + A(h,C) * phase in both grid axes and time.
    // For each deep-water component h_tt = -g k h.
    float3 dh = float3(wave.dhdx, wave.dhdz, rise);
    float3 dv = float3(riseGradient, -GRAVITY * motion.compression);
    float3 result = dh + da * phase * (dh + 0.32 * compressionDerivative)
        + a * 0.25 * inv*inv*inv * dv;
    wave.height += a * phase;
    wave.dhdx = result.x;
    wave.dhdz = result.y;
    motion.velocity.y = result.z;
}

#endif
