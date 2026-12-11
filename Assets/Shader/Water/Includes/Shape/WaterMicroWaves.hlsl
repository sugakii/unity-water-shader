#ifndef WATER_MICRO_WAVES_INCLUDED
#define WATER_MICRO_WAVES_INCLUDED

#include "../Common/WaterConstants.hlsl"
#include "WaterShapeTypes.hlsl"
#include "WaterShapeConfig.hlsl"

// 只散列稳定的波浪编号和种子，独立于宏观波浪的随机系统。
float MicroWaveRandom(uint waveIndex, uint channel, float seed)
{
    uint value = waveIndex * 0x9E3779B9u ^ channel * 0x85EBCA6Bu ^ asuint(seed);
    value ^= value >> 16;
    value *= 0x7FEB352Du;
    value ^= value >> 15;
    value *= 0x846CA68Bu;
    value ^= value >> 16;
    return float(value >> 8) * (1.0 / 16777216.0);
}

float MicroWavePhase(float spatialPhase, float angularSpeed, float time, float offset)
{
    float wrappedTime = time;
    if (abs(angularSpeed) > 1e-8)
    {
        float period = 2.0 * WATER_PI / abs(angularSpeed);
        wrappedTime = fmod(time, period);
    }
    return spatialPhase - angularSpeed * wrappedTime + offset;
}

MicroWaveParameters GenerateMicroWaveParameters(uint waveIndex, MicroParameters parameters)
{
    MicroWaveParameters wave;
    uint band = waveIndex / MICRO_WAVES_PER_BAND;
    uint bandIndex = waveIndex % MICRO_WAVES_PER_BAND;
    float frequencyT = (float(bandIndex) + MicroWaveRandom(waveIndex, 0u, parameters.randomSeed))
        / float(MICRO_WAVES_PER_BAND);
    // 三个频段各四组波，高频段承担较少的坡度能量。
    float frequencyRatio = exp2(lerp(-1.0, 0.0, frequencyT) + float(band));
    float energyFraction = band == 0u ? 0.30 : (band == 1u ? 0.50 : 0.20);

    float windLengthSq = dot(parameters.windDirection, parameters.windDirection);
    float2 windDirection = windLengthSq > 1e-8
        ? parameters.windDirection * rsqrt(windLengthSq) : float2(1.0, 0.0);
    uint angleBin = (waveIndex * 5u) % MICRO_WAVE_COUNT;
    float angleT = (float(angleBin) + MicroWaveRandom(waveIndex, 1u, parameters.randomSeed))
        / float(MICRO_WAVE_COUNT);
    float angle = lerp(-WATER_PI * 0.45, WATER_PI * 0.45, angleT);
    float angleSin, angleCos;
    sincos(angle, angleSin, angleCos);
    wave.direction = float2(
        windDirection.x * angleCos - windDirection.y * angleSin,
        windDirection.x * angleSin + windDirection.y * angleCos
    );
    wave.frequency = parameters.frequency * frequencyRatio;
    wave.amplitude = parameters.amplitude * sqrt(energyFraction / float(MICRO_WAVES_PER_BAND))
        / frequencyRatio;
    wave.flowSpeed = parameters.flowSpeed * rsqrt(frequencyRatio)
        * lerp(0.85, 1.15, MicroWaveRandom(waveIndex, 2u, parameters.randomSeed));
    wave.phaseOffset = 2.0 * WATER_PI * MicroWaveRandom(waveIndex, 3u, parameters.randomSeed);
    wave.bendPhaseOffset = 2.0 * WATER_PI * MicroWaveRandom(waveIndex, 4u, parameters.randomSeed);
    wave.packetPhaseOffset = 2.0 * WATER_PI * float2(
        MicroWaveRandom(waveIndex, 5u, parameters.randomSeed),
        MicroWaveRandom(waveIndex, 6u, parameters.randomSeed)
    );
    return wave;
}

