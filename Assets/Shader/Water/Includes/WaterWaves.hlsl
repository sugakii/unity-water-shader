#ifndef WATER_WAVES_INCLUDED
#define WATER_WAVES_INCLUDED

#include "Shape/WaterShapeTypes.hlsl"
#include "Shape/WaterWaveMath.hlsl"
#include "Shape/WaterSpectrum.hlsl"
#include "Shape/WaterRandom.hlsl"
#include "Shape/WaterShapeConfig.hlsl"

WaveResult EvaluateWaterWaves(
    float2 positionOS,
    float time,
    WaterWaveParameters parameters
)
{
    WaveParameters waves[WAVE_COUNT];
    int count = 0;

    SpectrumGridParameters grid;
    grid.deltaKx = max(parameters.deltaKx, 1e-6);
    grid.deltaKz = max(parameters.deltaKz, 1e-6);

    // 根据波数网格生成各组波浪
    for (int gridX = -WAVE_GRID_RADIUS; gridX <= WAVE_GRID_RADIUS; gridX++)
    {
        for (int gridZ = -WAVE_GRID_RADIUS; gridZ <= WAVE_GRID_RADIUS; gridZ++)
        {
            if (gridX == 0 && gridZ == 0)
                continue;

            float2 waveVector = float2(
                gridX * grid.deltaKx,
                gridZ * grid.deltaKz
            );

            float k = length(waveVector);

            if (k <= 1e-6)
                continue;

            SpectrumParameters spectrum;
            spectrum.waveVector = waveVector;
            spectrum.windDirection = parameters.windDirection;
            spectrum.windSpeed = parameters.windSpeed;
            spectrum.spectrumStrength = parameters.spectrumStrength;

            WaveParameters wave;
            wave.amplitude = CalculateWaveAmplitude(spectrum, grid);
            wave.waveNumber = k;
            wave.direction = waveVector / k;
            wave.phaseOffset = GenerateRandomPhase(
                float2(gridX, gridZ),
                parameters.randomSeed
            );

            waves[count] = wave;
            count++;
        }
    }

    // 累加当前顶点受到的波浪影响
    WaveResult total;
    total.height = 0;
    total.dhdx = 0;
    total.dhdz = 0;

    for (int waveIndex = 0; waveIndex < count; waveIndex++)
    {
        WaveResult waveResult = CalculateWave(
            positionOS,
            waves[waveIndex],
            time
        );

        // 多个波浪叠加时，h = h1 + h2, 因此 ∂h / ∂x = (∂h1 / ∂x) + (∂h2 / ∂x)
        total.height += waveResult.height;
        total.dhdx += waveResult.dhdx;
        total.dhdz += waveResult.dhdz;
    }

    return total;
}

#endif
