#ifndef WATER_APPEARANCE_INCLUDED
#define WATER_APPEARANCE_INCLUDED

#include "Appearance/WaterColorTypes.hlsl"
#include "Appearance/WaterEnvironment.hlsl"
#include "Appearance/WaterFresnel.hlsl"
#include "Appearance/WaterSpecular.hlsl"
#include "Appearance/WaterRefraction.hlsl"
#include "Appearance/WaterAbsorption.hlsl"
#include "Appearance/WaterCaustics.hlsl"

// 水体所呈现出来的效果由水体基础颜色、环境颜色和镜面反射高光三者共同作用产生
WaterColorResult EvaluateWaterAppearance(
    float3 normalWS,
    float3 viewDirWS,
    float3 positionWS,
    float2 screenUV,
    WaterColorParameters parameters
)
{
    WaterColorResult result;

    float3 lightDirWS = normalize(parameters.lightDirWS);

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
        parameters.perceptualRoughness,
        parameters.environmentOcclusion,
        parameters.planarReflectionStrength,
        parameters.planarReflectionDistortion
    );

    // Fresnel 反射比例
    float NdotV = saturate(dot(normalWS, viewDirWS));
    result.fresnel = saturate(CalculateSchlickFresnel(
        NdotV,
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
        parameters.perceptualRoughness,
        parameters.waterF0,
        parameters.specularModel
    );

    // 混合水体与环境，再叠加高光
    half3 finalColor = lerp(
        waterColor,
        result.environmentColor,
        result.fresnel
    );

    finalColor += result.specularContribution;

    // 预乘透明输出保留旧路径。折射路径已包含背景，输出 alpha=1。
    half alpha = saturate(parameters.baseColor.a);
    result.finalColor = half4(finalColor * alpha, alpha);
    result.caustic = 0;
    result.opticalDepth = 0.0;
    result.refractionAccepted = 0.0;
    result.transmittance = 1.0;
    if (parameters.refractionEnabled > 0.5)
    {
        WaterRefractionResult refraction = EvaluateWaterRefraction(
            screenUV, positionWS, normalWS, parameters.refractionStrength *
                lerp(1, smoothstep(0.01,0.32,parameters.shallowDepth), parameters.shoreBlend),
            parameters.refractionFadeDepth, parameters.refractionDepthMargin);
        // Limit the path in a thin sheet using Snell's law for a horizontal surface.
        float path = parameters.shallowDepth * rsqrt(1 - (1 - NdotV*NdotV) / (1.333*1.333));
        refraction.opticalDepth = lerp(refraction.opticalDepth,
            min(path,refraction.opticalDepth), parameters.shoreBlend);
        float depth = clamp(positionWS.y-refraction.receiverWS.y,0,refraction.opticalDepth);
        if (parameters.causticStrength > 0)
            result.caustic = parameters.causticStrength *
                WaterCaustics(refraction.receiverWS,depth,lightDirWS,parameters.time);
        refraction.color *= 1 + parameters.lightColor * result.caustic;
        half3 transmission = lerp(refraction.color, waterColor, alpha);
        if (parameters.absorptionEnabled > 0.5)
        {
            result.transmittance = CalculateWaterTransmittance(
                refraction.opticalDepth, parameters.extinction);
            half3 inScattering = parameters.deepWaterColor * lighting;
            transmission = CalculateWaterTransmission(
                refraction.color, inScattering, result.transmittance);
        }
        half3 composed = lerp(transmission, result.environmentColor, result.fresnel)
            + result.specularContribution;
        result.finalColor = half4(composed, 1);
        result.opticalDepth = refraction.opticalDepth;
        result.refractionAccepted = refraction.acceptedOffset;
    }

    return result;
}

#endif
