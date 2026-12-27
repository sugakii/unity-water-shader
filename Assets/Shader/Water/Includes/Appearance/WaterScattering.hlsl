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
    // Keep the artist tint, but bias the transmitted light toward blue water
    // and compress bright backlit crests without clipping individual channels.
    float3 radiance = strength*tint*sun*through*float3(1.0,0.58,1.0)
        * crest*(1-wash)*smoothstep(0,0.24,L.y)*(0.10+1.55*forward)*(0.45+grazing);
    float peak = max(radiance.r,max(radiance.g,radiance.b));
    return radiance / (1 + 2.5*peak);
}
#endif
