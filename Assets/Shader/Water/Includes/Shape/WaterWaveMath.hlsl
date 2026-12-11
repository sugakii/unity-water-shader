#ifndef WATER_WAVE_MATH_INCLUDED
#define WATER_WAVE_MATH_INCLUDED

#include "WaterShapeConfig.hlsl"
#include "WaterShapeTypes.hlsl"

// 计算波浪相位
float CalculateWavePhase(
    float2 positionOS,
    MacroWaveParameters wave,
    float time
)
{
    float coordinate = dot(positionOS, wave.direction);
    float angularFrequency = sqrt(GRAVITY * wave.waveNumber);

    float phase = wave.waveNumber * coordinate
                - time * angularFrequency
                + wave.phaseOffset;

    return phase;
}

// 根据相位计算波浪高度与坡度
WaveResult CalculateWaveFromPhase(
    MacroWaveParameters wave,
    float phase
)
{
    float height = sin(phase) * wave.amplitude;

    // 对波浪求导，得到坡度
    float slope = wave.amplitude * wave.waveNumber * cos(phase);

    float dhdx = slope * wave.direction.x;
    float dhdz = slope * wave.direction.y;

    WaveResult waveResult;

    waveResult.height = height;
    waveResult.dhdx = dhdx;
    waveResult.dhdz = dhdz;

    return waveResult;
}

// 计算完整波浪
WaveResult CalculateWave(
    float2 positionOS, 
    MacroWaveParameters wave,
    float time
)
{
    float phase = CalculateWavePhase(positionOS, wave, time);

    WaveResult waveResult = CalculateWaveFromPhase(wave, phase);

    return waveResult;
}

float3 CalculateNormalOS(float dhdx, float dhdz)
{
    // 求偏导数的目的是为了得到波浪在 x 轴和 z 轴上的切线，从而构造出一个与波浪相切的平面
    float3 tangentX = float3(1, dhdx, 0);
    float3 tangentZ = float3(0, dhdz, 1);

    // 在相切平面上求出一个与之垂直的向量作为此处波浪的法线
    float3 normalOS = normalize(cross(tangentZ, tangentX));

    // 利用点积求 cos 得出法线与 y 轴正方向的夹角大小，如果法线方向错误直接修正
    float3 referenceNormalOS = float3(0, 1, 0);
    if(dot(normalOS, referenceNormalOS) < 0) normalOS = -normalOS;

    return normalOS;
}

#endif
