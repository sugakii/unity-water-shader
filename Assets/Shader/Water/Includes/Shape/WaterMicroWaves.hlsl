#ifndef WATER_MICRO_WAVES_INCLUDED
#define WATER_MICRO_WAVES_INCLUDED

#include "../Common/WaterConstants.hlsl"
#include "WaterShapeTypes.hlsl"
#include "WaterShapeConfig.hlsl"
#include "WaterRandom.hlsl"

static const uint MICRO_WAVE_BAND_LOW = 0u;
static const uint MICRO_WAVE_BAND_MID = 1u;

// 计算波浪在当前位置、当前时刻的相位，并把参与运算时间限制在一个周期内
float MicroWavePhase(float spatialPhase, float angularSpeed, float time, float offset)
{
    float wrappedTime = time;
    if (abs(angularSpeed) > 1e-8)
    {
        float period = 2.0 * WATER_PI / abs(angularSpeed);
        wrappedTime = fmod(time, period);
    }
    return spatialPhase - angularSpeed * wrappedTime + offset;
}

// 分层随机采样，确保频率分布更加均匀且保留随机性
// 完全随机采样可能导致频率聚集在某个区间，另一些区间却缺少波浪
MicroWaveParameters GenerateMicroWaveParameters(uint waveIndex, MicroParameters parameters)
{
    MicroWaveParameters wave;

    // 分别得到当前波浪的频段和在该频段中的序号
    uint band = waveIndex / MICRO_WAVES_PER_BAND;
    uint bandIndex = waveIndex % MICRO_WAVES_PER_BAND;

    // t = (i + r) / 4，得到插值
    // 四组波各占一个区间，每组波又能在自己的区间内随机变化，频率均匀分布
    float frequencyT = (float(bandIndex) + MicroWaveRandom(waveIndex, 0u, parameters.randomSeed))
        / float(MICRO_WAVES_PER_BAND);

    // 低频提供较宽的起伏，中频构成主要水纹，高频补充少量细节。
    // 单独指定各频段范围，避免放大主体水纹时把细节也全部拉成大鼓包。
    float2 frequencyRange =
        band == MICRO_WAVE_BAND_LOW ? float2(0.7, 1.0) :
        band == MICRO_WAVE_BAND_MID ? float2(1.0, 2.0) :
        float2(3.0, 5.0);
    float frequencyRatio = exp2(lerp(log2(frequencyRange.x), log2(frequencyRange.y), frequencyT));

    // 坡度能量集中在主体水纹：低频 15%、中频 70%、高频 15%。
    float energyFraction =
        band == MICRO_WAVE_BAND_LOW ? 0.15 :
        band == MICRO_WAVE_BAND_MID ? 0.70 :
        0.15;

    float windLengthSq = dot(parameters.windDirection, parameters.windDirection);
    float2 windDirection = windLengthSq > 1e-8
        ? parameters.windDirection * rsqrt(windLengthSq) : float2(1.0, 0.0);

    // 模乘置换，重排索引顺序，5 和 12 互质，保证方向区间被完整分配，同时改变分配顺序
    uint angleBin = (waveIndex * 5u) % MICRO_WAVE_COUNT;
    float angleT = (float(angleBin) + MicroWaveRandom(waveIndex, 1u, parameters.randomSeed))
        / float(MICRO_WAVE_COUNT);

    // 偏转角控制在 -81° ~ 81° 间，防止偏转角超过 90°
    float angle = lerp(-WATER_PI * 0.45, WATER_PI * 0.45, angleT);
    float angleSin, angleCos;
    sincos(angle, angleSin, angleCos);
    wave.direction = float2(
        windDirection.x * angleCos - windDirection.y * angleSin,
        windDirection.x * angleSin + windDirection.y * angleCos
    );

    wave.frequency = parameters.frequency * frequencyRatio;

    // 坡度与波数成正比，k = 2πf，因此坡度与频率成正比，这样会导致高配波对法线产生过强的影响
    // Ai = A0 * √(Ei / 4) / ri，ki = 2πf0ri
    // 将上述两个公式代入坡度公式 slope = Ai * ki，此时频率倍率被抵消了，也就是说坡度不受频率倍率的影响
    // 通过这种方法，在同一频段配置下的不同频率波浪也可以拥有近似一致的坡度幅度
    wave.amplitude = parameters.amplitude * sqrt(energyFraction / float(MICRO_WAVES_PER_BAND))
        / frequencyRatio;

    // 流速与频率开方的倒数成正比，因此要乘 rsqrt(frequencyRatio)
    // 长波传播得更快，短波传播得更慢
    wave.flowSpeed = parameters.flowSpeed * rsqrt(frequencyRatio)
        * lerp(0.85, 1.15, MicroWaveRandom(waveIndex, 2u, parameters.randomSeed));

    // 将随机数转换为弧度制
    wave.phaseOffset = 2.0 * WATER_PI * MicroWaveRandom(waveIndex, 3u, parameters.randomSeed);
    wave.bendPhaseOffset = 2.0 * WATER_PI * MicroWaveRandom(waveIndex, 4u, parameters.randomSeed);
    wave.packetPhaseOffset = 2.0 * WATER_PI * float2(
        MicroWaveRandom(waveIndex, 5u, parameters.randomSeed),
        MicroWaveRandom(waveIndex, 6u, parameters.randomSeed)
    );

    return wave;
}

