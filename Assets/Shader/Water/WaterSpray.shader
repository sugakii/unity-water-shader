Shader "Custom/Water/Crest Spray"
{
    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "Queue"="Transparent+20" "RenderType"="Transparent" }
        Pass
        {
            ZWrite Off
            Cull Off
            Blend SrcAlpha OneMinusSrcAlpha
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct Drop
            {
                float3 positionWS;
                float radius;
                float3 velocityWS;
                float age;
            };
            StructuredBuffer<Drop> _Drops;
            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float alpha : TEXCOORD1;
                float2 sun : TEXCOORD2;
                float mist : TEXCOORD3;
            };

            Varyings vert(uint vertex : SV_VertexID)
            {
                Drop d = _Drops[vertex / 6];
                Varyings o = (Varyings)0;
                if (d.radius <= 0.0)
                {
                    o.positionCS = float4(2, 2, 2, 1);
                    return o;
                }
                const float2 corners[6] = {
                    float2(-1,-1), float2(1,-1), float2(1,1),
                    float2(-1,-1), float2(1,1), float2(-1,1)
                };
                o.uv = corners[vertex % 6];
                float3 center = TransformWorldToView(d.positionWS);
                float2 velocity = mul((float3x3)UNITY_MATRIX_V, d.velocityWS).xy;
                float speed = length(velocity);
                float2 axis = speed > 0.001 ? velocity / speed : float2(0,1);
                float2 across = float2(axis.y, -axis.x);
                float pixel = 2.0 * lerp(-center.z, 1.0, unity_OrthoParams.w) /
                    max(_ScaledScreenParams.y * abs(UNITY_MATRIX_P._m11), 0.01);
                // A few fast-dispersing flecks soften each burst during launch.
                o.mist = (vertex / 6) % 4 == 1 ? 1.0 : 0.0;
                float radius = max(d.radius, 0.95 * pixel);
                float width = lerp(radius, 0.027 + d.age * 0.16, o.mist);
                float stretch = 1.0 + min(1.8, speed * 0.68);
                center.xy += width * (across * o.uv.x + axis * o.uv.y * stretch);
                o.positionCS = mul(UNITY_MATRIX_P, float4(center, 1));
                o.alpha = lerp(saturate(d.radius / radius) * (1.0 - smoothstep(0.22, 0.58, d.age)),
                    0.48 * (1.0 - smoothstep(0.0, 0.24, d.age)), o.mist);
                float2 light = mul((float3x3)UNITY_MATRIX_V, _MainLightPosition.xyz).xy;
                o.sun = float2(dot(light, across), dot(light, axis));
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float2 uv = float2(i.uv.x * (1.2 - 0.32 * i.uv.y), i.uv.y);
                float r2 = dot(uv, uv);
                float edge = clamp(fwidth(r2), 0.04, 0.65);
                float coverage = 1.0 - smoothstep(1.0 - edge, 1.0 + edge, r2);
                float2 offset = i.uv - i.sun * 0.46;
                float glint = exp2(-16.0 * dot(offset, offset));
                float rim = smoothstep(0.32, 0.9, r2);
                half3 color = half3(0.32, 0.69, 0.79) + _MainLightColor.rgb * (0.16 + glint * 1.4 + rim * 0.24);
                float opacity = lerp(0.33 + glint * 0.6 + rim * 0.34, exp2(-4.0 * r2), i.mist);
                return half4(color, coverage * i.alpha * opacity);
            }
            ENDHLSL
        }
    }
}
