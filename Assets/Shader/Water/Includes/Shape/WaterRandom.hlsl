#ifndef WATER_RANDOM_INCLUDED
#define WATER_RANDOM_INCLUDED

// 二维哈希函数：将二维输入坐标映射为 [0, 1) 范围内的伪随机数
// 通过伪随机数为每个波浪分配随机相位
float Hash21(float2 p)
{
    p = frac(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);

    return frac(p.x * p.y);
}

float Hash21(float2 p, float seed)
{
    float2 seededPosition = p + seed * float2(17.17, 31.73);
    return Hash21(seededPosition);
}

float GenerateRandomPhase(float2 gridIndex, float seed)
{
    float randomValue = Hash21(gridIndex + seed * float2(17.17, 31.73));

    return randomValue * 6.28318560718;
}

#endif