#ifndef WATER_SPRAY_TYPES_INCLUDED
#define WATER_SPRAY_TYPES_INCLUDED

// Three 16-byte rows. Keep in sync with WaterCrestSpray.DropStride.
struct Drop
{
    float3 positionWS;
    float radius;
    float3 velocityWS;
    float age;
    float3 rootWS;
    float burst;
};

#endif
