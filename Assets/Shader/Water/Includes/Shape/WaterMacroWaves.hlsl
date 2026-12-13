#ifndef WATER_MACRO_WAVES_INCLUDED
#define WATER_MACRO_WAVES_INCLUDED

#include "WaterShapeConfig.hlsl"
#include "WaterShapeTypes.hlsl"
#include "WaterWaveMath.hlsl"
#include "WaterSpectrum.hlsl"
#include "WaterRandom.hlsl"

WaveResult EvaluateMacroWaves(
    float2 positionOS,
    float time,
    MacroParameters parameters,
    out float heightVariance,
    out MacroWaveTransport transport,
    out float2 crestData
)
{
    heightVariance = 0.0;
    transport = (MacroWaveTransport)0;
    crestData = 0.0;
    float strainBound = 0.0;
    MacroWaveParameters waves[WAVE_COUNT];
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

            MacroWaveParameters wave;
            wave.amplitude = CalculateWaveAmplitude(spectrum, grid);
            // 独立相位下的高度方差估计，归一化宏观起伏时使用。
            heightVariance += 0.5 * wave.amplitude * wave.amplitude;
            wave.waveNumber = k;
            strainBound += abs(wave.amplitude) * k;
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
        MacroWaveParameters wave = waves[waveIndex];
        float phase = CalculateWavePhase(positionOS, wave, time);
        WaveResult waveResult = CalculateWaveFromPhase(wave, phase);
        float kSquared = wave.waveNumber * wave.waveNumber;
        crestData.x += kSquared * waveResult.height;
        float curvatureAmplitude = kSquared * wave.amplitude;
        crestData.y += 0.5 * curvatureAmplitude * curvatureAmplitude;

        // h=A sin(phase) 对应水平轨道位移 D=A cos(phase)*direction。
        transport.displacement += wave.amplitude * cos(phase) * wave.direction;
        transport.gradient -= waveResult.height * wave.waveNumber * float3(
            wave.direction.x * wave.direction.x,
            wave.direction.x * wave.direction.y,
            wave.direction.y * wave.direction.y
        );

        // 多个波浪叠加时，h = h1 + h2, 因此 ∂h / ∂x = (∂h1 / ∂x) + (∂h2 / ∂x)
        total.height += waveResult.height;
        total.dhdx += waveResult.dhdx;
        total.dhdz += waveResult.dhdz;
    }

    // 用全局波陡上界限制坐标变形，避免高强度频谱造成折叠。
    float transportScale = min(1.0, 0.6 / max(strainBound, 1e-6));
    transport.displacement *= transportScale;
    transport.gradient *= transportScale;
    return total;
}

WaveResult EvaluateMacroWaves(float2 positionOS, float time, MacroParameters parameters,
    out float heightVariance, out MacroWaveTransport transport)
{
    float2 crestData;
    return EvaluateMacroWaves(positionOS, time, parameters, heightVariance, transport, crestData);
}

WaveResult EvaluateMacroWaves(float2 positionOS, float time, MacroParameters parameters,
    out float heightVariance)
{
    MacroWaveTransport transport;
    return EvaluateMacroWaves(positionOS, time, parameters, heightVariance, transport);
}

WaveResult EvaluateMacroWaves(float2 positionOS, float time, MacroParameters parameters)
{
    float heightVariance;
    return EvaluateMacroWaves(positionOS, time, parameters, heightVariance);
}

#endif
