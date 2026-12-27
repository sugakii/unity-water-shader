#ifndef WATER_REFRACTION_INCLUDED
#define WATER_REFRACTION_INCLUDED

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareOpaqueTexture.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"

struct WaterRefractionResult
{
    half3 color;
    float2 uv;
    float opticalDepth;
    float acceptedOffset;
    float3 receiverWS;
};

float WaterSceneEyeDepth(float rawDepth)
{
    return unity_OrthoParams.w > 0.5
        ? LinearDepthToEyeDepth(rawDepth)
        : LinearEyeDepth(rawDepth, _ZBufferParams);
}

bool WaterHasSceneDepth(float rawDepth)
{
    #if UNITY_REVERSED_Z
        return rawDepth > 1e-6;
    #else
        return rawDepth < 0.999999;
    #endif
}

// 屏幕空间近似折射。深度检查只允许采样水面后方的不透明物体。
WaterRefractionResult EvaluateWaterRefraction(
    float2 screenUV, float3 positionWS, float3 normalWS,
    float strength, float fadeDepth, float depthMargin)
{
    WaterRefractionResult result;
    float waterEyeDepth = -TransformWorldToView(positionWS).z;
    float baseRawDepth = SampleSceneDepth(screenUV);
    float baseGap = max(WaterSceneEyeDepth(baseRawDepth) - waterEyeDepth, 0.0);
    float depthFade = saturate(baseGap / max(fadeDepth, 1e-4));

    // 减去未扰动水面法线，平水面不会产生恒定偏移。
    float3 upWS = normalize(TransformObjectToWorldNormal(float3(0, 1, 0)));
    float2 normalOffset = TransformWorldToViewDir(normalWS - upWS, false).xy;
    float2 edgeDistance = min(screenUV, 1.0 - screenUV);
    float edgeFade = saturate(min(edgeDistance.x, edgeDistance.y) / 0.03);
    float2 aspectCorrection = float2(_ScaledScreenParams.y / _ScaledScreenParams.x, 1);
    float2 candidateUV = screenUV + normalOffset * max(strength, 0.0)
        * aspectCorrection * depthFade * edgeFade;

    bool insideScreen = all(candidateUV >= 0.0) && all(candidateUV <= 1.0);
    float2 safeUV = saturate(candidateUV);
    float candidateRawDepth = SampleSceneDepth(safeUV);
    float margin = max(depthMargin, 1e-4);
    bool behindWater = WaterSceneEyeDepth(candidateRawDepth) > waterEyeDepth + margin;
    bool hasDepth = WaterHasSceneDepth(baseRawDepth) && WaterHasSceneDepth(candidateRawDepth);
    bool accepted = insideScreen && behindWater && hasDepth && baseGap > margin;
    result.uv = accepted ? safeUV : screenUV;
    result.acceptedOffset = accepted ? 1.0 : 0.0;
    result.color = SampleSceneColor(result.uv);

    // 重建采样位置，用于下一阶段的光程与吸收。
    float chosenDepth = accepted ? candidateRawDepth : baseRawDepth;
    #if !UNITY_REVERSED_Z
        chosenDepth = lerp(UNITY_NEAR_CLIP_VALUE, 1.0, chosenDepth);
    #endif
    float3 backgroundWS = ComputeWorldSpacePosition(result.uv, chosenDepth, UNITY_MATRIX_I_VP);
    bool valid = WaterHasSceneDepth(accepted ? candidateRawDepth : baseRawDepth);
    result.receiverWS = valid ? backgroundWS : positionWS;
    // An invalid depth sample means that the opaque receiver is unavailable.
    // It must not be treated as a very deep water column, otherwise absorption
    // turns the missing-depth region into an artificial black patch.
    result.opticalDepth = valid && baseGap > margin
        ? min(length(backgroundWS - positionWS), 100.0)
        : 0.0;
    return result;
}

#endif
