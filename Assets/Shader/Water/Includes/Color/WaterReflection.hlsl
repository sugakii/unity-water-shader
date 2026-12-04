#ifndef WATER_REFLECTION_INCLUDED
#define WATER_REFLECTION_INCLUDED

float3 CalculateReflection(float3 surfaceToSourceDirWS,float3 normalWS)
{
    float3 reflectDirWS = reflect(-surfaceToSourceDirWS, normalWS);
    return reflectDirWS;
}

#endif