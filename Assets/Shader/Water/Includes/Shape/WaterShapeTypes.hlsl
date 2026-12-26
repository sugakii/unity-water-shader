#ifndef WATER_SHAPE_TYPES_INCLUDED
#define WATER_SHAPE_TYPES_INCLUDED

// 整个宏观水面波浪系统的输入配置
struct MacroParameters
{
    float shelfSpan;
    float propagation;
    float openSea;
    float2 windDirection;
    float windSpeed;
    float spectrumStrength;
    float deltaKx;
    float deltaKz;
    float randomSeed;
};

// 单个宏观波浪求值所需的基本参数
struct MacroWaveParameters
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

// 宏观波引起的水平轨道位移、速度与空间梯度。
struct MacroWaveTransport
{
    float2 displacement;
    float2 velocity;
    float4 gradient; // xx, xz, zx, zz; the coastal phase gradient is asymmetric
};

// Unscaled orbital velocity and local crest shape, in surface coordinates.
struct CrestMotion
{
    float surf;
    float2 shoreward;
    float4 incidentRise; // speed and derivatives in grid X,Z,time
    float breaking;
    float3 velocity;
    float convexity;
    float compression;
};

// 片元细节过滤掉的高度与坡度方差，供后续调制和光照使用。
struct MicroWaveVariance
{
    float height;
    float slope;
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

// 整个微观水面的整体配置
struct MicroParameters
{
    float2 windDirection;
    float amplitude;
    float frequency;
    float randomSeed;
    float flowSpeed;
    float bendStrength;
    float packetStrength;
};

// 自然涟漪的整体配置。area 为物体空间 XZ 中心与区域长宽。
struct RippleParameters
{
    float amplitude;
    float frequency;
    float speed;
    float lifetime;
    float packetWidth;
    float activity;
    float randomSeed;
    float4 area;
};

// 单组程序化微波的输入参数
struct MicroWaveParameters
{
    float amplitude;     // 实际振幅
    float frequency;     // 空间频率：周期/空间单位
    float2 direction;    // 传播方向
    float flowSpeed;     // 传播速度：空间单位/秒
    float phaseOffset;   // 初始相位：弧度
    float bendPhaseOffset;
    float2 packetPhaseOffset;
};

#endif
