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

阶段 04 已实现局部自然涟漪，对应分支 stage/04-natural-ripples。

- Shape/WaterRipples.hlsl 负责局部环形波包、生命周期、解析坡度与屏幕空间过滤。
- Shape/WaterRandom.hlsl 新增按波源编号、代次和通道取样的整数随机函数，保留原有宏观与微波序列。
- Shape/WaterShapeTypes.hlsl 保存 RippleParameters 输入配置，求值输出复用 WaveResult 与细节方差结构。
- WaterWaves.hlsl 的 EvaluateWaterDetails 整合原微波和自然涟漪，再沿用宏观输运、链式求导及高度调制。
- WaterSurface.shader 只新增材质参数装配、调用与 Debug View 11，未加入波源生成或环形波数学计算。

每个波源生成一个向外传播的高斯包络环形波包，传播相位为 k*(r-speed*age)。空间梯度同时包含波形、径向包络、源点平滑衰减和方向包络的导数。生命周期首尾用 smoothstep 平滑渐入渐出，波源位置仅在旧事件完全消失后重新随机生成。

固定 8 个候选波源，通过 Ripple Activity 控制事件活跃概率，各波源错峰生成。默认 Activity 为 0.6，生命周期为 4 秒，每代间隔为生命周期的 1.6 倍。8 个波源不会始终同时出现，也没有逐帧随机重置。默认波幅 0.012、频率 2.2 周期 / 物体空间单位、扩散速度 0.45 单位 / 秒、波包宽度 0.24。

Ripple Area 为物体空间 XZ 中心和区域长宽，默认 (0,0,10,10)，匹配当前 10x10 水面。放大水域或修改 Mesh 时需要相应设置该参数。涟漪在宏观反向输运坐标中求值，保留随宏观波运动和局部伸缩的效果，不依赖世界坐标高度。

涟漪只参与片元法线，不直接改变 Mesh 高度。Normal Source 的数值 2 仍表示细节法线，其显示名称从 MicroOnly 改为 DetailOnly，包含微波与涟漪。Debug View 11 单独显示涟漪在输运坐标中的坡度大小，已乘以 12 方便查看。Ripple Amplitude 或 Ripple Activity 设为 0 可关闭本阶段效果。

阶段 04 通过 Unity MCP 编译、15 组 HDR 渲染边界检查及 36 帧生命周期渲染。边界覆盖关闭振幅、零 / 高频率、零 / 全活跃、零速度、零生命周期、零宽度、零区域、时间 0 与 100000 秒，以及负种子和大种子，并补充了正交相机检查。所有读取的像素均为有限值。关闭涟漪与实际第三阶段源码对比的 HDR 最大 RGB 误差约为 1.91e-6。另有 1000 组解析坡度数值求导检查，最大绝对误差约 4.74e-10，源点处高度与坡度均为零，生命周期边界连续性检查通过。

本阶段属于美术可控的程序化表面细节。它没有模拟真实波源力、毛细 / 重力色散、岸壁反弹或物体交互。单个源仍具有环形结构，自然程度来自局部包络、方向强弱、错峰生成、多源叠加和宏观输运。正常着色中的可见程度依赖环境反射内容与光照角度，调试视图中的高对比圆环不代表最终画面亮度。

屏幕空间过滤针对环形载波，相位过滤掉的方差继续传递到现有高光抗锯齿。非常小的包络或远距离镜头仍需后续采样与性能验收。新增 8 个候选源会增加片元计算成本，尚未测量目标设备上的 GPU 毫秒开销。Presets/RipplesStage04.json 保存本轮参数。

阶段 05 波峰飞溅

当前分支 `stage/05-crest-spray-v2` 基于初版 `stage/05-crest-spray` 的 33138f6。两版均沿用阶段 04 的水面，不包含已放弃的表面白沫分支。

在 Unity 中选择水面对象，执行 Tools/Water/Enable Crest Spray 并保存场景。组件引用 WaterCrestSpray.compute 和 WaterSpray.shader，关闭 Water Crest Spray 即可单独关闭飞溅。仓库只包含 Assets/Shader，场景和材质需在本地配置。

旧场景的序列化参数会保留。将 Water Crest Spray 的 Minimum Height 设为 0.26 米，Vertical Speed Limit 设为 1.65 米/秒，Drop Radius 设为 0.012 米。新组件默认使用这组值。原有 launchSpeed 字段仅限制竖直速度上限。

