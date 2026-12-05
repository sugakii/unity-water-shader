#ifndef WATER_SPECULAR_INCLUDED
#define WATER_SPECULAR_INCLUDED

#include "WaterReflection.hlsl"

#define SPECULAR_MODEL_PHONG 0
#define SPECULAR_MODEL_BLINN_PHONG 1

// 判断向量方向是否位于水面上方
bool IsValidSpeculatGeometry(float3 surfaceToSourceDirWS, float3 normalWS)
{
    return dot(surfaceToSourceDirWS, normalWS) > 0;
}

// 计算 Phong 镜面高光
float CalculatePhongSpecular(
    float3 normalWS,
    float3 lightDirWS,
    float3 viewDirWS,
    float specularStrength,
    float shininess
)
{
    // 先判断光线方向和摄像机方向是否正确
    if(
        !IsValidSpeculatGeometry(lightDirWS, normalWS)
        || !IsValidSpeculatGeometry(viewDirWS, normalWS)
    )
    {
        return 0;
    }

    // 计算反射方向，lightDirWS 从水面指向光源，但我们计算反射光时需要取反
    float3 reflectDirWS = CalculateReflection(lightDirWS, normalWS);

    // 计算反射方向与观察方向的点积
    float RdotV = saturate(dot(reflectDirWS, viewDirWS));

    // 计算 Phong 高光强度
    float phongStrength = specularStrength * pow(RdotV, shininess);

    return phongStrength;
}

// 计算 Blinn-Phong 镜面高光
float CalculateBlinnPhongSpecular(
    float3 normalWS,
    float3 lightDirWS,
    float3 viewDirWS,
    float specularStrength,
    float shininess
)
{
    // 先判断光线方向和摄像机方向是否正确
    if(
        !IsValidSpeculatGeometry(lightDirWS, normalWS)
        || !IsValidSpeculatGeometry(viewDirWS, normalWS)
    )
    {
        return 0;
    }

    // 计算半程向量
    float halfVectorLength = length(lightDirWS + viewDirWS);
    float3 halfVectorWS = (lightDirWS + viewDirWS) / halfVectorLength;

    // 计算半程向量与法线的点积
    float NdotH = saturate(dot(halfVectorWS, normalWS));

    // 计算 Blinn-Phong 高光强度
    float blinnPhongStrength = specularStrength * pow(NdotH, shininess);
    
    return blinnPhongStrength;
}

// 统一调度镜面高光模型，返回最终 RGB 镜面高光贡献
float3 CalculateWaterSpecular(
    float3 normalWS,
    float3 lightDirWS,
    float3 viewDirWS,
    float3 lightColor,
    float3 specularColor,
    float specularStrength,
    float shininess,
    float specularModel
)
{   
    float phongStrength;
    switch(specularModel)
    {
        case SPECULAR_MODEL_PHONG:
            phongStrength = CalculatePhongSpecular(
                normalWS,
                lightDirWS,
                viewDirWS,
                specularStrength,
                shininess
            );
            break;
        case SPECULAR_MODEL_BLINN_PHONG:
            phongStrength = CalculateBlinnPhongSpecular(
                normalWS,
                lightDirWS,
                viewDirWS,
                specularStrength,
                shininess
            );
            break;
    }

    return lightColor * specularColor * phongStrength;
}

#endif