void AccumulateDirectionalMicroWave(
    float2 positionOS,
    float time,
    MicroWaveParameters wave,
    float bendStrength,
    float packetStrength,
    inout float2 slope,
    inout float unresolvedVariance
)
{
    float2 direction = wave.direction;
    float2 transverse = float2(-direction.y, direction.x);
    float waveNumber = 2.0 * WATER_PI * wave.frequency;
    float angularSpeed = waveNumber * wave.flowSpeed;

    float bendWaveNumber = waveNumber * 0.15;
    float bendPhase = MicroWavePhase(
        bendWaveNumber * dot(positionOS, transverse),
        angularSpeed * 0.09, time, wave.bendPhaseOffset
    );
    float bendSin, bendCos;
    sincos(bendPhase, bendSin, bendCos);
    float phase = MicroWavePhase(
        waveNumber * dot(positionOS, direction), angularSpeed, time, wave.phaseOffset
    ) + bendStrength * bendSin;
    float2 phaseGradient = waveNumber * direction
        + bendStrength * bendWaveNumber * bendCos * transverse;

    float2 packetDirection = direction * 0.6 + transverse * 0.8;
    float2 packetGradientA = waveNumber * 0.11 * direction;
    float2 packetGradientB = waveNumber * 0.07 * packetDirection;
    float packetPhaseA = MicroWavePhase(
        dot(positionOS, packetGradientA), angularSpeed * 0.065, time, wave.packetPhaseOffset.x
    );
    float packetPhaseB = MicroWavePhase(
        dot(positionOS, packetGradientB), -angularSpeed * 0.025, time, wave.packetPhaseOffset.y
    );
    float packetSinA, packetCosA, packetSinB, packetCosB;
    sincos(packetPhaseA, packetSinA, packetCosA);
    sincos(packetPhaseB, packetSinB, packetCosB);
    float modulation = 0.7 * packetStrength;
    float packetNormalization = rsqrt(1.0 + 0.25 * modulation * modulation);
    float envelope = (1.0 + modulation * packetSinA * packetSinB) * packetNormalization;
    float2 envelopeGradient = modulation * packetNormalization * (
        packetCosA * packetSinB * packetGradientA
        + packetSinA * packetCosB * packetGradientB
    );

    // 每个谐波按自身频率过滤，屏幕导数在所有像素一致执行。
    float cyclesPerPixel = max(abs(ddx(phase)), abs(ddy(phase))) / (2.0 * WATER_PI);
    float fundamentalVisibility = 1.0 - smoothstep(0.20, 0.50, cyclesPerPixel);
    float harmonicVisibility = 1.0 - smoothstep(0.20, 0.50, 2.0 * cyclesPerPixel);
    float phaseSin, phaseCos;
    sincos(phase, phaseSin, phaseCos);
    float doubleSin = 2.0 * phaseSin * phaseCos;
    float doubleCos = phaseCos * phaseCos - phaseSin * phaseSin;
    float crestShape = 0.16;
    float slopeNormalization = rsqrt(1.0 + 4.0 * crestShape * crestShape);
    float filteredHeight = fundamentalVisibility * phaseSin
        - crestShape * harmonicVisibility * doubleCos;
    float filteredDerivative = fundamentalVisibility * phaseCos
        + 2.0 * crestShape * harmonicVisibility * doubleSin;

    // 对包络和波形同时求导，局部强弱变化也贡献坡度。
    float amplitude = wave.amplitude * slopeNormalization;
    slope += amplitude * (
        envelope * filteredDerivative * phaseGradient + filteredHeight * envelopeGradient
    );
    // 相位均匀分布下的近似方差，补偿被过滤掉的法线细节。
    float fundamentalLost = 1.0 - fundamentalVisibility * fundamentalVisibility;
    float harmonicLost = 1.0 - harmonicVisibility * harmonicVisibility;
    unresolvedVariance += 0.5 * amplitude * amplitude * (
        envelope * envelope * dot(phaseGradient, phaseGradient)
            * (fundamentalLost + 4.0 * crestShape * crestShape * harmonicLost)
        + dot(envelopeGradient, envelopeGradient)
            * (fundamentalLost + crestShape * crestShape * harmonicLost)
    );
}

WaveResult EvaluateMicroWaves(
    float2 positionOS,
    MicroParameters parameters,
    float time,
    out float unresolvedVariance
)
{
    WaveResult result = (WaveResult)0;
    unresolvedVariance = 0.0;
    if (parameters.frequency <= 1e-6 || parameters.amplitude <= 0.0)
    {
        return result;
    }
    float2 slope = float2(0.0, 0.0);
    [unroll]
    for (uint waveIndex = 0u; waveIndex < MICRO_WAVE_COUNT; waveIndex++)
    {
        MicroWaveParameters wave = GenerateMicroWaveParameters(waveIndex, parameters);
        AccumulateDirectionalMicroWave(
            positionOS, time, wave,
            max(parameters.bendStrength, 0.0), saturate(parameters.packetStrength),
            slope, unresolvedVariance
        );
    }
    result.dhdx = slope.x;
    result.dhdz = slope.y;
    return result;
}

#endif
