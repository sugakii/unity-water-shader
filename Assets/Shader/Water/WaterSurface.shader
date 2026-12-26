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

        [Header(Refraction)]
        [Toggle] _RefractionEnabled("Refraction Enabled", Float) = 1
        _RefractionStrength("Refraction Strength", Range(0, 0.15)) = 0.035
        _RefractionFadeDepth("Refraction Shallow Fade", Float) = 0.5
        _RefractionDepthMargin("Refraction Depth Margin", Float) = 0.02

        [Header(Depth And Absorption)]
        [Toggle] _AbsorptionEnabled("Depth Absorption Enabled", Float) = 1
        _WaterExtinction("RGB Extinction Per World Unit", Vector) = (0.45, 0.16, 0.08, 0)
        _DeepWaterColor("Deep Water Scattering Color", Color) = (0.02, 0.16, 0.20, 1)

        // 波浪频谱生成
        [Header(Wave Simulation)]
        [Toggle] _OpenSea("Open Sea Grid", Float) = 0
        _ShoalingStrength("Shoaling Strength", Range(0, 1)) = 0
        _PropagationStrength("Shallow Propagation", Range(0, 1)) = 0
        _CrestLightScale("Crest Transmission",Range(0,4)) = 0.42
        _ScatterTint("Crest Scatter Tint",Color) = (0.18,0.94,0.82,1)
        _CausticScale("Underwater Caustics", Range(0,3)) = 0.38
        _VisibilityScale("Water Visibility Scale", Range(0.25,4)) = 1
        _ShoreTransitionStrength("Shore Transition Strength", Range(0, 1)) = 0.75
        _SurfStrength("Surf Breaking", Range(0, 1)) = 1
        [HideInInspector] _WavePath("Coastal phase path", 2D) = "black" {}
        [HideInInspector] _ShelfDepth("Shelf depth", 2D) = "black" {}
        [HideInInspector] _ShelfSpan("Shelf span", Float) = 0
        _WindDirection("Wind Direction", Vector) = (1, 0, 0, 0)
        _WindSpeed("Wind Speed", Float) = 8
        _SpectrumStrength("Spectrum Strength", Float) = 0.001

        // 高频微波参数
        [Header(Micro Wave)]
        _MicroWaveAmplitude("Micro Wave Amplitude", Float) = 0.006
        _MicroWaveFrequency("Micro Wave Frequency", Float) = 6
        _MicroWaveFlowSpeed("Micro Wave Flow Speed", Float) = 0.15
        _MicroWaveBendStrength("Micro Wave Bend Strength", Range(0, 2)) = 1.1
        _MicroWavePacketStrength("Micro Wave Packet Strength", Range(0, 1)) = 1.0
        _MicroWaveCrestInfluence("Macro Crest Influence", Range(0, 1)) = 1.0
        _MicroWaveTransportInfluence("Macro Transport", Range(0, 1)) = 1.0

        [Header(Natural Ripples)]
        _RippleAmplitude("Ripple Amplitude", Range(0, 0.03)) = 0.012
        _RippleFrequency("Ripple Frequency", Range(0.1, 8)) = 2.2
        _RippleSpeed("Ripple Expansion Speed", Range(0, 2)) = 0.45
        _RippleLifetime("Ripple Lifetime", Range(0.5, 10)) = 4
        _RipplePacketWidth("Ripple Packet Width", Range(0.05, 1)) = 0.24
        _RippleActivity("Ripple Activity", Range(0, 1)) = 0.6
        _RippleArea("Ripple Area Center XZ And Size XZ", Vector) = (0, 0, 10, 10)

        [Header(Surface Foam)]
        _CrestFoamStrength("Whitecap Strength", Range(0, 1)) = 0.78
        _ShoreFoamStrength("Shore Foam Strength", Range(0, 1)) = 0.88
        _FoamDetailSize("Foam Detail Tile Size", Range(0.3, 5)) = 1.85
        _FoamTint("Foam Tint", Color) = (0.87, 0.96, 0.97, 1)

        // 波数空间采样
        [Header(Spectrum Sampling)]
        _GridDeltaX("Grid Delta X", Float) = 0.5
        _GridDeltaZ("Grid Delta Z", Float) = 0.5

        // 波浪随机相位
        [Header(Randomization)]
        _RandomSeed("Random Seed", Float) = 2

        // 调试可视化
        [Header(Debug)]
        [IntRange] _DebugView("Debug View", Range(0, 18)) = 0
        _SlopeDebugScale("Slope Debug Scale", Float) = 2

        // 反射与镜面高光
        [Header(Environment Reflection)]
        _PerceptualRoughness("Perceptual Roughness", Range(0, 1)) = 0.10
        _EnvironmentOcclusion("Environment Occlusion", Range(0, 1)) = 1
        _PlanarReflectionStrength("Planar Reflection Strength", Range(0, 1)) = 1
        _PlanarReflectionDistortion("Planar Reflection Distortion", Range(0, 0.1)) = 0.015

        [Header(Fresnel)]
        _WaterF0("Water F0", Range(0, 1)) = 0.020373

        [Header(Specular)]
        _SpecularColor("Specular Color", Color) = (1, 1, 1, 1)
        _SpecularStrength("Specular Strength", Range(0, 2)) = 1
        _Shininess("Shininess", Range(1, 256)) = 64

        [Enum(Phong, 0, BlinnPhong, 1, CookTorrance, 2)]
        _SpecularModel("Specular Model", Integer) = 0

        [Enum(Combined, 0, MacroOnly, 1, DetailOnly, 2, Flat, 3)]
        _NormalSource("Normal Source", Integer) = 0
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
            Blend One OneMinusSrcAlpha
            ZWrite Off

            HLSLPROGRAM

            #pragma vertex vert
            #pragma target 3.5
            #pragma fragment frag
            #pragma multi_compile_fragment _ _REFLECTION_PROBE_BLENDING
            #pragma multi_compile_fragment _ _REFLECTION_PROBE_BOX_PROJECTION

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            // 功能总入口
            #include "Includes/WaterWaves.hlsl"
            #include "Includes/Shape/WaterContacts.hlsl"
            #include "Includes/Shape/WaterShoaling.hlsl"
            #include "Includes/Shape/WaterSwash.hlsl"
            #include "Includes/WaterAppearance.hlsl"
            #include "Includes/Appearance/WaterScattering.hlsl"
            #include "Includes/Appearance/WaterFoam.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 positionOS : TEXCOORD0;
                float2 macroSlope : TEXCOORD1;
                float3 positionWS : TEXCOORD2;
                float4 macroHeightData : TEXCOORD3; // 高度、方差、浅水权重、破碎权重
                float2 macroDisplacement : TEXCOORD4;
                float4 macroJacobian : TEXCOORD5;
                float wash : TEXCOORD6;
            };

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseColor;

                float4 _AmbientColor;
                float _RefractionEnabled;
                float _RefractionStrength;
                float _RefractionFadeDepth;
                float _RefractionDepthMargin;
                float _AbsorptionEnabled;
                float4 _WaterExtinction;
                float4 _DeepWaterColor;

                float4 _WindDirection;
                float _OpenSea;
                float _ShoalingStrength;
                float _PropagationStrength;
                float _CrestLightScale;
                float4 _ScatterTint;
                float _CausticScale;
                float _VisibilityScale;
                float _ShoreTransitionStrength;
                float _SurfStrength;
                float _ShelfSpan;
                float _WindSpeed;
                float _SpectrumStrength;

                float _MicroWaveAmplitude;
                float _MicroWaveFrequency;
                float _MicroWaveFlowSpeed;
                float _MicroWaveBendStrength;
                float _MicroWavePacketStrength;
                float _MicroWaveCrestInfluence;
                float _MicroWaveTransportInfluence;
                float _RippleAmplitude;
                float _RippleFrequency;
                float _RippleSpeed;
                float _RippleLifetime;
                float _RipplePacketWidth;
                float _RippleActivity;
                float4 _RippleArea;
                float _CrestFoamStrength;
                float _ShoreFoamStrength;
                float _FoamDetailSize;
                float4 _FoamTint;

                float _GridDeltaX;
                float _GridDeltaZ;

                float _RandomSeed;

                float _DebugView;
                float _SlopeDebugScale;

                float _WaterF0;

                float _PerceptualRoughness;
                float _EnvironmentOcclusion;
                float _PlanarReflectionStrength;
                float _PlanarReflectionDistortion;

                float4 _SpecularColor;
                float _SpecularStrength;
                float _Shininess;

                int _SpecularModel;
                int _NormalSource;
            CBUFFER_END

            float4 _OceanGrid;
            Varyings vert(Attributes IN)
            {
                Varyings OUT;

                float3 positionOS = IN.positionOS.xyz;
                float2 localGrid = positionOS.xz;
                positionOS.xz += _OceanGrid.xy + sign(localGrid)*_OceanGrid.z *
                    saturate((abs(localGrid)-80)/432);

                // 根据材质参数组装整个波浪系统的输入
                MacroParameters macroParameters;
                macroParameters.shelfSpan = _ShelfSpan;
                macroParameters.propagation = _PropagationStrength;
                macroParameters.openSea = _OpenSea;
                macroParameters.windDirection = _WindDirection.xy;
                macroParameters.windSpeed = _WindSpeed;
                macroParameters.spectrumStrength = _SpectrumStrength;
                macroParameters.deltaKx = _GridDeltaX;
                macroParameters.deltaKz = _GridDeltaZ;
                macroParameters.randomSeed = _RandomSeed;

                // 计算当前顶点的总高度和总坡度
                float macroHeightVariance = 0;
                MacroWaveTransport transport = (MacroWaveTransport)0;
                CrestMotion motion = (CrestMotion)0;
                WaveResult waves = (WaveResult)0;
                // The horizon is flat after the radial fade. Avoid the spectrum loop there.
                [branch] if (_OpenSea <= 0.5 || dot(localGrid,localGrid) < 6400)
                    waves = EvaluateMacroWaves(positionOS.xz, _Time.y, macroParameters,
                        macroHeightVariance, transport, motion);

                float2 scaleXZ = float2(length(TransformObjectToWorldDir(float3(1,0,0), false)),
                    length(TransformObjectToWorldDir(float3(0,0,1), false)));
                float2 size = (unity_RendererBounds_Max.xz - unity_RendererBounds_Min.xz) /
                    max(scaleXZ, 1e-4);
                float4 area = _FoamValid > 0.5 ? _FoamArea : float4(-0.5 * size, size);
                // The horizon skirt has large cells. Fade out geometric waves
                // before the grid becomes too sparse to resolve the shortest one.
                if (_OpenSea > 0.5)
                {
                    float distanceOS = length(localGrid);
                    float f = saturate((distanceOS - 44.0) / 36.0);
                    float fade = 1.0 - f * f * (3.0 - 2.0 * f);
                    float2 df = (-6.0 / 36.0) * f * (1.0 - f) * localGrid / max(distanceOS, 1e-4);
                    float2 slope = fade * float2(waves.dhdx, waves.dhdz) + df * waves.height;
                    waves.height *= fade;
                    waves.dhdx = slope.x;
                    waves.dhdz = slope.y;
                    transport.displacement *= fade;
                    transport.gradient *= fade;
                }
                WaterOrbit orbit = CalculateWaterOrbit(positionOS.xz, area, transport, _OpenSea);
                float2 shelf = ShapeShelfWave(positionOS.xz, orbit, macroHeightVariance,
                    _OpenSea * _ShoalingStrength, _ShelfSpan, _SurfStrength * _PropagationStrength, waves, motion);
                positionOS.xz += orbit.displacement;
                OUT.wash = ApplySwash(positionOS.xz, orbit.jacobian, waves);
                positionOS.y += waves.height;

                OUT.positionOS = positionOS.xz;

                // 传递宏观坡度
                OUT.macroSlope = float2(waves.dhdx, waves.dhdz);
                OUT.macroHeightData = float4(waves.height, macroHeightVariance, shelf);
                OUT.macroDisplacement = orbit.displacement;
                OUT.macroJacobian = orbit.jacobian;

                OUT.positionWS = TransformObjectToWorld(positionOS);
                OUT.positionCS = TransformObjectToHClip(positionOS);

                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                if (_DebugView > 15.5 && _DebugView < 16.5) return half4(IN.macroHeightData.www, 1);
                if (_DebugView > 14.5 && _DebugView < 15.5) return half4(IN.macroHeightData.zzz, 1);
                // 在片元阶段组装微观参数
                MicroParameters microParameters;
                microParameters.windDirection = _WindDirection.xy;
                microParameters.amplitude = _MicroWaveAmplitude;
                microParameters.frequency = _MicroWaveFrequency;
                microParameters.flowSpeed = _MicroWaveFlowSpeed;
                microParameters.randomSeed = _RandomSeed;
                microParameters.bendStrength = _MicroWaveBendStrength;
                microParameters.packetStrength = _MicroWavePacketStrength;

                RippleParameters rippleParameters;
                rippleParameters.amplitude = _RippleAmplitude;
                rippleParameters.frequency = _RippleFrequency;
                rippleParameters.speed = _RippleSpeed;
                rippleParameters.lifetime = _RippleLifetime;
                rippleParameters.packetWidth = _RipplePacketWidth;
                rippleParameters.activity = _RippleActivity;
                rippleParameters.randomSeed = _RandomSeed;
                rippleParameters.area = _RippleArea;

                MicroWaveVariance microVariance;
                // 在位移后的坐标与原始网格之间插值，避免二次输运。
                float transportInfluence = saturate(_MicroWaveTransportInfluence);
                float2 microPosition = IN.positionOS - transportInfluence * IN.macroDisplacement;
                float2 rippleSlope;
                WaveResult microWaves = EvaluateWaterDetails(
                    microPosition,
                    microParameters,
                    rippleParameters,
                    _Time.y,
                    microVariance,
                    rippleSlope
                );
                float4 inverseJ = InverseWaterJacobian(IN.macroJacobian);
                TransformTransportedMicroSlope(inverseJ,
                    transportInfluence, microWaves, microVariance);

                float2 macroSlope = WaterSlopeToSurface(inverseJ, IN.macroSlope);
                WaveResult macroWaves;
                macroWaves.height = IN.macroHeightData.x;
                macroWaves.dhdx = macroSlope.x;
                macroWaves.dhdz = macroSlope.y;
                float crestGain;
                microWaves = ModulateMicroWavesByMacro(
                    macroWaves, IN.macroHeightData.y, microWaves,
                    _MicroWaveCrestInfluence, microVariance, crestGain
                );
                float2 microSlope = float2(
                    microWaves.dhdx,
                    microWaves.dhdz
                );

                microSlope += ContactSlope(IN.positionOS,_Time.y);
                float2 finalSlope = macroSlope + microSlope;

                // 根据调试参数选择法线来源
                if(_NormalSource == 1)
                {
                    finalSlope = macroSlope;
                }
                else if(_NormalSource == 2)
                {
                    finalSlope = microSlope;
                }
                else if(_NormalSource == 3)
                {
                    finalSlope = float2(0, 0);
                }

                // 构造最终法线
                float3 normalOS = CalculateNormalOS(
                    finalSlope.x,
                    finalSlope.y
                );

                // 转换成世界空间法线
                float3 normalWS = normalize(TransformObjectToWorldNormal(normalOS));

                // 像素内法线的近似方差，加上被过滤掉的坡度能量。
                float3 normalDx = ddx(normalWS);
                float3 normalDy = ddy(normalWS);
                float normalVariance = (dot(normalDx, normalDx) + dot(normalDy, normalDy)) / 12.0;
                float unresolvedVariance = _NormalSource == 0 || _NormalSource == 2
                    ? microVariance.slope : 0.0;
                float roughnessSquared = _PerceptualRoughness * _PerceptualRoughness;
                float filteredAlphaSquared = saturate(roughnessSquared * roughnessSquared
                    + min(0.5 * (normalVariance + unresolvedVariance), 0.06));
                float filteredRoughness = max(0.035, sqrt(sqrt(filteredAlphaSquared)));

                // 顶点指向摄像机的方向向量
                float3 viewDirWS = GetWorldSpaceNormalizeViewDir(IN.positionWS);

                // 将裁剪空间坐标转换成屏幕二维平面的坐标
                float2 screenUV = GetNormalizedScreenSpaceUV(IN.positionCS);

                // 获取主光源
                Light mainLight = GetMainLight();
                float3 lightDirWS = mainLight.direction.xyz;
                float3 lightColor = mainLight.color.rgb;

                // 从材质参数组装颜色输入
                WaterColorParameters macroParameters;
                macroParameters.causticStrength = _CausticScale;
                macroParameters.time = _Time.y;
                macroParameters.baseColor = _BaseColor;

                macroParameters.lightDirWS = lightDirWS;
                macroParameters.lightColor = lightColor;
                macroParameters.ambientColor = _AmbientColor.rgb;

                macroParameters.waterF0 = _WaterF0;

                macroParameters.specularColor = _SpecularColor.rgb;
                macroParameters.specularStrength = _SpecularStrength;
                macroParameters.shininess = _Shininess;

                macroParameters.perceptualRoughness = filteredRoughness;
                macroParameters.environmentOcclusion = _EnvironmentOcclusion;
                macroParameters.planarReflectionStrength = _PlanarReflectionStrength;
                macroParameters.planarReflectionDistortion = _PlanarReflectionDistortion;

                macroParameters.specularModel = _SpecularModel;
                macroParameters.refractionEnabled = _RefractionEnabled;
                macroParameters.refractionStrength = _RefractionStrength;
                macroParameters.refractionFadeDepth = _RefractionFadeDepth;
                macroParameters.refractionDepthMargin = _RefractionDepthMargin;
                macroParameters.absorptionEnabled = _AbsorptionEnabled;
                float4 flow = 0;
                if (IN.wash > 0) flow = _Swash.SampleLevel(sampler_Swash,WashUV(IN.positionOS),0);
                macroParameters.shallowDepth = max(flow.x,0);
                macroParameters.shoreBlend = saturate(IN.wash * _ShoreTransitionStrength);
                macroParameters.extinction = _WaterExtinction.xyz / max(_VisibilityScale,0.25);
                macroParameters.deepWaterColor = _DeepWaterColor.rgb;

                // 统一计算水面颜色
                WaterColorResult result = EvaluateWaterAppearance(
                    normalWS,
                    viewDirWS,
                    IN.positionWS,
                    screenUV,
                    macroParameters
                );

                half3 crestLight = WaterCrestLight(macroWaves.height,IN.macroHeightData.y,
                    IN.wash,normalWS,viewDirWS,lightDirWS,lightColor,_ScatterTint.rgb,_CrestLightScale);
                if (_DebugView > 17.5) return half4(crestLight,1);
                if (_DebugView > 16.5) return half4(result.caustic.xxx,1);
                result.finalColor.rgb += crestLight * (1-result.fresnel) * result.finalColor.a;

                float3 foam = WaterFoamCoverage(IN.positionOS, IN.macroDisplacement, microSlope,
                    float2(_CrestFoamStrength, _ShoreFoamStrength), _FoamDetailSize, _Time.y, _OpenSea,
                    abs(dot(viewDirWS, TransformObjectToWorldNormal(float3(0, 1, 0)))));
                float tile = max(0.1,_FoamDetailSize);
                float lod = max(0,log2(max(length(fwidth(IN.positionOS))*512/tile,1)));
                float opacity = 1;
                float coastMask = CoastDepthMask(IN.positionOS, IN.wash);
                if (IN.wash > 0)
                {

                    opacity = lerp(1,smoothstep(0.003,0.045,flow.x),IN.wash);
                    clip(opacity-0.002);
                    float coverage = SwashCoverage(IN.positionOS,flow,_Time.y,tile,_ShoreFoamStrength,lod);
                    foam.yz = lerp(foam.yz,float2(flow.w,coverage),IN.wash);
                    float activeWater = smoothstep(0.002,0.045,flow.x);
                    float edgeCoverage = lerp(0.58,1.0,activeWater);
                    opacity *= lerp(1.0,edgeCoverage,coastMask*_ShoreTransitionStrength);
                }
                if (_DebugView > 13.5) return half4(foam.zzz, 1);
                if (_DebugView > 12.5) return half4(foam.yyy, 1);
                if (_DebugView > 11.5) return half4(foam.xxx, 1);
                // Mode 11: 自然涟漪坡度，输运坐标中的局部值。
                if (_DebugView > 10.5) return half4(saturate(length(rippleSlope) * 12.0).xxx, 1);
                // Mode 10: 当前相机是否有可用的平面倒影。
                if (_DebugView > 9.5) return half4(_WaterPlanarValid.xxx, 1);
                // Mode 9: RGB 透射率。
                if (_DebugView > 8.5) return half4(result.transmittance, 1);
                // Mode 8: 折射采样是否通过深度保护。
                if (_DebugView > 7.5) return half4(result.refractionAccepted.xxx, 1);
                // Mode 7: 水中光程，5 米映射为白色。
                if (_DebugView > 6.5) return half4(saturate(result.opticalDepth / 5.0).xxx, 1);

                // Mode 6: 宏观波对微波的强度调制，亮处细纹较强。
                if(_DebugView > 5.5)
                {
                    return half4(crestGain.xxx, 1);
                }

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

                return opacity * CompositeWaterFoam(result.finalColor, foam.z, _FoamTint.rgb,
                    lightColor, _AmbientColor.rgb, normalWS, lightDirWS);
             }
 
            ENDHLSL
        }
    }
}