- WaterMacroWaves.hlsl 在同一波谱上求水平轨道速度 Σ(ω h d)、竖直速度、凸性和水平压缩量 Σ(k h)。飞溅继承局部水流，风速只参与波谱计算。
- WaterCrestSpray.compute 的 DetectCrests 用 16×16 个带抖动的探测点检查瞬时高度和凸性。压缩量大于 0.06、沿水流的绝对坡度小于 0.095 且接近浪峰时才触发。每点冷却 0.85 秒，需回落或失去凸性后才能再次触发。这些是为当前波谱选的视觉近似。
- LaunchDrop 在横跨水流的弧线上重新检查每个出生点。令 h 为高于静水面的高度，初始竖直速度满足 v²/(2g) ≤ min(0.75 × (h − Minimum Height), 0.32 × h)。这限制了水滴从出生位置继续上升的高度。SimulateDrops 施加阻力与重力，触水、越界或超时即回收。每个探测点有 12 个槽位，合计 3072 个，运行时无需 CPU 回读。
- WaterSpray.shader 用相邻水滴的短轨迹生成薄水片，按间距和年龄撕开，最长持续 0.14 秒。离散水滴与雾滴继续飞行。WaterCrestSpray.cs 管理 GPU 资源和相机绘制。

当前目标为支持 Compute Shader 的桌面平台，水面为局部 Y=0、水平放置的矩形。水滴与解析波面相交时回收，未实现物体碰撞、回落涟漪或水体体积遮挡。停顿超过 0.25 秒重置粒子。GPU 耗时仍需在目标设备测量。

Unity GPU 回读测试采用 10×10 水面、风向 (1,1)、波谱强度 0.00125、网格步长 (0.5,0.5) 和种子 2。每组从空缓冲开始，首帧步长为零，包含首尾帧。以下为 30 Hz 数据，记录单颗水滴相对出生中心的最大上升值。不同时间窗不可直接用于比较风速效应。

| 风速 | 采样时间（秒） | 出生水滴数 | 最大上升 |
| --- | --- | --- | --- |
| 4 | 200–203 | 0 | — |
| 4.5 | 200–203 | 26 | 0.007 米 |
| 9.5 | 100–103 | 328 | 0.101 米 |
| 20 | 200–203 | 250 | 0.070 米 |
| 20，零波谱强度 | 200–203 | 0 | — |

风速 4.5 的出生高度约 0.261–0.277 米。15、30、60 Hz 下以上各组均未发现越过竖直能量上限或低于门槛发射的情况。离散检测会遗漏短峰，风速 9.5 的三组分别记录到 277、328、333 颗水滴。

阶段 06 浪尖白沫和岸边冲刷

分支 `stage/06-shore-crest-foam` 从第五阶段 f409913 开始。第五阶段继续负责空中的水片、水滴和雾滴，本阶段负责留在水面上的白沫。

### 场景接入

1. 选择水平矩形水面，运行 Tools/Water/Enable Surface Foam。首次运行会收集同场景附近无刚体、非触发器的 Collider。检查 Water Foam 的 Static Shores 列表，只留下实际接触水面的静态岸坡、岩石或池壁，保存场景。后续执行菜单会保留手工选择。
2. 改动岸线几何后，在 Water Foam 组件菜单执行 Rebuild Shore Heights。浅水范围 Shallow Depth 默认 0.20 米，白沫半衰期 Half Life 默认 0.52 秒。存在 Water Crest Spray 时共用 Minimum Height，否则使用 Standalone Crest Height。
3. 材质的 Whitecap Strength 和 Shore Foam Strength 分别控制两个来源。默认 0.78 和 0.88，细节单块宽度默认 1.85 个物体空间单位。两项强度都为零时停止更新。Debug View 12、13、14 分别显示浪尖历史、岸边历史和最终覆盖率。

### 实现与边界

- WaterShoreHeight 以静水面为零点，在水域外额外采样 8 格。每个位置只记录最高交点，桥梁和悬空物体需要从列表排除。没有岸线时仍可生成浪尖白沫。
- WaterSimulationInputs 与 WaterSimulation.hlsl 统一两套模拟的波谱输入。WaterFoam.compute 根据局部波高、压缩量、凸性和竖直速度生成浪尖泡沫。水深和邻近障碍物决定冲刷范围，上升与迎岸流速决定生成强度，退浪将残沫带回水中。
- WaterFoam 使用两张 128×128 RGHalf 贴图交替读写。每次更新沿水流反向采样历史，岸边半衰期为 Half Life / 0.68。约 30 Hz 更新，时间倒退或间隔超过 0.25 秒会清空历史。静态高度图和可平铺细节贴图在初始化时生成。WaterFoam.hlsl 负责细节和光照合成，保留原有预乘透明与折射输出。
- 当前针对 10×10 的水平水面和支持 RGHalf 随机写入的桌面 GPU。近岸回流为视觉近似。未模拟湿沙、水体体积守恒、岩石反射波或动态物体碰撞。大海面需要分块或多级采样，远距离和目标设备性能仍待验证。

