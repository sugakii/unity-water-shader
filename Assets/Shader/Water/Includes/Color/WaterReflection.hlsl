#ifndef WATER_REFLECTION_INCLUDED
#define WATER_REFLECTION_INCLUDED

float3 CalculateReflection(float3 directionWS,float3 normalWS)
{
    float3 reflectDirWS = reflect(-directionWS, normalWS);
    return reflectDirWS;
}

#endif