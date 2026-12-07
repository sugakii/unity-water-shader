#ifndef WATER_WAVES_INCLUDED
#define WATER_WAVES_INCLUDED

#include "Shape/WaterMacroWaves.hlsl"
#include "Shape/WaterMicroWaves.hlsl"

WaveResult EvaluateWaterWaves(
    float2 positionOS,
    float time,
    WaterWaveParameters parameters
)
{
    WaveResult macroResult = EvaluateMacroWaves(
        positionOS,
        time,
        parameters
    );
    MicroWaveResult microResult = EvaluateMicroWaves(
        positionOS,
        time,
        parameters.randomSeed
    );

    macroResult.dhdx += microResult.dhdx;
    macroResult.dhdz += microResult.dhdz;

    return macroResult;
}

#endif