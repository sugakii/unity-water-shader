#ifndef WATER_FOAM_INCLUDED
#define WATER_FOAM_INCLUDED

#include "WaterColorTypes.hlsl"
#include "WaterDepth.hlsl"
#include "../Shape/WaterRandom.hlsl"

struct WaterFoamResult
{
    float coverage;
    float shoreline;
    float crest;
};

static const float FOAM_CURVATURE_TRANSITION = 0.7;

float FoamValueNoise(float2 position, float seed)
{
    int2 cell = (int2)floor(position);
    float2 local = frac(position);
    float2 blend = local * local * (3.0 - 2.0 * local);
    return lerp(lerp(GridRandom(cell, 0u, seed), GridRandom(cell + int2(1,0), 0u, seed), blend.x),
        lerp(GridRandom(cell + int2(0,1), 0u, seed),
        GridRandom(cell + int2(1,1), 0u, seed), blend.x), blend.y);
}

// 单元内的气泡孔洞与低频聚散分布。屏幕导数由调用者预先计算。
float CalculateFoamPattern(float2 position, float footprint, float time, float seed)
{
    int2 cell = (int2)floor(position);
    float2 local = frac(position);
    float nearestSquared = 10.0;
    [unroll]
    for (int z = -1; z <= 1; z++)
    {
        [unroll]
        for (int x = -1; x <= 1; x++)
        {
            int2 offset = int2(x,z);
            float2 center = float2(GridRandom(cell + offset, 1u, seed),
                GridRandom(cell + offset, 2u, seed));
            float2 delta = float2(offset) + center - local;
            nearestSquared = min(nearestSquared, dot(delta, delta));
        }
    }
    float aa = max(footprint, 0.015);
    float bubbles = smoothstep(0.18 - aa, 0.18 + aa, sqrt(nearestSquared));
    bubbles = lerp(bubbles, 0.90, saturate((footprint - 0.35) / 0.65));
    float noiseA = FoamValueNoise(position * 0.18, seed);
    float noiseB = FoamValueNoise(position * 0.21 + float2(17.2,31.7), seed);
    float phase = fmod(max(time,0.0), 12.5663706144) * 0.5;
    float patch = lerp(noiseA, noiseB, 0.5 + 0.5 * sin(phase));
    float patchAA = max(footprint * 0.18, 0.01);
    return bubbles * smoothstep(0.32 - patchAA, 0.67 + patchAA, patch);
}

float CalculateCrestFoamMask(WaterFoamSurface surface, WaterFoamParameters parameters)
{
    float worldYScale = length(TransformObjectToWorldDir(float3(0,1,0), false));
    float height = surface.macroHeight * worldYScale;
    float threshold = max(parameters.crestHeight, 0.0);
    float heightGate = smoothstep(threshold,
        threshold + max(parameters.crestHeightFade, 0.01), height);
    float curvature = surface.crestData.x / max(sqrt(max(surface.crestData.y,0.0)),1e-5);
    float crestGate = smoothstep(max(parameters.crestCurvature,0.0),
        max(parameters.crestCurvature,0.0) + FOAM_CURVATURE_TRANSITION, curvature);
    return saturate(parameters.crestStrength) * heightGate * crestGate;
}

WaterFoamResult EvaluateWaterFoam(float3 positionWS, WaterDepthSample depth,
    WaterFoamSurface surface, WaterFoamParameters parameters, float time)
{
    WaterFoamResult result = (WaterFoamResult)0;
    float scale = max(parameters.patchScale, 0.1);
    float2 direction = parameters.flowDirection;
    float directionLength = length(direction);
    direction = directionLength > 1e-5 ? direction / directionLength : float2(1,0);
    float2 patternPosition = surface.detailPositionOS * scale
        - direction * max(parameters.flowSpeed,0.0) * max(time,0.0) * scale;
    // 始终在统一控制流中计算屏幕导数，后续无泡沫区域可跳过程序化图案。
    float footprint = max(length(ddx(patternPosition)), length(ddy(patternPosition)));
    if (parameters.shoreStrength <= 0.0 && parameters.crestStrength <= 0.0)
        return result;
    float contact = WaterContactDistance(depth, positionWS);
    float shore = parameters.shoreWidth > 0.0 && depth.valid > 0.5
        ? 1.0 - smoothstep(0.0, max(parameters.shoreWidth,0.01), contact) : 0.0;
    result.shoreline = saturate(parameters.shoreStrength) * shore;
    result.crest = CalculateCrestFoamMask(surface, parameters);
    float mask = 1.0 - (1.0 - result.shoreline) * (1.0 - result.crest);
    if (mask <= 1e-5) return result;
    result.coverage = mask * CalculateFoamPattern(patternPosition, footprint, time, parameters.randomSeed);
    return result;
}

// 预乘透明合成。泡沫覆盖会减少下方水体反射和透射，避免重复叠亮。
half4 CompositeWaterFoam(half4 water, WaterFoamResult foam, half3 color, half3 lighting)
{
    float coverage = saturate(foam.coverage);
    return half4(lerp(water.rgb, color * lighting, coverage),
        lerp(water.a, 1.0h, coverage));
}

#endif
