#ifndef WATER_CONTACTS_INCLUDED
#define WATER_CONTACTS_INCLUDED
float4 _Contacts[12];
float _ContactCount;
float2 ContactSlope(float2 p, float time)
{
    float2 slope = 0;
    float filter = 1-smoothstep(0.06,0.18,length(fwidth(p)));
    [loop] for (int i=0;i<(int)_ContactCount;i++)
    {
        float4 pulse = _Contacts[i];
        float t = time-pulse.z;
        float2 d = p-pulse.xy;
        float r = sqrt(dot(d,d)+0.0001);
        float x = r-1.55*t;
        if (t<0 || t>=2 || abs(x)>1.1) continue;
        float fade = smoothstep(0,0.08,t)*(1-smoothstep(0.2,2,t));
        float envelope = 0.012*pulse.w*fade*exp(-7*x*x);
        slope += d/r * envelope*(19*cos(19*x)-14*x*sin(19*x));
    }
    return slope*filter;
}
#endif
