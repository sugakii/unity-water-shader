#ifndef WATER_WAVE_MATH_INCLUDED
#define WATER_WAVE_MATH_INCLUDED

#include "WaterShapeConfig.hlsl"
#include "WaterShapeTypes.hlsl"

WaveResult CalculateWave(float2 position, WaveParameters wave, float time)
{
    // s = (x, z) · (dx, dz) = xdx + zdz
    // 将当前顶点的位置投影到波浪传播方向上，把原来的二维坐标转换成波浪传播方向的一维坐标
    float coordinate = dot(position, wave.direction);

    // h = Asin(ks - ωt + ϕ)，此处的 k 表示波数，描述波浪在空间中变化的快慢
    // 深水重力波：ω = √gk，vp = √(g / k) 此处的 v 是单个波传播的相对速度
    // 群速度：指的是一组波形成的整体向前传播的速度，vg = dω / dk，把上面 ω 公式代入可得 vg = 0.5 * √(g / k) = 0.5 * vp
    // 群速度只有相速度的一半
    float phase = wave.waveNumber * coordinate - time * sqrt(GRAVITY * wave.waveNumber) + wave.phaseOffset;
    float height = sin(phase) * wave.amplitude;

    // 对上面的 wave 进行求导，∂h / ∂s 得到的是当前波浪的斜率
    float slope = wave.amplitude * wave.waveNumber * cos(phase);

    // 我们还要求分开的 x 和 z 的偏导数，根据公式 ∂h / ∂x = (∂h / ∂s) · (∂s / ∂x)
    // ∂h / ∂x 就是我们上面求得的 slope，∂s / ∂x 就是 dx，也就是 direction.x
    float dhdx = slope * wave.direction.x;
    float dhdz = slope * wave.direction.y;

    WaveResult waveResult;

    waveResult.height = height;
    waveResult.dhdx = dhdx;
    waveResult.dhdz = dhdz;

    return waveResult;
}

float3 CalculateNormalOS(float dhdx, float dhdz)
{
    // 求偏导数的目的是为了得到波浪在 x 轴和 z 轴上的切线，从而构造出一个与波浪相切的平面
    float3 tangentX = float3(1, dhdx, 0);
    float3 tangentZ = float3(0, dhdz, 1);

    // 在相切平面上求出一个与之垂直的向量作为此处波浪的法线
    float3 normalOS = normalize(cross(tangentZ, tangentX));

    // 利用点积求 cos 得出法线与 y 轴正方向的夹角大小，如果法线方向错误直接修正
    float3 referenceNormalOS = float3(0, 1, 0);
    if(dot(normalOS, referenceNormalOS) < 0) normalOS = -normalOS;

    return normalOS;
}

#endif
