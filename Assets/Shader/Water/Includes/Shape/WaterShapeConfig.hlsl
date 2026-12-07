#ifndef WATER_SHAPE_CONFIG_INCLUDED
#define WATER_SHAPE_CONFIG_INCLUDED

// 波浪模拟常量
static const float GRAVITY = 9.81;

// 波浪采样配置
#define WAVE_GRID_RADIUS 4
#define WAVE_COUNT ((2 * WAVE_GRID_RADIUS + 1) * (2 * WAVE_GRID_RADIUS + 1) - 1)

// 高频波浪组数
#define WATER_MICRO_WAVE_COUNT 4

#endif