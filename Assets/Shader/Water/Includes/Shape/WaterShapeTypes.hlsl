#ifndef WATER_SHAPE_TYPES_INCLUDED
#define WATER_SHAPE_TYPES_INCLUDED

// 整个水面波浪系统的输入配置
struct MacroParameters
{
    float2 windDirection;
    float windSpeed;
    float spectrumStrength;
    float deltaKx;
    float deltaKz;
    float randomSeed;
};

// 单个波浪求值所需的基本参数
struct WaveParameters
{
    float amplitude;
    float waveNumber;
    float2 direction;  // direction = (dx, dz)
    float phaseOffset;
};

// 单次波浪计算出的数据，包括宏观和微观
struct WaveResult
{
    float height;
    float dhdx;
    float dhdz;
};

// 用于记录计算菲利普斯波谱的参数
struct SpectrumParameters
{
    float2 waveVector;
    float2 windDirection;
    float windSpeed;
    float spectrumStrength;
};

// 记录波束空间的采样网络
struct SpectrumGridParameters
{
    float deltaKx;
    float deltaKz;
};

// 记录高频微波的基本参数
struct MicroParameters
{
    float2 windDirection;
    float amplitude;
    float frequency;
    float randomSeed;
    float flowSpeed;
};

#endif
