#ifndef WATER_SIMULATION_INCLUDED
#define WATER_SIMULATION_INCLUDED

#include "WaterMacroWaves.hlsl"
#include "WaterOrbit.hlsl"
#include "WaterShoaling.hlsl"

float4 _Area; // min XZ, size XZ in object space
float4 _Wind; // direction XY, speed, spectrum strength
float2 _GridDelta;
float _OpenSea;
float _ShoalingStrength, _ShelfSpan;
float _PropagationStrength;
float _SurfStrength;
float _Seed, _WaveTime, _Step, _MinHeight;
uint _Reset;

WaveResult GridSurface(float2 q, out CrestMotion motion, out WaterOrbit orbit)
{
    MacroParameters p;
    p.shelfSpan = _ShelfSpan;
    p.propagation = _PropagationStrength;
    p.openSea = _OpenSea;
    p.windDirection = _Wind.xy;
    p.windSpeed = _Wind.z;
    p.spectrumStrength = _Wind.w;
    p.deltaKx = _GridDelta.x;
    p.deltaKz = _GridDelta.y;
    p.randomSeed = _Seed;
    float variance;
    MacroWaveTransport transport;
    WaveResult wave = EvaluateMacroWaves(q, _WaveTime, p, variance, transport, motion);
    orbit = CalculateWaterOrbit(q, _Area, transport, _OpenSea);
    float2 shelf = ShapeShelfWave(q, orbit, variance, _OpenSea * _ShoalingStrength, _ShelfSpan,
        _SurfStrength * _PropagationStrength, wave, motion);
    motion.breaking = shelf.y;
    float2 slope = WaterSlopeToSurface(InverseWaterJacobian(orbit.jacobian), float2(wave.dhdx, wave.dhdz));
    wave.dhdx = slope.x;
    wave.dhdz = slope.y;
    return wave;
}
#endif
