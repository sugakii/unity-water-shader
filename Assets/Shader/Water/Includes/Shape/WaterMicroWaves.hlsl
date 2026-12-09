#ifndef WATER_MICRO_WAVES_INCLUDED
#define WATER_MICRO_WAVES_INCLUDED

#include "WaterShapeTypes.hlsl"
#include "WaterNoise.hlsl"

WaveResult EvaluateMicroWaves(
    float2 positionOS,
    MicroParameters microParameters,
    float time
)
{
    WaveResult microResult;
    microResult.height = 0;
    microResult.dhdx = 0;
    microResult.dhdz = 0;

    float2 microSlope;

    float noiseHeight = EvaluateAnimatedNoiseHeight(
        positionOS,
        microParameters.amplitude,
        microParameters.frequency,
        microParameters.randomSeed,
        time,
        microParameters.windDirection,
        microParameters.flowSpeed,
        microSlope
    );

    microResult.height += noiseHeight;
    microResult.dhdx += microSlope.x;
    microResult.dhdz += microSlope.y;

    return microResult;
}

#endif