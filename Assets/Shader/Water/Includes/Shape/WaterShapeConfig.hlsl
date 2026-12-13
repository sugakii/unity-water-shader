#ifndef WATER_SHAPE_CONFIG_INCLUDED
#define WATER_SHAPE_CONFIG_INCLUDED

// 波浪模拟常量
static const float GRAVITY = 9.81;

// 高频微波数量
#define MICRO_WAVES_PER_BAND 4
#define MICRO_WAVE_COUNT (3 * MICRO_WAVES_PER_BAND)

// 固定候选波源数量，通过 activity 控制活跃比例。
#define RIPPLE_SOURCE_COUNT 8

// 波浪采样配置
#define WAVE_GRID_RADIUS 4
#define WAVE_COUNT ((2 * WAVE_GRID_RADIUS + 1) * (2 * WAVE_GRID_RADIUS + 1) - 1)

#endif
