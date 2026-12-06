#ifndef WATER_SPECULAR_INCLUDED
#define WATER_SPECULAR_INCLUDED

#include "WaterReflection.hlsl"
#include "WaterGGX.hlsl"
#include "WaterGGXGeometry.hlsl"
#include "WaterFresnel.hlsl"

#define SPECULAR_MODEL_PHONG 0
#define SPECULAR_MODEL_BLINN_PHONG 1
#define SPECULAR_MODEL_COOK_TORRANCE 2

static const float WATER_BRDF_MIN_DENOMINATOR = 1e-4;

// 判断向量方向是否位于水面上方
bool IsValidSpecularGeometry(float3 surfaceToSourceDirWS, float3 normalWS)
{
    return dot(surfaceToSourceDirWS, normalWS) > 0;
}

// 计算半程向量
float3 CalculateHalfVector(
    float3 lightDirWS,
    float3 viewDirWS
)
{
    float3 halfVector = lightDirWS + viewDirWS;

    // 检查半程向量的长度
    float halfVectorLengthSq = dot(halfVector, halfVector);

    if(halfVectorLengthSq < 1e-8)
    {
        return 0;
    }

    // 安全归一化
    float3 halfVectorWS = normalize(halfVector);

    return halfVectorWS;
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
        !IsValidSpecularGeometry(lightDirWS, normalWS)
        || !IsValidSpecularGeometry(viewDirWS, normalWS)
    )
    {
        return 0;
    }

    // 计算反射方向，lightDirWS 从水面指向光源，但我们计算反射光时需要取反
    float3 reflectDirWS = CalculateReflection(lightDirWS, normalWS);

    // 计算反射方向与观察方向的点积
    float RdotV = saturate(dot(reflectDirWS, viewDirWS));

    // 计算 Phong 高光强度
    float specularIntensity = specularStrength * pow(RdotV, shininess);

    return specularIntensity;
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
        !IsValidSpecularGeometry(lightDirWS, normalWS)
        || !IsValidSpecularGeometry(viewDirWS, normalWS)
    )
    {
        return 0;
    }

    float3 halfVectorWS = CalculateHalfVector(lightDirWS, viewDirWS);

    // 计算半程向量与法线的点积
    float NdotH = saturate(dot(halfVectorWS, normalWS));

    // 计算 Blinn-Phong 高光强度
    float blinnspecularIntensity = specularStrength * pow(NdotH, shininess);
    
    return blinnspecularIntensity;
}

// 整合 Cook-Torrance 公式，计算 BRDF
float CalculateCookTorranceBRDF(
    float3 normalWS,
    float3 lightDirWS,
    float3 viewDirWS,
    float perceptualRoughness,
    float F0
)
{
    float3 halfVectorWS = CalculateHalfVector(lightDirWS, viewDirWS);
    float NdotL = dot(normalWS, lightDirWS);
    float NdotV = dot(normalWS, viewDirWS);
    float NdotH = dot(normalWS, halfVectorWS);
    float VdotH = dot(viewDirWS, halfVectorWS);

    if(NdotL <= 0 || NdotV <= 0)
    {
        return 0;
    }

    NdotL = saturate(NdotL);
    NdotV = saturate(NdotV);

    float normalDistribution = CalculateGGXDistribution(NdotH, perceptualRoughness);
    float geometry = CalculateSmithGGXGeometry(NdotL, NdotV, perceptualRoughness);
    float fresnel = CalculateSchlickFresnel(VdotH, F0);

    float denominator = 4 * NdotL * NdotV;
    denominator = max(denominator, WATER_BRDF_MIN_DENOMINATOR);
    float BRDF = normalDistribution * geometry * fresnel / denominator;

    return BRDF;
}

// 计算 Cook-Torrance 模型下最终 RGB 镜面反射贡献
float3 CalculateCookTorranceSpecular(
    float3 normalWS,
    float3 lightDirWS,
    float3 viewDirWS,
    float3 lightColor,
    float perceptualRoughness,
    float F0
)
{
    float BRDF = CalculateCookTorranceBRDF(
        normalWS,
        lightDirWS,
        viewDirWS,
        perceptualRoughness,
        F0
    );

    float NdotL = dot(normalWS, lightDirWS);
    float3 specularContribution = BRDF * lightColor * max(0, NdotL);

    return specularContribution;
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
    float perceptualRoughness,
    float F0,
    int specularModel
)
{   
    float specularIntensity = 0;
    switch(specularModel)
    {
        case SPECULAR_MODEL_PHONG:
            specularIntensity = CalculatePhongSpecular(
                normalWS,
                lightDirWS,
                viewDirWS,
                specularStrength,
                shininess
            );
            break;
        case SPECULAR_MODEL_BLINN_PHONG:
            specularIntensity = CalculateBlinnPhongSpecular(
                normalWS,
                lightDirWS,
                viewDirWS,
                specularStrength,
                shininess
            );
            break;
        case SPECULAR_MODEL_COOK_TORRANCE:
             return CalculateCookTorranceSpecular(
                normalWS,
                lightDirWS,
                viewDirWS,
                lightColor,
                perceptualRoughness,
                F0
            );
        default :
            break;
    }

    return lightColor * specularColor * specularIntensity;
}

#endif