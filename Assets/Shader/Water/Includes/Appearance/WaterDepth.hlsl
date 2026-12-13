#ifndef WATER_DEPTH_INCLUDED
#define WATER_DEPTH_INCLUDED

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"

struct WaterDepthSample
{
    float raw;
    float eye;
    float3 positionWS;
    float valid;
};

float WaterSceneEyeDepth(float rawDepth)
{
    return unity_OrthoParams.w > 0.5 ? LinearDepthToEyeDepth(rawDepth)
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

float3 ReconstructWaterBackground(float2 uv, float rawDepth)
{
    #if !UNITY_REVERSED_Z
        rawDepth = lerp(UNITY_NEAR_CLIP_VALUE, 1.0, rawDepth);
    #endif
    return ComputeWorldSpacePosition(uv, rawDepth, UNITY_MATRIX_I_VP);
}

WaterDepthSample SampleWaterDepth(float2 uv)
{
    WaterDepthSample sample;
    sample.raw = SampleSceneDepth(uv);
    sample.eye = WaterSceneEyeDepth(sample.raw);
    sample.valid = WaterHasSceneDepth(sample.raw) ? 1.0 : 0.0;
    sample.positionWS = sample.valid > 0.5
        ? ReconstructWaterBackground(uv, sample.raw) : 0.0;
    return sample;
}

float WaterContactDistance(WaterDepthSample sample, float3 surfaceWS)
{
    float surfaceEye = -TransformWorldToView(surfaceWS).z;
    return sample.valid > 0.5 && sample.eye > surfaceEye + 1e-4
        ? min(length(sample.positionWS - surfaceWS), 100.0) : 100.0;
}

#endif
