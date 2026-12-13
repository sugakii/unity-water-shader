#ifndef WATER_ABSORPTION_INCLUDED
#define WATER_ABSORPTION_INCLUDED

// RGB 消光系数以世界空间单位的倒数计。系数为零时完整保留透射颜色。
float3 CalculateWaterTransmittance(float opticalDepth, float3 extinction)
{
    return exp(-max(extinction, 0.0) * max(opticalDepth, 0.0));
}

half3 CalculateWaterTransmission(
    half3 backgroundColor, half3 inScatteringColor, float3 transmittance)
{
    // 单一均匀介质近似。散射颜色是美术参数，没有积分多重散射。
    return backgroundColor * transmittance
        + inScatteringColor * (1.0 - transmittance);
}

#endif
