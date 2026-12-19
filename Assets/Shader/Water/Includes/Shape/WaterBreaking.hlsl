#ifndef WATER_BREAKING_INCLUDED
#define WATER_BREAKING_INCLUDED

#include "WaterOrbit.hlsl"

// The mesh limits horizontal strain to prevent foldovers. Use the degree
// of compression before inversion; waiting for a negative determinant
// would never release a breaker on this grid.
float BreakingPotential(CrestMotion motion, WaterOrbit orbit)
{
    float4 j = orbit.jacobian;
    float squeezed = 1.0 - (j.x*j.w - j.y*j.z);
    float pinch = smoothstep(0.025, 0.20, squeezed);
    float convex = smoothstep(0.01, 0.32, motion.convexity);
    return sqrt(pinch * convex) * smoothstep(0.06, 0.26, motion.compression);
}

float CrestStrength(float excess, CrestMotion motion)
{
    return saturate(excess / 0.12 * (1.0 + 0.35 * motion.breaking))
        * smoothstep(0.06, 0.22, motion.compression);
}

// Only the strongest parts of an eligible crest produce an overturning lip.
float LipStrength(float excess, float riseMemory, float2 current,
    CrestMotion motion, WaterOrbit orbit)
{
    float energy = dot(current, current) + riseMemory * riseMemory;
    return saturate(BreakingPotential(motion, orbit)
        * smoothstep(0.035, 0.16, excess) * smoothstep(0.12, 0.88, energy)
        * smoothstep(0.075, 0.40, riseMemory) * (1.0 + 0.35 * motion.breaking));
}

#endif
