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
            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST, _BaseColor, _WetColor;
                float _WetSandStrength, _DrySmoothness, _WetSmoothness;
            CBUFFER_END

            struct Attributes { float3 positionOS:POSITION; float3 normalOS:NORMAL; float2 uv:TEXCOORD0; };
            struct Varyings { float4 positionCS:SV_POSITION; float3 positionWS:TEXCOORD0; float3 normalWS:TEXCOORD1; float2 uv:TEXCOORD2; };
            Varyings Vert(Attributes i)
            {
                Varyings o;
                o.positionWS=TransformObjectToWorld(i.positionOS);
                o.positionCS=TransformWorldToHClip(o.positionWS);
                o.normalWS=TransformObjectToWorldNormal(i.normalOS);
                o.uv=TRANSFORM_TEX(i.uv,_BaseMap);
                return o;
            }
            half4 Frag(Varyings i):SV_Target
            {
                float2 swashUV=(i.positionWS.xz+float2(32,6))/float2(64,24);
                float h=SAMPLE_TEXTURE2D_LOD(_Swash,sampler_Swash,swashUV,0).r;
                float d=SAMPLE_TEXTURE2D_LOD(_ShelfDepth,sampler_ShelfDepth,i.positionWS.xz/64+0.5,0).r;
                float shore=smoothstep(0.38,-0.08,d);
                float wet=saturate(smoothstep(0.002,0.045,h)*shore*_WetSandStrength);
                float3 albedo=SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,i.uv).rgb*_BaseColor.rgb;
                albedo=lerp(albedo,albedo*_WetColor.rgb,wet);
                float3 n=normalize(i.normalWS);
                Light light=GetMainLight();
                float ndl=saturate(dot(n,light.direction));
                float3 view=normalize(GetWorldSpaceViewDir(i.positionWS));
                float3 halfDir=normalize(light.direction+view);
                float spec=pow(saturate(dot(n,halfDir)),lerp(18,64,wet))*lerp(.02,.16,wet);
                float3 color=albedo*(0.28+light.color*ndl*0.72)+light.color*spec;
                color=MixFog(color,ComputeFogFactor(i.positionCS.z));
                return half4(color,1);
            }
            ENDHLSL
        }
    }
}
