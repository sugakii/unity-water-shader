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

阶段 02 已实现基于光程的 RGB 消光与水体颜色，对应分支 stage/02-depth-absorption，在阶段 01 上继续开发。

- 新增 Appearance/WaterAbsorption.hlsl，使用 T=exp(-extinction*depth) 计算各颜色通道透射率。
- 默认 RGB 消光系数为 (0.45, 0.16, 0.08)，单位为世界空间单位的倒数。这是美术起点，没有针对某种真实水样标定。
- Deep Water Scattering Color 默认 (0.02, 0.16, 0.20)，通过主光与环境颜色得到均匀介质的散射颜色近似。
- 开启 Depth Absorption 后，Base Color alpha 不再控制透射率，水中光程与消光系数共同控制。关闭吸收可恢复阶段 01 的常量染色。
- 关闭 Refraction Enabled 可回到早期透明路径。Debug View 9 显示 RGB 透射率，白色表示完整透射。
- 折射位移后的采样点到水面点之间的距离作为光程近似。它包含视角变化，不等同于垂直水深。
- 未采样到有效背景深度时，光程为零，避免把天空错误解释为无限深的水。

阶段 02 通过 Unity MCP 的 12 组 HDR 渲染边界检查，所有读取的像素均为有限值。覆盖关闭折射、偏移为零、偏移 0.15、消光为零、消光为 100、负消光、零浅水衰减距离、负深度保护间距、正交相机、零微波振幅、零宏观频谱及时间 100000 秒。透视和正交画面、光程与透射率调试画面均已检查。

有限像素检查只验证数值稳定性，不代表已通过所有镜头的视觉验收。单一散射颜色不包含多重散射、体积光和焦散。水下视角、XR 与移动端仍需单独开发和验证。

阶段 01 与 02 的默认参数在 Shader 中，开发现场的微波材质参数延续上一轮最终值。Presets/OpticsStage02.json 记录本次预览参数，可用于后续复现，代码不会自动加载该文件。

阶段 03 已实现可选平面反射、环境贴图回退与反射探针混合 / 盒投影变体，对应分支 stage/03-environment-reflections。

- Runtime/WaterPlanarReflectionMath.cs 负责反射矩阵与裁剪平面计算。
- Runtime/WaterPlanarReflection.cs 负责相机、HDR 纹理、刷新节流、按相机绑定与资源释放。
- Appearance/WaterPlanarReflection.hlsl 负责平面倒影采样、法线扰动、粗糙度 mip 与屏幕边缘回退。
- WaterEnvironment.hlsl 整合天空盒 / 探针与平面倒影。WaterAppearance.hlsl 继续负责 Fresnel 和最终颜色合成，新增组件不修改光吸收与波浪算法。
- Editor/WaterReflectionSetup.cs 只提供配置菜单。选择水面后，执行 Tools > Water > Enable Planar Reflection 即可添加组件。也可以手动添加 WaterPlanarReflection。
- Shader 中 Planar Reflection Strength 为 0 时使用天空盒 / 探针路径。缺少组件、采集失败、相机在水下或不支持的相机也会回退。
- Debug View 10 显示当前相机是否有有效的平面倒影。Debug View 4 继续显示最终参与合成的反射颜色。
- 视线方向统一使用 URP 的 GetWorldSpaceNormalizeViewDir，修正正交相机原先被当作透视相机处理的问题。

默认每个受支持相机以 30 Hz、半分辨率采集，最长边限制为 1024。反射相机关闭后处理、阴影、MSAA、Opaque Texture 与 Depth Texture。游戏视图默认采集 Camera.main，也可以在组件中指定相机。编辑模式下预览 Camera.main 与当前 Scene View，相机各自保存一份 HDR 纹理。

采集使用 UniversalRenderPipeline.SingleCameraRequest，并在渲染循环外通过 RenderPipeline.SubmitRenderRequest 发起。beginCameraRendering 只负责绑定已有纹理，不递归渲染。镜像相机隐藏且关闭自身自动渲染，水面 Renderer 在采集期间临时排除，GL.invertCulling 与 Renderer 状态在 finally 中恢复。

阶段 03 的 Unity MCP 测试使用临时红色 / 黄色物体验证倒影方向与法线扰动。5 组 HDR 场景覆盖透视、正交、倾斜平面、水下回退、组件禁用回退，所有像素为有限值。测试确认无关 MaterialPropertyBlock 属性保留、分辨率上限生效，以及禁用后反射相机和 RenderTexture 均释放。另有 500 组反射矩阵数值检查，覆盖平面点不变、两次反射恢复原点和有符号距离翻转。测试过程发现的纹理 Y 翻转与组件初始化问题已修正。

阶段 03 仍有以下限制。

- 以物体局部 XZ 的平均平面为反射面，宏观起伏通过微观 / 宏观最终法线扰动倒影近似。它不是完整的起伏水面光线追踪。
- 粗糙度使用普通 mip 近似，不是 GGX 卷积预过滤。反射阴影关闭可能使倒影中的受阴影物体偏亮。
- 平面反射增加场景渲染成本。节流、相机分辨率上限和 Reflection Layers 可控，但尚未完成目标硬件 GPU 毫秒预算验收。
- MaterialPropertyBlock 为每个水面 / 相机绑定纹理，可能影响该 Renderer 的 SRP Batcher 路径，需要后续性能阶段衡量。
- 当前不支持 XR、多层水面的互相反射与水下倒影。游戏运行默认只为指定相机采集，相机堆叠和分屏需单独配置 / 验收。
- 反射缓存会随采集更新，快速移动时可能有最多一个采集间隔的延迟。平均水面裁剪也可能省略低于平面的局部波峰附近物体。

组件附加在本地场景中用于预览，场景文件继续不上传。其他机器检出阶段 03 后，需要通过配置菜单附加组件。Presets/ReflectionsStage03.json 记录默认采集与材质设置，不会自动加载。

接口参考 Unity 6 RenderPipeline.SubmitRenderRequest 文档。
https://docs.unity.com/en-us/engine/6000.0/script-reference/unityengine/rendering/renderpipeline/submitrenderrequest

后续阶段推进自然涟漪、非交互泡沫与水花、阳光碎闪及性能评估。外部物体入水、碰撞、浮力与交互波纹仍留到下一轮。
