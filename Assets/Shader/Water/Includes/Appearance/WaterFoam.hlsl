#ifndef WATER_FOAM_INCLUDED
#define WATER_FOAM_INCLUDED

TEXTURE2D(_FoamField);
SAMPLER(sampler_FoamField);
TEXTURE2D(_FoamDetail);
SAMPLER(sampler_FoamDetail);
float4 _FoamArea;
float _FoamValid;

// The history field and detail share the original grid coordinates.
float3 WaterFoamCoverage(float2 positionOS, float2 displacement, float2 slope,
    float2 strength, float detailSize, float time, float openSea, float viewElevation)
{
    if (_FoamValid < 0.5 || !any(strength > 0.0)) return 0;
    float2 fieldUV = (positionOS - displacement - _FoamArea.xy) / max(_FoamArea.zw, 1e-5);
    float2 field = SAMPLE_TEXTURE2D_LOD(_FoamField, sampler_FoamField, fieldUV, 0).rg;
    if (openSea > 0.5)
        field *= 1.0 - smoothstep(0.36, 0.49, length(fieldUV - 0.5));
    float2 uv = (positionOS - displacement + slope * 0.047) / max(detailSize, 0.1);
    float2 drift = float2(sin(time * 0.69), cos(time * 0.87)) * 0.033;
    float2 coarse = SAMPLE_TEXTURE2D(_FoamDetail, sampler_FoamDetail, uv + drift).rg;
    float2 fineUV = float2(uv.x - uv.y, uv.x + uv.y) * 1.73 - drift;
    float2 fine = SAMPLE_TEXTURE2D(_FoamDetail, sampler_FoamDetail, fineUV).rg;
    float patch = 0.67 * coarse.r + 0.33 * fine.r;
    float bubbles = 0.58 * coarse.g + 0.42 * fine.g;
    field *= step(1e-6, strength);
    float density = 1.0 - (1.0 - field.r) * (1.0 - field.g);
    float opacity = 1.0 - (1.0 - field.r * strength.x) * (1.0 - field.g * strength.y);
    // Thin remnants split into islands, while fresh sources fill the gaps between bubbles.
    float islands = smoothstep(0.59, 0.81, patch + 0.32 * (bubbles - 0.4) + 0.35 * density);
    float froth = smoothstep(0.22, 0.58, bubbles + 0.22 * (fine.r - 0.5));
    float coverage = saturate(opacity * (0.085 + islands * (0.56 + 0.86 * froth)));
    // At grazing angles the narrow crest projects to a few pixels and small
    // bubbles disappear in the mip chain. Keep their mean optical coverage.
    float grazing = openSea * (1.0 - smoothstep(0.12, 0.52, viewElevation));
    float cap = saturate(field.r * strength.x);
    // Break up the silhouette at a larger scale than the individual bubbles.
    // Sample before the micro-slope warp so its derivatives do not erase these islands.
    float2 patchUV = (positionOS - displacement) / max(1.6 * detailSize, 0.1);
    float macroPatch = SAMPLE_TEXTURE2D(_FoamDetail, sampler_FoamDetail, patchUV + drift).r;
    float envelope = smoothstep(0.35, 0.70, lerp(patch, macroPatch, 0.72) + 0.10 * cap);
    float veil = cap * (0.09 + 0.91 * envelope);
    coverage = lerp(coverage, max(coverage, 1.0 - (1.0 - veil) * (1.0 - veil)), grazing);
    return float3(field, coverage);
}

half4 CompositeWaterFoam(half4 water, float coverage, half3 tint, half3 lightColor,
    half3 ambient, float3 normalWS, float3 lightDirWS)
{
    float diffuse = saturate(dot(normalWS, lightDirWS));
    half3 foam = tint * (ambient + lightColor * (0.22 + 0.72 * diffuse));
    return lerp(water, half4(foam, 1.0), coverage);
}
#endif
