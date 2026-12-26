Shader "Custom/Water/WetSand"
{
    Properties
    {
        _BaseMap ("Sand Albedo", 2D) = "white" {}
        _BaseColor ("Sand Color", Color) = (1,1,1,1)
        _WetColor ("Wet Sand Color", Color) = (0.52,0.58,0.60,1)
        _WetSandStrength ("Wet Sand Strength", Range(0,1)) = 1
        _DrySmoothness ("Dry Smoothness", Range(0,1)) = 0.04
        _WetSmoothness ("Wet Smoothness", Range(0,1)) = 0.35
        _SedimentStrength ("Sediment Strength", Range(0,1)) = 0.8
        _SedimentNormalStrength ("Sediment Normal Strength", Range(0,2)) = 1
        _SandRippleStrength ("Sand Ripple Strength", Range(0,1)) = 0.35
        _DryingContrast ("Drying Contrast", Range(0,1)) = 0.65
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" }
        Pass
        {
            Name "UniversalForward"
            Tags { "LightMode"="UniversalForward" }
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma multi_compile_fog
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);
            TEXTURE2D(_Swash); SAMPLER(sampler_Swash);
            TEXTURE2D(_ShelfDepth); SAMPLER(sampler_ShelfDepth);
            TEXTURE2D(_Sediment); SAMPLER(sampler_Sediment);
            TEXTURE2D(_Wetness); SAMPLER(sampler_Wetness);
            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST, _BaseColor, _WetColor;
                float _WetSandStrength, _DrySmoothness, _WetSmoothness, _SedimentStrength;
                float _SedimentNormalStrength, _SandRippleStrength;
                float _DryingContrast;
                float _WetnessValid;
            CBUFFER_END

            struct Attributes { float3 positionOS:POSITION; float3 normalOS:NORMAL; float2 uv:TEXCOORD0; };
            struct Varyings { float4 positionCS:SV_POSITION; float3 positionWS:TEXCOORD0; float3 normalWS:TEXCOORD1; float2 uv:TEXCOORD2; float3 localFog:TEXCOORD3; };
            Varyings Vert(Attributes i)
            {
                Varyings o;
                o.positionWS=TransformObjectToWorld(i.positionOS);
                o.positionCS=TransformWorldToHClip(o.positionWS);
                o.normalWS=TransformObjectToWorldNormal(i.normalOS);
                o.localFog=float3(i.positionOS.xz,ComputeFogFactor(o.positionCS.z));
                o.uv=TRANSFORM_TEX(i.uv,_BaseMap);
                return o;
            }
            half4 Frag(Varyings i):SV_Target
            {
                float2 swashUV=(i.localFog.xy+float2(32,6))/float2(64,24);
                float2 margin=min(swashUV,1-swashUV)*float2(64,24);
                float valid=_WetnessValid*smoothstep(0,3,min(margin.x,margin.y));
                float h=SAMPLE_TEXTURE2D_LOD(_Swash,sampler_Swash,swashUV,0).r;
                float sediment=SAMPLE_TEXTURE2D_LOD(_Sediment,sampler_Sediment,swashUV,0).r*_SedimentStrength*valid;
                float sedimentMask=smoothstep(0.035,0.24,sediment);
                float wetMemory=SAMPLE_TEXTURE2D_LOD(_Wetness,sampler_Wetness,swashUV,0).r;
                float d=SAMPLE_TEXTURE2D_LOD(_ShelfDepth,sampler_ShelfDepth,i.localFog.xy/64+0.5,0).r;
                float shore=valid*(1-smoothstep(-0.08,0.38,d));
                float activeWet=saturate(smoothstep(0.002,0.045,h)*shore);
                float wetMemoryRange=saturate(wetMemory*shore);
                float wet=saturate(max(activeWet,wetMemoryRange)*_WetSandStrength);
                float drying=saturate((1-wetMemoryRange)*_DryingContrast);
                float3 albedo=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,i.uv).rgb*_BaseColor.rgb;
                albedo=lerp(albedo,albedo*_WetColor.rgb,wet);
                float2 texel=float2(1.0/256.0,1.0/96.0);
                float sedX=SAMPLE_TEXTURE2D_LOD(_Sediment,sampler_Sediment,swashUV+float2(texel.x,0),0).r
                    - SAMPLE_TEXTURE2D_LOD(_Sediment,sampler_Sediment,swashUV-float2(texel.x,0),0).r;
                float sedZ=SAMPLE_TEXTURE2D_LOD(_Sediment,sampler_Sediment,swashUV+float2(0,texel.y),0).r
                    - SAMPLE_TEXTURE2D_LOD(_Sediment,sampler_Sediment,swashUV-float2(0,texel.y),0).r;
                float footprint=length(fwidth(i.positionWS.xz));
                float grain=lerp(0.5,frac(sin(dot(floor(i.positionWS.xz*80),float2(12.9898,78.233)))*43758.5453),
                    1-smoothstep(0.003,0.016,footprint));
                float2 p=i.positionWS.xz;
                float phaseA=dot(p,float2(1.65,0.72))*6.28318;
                float phaseB=dot(p,float2(-0.58,1.92))*6.28318+1.7;
                float2 rippleGrad=float2(
                    0.55*cos(phaseA)*1.65 + 0.35*cos(phaseB)*-0.58,
                    0.55*cos(phaseA)*0.72 + 0.35*cos(phaseB)*1.92);
                float rippleWeight=(1-smoothstep(0.08,0.3,footprint))*_SandRippleStrength*(0.25+0.75*wet)
                    * (0.35+0.65*sedimentMask);
                float2 normalDelta=float2(sedX,sedZ)*_SedimentNormalStrength*4.0*valid*_SedimentStrength
                    + rippleGrad*0.018*rippleWeight;
                float3 n=normalize(i.normalWS+float3(-normalDelta.x,0,-normalDelta.y)
                    + float3(grain-0.5,0,frac(grain*17.0)-0.5)*0.012*rippleWeight);
                float depositTone=saturate(sedimentMask*(0.65+0.35*grain)*(1-0.25*drying));
                albedo=lerp(albedo,albedo*float3(0.84,0.79,0.68),depositTone);
                Light light=GetMainLight(TransformWorldToShadowCoord(i.positionWS));
                light.color *= light.shadowAttenuation;
                float ndl=saturate(dot(n,light.direction));
                float3 view=normalize(GetWorldSpaceViewDir(i.positionWS));
                float3 halfDir=normalize(light.direction+view);
                float spec=pow(saturate(dot(n,halfDir)),exp2(4+7*lerp(_DrySmoothness,_WetSmoothness,wet)))*lerp(.02,.16,wet)
                    + sediment*0.025*pow(saturate(dot(n,halfDir)),32);
                spec *= lerp(0.72,1.0,wet);
                float3 color=albedo*(0.28+light.color*ndl*0.72)+light.color*spec;
                color=MixFog(color,i.localFog.z);
                return half4(color,1);
            }
            ENDHLSL
        }
        UsePass "Universal Render Pipeline/Lit/DepthOnly"
        UsePass "Universal Render Pipeline/Lit/DepthNormals"
        UsePass "Universal Render Pipeline/Lit/ShadowCaster"
    }
}
