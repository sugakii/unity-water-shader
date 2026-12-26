#ifndef WATER_COLOR_TYPES_INCLUDED
#define WATER_COLOR_TYPES_INCLUDED

// 水面颜色求值所需的材质与光照参数
struct WaterColorParameters
{
    half4 baseColor;

    float3 lightDirWS;
    half3 lightColor;
    half3 ambientColor;

    float waterF0;

    half3 specularColor;
    float specularStrength;
    float shininess;

    // 环境反射参数
    float perceptualRoughness;
    float environmentOcclusion;
    float planarReflectionStrength;
    float planarReflectionDistortion;

    float refractionEnabled;
    float refractionStrength;
    float refractionFadeDepth;
    float refractionDepthMargin;
    float absorptionEnabled;
    float shallowDepth;
    float causticStrength;
    float time;
    float shoreBlend;
    float3 extinction;
    half3 deepWaterColor;

    // 镜面高光模型选择
    int specularModel;
};

// 最终颜色，以及调试需要的中间结果
struct WaterColorResult
{
    half4 finalColor;
    half3 environmentColor;
    half3 specularContribution;
    float fresnel;
    float caustic;
    float opticalDepth;
    float refractionAccepted;
    float3 transmittance;
};

#endif
