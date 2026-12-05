#ifndef WATER_SPECULAR_INCLUDED
#define WATER_SPECULAR_INCLUDED

#include "WaterReflection.hlsl"

float3 CalculateWaterSpecular(
    float3 normalWS,
    float3 lightDirWS,
    float3 viewDirWS,
    float3 lightColor,
    float3 specularColor,
    float specularStrength,
    float shininess
)
{
    // 先判断光线方向和摄像机方向是否正确
    if(dot(lightDirWS, normalWS) <= 0 || dot(viewDirWS, normalWS) <= 0)
    {
        return 0;
    }

    // 计算反射方向，lightDirWS 从水面指向光源，但我们计算反射光时需要取反
    float3 reflectDirWS = CalculateReflection(lightDirWS, normalWS);

    // 计算反射方向与观察方向的点积
    float RdotV = saturate(dot(reflectDirWS, viewDirWS));

    // 计算 Phong 高光强度
    float phongStrength = specularStrength * pow(RdotV, shininess);

    return lightColor * specularColor * phongStrength;
}

#endif