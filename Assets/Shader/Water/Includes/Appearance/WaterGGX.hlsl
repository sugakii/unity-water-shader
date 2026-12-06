#ifndef WATER_GGX_INCLUDED
#define WATER_GGX_INCLUDED

#include "../Common/WaterConstants.hlsl"

// 负责计算 GGX，GGX是微表面的法线分布
float CalculateGGXDistribution(
    float NdotH,
    float perceptualRoughness
)
{
    if(NdotH <= 0 || perceptualRoughness < 1e-8)
    {
        return 0;
    }

    if(NdotH > 1) 
    {
        NdotH = saturate(NdotH);
    }

    float alpha = perceptualRoughness * perceptualRoughness;
    float alphaSqr = alpha * alpha;
    float denominator = WATER_PI * pow((pow(NdotH, 2) * (alphaSqr - 1) + 1), 2);
    float normalDistribution = alphaSqr / denominator;

    return normalDistribution;
}

#endif