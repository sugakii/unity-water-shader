# Unity Water Shader

使用 Unity URP 和 HLSL 编写的水面 Shader 学习项目，包含波谱采样、波浪顶点位移、法线计算、Fresnel、环境反射和 Phong 高光。

## 打开项目

1. 使用 Unity Hub 打开仓库目录。
2. 项目编辑器版本为 Unity **6000.5.6f1**，URP 版本为 **17.5.0**。首次打开时等待 Package Manager 还原依赖。
3. 打开 `Assets/Scenes/SampleScene.unity` 查看水面。

## 代码结构

- `Assets/Shader/Water/WaterSurface.shader` 提供材质属性和顶点、片元入口。
- `Assets/Shader/Water/Includes/WaterWaves.hlsl` 组织波浪求值。
- `Assets/Shader/Water/Includes/WaterColor.hlsl` 组织水面颜色求值。
- `Assets/Shader/Water/Includes/Shape/` 保存形状计算和类型。
- `Assets/Shader/Water/Includes/Color/` 保存颜色计算和类型。

材质的 Debug View 参数提供最终颜色、法线、坡度、Fresnel、环境反射和镜面高光视图。
