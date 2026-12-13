#ifndef WATER_COLOR_TYPES_INCLUDED
#define WATER_COLOR_TYPES_INCLUDED

struct WaterFoamParameters
{
    half3 color;
    float shoreStrength;
    float shoreWidth;
    float crestStrength;
    float crestHeight;
    float crestHeightFade;
    float crestCurvature;
    float patchScale;
    float flowSpeed;
    float2 flowDirection;
    float randomSeed;
};

// 形状层提供原始数据，泡沫模块负责生成条件与分布。
struct WaterFoamSurface
{
    float2 detailPositionOS;
    float macroHeight;
    float2 crestData; // 负拉普拉斯、高度二阶导数的方差
};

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
    float3 extinction;
    half3 deepWaterColor;
    WaterFoamParameters foam;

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
    float opticalDepth;
    float refractionAccepted;
    float3 transmittance;
    float foamCoverage;
    float shoreFoam;
    float crestFoam;
};

#endif
