#ifndef WATER_COLOR_INCLUDED
#define WATER_COLOR_INCLUDED

#include "Color/WaterColorTypes.hlsl"
#include "Color/WaterEnvironment.hlsl"
#include "Color/WaterFresnel.hlsl"
#include "Color/WaterSpecular.hlsl"

WaterColorResult EvaluateWaterColor(
    float3 normalWS,
    float3 viewDirWS,
    float3 positionWS,
    float2 screenUV,
    WaterColorParameters parameters,
    float specularModel
)
{
    WaterColorResult result;

    float3 lightDirWS = normalize(parameters.lightDirectionWS);

    // 水体基础颜色
    float diffuse = saturate(dot(normalWS, lightDirWS));

    half3 directLight = parameters.lightColor * diffuse;
    half3 lighting = directLight + parameters.ambientColor;
    half3 waterColor = parameters.baseColor.rgb * lighting;

    // 环境反射
    result.environmentColor = CalculateWaterEnvironment(
        normalWS,
        viewDirWS,
        positionWS,
        screenUV,
        parameters.environmentPerceptualRoughness,
        parameters.environmentOcclusion
    );

    // Fresnel 反射比例
    result.fresnel = saturate(CalculateWaterFresnel(
        normalWS,
        viewDirWS,
        parameters.waterF0
    ));

    // 光源产生的镜面高光
    result.specularContribution = CalculateWaterSpecular(
        normalWS,
        lightDirWS,
        viewDirWS,
        parameters.lightColor,
        parameters.specularColor,
        parameters.specularStrength,
        parameters.shininess,
        specularModel
    );

    // 混合水体与环境，再叠加高光
    half3 finalColor = lerp(
        waterColor,
        result.environmentColor,
        result.fresnel
    );

    finalColor += result.specularContribution;

    result.finalColor = half4(finalColor, parameters.baseColor.a);

    return result;
}

#endif
