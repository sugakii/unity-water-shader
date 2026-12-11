#ifndef WATER_MICRO_WAVES_INCLUDED
#define WATER_MICRO_WAVES_INCLUDED

#include "../Common/WaterConstants.hlsl"
#include "WaterShapeTypes.hlsl"
#include "WaterShapeConfig.hlsl"
#include "WaterRandom.hlsl"

void AccumulateDirectionalMicroWave(
    float2 positionOS,
    float time,
    MicroWaveParameters wave,
    inout float2 slope
)
{
    float2 waveDirection = normalize(wave.direction);
    float waveNumber = 2 * WATER_PI * wave.frequency;
    float wrappedTime = 0;

    if(wave.flowSpeed > 1e-6 && wave.frequency > 1e-6)
    {
        float period = 1 / (wave.frequency * abs(wave.flowSpeed));
        wrappedTime = fmod(time, period);
    }

    float phase = waveNumber * (dot(positionOS, waveDirection) - wave.flowSpeed * wrappedTime) + wave.phaseOffset;
    float phaseStep = max(abs(ddx(phase)), abs(ddy(phase)));
    float cyclesPerPixel = phaseStep / (2.0 * WATER_PI);
    float visibility = 1.0 - smoothstep(0.25, 0.5, cyclesPerPixel);

    slope += visibility * wave.amplitude * waveNumber * cos(phase) * waveDirection;
}

MicroWaveParameters GenerateMicroWaveParameters(
    int waveIndex,
    MicroParameters parameters
)
{
    MicroWaveParameters microParameters;

    // 先求4个随机值
    float uFrequency = Hash21(float2(waveIndex, 0), parameters.randomSeed);
    float uAngle = Hash21(float2(waveIndex, 1), parameters.randomSeed);
    float uFlowSpeed = Hash21(float2(waveIndex, 2), parameters.randomSeed);
    float uPhaseOffset = Hash21(float2(waveIndex, 3), parameters.randomSeed);

    // 将频率和流速的随机值直接映射到倍率上
    float frequencyT = (waveIndex + uFrequency) / float(MICRO_WAVE_COUNT);
    float rFrequency = exp2(lerp(-1, 1, frequencyT));
    float rFlowSpeed = lerp(0.8, 1.2, uFlowSpeed);

    // uAngle 求出的是偏转角的随机值，这一步是为了将偏转角的旋转映射到方向向量中
    int angleBin = (waveIndex * 3) % MICRO_WAVE_COUNT;
    float angleT = (angleBin + uAngle) / float(MICRO_WAVE_COUNT);
    float angleOffset = lerp(-WATER_PI / 3.0, WATER_PI / 3.0, angleT);
    float2 waveDirection = normalize(parameters.windDirection);
    waveDirection = float2(
        waveDirection.x * cos(angleOffset) - waveDirection.y * sin(angleOffset),
        waveDirection.x * sin(angleOffset) + waveDirection.y * cos(angleOffset)
    );

    microParameters.amplitude = parameters.amplitude / (rFrequency * sqrt(MICRO_WAVE_COUNT));
    microParameters.frequency = parameters.frequency * rFrequency;
    microParameters.direction = waveDirection;
    microParameters.flowSpeed = parameters.flowSpeed * rFlowSpeed;
    microParameters.phaseOffset = lerp(0, 2 * WATER_PI, uPhaseOffset); // 随机值直接映射到初始相位

    return microParameters;
}

WaveResult EvaluateMicroWaves(
    float2 positionOS,
    MicroParameters parameters,
    float2 direction,
    float time
)
{
    WaveResult microResult;

    microResult.dhdx = 0;
    microResult.dhdz = 0;

    float2 slope = float2(0, 0);

    MicroWaveParameters waves[MICRO_WAVE_COUNT];

    for(int i = 0; i < MICRO_WAVE_COUNT; i++)
    {
        waves[i] = GenerateMicroWaveParameters(i, parameters);

        AccumulateDirectionalMicroWave(
        positionOS,
        time,
        waves[i],
        slope
    );

    }

    microResult.height = 0;
    microResult.dhdx += slope.x;
    microResult.dhdz += slope.y;

    return microResult;
}

#endif