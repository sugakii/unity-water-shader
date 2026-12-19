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
            uint _DropsPerCell;
            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float alpha : TEXCOORD1;
                float2 sun : TEXCOORD2;
                float mist : TEXCOORD3;
                float sheet : TEXCOORD4;
            };

            // Join adjacent leading edges briefly. Reconstruct only the trailing end of
            // their recent trajectory so the sheet lifts off, thins and tears into drops.
            Varyings SheetVertex(uint id, Drop a, float2 corner, Varyings o)
            {
                if (a.age >= 0.14 || (id + 1) % _DropsPerCell == 0) return o;
                Drop b = _Drops[id + 1];
                if (b.radius <= 0.0 || abs(a.age - b.age) > 0.001) return o;
                float span = distance(a.positionWS, b.positionWS);
                float tear = (1.0 - smoothstep(0.065, 0.14, span))
                    * (1.0 - smoothstep(0.025, 0.14, a.age));
                if (tear <= 0.0) return o;

                float2 uv = corner * 0.5 + 0.5;
                float3 tip = lerp(a.positionWS, b.positionWS, uv.x);
                float3 velocity = lerp(a.velocityWS, b.velocityWS, uv.x);
                float trail = min(a.age, 0.075) * (1.0 - uv.y);
                float3 pos = tip - velocity * trail;
                pos.y -= 4.905 * trail * trail;
                o.positionCS = TransformWorldToHClip(pos);
                o.uv = float2(float(id % _DropsPerCell) + uv.x, uv.y);
                o.alpha = tear * saturate((a.radius + b.radius) * 84.0);
                o.sun = float2(a.age, frac(float(id / _DropsPerCell) * 0.618034) * 17.0);
                o.sheet = 1.0;
                return o;
            }

            Varyings vert(uint vertex : SV_VertexID)
            {
                uint id = vertex / 12;
                Drop d = _Drops[id];
                Varyings o = (Varyings)0;
                o.positionCS = float4(2, 2, 2, 1);
                if (d.radius <= 0.0) return o;
                const float2 corners[6] = {
                    float2(-1,-1), float2(1,-1), float2(1,1),
                    float2(-1,-1), float2(1,1), float2(-1,1)
                };
                float2 corner = corners[vertex % 6];
                if (vertex % 12 < 6) return SheetVertex(id, d, corner, o);
                o.uv = corner;
                float3 center = TransformWorldToView(d.positionWS);
                float2 velocity = mul((float3x3)UNITY_MATRIX_V, d.velocityWS).xy;
                float speed = length(velocity);
                float2 axis = speed > 0.001 ? velocity / speed : float2(0,1);
                float2 across = float2(axis.y, -axis.x);
                float pixel = 2.0 * lerp(-center.z, 1.0, unity_OrthoParams.w) /
                    max(_ScaledScreenParams.y * abs(UNITY_MATRIX_P._m11), 0.01);
                // A few fast-dispersing flecks soften each burst during launch.
                o.mist = frac(float(id) * 0.618034) < 0.18 ? 1.0 : 0.0;
                float radius = max(d.radius, 1.18 * pixel);
                float width = lerp(radius, d.radius * 3.0 + min(d.age, 0.16) * 0.17, o.mist);
                float stretch = 1.0 + min(1.2, speed * 0.52);
                center.xy += width * (across * o.uv.x + axis * o.uv.y * stretch);
                o.positionCS = mul(UNITY_MATRIX_P, float4(center, 1));
                o.alpha = lerp(sqrt(saturate(d.radius / radius)) * (1.0 - smoothstep(0.22, 0.58, d.age)),
                    0.50 * (1.0 - smoothstep(0.035, 0.20, d.age)), o.mist);
                o.alpha *= lerp(0.22, 1.0, smoothstep(0.0, 0.025, d.age));
                float2 light = mul((float3x3)UNITY_MATRIX_V, _MainLightPosition.xyz).xy;
                o.sun = float2(dot(light, across), dot(light, axis));
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                if (i.sheet > 0.5)
                {
                    // Thin patches open up from the tail. The pattern travels with the strip.
                    float x = i.uv.x + i.sun.y, y = i.uv.y;
                    float strands = 0.5 + 0.26 * sin(x * 3.1 + y * 2.4)
                        + 0.14 * sin(x * 8.3 - y * 5.5) + 0.10 * cos(x * 15.4 + y * 8.0);
                    float thickness = y * 0.84 + strands - 0.62 - i.sun.x * 3.6;
                    float aa = clamp(fwidth(thickness), 0.18, 0.38);
                    float film = smoothstep(-aa, aa, thickness) * smoothstep(0.10, 0.82, y);
                    float lip = smoothstep(0.72, 1.0, y + 0.32 * (strands - 0.5));
                    half3 tint = half3(0.34, 0.62, 0.70) + _MainLightColor.rgb * (0.22 + 0.54 * lip);
                    return half4(tint, saturate(film * i.alpha * (0.42 + 0.45 * lip) * (0.50 + strands)));
                }
                float2 uv = float2(i.uv.x * (1.2 - 0.32 * i.uv.y), i.uv.y);
                float r2 = dot(uv, uv);
                float edge = clamp(fwidth(r2), 0.04, 0.65);
                float coverage = 1.0 - smoothstep(1.0 - edge, 1.0 + edge, r2);
                float2 offset = i.uv - i.sun * 0.46;
                float glint = exp2(-9.0 * dot(offset, offset));
                float rim = smoothstep(0.32, 0.9, r2);
                half3 color = half3(0.37, 0.66, 0.76) + _MainLightColor.rgb * (0.12 + glint * 1.2 + rim * 0.09);
                float opacity = lerp(0.49 + glint * 0.49 + rim * 0.10, exp2(-4.0 * r2), i.mist);
                return half4(color, coverage * i.alpha * opacity);
            }
            ENDHLSL
        }
    }
}
