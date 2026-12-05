#ifndef WATER_SPECTRUM_INCLUDED
#define WATER_SPECTRUM_INCLUDED

#include "WaterShapeConfig.hlsl"
#include "WaterShapeTypes.hlsl"

float CalculatePhillipsSpectrum(SpectrumParameters spectrum)
{
    // 菲利普斯波谱
    if(spectrum.windSpeed <= 1e-6) return 0;

    // 获取波数向量的模长，即波数 k
    float k = length(spectrum.waveVector);
    if(k <= 1e-6) return 0;

    // 将波数向量归一化，得到当前波浪的传播方向
    float2 waveDirection = normalize(spectrum.waveVector);

    if(length(spectrum.windDirection) <= 1e-6) return 0;
    float2 windDirection = normalize(spectrum.windDirection);

    // 计算风速对应的特征长度：
    // L = V² / g
    float characteristicLength = pow(spectrum.windSpeed, 2) / GRAVITY;

    // 获取波谱整体强度
    float strength = spectrum.spectrumStrength;
    if(strength <= 0) return 0;

    // 长波限制项：
    // 抑制波数过小、波长过长的波浪
    // k 越接近零，该项越接近零
    float longWaveLimit = exp(-(1 / pow(k * characteristicLength, 2)));

    // 短波衰减项：
    // 根据 1/k⁴ 衰减高波数对应的能量
    // 波数越大，该项越小
    float shortWaveAttenuation = 1 / pow(k, 4);

    // 计算波浪传播方向与风向之间的夹角余弦
    float alignment = dot(waveDirection, windDirection);

    // 使用夹角余弦的平方，使波谱能量受到波浪传播方向的影响
    float directionWeight = alignment * alignment;

    return strength * longWaveLimit * shortWaveAttenuation * directionWeight;
}

float CalculateWaveAmplitude(SpectrumParameters spectrum, SpectrumGridParameters grid)
{
    float spectrumValue = CalculatePhillipsSpectrum(spectrum);

    // 计算波数空间中单个采样单元的面积
    float deltaAk = grid.deltaKx * grid.deltaKz;
    float amplitude = sqrt(2 * spectrumValue * deltaAk);
    return amplitude;
}

#endif