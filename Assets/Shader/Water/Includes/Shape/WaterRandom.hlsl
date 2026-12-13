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

// 只散列稳定的波浪编号和种子，独立于宏观波浪的随机系统。
float MicroWaveRandom(uint waveIndex, uint channel, float seed)
{
    uint value = waveIndex * 0x9E3779B9u ^ channel * 0x85EBCA6Bu ^ asuint(seed);
    value ^= value >> 16;  // 右移 16 位恰好吧 32 位整数的高板部分对齐到低半部分
    value *= 0x7FEB352Du;
    value ^= value >> 15;  // 右移 15 位恰好错开一位，使第二次异或混合的位之间具有不同的对应关系
    value *= 0x846CA68Bu;
    value ^= value >> 16;  // 再次把高位信息混入低位

    // 32 位整数右移 8 位后，保留高 24 位，取值为 0 ~ 2^24 - 1，再除以 2^24，就得到[0, 1)范围内的浮点数
    return float(value >> 8) * (1.0 / 16777216.0);
}

// 涟漪使用独立的编号、代次和通道，不改变宏观与微波的随机序列。
float RippleRandom(uint sourceIndex, uint generation, uint channel, float seed)
{
    uint value = sourceIndex * 0x9E3779B9u ^ generation * 0x85EBCA6Bu
        ^ channel * 0xC2B2AE35u ^ asuint(seed);
    value ^= value >> 16;
    value *= 0x7FEB352Du;
    value ^= value >> 15;
    value *= 0x846CA68Bu;
    value ^= value >> 16;
    return float(value >> 8) * (1.0 / 16777216.0);
}

// 稳定整数格点随机值，供外观层的程序化泡沫使用。
float GridRandom(int2 cell, uint channel, float seed)
{
    uint value = asuint(cell.x) * 0x9E3779B9u ^ asuint(cell.y) * 0x85EBCA6Bu
        ^ channel * 0xC2B2AE35u ^ asuint(seed);
    value ^= value >> 16;
    value *= 0x7FEB352Du;
    value ^= value >> 15;
    value *= 0x846CA68Bu;
    value ^= value >> 16;
    return float(value >> 8) * (1.0 / 16777216.0);
}

#endif
