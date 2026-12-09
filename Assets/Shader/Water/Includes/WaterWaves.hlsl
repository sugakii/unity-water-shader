#ifndef WATER_WAVES_INCLUDED
#define WATER_WAVES_INCLUDED

#include "Shape/WaterMacroWaves.hlsl"
#include "Shape/WaterMicroWaves.hlsl"

WaveResult EvaluateWaterWaves(
    float2 positionOS,
    float time,
    MacroParameters macroParameters
)
{
    return EvaluateMacroWaves(
        positionOS,
        time,
        macroParameters
    );
}

#endif