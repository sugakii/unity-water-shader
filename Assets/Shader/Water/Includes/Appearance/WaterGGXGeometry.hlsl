#ifndef WATER_GGX_GEOMETRY_INCLUDED
#define WATER_GGX_GEOMETRY_INCLUDED

// 计算单个方向上的几何遮蔽比例
float CalculateSmithGGXG1(
    float NdotX,
    float perceptualRoughness
)
{
    if(NdotX <= 0)
    {
        return 0;
    }

    if(NdotX > 1) 
    {
        NdotX = saturate(NdotX);
    }

    float alpha = perceptualRoughness * perceptualRoughness;
    float alphaSqr = alpha * alpha;
    float denominator = NdotX + sqrt(alphaSqr + (1 - alphaSqr) * NdotX * NdotX);
    float G1 = 2 * NdotX / denominator;

    return G1;
}

// 负责整合光照方向和观察方向的几何遮蔽结果
float CalculateSmithGGXGeometry(
    float NdotL,
    float NdotV,
    float perceptualRoughness
)
{
    float GL = CalculateSmithGGXG1(NdotL, perceptualRoughness);
    float GV = CalculateSmithGGXG1(NdotV, perceptualRoughness);
    float geometry = GL * GV;

    return geometry;
}

#endif