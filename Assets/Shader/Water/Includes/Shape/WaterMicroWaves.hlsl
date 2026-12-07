#ifndef WATER_MICRO_WAVES_INCLUDED
#define WATER_MICRO_WAVES_INCLUDED

#include "WaterShapeConfig.hlsl"
#include "WaterShapeTypes.hlsl"
#include "WaterWaveMath.hlsl"
#include "WaterRandom.hlsl"

MicroWaveResult EvaluateMicroWaves(
    float2 positionOS,
    float time,
    float randomSeed
)
{
    WaveParameters waves[WATER_MICRO_WAVE_COUNT];

    waves[0].amplitude = 0.0015;
    waves[0].waveNumber = 12;
    waves[0].direction = float2(1, 0);

    waves[1].amplitude = 0.0012;
    waves[1].waveNumber = 18;
    waves[1].direction = float2(0.8, 0.6);

    waves[2].amplitude = 0.0009;
    waves[2].waveNumber = 24;
    waves[2].direction = float2(-0.6, 0.8);

    waves[3].amplitude = 0.0007;
    waves[3].waveNumber = 30;
    waves[3].direction = float2(0.6, -0.8);

    MicroWaveResult microResult;
    microResult.dhdx = 0;
    microResult.dhdz = 0;

    for(int i = 0; i < WATER_MICRO_WAVE_COUNT; i++)
    {
        waves[i].phaseOffset = GenerateRandomPhase(float2((float)i, 0), randomSeed);
        WaveResult result = CalculateWave(positionOS, waves[i], time);
        microResult.dhdx += result.dhdx;
        microResult.dhdz += result.dhdz;
    }

    return microResult;
}

#endif