### 验证

在 Unity 编辑器用临时斜坡与球形障碍测试，沿用第五阶段波谱，风速 20，30 Hz。静水初始两个通道均为零。造浪后，探测区内岸边泡沫前沿从局部 Z 2.93 移到 2.38，随后回到 2.85（选取 X 1–2、绿色通道大于 0.12）。远离岸线的 Z 小于 −2 区域未测到岸边来源。关闭波谱后 16 步，浪尖通道总量由 414.72 衰减到 202.56。检查帧的数值均在 0–1 内。

复测第五阶段相同时间窗和风速 4、4.5、9.5、20，出生水滴数仍为 0、26、328、250。临时测试几何与相机不保存在 SampleScene 中。

### 设计参考

[Crest 的 UpdateFoam.compute](https://github.com/wave-harmonic/crest/blob/master/crest/Assets/Crest/Crest/Shaders/Resources/UpdateFoam.compute) 提供了历史输运、衰减及区分浅水和浪尖来源的思路。[Unity BoatAttack 的 WaterCommon.hlsl](https://github.com/Unity-Technologies/BoatAttack/blob/master/Packages/com.verasl.water-system/Shaders/WaterCommon.hlsl) 展示了多来源覆盖率、纹理和光照合成。本工程用解析轨道速度、静态碰撞体高度和程序化细节独立实现。

### 阶段 06 补充 · 宏观波浪运动

分支 `stage/06-macro-wave-motion`，基于 a54cd6a。保持材质参数、波浪数量、重力色散关系和白沫生成阈值不变。

- WaterSpectrum 在 Phillips 谱上增加针对有限波数范围的经验风速增益，强风时提高短波占比。正反波按顺风偏好分配同一对波的能量。风速控制波谱，不直接乘到时间上，也没有独立的起浪风速门槛。
- WaterMacroWaves 为水平轨道按 min(1, 1/k) 分配权重，限制短波对网格挤压的贡献。用位移梯度上界的最大特征值限制整体变形。WaterOrbit 在池边平滑收住垂直于池壁的水平分量，保留沿岸和竖直运动。
- WaterSurface 的网格点从 q 移至 x = q + D。坡度用逆转置雅可比变换。白沫历史与满输运的细纹在 q 上采样，岸边高度在 x 上采样。飞溅从 x 发射，回落时反求水滴正下方的网格点，最多算三次波场。白沫和飞溅仍可使用限幅前的入射流速。

Unity GPU 验证使用 10×10 水面、101×101 采样点、风向 (1,1)、波谱强度 0.00125、波数步长 (0.5,0.5)、种子 2。时间 100–110 秒，步长 0.1 秒。各列依次为高度均方根、竖直速度均方根、水平位移均方根和最高波峰，单位为米和米每秒。

| 波谱 | 风速 | 高度 RMS | 竖直速度 RMS | 水平位移 RMS | 最高波峰 |
|---|---:|---:|---:|---:|---:|
| 原版 | 20 | 0.1261 | 0.3161 | 0 | 0.459 |
| 原版 | 100 | 0.1262 | 0.3164 | 0 | 0.460 |
| 新版 | 0 | 0 | 0 | 0 | 0 |
| 新版 | 4 | 0.0499 | 0.1451 | 0.0407 | 0.177 |
| 新版 | 10 | 0.0997 | 0.2641 | 0.0821 | 0.334 |
| 新版 | 20 | 0.1213 | 0.3311 | 0.0984 | 0.419 |
| 新版 | 50 | 0.1520 | 0.4378 | 0.1200 | 0.547 |
| 新版 | 100 | 0.1721 | 0.5142 | 0.1330 | 0.633 |

测试中最小水平雅可比行列式为 0.554，池壁法向位移小于 1e−6 米。另对风速 20 和 100 每隔 0.5 秒复核一次反求高度，与解析波面最大偏差小于 0.000013 米，不含网格三角形插值误差。

适用于当前矩形水面。未提供白沫模拟区域时，顶点着色器按居中、与世界轴对齐的水面估算局部边界。测试时间窗内的峰值不代表永久上限。仍未模拟浅水增陡、破碎、冲岸和反射回浪。
