#ifndef WATER_WAVES_INCLUDED
#define WATER_WAVES_INCLUDED

#include "Shape/WaterMacroWaves.hlsl"
#include "Shape/WaterMicroWaves.hlsl"
#include "Shape/WaterRipples.hlsl"

// 细节层统一整合微波与自然涟漪，两个求值模块各自维护算法。
WaveResult EvaluateWaterDetails(
    float2 positionOS, MicroParameters microParameters, RippleParameters rippleParameters,
    float time, out MicroWaveVariance variance, out float2 rippleSlope)
{
    WaveResult result = EvaluateMicroWaves(positionOS, microParameters, time, variance);
    MicroWaveVariance rippleVariance;
    WaveResult ripples = EvaluateNaturalRipples(positionOS, rippleParameters, time, rippleVariance);
    result.height += ripples.height;
    result.dhdx += ripples.dhdx;
    result.dhdz += ripples.dhdz;
    variance.height += rippleVariance.height;
    variance.slope += rippleVariance.slope;
    rippleSlope = float2(ripples.dhdx, ripples.dhdz);
    return result;
}

// 对 q=x-D(x,t) 的采样结果应用链式法则：gradient_x = J^T * gradient_q。
void TransformTransportedMicroSlope(
    float3 displacementGradient, float influence,
    inout WaveResult microWaves, inout MicroWaveVariance variance)
{
    float3 jacobian = float3(1.0, 0.0, 1.0)
        - saturate(influence) * displacementGradient;
    float2 slope = float2(microWaves.dhdx, microWaves.dhdz);
    microWaves.dhdx = jacobian.x * slope.x + jacobian.y * slope.y;
    microWaves.dhdz = jacobian.y * slope.x + jacobian.z * slope.y;

    // 方差只有标量，使用最大主伸缩率给出保守的过滤补偿。
    float halfTrace = 0.5 * (jacobian.x + jacobian.z);
    float radius = length(float2(0.5 * (jacobian.x - jacobian.z), jacobian.y));
    float maxStretch = abs(halfTrace) + radius;
    variance.slope *= maxStretch * maxStretch;
}

WaveResult EvaluateWaterWaves(float2 positionOS, float time,
    MacroParameters macroParameters, out float heightVariance,
    out MacroWaveTransport transport, out float2 crestData)
{
    return EvaluateMacroWaves(positionOS, time, macroParameters, heightVariance, transport, crestData);
}

WaveResult EvaluateWaterWaves(float2 positionOS, float time,
    MacroParameters macroParameters, out float heightVariance,
    out MacroWaveTransport transport)
{
    return EvaluateMacroWaves(positionOS, time, macroParameters, heightVariance, transport);
}

// 用宏观相对起伏调制微波高度，并按乘积法则同步更新坡度与未解析方差。
WaveResult ModulateMicroWavesByMacro(
    WaveResult macroWaves,
    float macroHeightVariance,
    WaveResult microWaves,
    float influence,
    inout MicroWaveVariance variance,
    out float gain
)
{
    float strength = saturate(influence);
    float heightScale = max(sqrt(max(macroHeightVariance, 0.0)), 1e-5);
    // 宏观位移为零对应平均水面，下方保留少量细纹，上方平滑增强。
    float troughGain = 0.30;
    float heightT = saturate(macroWaves.height / heightScale);
    float smoothHeight = heightT * heightT * (3.0 - 2.0 * heightT);
    gain = lerp(1.0, lerp(troughGain, 1.0, smoothHeight), strength);
    float gainDerivative = strength * (1.0 - troughGain)
        * 6.0 * heightT * (1.0 - heightT) / heightScale;
    float2 gainGradient = gainDerivative * float2(macroWaves.dhdx, macroWaves.dhdz);

    float2 microSlope = float2(microWaves.dhdx, microWaves.dhdz);
    float2 modulatedSlope = gain * microSlope + microWaves.height * gainGradient;
    WaveResult result;
    result.height = gain * microWaves.height;
    result.dhdx = modulatedSlope.x;
    result.dhdz = modulatedSlope.y;
    variance.slope = gain * gain * variance.slope
        + dot(gainGradient, gainGradient) * variance.height;
    variance.height *= gain * gain;
    return result;
}

WaveResult EvaluateWaterWaves(
    float2 positionOS,
    float time,
    MacroParameters macroParameters,
    out float heightVariance
)
{
    return EvaluateMacroWaves(positionOS, time, macroParameters, heightVariance);
}

WaveResult EvaluateWaterWaves(
    float2 positionOS,
    float time,
    MacroParameters macroParameters
)
{
    return EvaluateMacroWaves(
        positionOS,
        time,
        macroParameters
    );
}

#endif
