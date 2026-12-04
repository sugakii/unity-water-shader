#ifndef WATER_FRESNEL_INCLUDED
#define WATER_FRESNEL_INCLUDED

// 菲涅尔效应: 光线在两种不同折射率的介质交界面发生反射时，反射率会随着观察角度的变化而改变的现象
// 当观察方向接近水面法线时，反射率较低; 当观察角度趋于掠射角时，反射率逐渐升高
// 计算水面的菲涅耳反射率
// normal：水面世界空间法线，要求归一化
// viewDir：从水面指向摄像机的观察方向，要求归一化
// F0：水面正入射时的基础反射率
// 返回值：当前观察角度下的菲涅耳反射率
float CalculateWaterFresnel(float3 normal, float3 viewDir, float F0)
{
    float NdotV = saturate(dot(normal, viewDir));
    float fresnel = F0 + (1 - F0) * pow(1 - NdotV, 5);
    return fresnel;
}

#endif