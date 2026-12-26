#ifndef WATER_MACRO_WAVES_INCLUDED
#define WATER_MACRO_WAVES_INCLUDED

#include "WaterShapeConfig.hlsl"
#include "WaterShapeTypes.hlsl"
#include "WaterWaveMath.hlsl"
#include "WaterSpectrum.hlsl"
#include "WaterRandom.hlsl"

#include "WaterCrestShape.hlsl"
#include "WaterPropagation.hlsl"

WaveResult EvaluateMacroWaves(
    float2 positionOS,
    float time,
    MacroParameters parameters,
    out float heightVariance,
    out MacroWaveTransport transport,
    out CrestMotion crestMotion
)
{
    crestMotion = (CrestMotion)0;
    heightVariance = 0.0;
    transport = (MacroWaveTransport)0;
    float3 strainBound = 0.0;
    float2 riseGradient = 0.0;
    float3 compressionDerivative = 0.0; // grid XZ and time
    WaveResult total = (WaveResult)0;
    WavePath path = ReadWavePath(positionOS, parameters.shelfSpan, parameters.propagation * parameters.openSea);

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

            // A regular k-grid repeats every 2*pi/deltaK. Rotate opposite pairs
            // together, retaining wavelengths and dispersion on the large mesh.
            if (parameters.openSea > 0.5)
            {
                int pair = abs(gridX + (2 * WAVE_GRID_RADIUS + 1) * gridZ);
                float a = (frac(float(pair) * 0.61803399) - 0.5) * 0.38;
                waveVector = (waveVector + a * float2(-waveVector.y, waveVector.x))
                    * rsqrt(1.0 + a * a);
            }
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
            wave.direction = waveVector / k;
            float3 tensor = float3(wave.direction.x * wave.direction.x,
                wave.direction.x * wave.direction.y, wave.direction.y * wave.direction.y);
            // Reserve horizontal motion for the swell. Otherwise the short waves
            // consume the strain budget and stronger winds slow the whole orbit.
            float orbitWeight = min(1.0, 1.0 / k);
            strainBound += wave.amplitude * orbitWeight * k * tensor;
            wave.phaseOffset = GenerateRandomPhase(
                float2(gridX, gridZ),
                parameters.randomSeed
            );

            float3 correction = PathCorrection(path, k, wave.direction.y);
            float2 localK = waveVector + correction.yz;
            float phase = CalculateWavePhase(positionOS, wave, time) + correction.x;
            WaveResult waveResult = CalculateWaveFromPhase(wave, phase);
            float2 slope = localK * (wave.amplitude * cos(phase));
            waveResult.dhdx = slope.x;
            waveResult.dhdz = slope.y;
            // Keep the incident flow for the crest and shore models before limiting the mesh.
            float omega = sqrt(GRAVITY * k);
            float2 velocity = omega * waveResult.height * wave.direction;
            crestMotion.velocity.xz += velocity;
            crestMotion.velocity.y -= omega * wave.amplitude * cos(phase);
            riseGradient += omega * waveResult.height * localK;
            compressionDerivative += k * float3(waveResult.dhdx, waveResult.dhdz,
                -omega * wave.amplitude * cos(phase));
            crestMotion.convexity += k * k * waveResult.height;
            crestMotion.compression += k * waveResult.height; // -div(horizontal displacement)

            // h=A sin(phase) 对应水平轨道位移 D=A cos(phase)*direction。
            transport.displacement += orbitWeight * wave.amplitude * cos(phase) * wave.direction;
            transport.gradient -= orbitWeight * waveResult.height * wave.direction.xxyy * localK.xyxy;
            transport.velocity += orbitWeight * velocity;

            // 多个波浪叠加时，h = h1 + h2, 因此 ∂h / ∂x = (∂h1 / ∂x) + (∂h2 / ∂x)
            total.height += waveResult.height;
            total.dhdx += waveResult.dhdx;
            total.dhdz += waveResult.dhdz;
        }
    }

    // Largest eigenvalue of sum(A k d d^T) bounds compression in any direction.
    float maxStrain = 0.5 * (strainBound.x + strainBound.z)
        + length(float2(0.5 * (strainBound.x - strainBound.z), strainBound.y));
    float transportScale = min(1.0, 0.85 / max(maxStrain, 1e-6));
    transport.displacement *= transportScale;
    transport.gradient *= transportScale;
    transport.velocity *= transportScale;
    crestMotion.incidentRise = float4(crestMotion.velocity.y, riseGradient, -GRAVITY * crestMotion.compression);
    if (parameters.openSea > 0.5)
        ShapeBreakingCrest(riseGradient, compressionDerivative, total, crestMotion);
    return total;
}

WaveResult EvaluateMacroWaves(float2 positionOS, float time, MacroParameters parameters,
    out float heightVariance, out MacroWaveTransport transport)
{
    CrestMotion crestMotion;
    return EvaluateMacroWaves(positionOS, time, parameters, heightVariance, transport, crestMotion);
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
