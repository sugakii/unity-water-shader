Shader "Custom/FirstShader"
{
    Properties
    {
        // 水面基础外观
        [Header(Surface Appearance)]
        _BaseColor ("Base Color", Color) = (0.016, 0.122, 0.2, 1)

        // 基础光照
        [Header(Lighting)]
        _AmbientColor("Ambient Color", Color) = (0.08, 0.12, 0.18, 1)  // 环境光

        // 波浪频谱生成
        [Header(Wave Simulation)]
        _WindDirection("Wind Direction", Vector) = (1, 0, 0, 0)
        _WindSpeed("Wind Speed", Float) = 8
        _SpectrumStrength("Spectrum Strength", Float) = 0.001

        // 波数空间采样
        [Header(Spectrum Sampling)]
        _GridDeltaX("Grid Delta X", Float) = 0.5
        _GridDeltaZ("Grid Delta Z", Float) = 0.5

        // 波浪随机相位
        [Header(Randomization)]
        _RandomSeed("Random Seed", Float) = 2

        // 调试可视化
        [Header(Debug)]
        [IntRange] _DebugView("Debug View", Range(0, 5)) = 0
        _SlopeDebugScale("Slope Debug Scale", Float) = 2

        // 反射与镜面高光
        [Header(Environment Reflection)]
        _EnvironmentPerceptualRoughness("Environment Perceptual Roughness", Range(0, 1)) = 0
        _EnvironmentOcclusion("Environment Occlusion", Range(0, 1)) = 1

        [Header(Fresnel)]
        _WaterF0("Water F0", Range(0, 1)) = 0.020373

        [Header(Specular)]
        _SpecularColor("Specular Color", Color) = (1, 1, 1, 1)
        _SpecularStrength("Specular Strength", Range(0, 2)) = 1
        _Shininess("Shininess", Range(1, 256)) = 64

        [Enum(Phong, 0, BlinnPhong, 1)]
        _SpecularModel("Specular Model", int) = 0
    }

    SubShader
    {
        Tags
        {
            "RenderPipeline" = "UniversalPipeline"
            "RenderType" = "Transparent"
            "Queue" = "Transparent"
        }

        Pass
        {
            Tags { "LightMode" = "SRPDefaultUnlit" }

            // Blend 用来判断当前物体是否要与屏幕上已存在的颜色混合
            // ZWrite 决定当前物体通过深度测试之后，是否要把自己的深度写入深度缓冲区，关闭之后可以避免一个透明物体遮挡后续透明物体
            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite Off

            HLSLPROGRAM

            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            // 功能总入口
            #include "Includes/WaterWaves.hlsl"
            #include "Includes/WaterAppearance.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 normalOS : TEXCOORD1;
                float3 positionWS : TEXCOORD2;
            };

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseColor;

                float4 _AmbientColor;

                float4 _WindDirection;
                float _WindSpeed;
                float _SpectrumStrength;

                float _GridDeltaX;
                float _GridDeltaZ;

                float _RandomSeed;

                float _DebugView;
                float _SlopeDebugScale;

                float _WaterF0;

                float _EnvironmentPerceptualRoughness;
                float _EnvironmentOcclusion;

                float4 _SpecularColor;
                float _SpecularStrength;
                float _Shininess;

                int _SpecularModel;
            CBUFFER_END

            Varyings vert(Attributes IN)
            {
                Varyings OUT;

                float3 positionOS = IN.positionOS.xyz;

                // 根据材质参数组装整个波浪系统的输入
                WaterWaveParameters parameters;
                parameters.windDirection = _WindDirection.xy;
                parameters.windSpeed = _WindSpeed;
                parameters.spectrumStrength = _SpectrumStrength;
                parameters.deltaKx = _GridDeltaX;
                parameters.deltaKz = _GridDeltaZ;
                parameters.randomSeed = _RandomSeed;

                // 计算当前顶点的总高度和总坡度
                WaveResult waves = EvaluateWaterWaves(
                    positionOS.xz,
                    _Time.y,
                    parameters
                );

                positionOS.y += waves.height;

                float3 normalOS = CalculateNormalOS(waves.dhdx, waves.dhdz);

                OUT.positionWS = TransformObjectToWorld(positionOS);
                OUT.positionCS = TransformObjectToHClip(positionOS);
                OUT.normalOS = normalOS;

                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                // 将物体空间法线坐标转换为世界空间坐标
                float3 normalWS = normalize(TransformObjectToWorldNormal(IN.normalOS));

                // 顶点指向摄像机的方向向量
                float3 viewDirWS = normalize(_WorldSpaceCameraPos - IN.positionWS);

                // 将裁剪空间坐标转换成屏幕二维平面的坐标
                float2 screenUV = GetNormalizedScreenSpaceUV(IN.positionCS);

                // 获取主光源
                Light mainLight = GetMainLight();
                float3 lightDirectionWS = mainLight.direction.xyz;
                float3 lightColor = mainLight.color.rgb;

                // 从材质参数组装颜色输入
                WaterColorParameters parameters;
                parameters.baseColor = _BaseColor;

                parameters.lightDirectionWS = lightDirectionWS;
                parameters.lightColor = lightColor;
                parameters.ambientColor = _AmbientColor.rgb;

                parameters.waterF0 = _WaterF0;

                parameters.specularColor = _SpecularColor.rgb;
                parameters.specularStrength = _SpecularStrength;
                parameters.shininess = _Shininess;

                parameters.environmentPerceptualRoughness = _EnvironmentPerceptualRoughness;
                parameters.environmentOcclusion = _EnvironmentOcclusion;

                parameters.specularModel = _SpecularModel;

                // 统一计算水面颜色
                WaterColorResult result = EvaluateWaterAppearance(
                    normalWS,
                    viewDirWS,
                    IN.positionWS,
                    screenUV,
                    parameters
                );

                // Mode 5: 镜面高光可视化
                if(_DebugView > 4.5)
                {
                    return half4(result.specularContribution, 1);
                }

                // Mode 4: 环境反射光可视化
                if(_DebugView > 3.5)
                {
                    return half4(result.environmentColor, 1);
                }

                // Mode 3: Fresnel 可视化
                if(_DebugView > 2.5)
                {
                    float fresnel = result.fresnel;
                    return half4(fresnel, fresnel, fresnel, 1);
                }

                // Mode 2: 坡度可视化
                if(_DebugView > 1.5)
                {
                    float slopeMagnitude = length(normalWS.xz) / max(abs(normalWS.y), 1e-5);
                    float debugValue = saturate(slopeMagnitude * _SlopeDebugScale);
                    return half4(debugValue, debugValue, debugValue, 1);
                }

                // Mode 1: 法线可视化
                if(_DebugView > 0.5)
                {
                    return half4(normalWS * 0.5 + 0.5, 1);
                }

                // Mode 0: 正常光照 
                // 最终颜色的透明度为 _BaseColor 的透明度
                return result.finalColor;
             }
 
            ENDHLSL
        }
    }
}
