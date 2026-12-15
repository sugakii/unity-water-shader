#ifndef WATER_SIMULATION_INCLUDED
#define WATER_SIMULATION_INCLUDED

#include "WaterMacroWaves.hlsl"

float4 _Area; // min XZ, size XZ in object space
float4 _Wind; // direction XY, speed, spectrum strength
float2 _GridDelta;
float _Seed, _WaveTime, _Step, _MinHeight;
uint _Reset;

WaveResult Surface(float2 xz, out CrestMotion motion)
{
    MacroParameters p;
    p.windDirection = _Wind.xy;
    p.windSpeed = _Wind.z;
    p.spectrumStrength = _Wind.w;
    p.deltaKx = _GridDelta.x;
    p.deltaKz = _GridDelta.y;
    p.randomSeed = _Seed;
    float variance;
    MacroWaveTransport transport;
    return EvaluateMacroWaves(xz, _WaveTime, p, variance, transport, motion);
}
#endif