void AccumulateDirectionalMicroWave(
    float2 positionOS,
    float time,
    MicroWaveParameters wave,
    float bendStrength,
    float packetStrength,
    inout WaveResult total,
    inout MicroWaveVariance variance
)
{
    float2 direction = wave.direction;

    // 与波浪传播方向垂直的方向
    float2 transverse = float2(-direction.y, direction.x);
    float waveNumber = 2.0 * WATER_PI * wave.frequency;
    float angularSpeed = waveNumber * wave.flowSpeed;

    // 使弯曲调制的空间频率比主体波浪低
    float bendWaveNumber = waveNumber * 0.15;

    // 弯曲与包络采用不同的运动速度，让纹理在数秒尺度内演化。
    float bendPhase = MicroWavePhase(
        bendWaveNumber * dot(positionOS, transverse),
        angularSpeed * 0.43,
        time,
        wave.bendPhaseOffset
    );

    float bendSin, bendCos;
    sincos(bendPhase, bendSin, bendCos);

    // 利用两个低频调制相位，得到局部振幅包络
    float2 packetDirection = direction * 0.6 + transverse * 0.8;
    float2 packetGradientA = waveNumber * 0.23 * direction;
    float2 packetGradientB = waveNumber * 0.19 * packetDirection;
    float packetPhaseA = MicroWavePhase(
        dot(positionOS, packetGradientA), angularSpeed * 0.61, time, wave.packetPhaseOffset.x
    );
    float packetPhaseB = MicroWavePhase(
        dot(positionOS, packetGradientB), -angularSpeed * 0.37, time, wave.packetPhaseOffset.y
    );
    float packetSinA, packetCosA, packetSinB, packetCosB;
    sincos(packetPhaseA, packetSinA, packetCosA);
    sincos(packetPhaseB, packetSinB, packetCosB);
    float packetShape = packetSinA * packetSinB;
    float2 packetShapeGradient = packetCosA * packetSinB * packetGradientA
        + packetSinA * packetCosB * packetGradientB;

    // 复用包络相位驱动弯曲；不同方向与速度共同改变局部纹理形状。
    float bendShape = 0.65 * bendSin + 0.35 * packetShape;
    float2 bendGradient = 0.65 * bendWaveNumber * bendCos * transverse
        + 0.35 * packetShapeGradient;
    float phase = MicroWavePhase(
        waveNumber * dot(positionOS, direction),
        angularSpeed, time, wave.phaseOffset
    ) + bendStrength * bendShape;
    float2 phaseGradient = waveNumber * direction + bendStrength * bendGradient;

    float modulation = 0.7 * packetStrength;
    float packetNormalization = rsqrt(1.0 + 0.25 * modulation * modulation);
    float envelope = (1.0 + modulation * packetShape) * packetNormalization;
    float2 envelopeGradient = modulation * packetNormalization * packetShapeGradient;

    // 每个谐波按自身频率过滤，屏幕导数在所有像素一致执行。
    float cyclesPerPixel = max(abs(ddx(phase)), abs(ddy(phase))) / (2.0 * WATER_PI);
    float fundamentalVisibility = 1.0 - smoothstep(0.20, 0.50, cyclesPerPixel);
    float harmonicVisibility = 1.0 - smoothstep(0.20, 0.50, 2.0 * cyclesPerPixel);
    float phaseSin, phaseCos;
    sincos(phase, phaseSin, phaseCos);
    float doubleSin = 2.0 * phaseSin * phaseCos;
    float doubleCos = phaseCos * phaseCos - phaseSin * phaseSin;
    float crestShape = 0.16;
    float slopeNormalization = rsqrt(1.0 + 4.0 * crestShape * crestShape);
    float filteredHeight = fundamentalVisibility * phaseSin
        - crestShape * harmonicVisibility * doubleCos;
    float filteredDerivative = fundamentalVisibility * phaseCos
        + 2.0 * crestShape * harmonicVisibility * doubleSin;

    // 对包络和波形同时求导，局部强弱变化也贡献坡度。
    float amplitude = wave.amplitude * slopeNormalization;
    float2 waveSlope = amplitude * (
        envelope * filteredDerivative * phaseGradient + filteredHeight * envelopeGradient
    );
    total.height += amplitude * envelope * filteredHeight;
    total.dhdx += waveSlope.x;
    total.dhdz += waveSlope.y;
    // 相位均匀分布下的近似方差，补偿被过滤掉的法线细节。
    float fundamentalLost = 1.0 - fundamentalVisibility * fundamentalVisibility;
    float harmonicLost = 1.0 - harmonicVisibility * harmonicVisibility;
    variance.height += 0.5 * amplitude * amplitude * envelope * envelope
        * (fundamentalLost + crestShape * crestShape * harmonicLost);
    variance.slope += 0.5 * amplitude * amplitude * (
        envelope * envelope * dot(phaseGradient, phaseGradient)
            * (fundamentalLost + 4.0 * crestShape * crestShape * harmonicLost)
        + dot(envelopeGradient, envelopeGradient)
            * (fundamentalLost + crestShape * crestShape * harmonicLost)
    );
}

WaveResult EvaluateMicroWaves(
    float2 positionOS,
    MicroParameters parameters,
    float time,
    out MicroWaveVariance variance
)
{
    WaveResult result = (WaveResult)0;
    variance = (MicroWaveVariance)0;
    if (parameters.frequency <= 1e-6 || parameters.amplitude <= 0.0)
    {
        return result;
    }
    [unroll]
    for (uint waveIndex = 0u; waveIndex < MICRO_WAVE_COUNT; waveIndex++)
    {
        MicroWaveParameters wave = GenerateMicroWaveParameters(waveIndex, parameters);
        AccumulateDirectionalMicroWave(
            positionOS, time, wave,
            max(parameters.bendStrength, 0.0), saturate(parameters.packetStrength),
            result, variance
        );
    }
    return result;
}

WaveResult EvaluateMicroWaves(
    float2 positionOS,
    MicroParameters parameters,
    float time,
    out float unresolvedVariance
)
{
    MicroWaveVariance variance;
    WaveResult result = EvaluateMicroWaves(positionOS, parameters, time, variance);
    unresolvedVariance = variance.slope;
    return result;
}

#endif
