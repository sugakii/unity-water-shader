#ifndef WATER_ORBIT_INCLUDED
#define WATER_ORBIT_INCLUDED

#include "WaterShapeTypes.hlsl"

// q labels the original grid. The horizontal surface is x(q,t) = q + D(q,t).
// Matrices are stored row-major as (xx,xz,zx,zz).
struct WaterOrbit
{
    float2 displacement;
    float2 velocity;
    float4 jacobian;
};

WaterOrbit CalculateWaterOrbit(float2 q, float4 area, MacroWaveTransport transport, float openSea)
{
    float2 size = max(area.zw, 1e-4);
    float2 at = q - area.xy;
    float2 width = min(1.5, 0.5 * size);
    float2 u = saturate(min(at, size - at) / width);
    // A local simulation window in open water has no physical walls.
    if (openSea > 0.5) u = 1.0;
    // Pin only the component perpendicular to each pool wall. A smooth length
    // limit keeps the compression bounded even when the spectrum is amplified.
    float2 weight = u * u * (3.0 - 2.0 * u);
    float2 dw = sign(size * 0.5 - at) * 6.0 * u * (1.0 - u) / width;
    float2 d = transport.displacement;
    float2 ratio = d / (0.42 * width);
    float2 scale = rsqrt(1.0 + ratio * ratio);
    float2 derivative = weight * scale * scale * scale;
    WaterOrbit orbit;
    orbit.displacement = weight * d * scale;
    orbit.velocity = derivative * transport.velocity;
    orbit.jacobian = derivative.xxyy * transport.gradient.xyyz;
    orbit.jacobian.xw += 1.0 + dw * d * scale;
    return orbit;
}

float4 InverseWaterJacobian(float4 j)
{
    return float4(j.w, -j.y, -j.z, j.x) / max(j.x * j.w - j.y * j.z, 1e-5);
}

float2 WaterVectorToGrid(float4 inverseJ, float2 vectorXZ)
{
    return float2(dot(inverseJ.xy, vectorXZ), dot(inverseJ.zw, vectorXZ));
}

float2 WaterSlopeToSurface(float4 inverseJ, float2 slope)
{
    return float2(dot(inverseJ.xz, slope), dot(inverseJ.yw, slope));
}

#endif
