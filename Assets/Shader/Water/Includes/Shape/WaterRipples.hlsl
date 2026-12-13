#ifndef WATER_RIPPLES_INCLUDED
#define WATER_RIPPLES_INCLUDED

#include "../Common/WaterConstants.hlsl"
#include "WaterShapeTypes.hlsl"
#include "WaterShapeConfig.hlsl"
#include "WaterRandom.hlsl"

// 单个有限生命周期的环形波包。解析求导包含径向包络与方向包络。
void AccumulateNaturalRipple(
    float2 positionOS, RippleParameters parameters, float time, uint sourceIndex,
    inout WaveResult total, inout MicroWaveVariance variance)
{
    float lifetime = max(parameters.lifetime, 0.1);
    float period = lifetime * 1.6;
    float stagger = (float(sourceIndex) + RippleRandom(sourceIndex, 0u, 0u,
        parameters.randomSeed)) / float(RIPPLE_SOURCE_COUNT);
    float clock = max(time, 0.0) + stagger * period;
    uint generation = (uint)floor(clock / period);
    float age = clock - float(generation) * period;
    float active = RippleRandom(sourceIndex, generation, 1u, parameters.randomSeed)
        < saturate(parameters.activity) ? 1.0 : 0.0;
    float lifeEnvelope = smoothstep(0.0, lifetime * 0.15, age)
        * (1.0 - smoothstep(lifetime * 0.65, lifetime, age));

    float2 randomCenter = float2(
        RippleRandom(sourceIndex, generation, 2u, parameters.randomSeed),
        RippleRandom(sourceIndex, generation, 3u, parameters.randomSeed));
    float2 center = parameters.area.xy + (randomCenter - 0.5)
        * max(abs(parameters.area.zw), 0.1) * 0.9;
    float2 delta = positionOS - center;
    float coreRadius = 0.06;
    float radius = sqrt(dot(delta, delta) + coreRadius * coreRadius);
    float2 radialDirection = delta / radius;
    float speed = max(parameters.speed, 0.0) * lerp(0.8, 1.2,
        RippleRandom(sourceIndex, generation, 4u, parameters.randomSeed));
    float waveNumber = 2.0 * WATER_PI * max(parameters.frequency, 1e-6)
        * lerp(0.85, 1.15, RippleRandom(sourceIndex, generation, 5u, parameters.randomSeed));
    float packetDistance = radius - speed * age;
    float width = max(parameters.packetWidth, 0.05);
    float gaussian = exp(-0.5 * packetDistance * packetDistance / (width * width));
    float2 gaussianGradient = -packetDistance / (width * width) * gaussian * radialDirection;

    // 中心使用光滑衰减，避免距离方向在波源处奇异。
    float coreExp = exp(-dot(delta, delta) / (coreRadius * coreRadius));
    float core = 1.0 - coreExp;
    float2 coreGradient = 2.0 * coreExp * delta / (coreRadius * coreRadius);
    float angle = 2.0 * WATER_PI * RippleRandom(
        sourceIndex, generation, 6u, parameters.randomSeed);
    float axisSin, axisCos;
    sincos(angle, axisSin, axisCos);
    float2 axis = float2(axisCos, axisSin);
    float facing = 0.5 + 0.5 * dot(radialDirection, axis);
    float arc = 0.15 + 0.85 * facing * facing;
    float2 facingGradient = 0.5 * (axis - radialDirection
        * dot(radialDirection, axis)) / radius;
    float2 arcGradient = 1.7 * facing * facingGradient;
    float envelope = gaussian * core * arc;
    float2 envelopeGradient = gaussianGradient * core * arc
        + gaussian * coreGradient * arc + gaussian * core * arcGradient;

    float phase = waveNumber * packetDistance;
    float cyclesPerPixel = max(abs(ddx(phase)), abs(ddy(phase))) / (2.0 * WATER_PI);
    float visibility = 1.0 - smoothstep(0.20, 0.50, cyclesPerPixel);
    float phaseSin, phaseCos;
    sincos(phase, phaseSin, phaseCos);
    float amplitude = max(parameters.amplitude, 0.0) * active * lifeEnvelope
        * rsqrt(1.0 + speed * age);
    float2 phaseGradient = waveNumber * radialDirection;
    float2 slope = amplitude * visibility
        * (phaseCos * envelopeGradient - phaseSin * envelope * phaseGradient);
    total.height += amplitude * visibility * envelope * phaseCos;
    total.dhdx += slope.x;
    total.dhdz += slope.y;
    float lost = 1.0 - visibility * visibility;
    float heightVariance = 0.5 * amplitude * amplitude * envelope * envelope * lost;
    variance.height += heightVariance;
    variance.slope += heightVariance * dot(phaseGradient, phaseGradient)
        + 0.5 * amplitude * amplitude * lost * dot(envelopeGradient, envelopeGradient);
}

WaveResult EvaluateNaturalRipples(
    float2 positionOS, RippleParameters parameters, float time,
    out MicroWaveVariance variance)
{
    WaveResult result = (WaveResult)0;
    variance = (MicroWaveVariance)0;
    if (parameters.amplitude <= 0.0 || parameters.frequency <= 1e-6
        || parameters.speed <= 0.0 || parameters.activity <= 0.0)
        return result;

    [unroll]
    for (uint source = 0u; source < RIPPLE_SOURCE_COUNT; source++)
        AccumulateNaturalRipple(positionOS, parameters, time, source, result, variance);
    return result;
}

#endif
