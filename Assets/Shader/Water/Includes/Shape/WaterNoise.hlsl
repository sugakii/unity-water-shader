#ifndef WATER_NOISE_INCLUDED
#define WATER_NOISE_INCLUDED

#include "WaterRandom.hlsl"

// 二维值噪声
float ValueNoise2D(
    float2 positionNS, 
    float randomSeed, 
    out float2 gradient
)
{
    float2 cell = floor(positionNS);
    float2 local = frac(positionNS);

    float2 u = local * local * (3 - 2 * local);

    float a = Hash21(cell, randomSeed);
    float b = Hash21(cell + float2(1, 0), randomSeed);
    float c = Hash21(cell + float2(0, 1), randomSeed);
    float d = Hash21(cell + float2(1, 1), randomSeed);

    float bottom = lerp(a, b, u.x);
    float top = lerp(c, d, u.x);

    float noise = lerp(bottom, top, u.y);

    // 平滑插值函数的导数
    float duDx = 6 * local.x * (1 - local.x);
    float dvDz = 6 * local.y * (1 - local.y);

    // X、Z 方向偏导
    float dNdx = lerp(b - a, d - c, u.y) * duDx;
    float dNdz = (top - bottom) * dvDz;

    gradient = float2(dNdx, dNdz);

    return noise;
}

// 生成静态二维噪声
float EvaluateNoiseHeight(
    float2 positionOS,
    float amplitude,
    float frequency,
    float randomSeed,
    out float2 slope
)
{
    // 将物体空间坐标映射到噪声空间
    float2 noisePosition = positionOS * frequency;

    // 获取噪声值和噪声梯度
    float2 gradient;
    float noiseHeight = ValueNoise2D(noisePosition, randomSeed, gradient);

    // 计算实际空间中的高度和坡度, amplitude * frequency 是求实际空间而非噪声空间，因此要乘上导数
    slope = gradient * amplitude * frequency;

    // 计算高度扰动
    return amplitude * (noiseHeight - 0.5);
}

// 生成动态二维噪声
float EvaluateAnimatedNoiseHeight(
    float2 positionOS,
    float amplitude,
    float frequency,
    float randomSeed,
    float time,
    float2 windDirection,
    float flowSpeed,
    out float2 slope
)
{
    float2 movingPosition = positionOS - windDirection * time * flowSpeed;

    return EvaluateNoiseHeight(
        movingPosition,
        amplitude,
        frequency,
        randomSeed,
        slope
    );
}

#endif