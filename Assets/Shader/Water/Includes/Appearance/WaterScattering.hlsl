#ifndef WATER_SCATTERING_INCLUDED
#define WATER_SCATTERING_INCLUDED
// Single scattering proxy. Thin raised crests transmit more backlight.
half3 WaterCrestLight(float h, float variance, float wash, float3 N, float3 V,
    float3 L, half3 sun, half3 tint, float strength)
{
    float crest = smoothstep(0.45,1.95,h * rsqrt(max(variance,0.0025)));
    float forward = pow(saturate(dot(-L,V)*0.5+0.5),5);
    float grazing = 1-saturate(dot(N,V));
    float path = lerp(2.8,0.42,crest);
    float3 through = exp(-path*float3(1.7,0.55,0.4));
    return strength*tint*sun*through*crest*(1-wash)*smoothstep(0,0.24,L.y)
        * (0.12 + 2.4*forward)*(0.45+grazing);
}
#endif
