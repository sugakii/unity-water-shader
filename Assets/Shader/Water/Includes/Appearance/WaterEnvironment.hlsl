#ifndef WATER_ENVIRONMENT_INCLUDED
#define WATER_ENVIRONMENT_INCLUDED

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

#include "WaterReflection.hlsl"
#include "WaterPlanarReflection.hlsl"

half3 CalculateWaterEnvironment(
    float3 normalWS,
    float3 viewDirWS,
    float3 positionWS,
    float2 screenUV,
    float environmentPerceptualRoughness,
    float environmentOcclusion,
    float planarStrength,
    float planarDistortion
)
{
    // viewDirWS 从水面指向摄像机
    float3 reflectDirWS = CalculateReflection(viewDirWS, normalWS);

    // 沿反射方向采样环境反射颜色
    half3 environmentColor = GlossyEnvironmentReflection(
        reflectDirWS,
        positionWS,
        saturate(environmentPerceptualRoughness),
        saturate(environmentOcclusion),
        screenUV
    );

    return EvaluateWaterPlanarReflection(environmentColor, positionWS, normalWS, viewDirWS, reflectDirWS,
        environmentPerceptualRoughness, environmentOcclusion, planarStrength, planarDistortion);
}

#endif
