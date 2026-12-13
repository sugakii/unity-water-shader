水面 Shader 阶段记录

起点为 main 提交 091b055，保留宏观与微观波浪、坐标输运和三种镜面模型。后续阶段使用独立 GitHub 分支保存，只跟踪 Assets/Shader 下的代码、文档及 Unity 元数据。

阶段 01 已实现屏幕空间折射与深度保护，对应分支 stage/01-refraction-depth-protection。

- 新增 Appearance/WaterRefraction.hlsl，采样 URP 的不透明颜色和深度纹理。
- 通过视空间法线偏差生成折射偏移，浅水和屏幕边缘平滑减弱偏移。
- 偏移位置采样到前景、天空、屏幕外或无效深度时回退原始 UV。
- 预乘透明混合支持关闭折射时的原有外观，开启时在 Shader 内合成背景、反射与直接高光。
- 关闭 Refraction Enabled 可检查旧透明路径，Refraction Strength 为 0 可检查无扭曲合成。
- Debug View 7 显示光程，8 显示偏移是否通过深度检查。

运行需要 URP Opaque Texture 与 Depth Texture。两项在当前 PC_RPAsset 中已开启，阶段代码不会自动修改渲染管线。平台目标为当前 Windows DX12 与 Unity 6000.5.6f1 / URP 17.5.0。

阶段 01 在 Unity MCP 中完成 Shader 编译、固定时间透视与正交渲染、临时穿水物体和最大偏移 0.15 的测试，Shader 无编译错误。测试物体与相机均已销毁，没有写入场景。

折射采用屏幕空间 UV 偏移近似，只能看到颜色纹理内的不透明物体。它无法重建屏幕外物体、处理透明物体的正确层次，也没有模拟严格的 Snell 光线追踪。深度保护使用当前水面点的视深度作为近似参照，极端掠射和遮挡变化仍可能产生回退接缝。XR、移动端与动态分辨率尚未验收。

调试截图保存在开发机的 Codex visualizations 目录，不上传到源码分支。材质与场景延续项目既有约定，不上传 GitHub，新增参数的默认值保存在 WaterSurface.shader 中。

下一阶段将加入 Beer-Lambert RGB 消光与基于光程的水体颜色。
