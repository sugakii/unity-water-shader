#ifndef WATER_PLANAR_REFLECTION_INCLUDED
#define WATER_PLANAR_REFLECTION_INCLUDED

TEXTURE2D(_WaterPlanarTexture);
SAMPLER(sampler_WaterPlanarTexture);
float4x4 _WaterPlanarVP;
float4 _WaterPlanarPlane;
float _WaterPlanarValid;
float _WaterPlanarMaxMip;

// 只对相机采集的平面倒影求值。无有效采集结果时沿用环境贴图。
half3 EvaluateWaterPlanarReflection(
    half3 fallback, float3 positionWS, float3 normalWS,
    float roughness, float occlusion, float strength, float distortion)
{
    if (_WaterPlanarValid < 0.5 || strength <= 0.0) return fallback;
    float3 planeNormal = _WaterPlanarPlane.xyz;
    float3 planePosition = positionWS - planeNormal
        * (dot(planeNormal, positionWS) + _WaterPlanarPlane.w);
    float4 projected = mul(_WaterPlanarVP, float4(planePosition, 1));
    if (projected.w <= 1e-5) return fallback;
    // GPU 投影用于 RenderTexture 时已翻转 Y，采样 UV 需恢复纹理坐标方向。
    #if UNITY_UV_STARTS_AT_TOP
        projected.y = -projected.y;
    #endif
    float2 uv = projected.xy / projected.w * 0.5 + 0.5;
    float3 perturbation = normalWS - planeNormal;
    float2 offset = float2(
        dot(_WaterPlanarVP[0].xyz, perturbation),
        dot(_WaterPlanarVP[1].xyz, perturbation)) * max(distortion, 0.0);
    #if UNITY_UV_STARTS_AT_TOP
        offset.y = -offset.y;
    #endif
    uv += offset;
    float2 border = min(uv, 1.0 - uv);
    float weight = saturate(min(border.x, border.y) / 0.04) * saturate(strength);
    float r = saturate(roughness);
    float mip = r * (1.7 - 0.7 * r) * max(_WaterPlanarMaxMip, 0.0);
    half3 planar = SAMPLE_TEXTURE2D_LOD(_WaterPlanarTexture,
        sampler_WaterPlanarTexture, saturate(uv), mip).rgb * saturate(occlusion);
    return lerp(fallback, planar, weight);
}

#endif
