#ifndef WATER_FRESNEL_INCLUDED
#define WATER_FRESNEL_INCLUDED

// 菲涅尔效应: 光线在两种不同折射率的介质交界面发生反射时，反射率会随着观察角度的变化而改变的现象
// 当观察方向接近水面法线时，反射率较低; 当观察角度趋于掠射角时，反射率逐渐升高
// 计算水面的菲涅耳反射率
// F0：水面正入射时的基础反射率
// 返回值：当前观察角度下的菲涅耳反射率
float CalculateSchlickFresnel(
    float cosTheta,
    float F0
)
{
    cosTheta = saturate(cosTheta);
    float fresnel = F0 + (1 - F0) * pow(1 - cosTheta, 5);
    return fresnel;
}

#endif