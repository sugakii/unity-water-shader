#ifndef WATER_NOISE_INCLUDED
#define WATER_NOISE_INCLUDED

#include "WaterRandom.hlsl"

// 二维值噪声
float ValueNoise2D(float2 positionNS, out float2 gradient)
{
    float2 cell = floor(positionNS);
    float2 local = frac(positionNS);

    float2 u = local * local * (3 - 2 * local);

    float a = Hash21(cell);
    float b = Hash21(cell + float2(1, 0));
    float c = Hash21(cell + float2(0, 1));
    float d = Hash21(cell + float2(1, 1));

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

float EvaluateNoiseHeight(
    float2 positionOS,
    float amplitude,
    float frequency,
    out float2 slope
)
{
    // 将物体空间坐标映射到噪声空间
    float2 noisePosition = positionOS * frequency;

    // 获取噪声值和噪声梯度
    float2 gradient;
    float noise = ValueNoise2D(noisePosition, gradient);

    // 计算实际空间中的高度和坡度, amplitude * frequency 是求实际空间而非噪声空间，因此要乘上导数
    slope = gradient * amplitude * frequency;

    // 计算高度扰动
    return amplitude * (noise - 0.5);
}

#endif